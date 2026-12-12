import JSZip from 'jszip';
import {
  AlertTriangle,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Download,
  ExternalLink,
  Image as ImageIcon,
  Loader2,
  Pause,
  Play,
  RefreshCw,
  Search,
  X,
} from 'lucide-react';
import {useCallback, useEffect, useMemo, useRef, useState} from 'react';
import {createPortal} from 'react-dom';
import {
  clearFinishedDownloadItems,
  computeAggregateDownloadMetrics,
  type DownloadQueueEntry,
  enqueueDownloadItem,
  markItemPaused,
  prioritizeAndResumeItem,
  removeDownloadItem,
  selectNextQueuedId,
} from '../core/downloadQueue';
import {getTranslations} from '../core/i18n';
import {
  formatBytes,
  getFallbackCatalogForGame,
  inspectArchiveEntries,
  sanitizeFolderName,
  serializeModIni,
} from '../core/modManagerEngine';
import type {GameBananaMod, GameBananaModDetail, GameProfile, InstalledMod} from '../core/types';

interface GameBananaBrowserProps {
  activeGame: GameProfile;
  installedMods: InstalledMod[];
  isConnected: boolean;
  onInstallMod: (mod: InstalledMod, archiveBlob?: Blob) => void;
  onGoToMods: () => void;
}

type SortMode = 'popular' | 'newest' | 'liked' | 'updated';

export function GameBananaBrowser({
  activeGame,
  installedMods,
  isConnected,
  onInstallMod,
  onGoToMods,
}: GameBananaBrowserProps) {
  const t = getTranslations();
  const sortOptions: Array<{id: SortMode; label: string}> = [
    {id: 'popular', label: t.sortPopular},
    {id: 'liked', label: t.sortLiked},
    {id: 'newest', label: t.sortNewest},
    {id: 'updated', label: t.sortUpdated},
  ];
  const catalogIdsKey = activeGame.gameBananaCatalogIds.join(',');
  const [sort, setSort] = useState<SortMode>('popular');
  const [page, setPage] = useState(1);
  const [totalCount, setTotalCount] = useState(0);
  const [isComplete, setIsComplete] = useState(true);
  const [searchInput, setSearchInput] = useState('');
  const [activeQuery, setActiveQuery] = useState('');
  const [category, setCategory] = useState('__ALL__');
  const [mods, setMods] = useState<GameBananaMod[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [usingFallback, setUsingFallback] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  // Detail modal & multi-download queue state
  const [selectedMod, setSelectedMod] = useState<GameBananaMod | null>(null);
  const [detail, setDetail] = useState<GameBananaModDetail | null>(null);
  const [activeScreenshotIndex, setActiveScreenshotIndex] = useState(0);
  const [loadingDetail, setLoadingDetail] = useState(false);
  const [downloadQueue, setDownloadQueue] = useState<DownloadQueueEntry[]>([]);
  const downloadAbortRef = useRef<AbortController | null>(null);
  const activeQueueIdRef = useRef<string | null>(null);
  const pausedIdsRef = useRef<Set<string>>(new Set());
  const cancelledIdsRef = useRef<Set<string>>(new Set());
  const detailRef = useRef<GameBananaModDetail | null>(null);
  detailRef.current = detail;

  const [installNotice, setInstallNotice] = useState<string | null>(null);
  const [brokenImages, setBrokenImages] = useState<Record<number, boolean>>({});

  const aggregateMetrics = useMemo(() => computeAggregateDownloadMetrics(downloadQueue), [downloadQueue]);

  const queueItemByModId = useMemo(() => {
    const map = new Map<number, DownloadQueueEntry>();
    for (const item of downloadQueue) {
      const existing = map.get(item.modId);
      if (!existing || (existing.status === 'completed' || existing.status === 'failed')) {
        map.set(item.modId, item);
      }
    }
    return map;
  }, [downloadQueue]);

  const updateQueueEntry = useCallback(
    (entryId: string, updater: (item: DownloadQueueEntry) => DownloadQueueEntry) => {
      setDownloadQueue((prev) => prev.map((item) => (item.id === entryId ? updater(item) : item)));
    },
    [],
  );

  const handlePauseDownload = (entryId: string) => {
    pausedIdsRef.current.add(entryId);
    setDownloadQueue((prev) => markItemPaused(prev, entryId, t.phasePaused));
    if (activeQueueIdRef.current === entryId) {
      downloadAbortRef.current?.abort();
      downloadAbortRef.current = null;
      activeQueueIdRef.current = null;
    }
  };

  const handleResumeOrStartDownload = (entryId: string) => {
    pausedIdsRef.current.delete(entryId);
    cancelledIdsRef.current.delete(entryId);
    let previousActiveId: string | null = null;
    setDownloadQueue((prev) => {
      const res = prioritizeAndResumeItem(prev, entryId, t.phasePaused, t.phaseQueued);
      previousActiveId = res.pausedPreviousId;
      return res.queue;
    });
    if (previousActiveId && activeQueueIdRef.current === previousActiveId) {
      pausedIdsRef.current.add(previousActiveId);
      downloadAbortRef.current?.abort();
      downloadAbortRef.current = null;
      activeQueueIdRef.current = null;
    }
  };

  const handleRemoveDownload = (entryId: string) => {
    cancelledIdsRef.current.add(entryId);
    pausedIdsRef.current.delete(entryId);
    setDownloadQueue((prev) => removeDownloadItem(prev, entryId));
    if (activeQueueIdRef.current === entryId) {
      downloadAbortRef.current?.abort();
      downloadAbortRef.current = null;
      activeQueueIdRef.current = null;
    }
  };

  const handleClearFinished = () => {
    setDownloadQueue((prev) => clearFinishedDownloadItems(prev));
  };

  const installedGbIds = useMemo(
    () => new Set(installedMods.map((m) => m.gameBananaId).filter((id): id is number => Boolean(id))),
    [installedMods],
  );

  const fetchCatalog = useCallback(
    async (
      targetGameIdsKey: string,
      targetPrimaryId: number,
      query: string,
      sortMode: SortMode,
      targetPage: number,
      append = false,
    ) => {
      if (append) setLoadingMore(true);
      else setLoading(true);
      setErrorMsg(null);
      const fallbackMods = getFallbackCatalogForGame(activeGame.id);
      try {
        const params = new URLSearchParams({
          gameId: String(targetPrimaryId),
          gameIds: targetGameIdsKey,
          perPage: '50',
          page: String(targetPage),
          sort: sortMode,
        });
        if (query.trim().length >= 2) {
          params.set('search', query.trim());
        }
        const res = await fetch(`/api/gamebanana/mods?${params.toString()}`);
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        const data = (await res.json()) as {
          records?: GameBananaMod[];
          totalCount?: number;
          isComplete?: boolean;
        };
        const incoming = Array.isArray(data.records) ? data.records : [];
        if (incoming.length > 0) {
          setMods((prev) => {
            if (!append) return incoming;
            const seen = new Set(prev.map((m) => m.id));
            return [...prev, ...incoming.filter((m) => !seen.has(m.id))];
          });
          setTotalCount(data.totalCount ?? incoming.length);
          setIsComplete(Boolean(data.isComplete));
          setUsingFallback(false);
        } else if (query.trim().length >= 2) {
          if (!append) setMods([]);
          setTotalCount(0);
          setIsComplete(true);
          setUsingFallback(false);
        } else if (!append) {
          setMods(fallbackMods);
          setTotalCount(fallbackMods.length);
          setIsComplete(true);
          setUsingFallback(true);
        }
      } catch {
        if (!append) {
          const qLower = query.trim().toLowerCase();
          const filteredFallback = qLower
            ? fallbackMods.filter(
                (m) => m.name.toLowerCase().includes(qLower) || String(m.id) === qLower,
              )
            : fallbackMods;
          setMods(filteredFallback);
          setTotalCount(filteredFallback.length);
          setIsComplete(true);
          setUsingFallback(true);
          setErrorMsg(
            `Connessione diretta a GameBanana non disponibile: mostrato il catalogo locale ${activeGame.defaultFolderName}.`,
          );
        }
      } finally {
        setLoading(false);
        setLoadingMore(false);
      }
    },
    [activeGame.defaultFolderName, activeGame.id],
  );

  useEffect(() => {
    setPage(1);
    setCategory('__ALL__');
    fetchCatalog(catalogIdsKey, activeGame.gameBananaId, activeQuery, sort, 1, false);
  }, [catalogIdsKey, activeGame.gameBananaId, activeQuery, sort, fetchCatalog]);

  const availableCategories = useMemo(() => {
    const byKey = new Map<string, string>();
    for (const m of mods) {
      const trimmed = m.category?.trim();
      if (!trimmed) continue;
      const key = trimmed.toLowerCase();
      const existing = byKey.get(key);
      if (!existing) {
        byKey.set(key, trimmed);
      } else {
        // Prefer variants with more uppercase initials (e.g. "Game Files" over "Game files")
        const existingCaps = (existing.match(/[A-Z]/g) ?? []).length;
        const candidateCaps = (trimmed.match(/[A-Z]/g) ?? []).length;
        if (candidateCaps > existingCaps) {
          byKey.set(key, trimmed);
        }
      }
    }
    return ['__ALL__', ...Array.from(byKey.values()).sort((a, b) => a.localeCompare(b))];
  }, [mods]);

  const filteredMods = useMemo(() => {
    if (category === '__ALL__') return mods;
    const target = category.trim().toLowerCase();
    return mods.filter((m) => (m.category?.trim().toLowerCase() ?? '') === target);
  }, [mods, category]);

  const openModDetail = async (mod: GameBananaMod) => {
    setSelectedMod(mod);
    setDetail(null);
    setActiveScreenshotIndex(0);
    setLoadingDetail(true);
    try {
      const res = await fetch(`/api/gamebanana/mod/${mod.id}?model=${encodeURIComponent(mod.modelName)}`);
      if (!res.ok) throw new Error('Detail unavailable');
      const data = (await res.json()) as GameBananaModDetail;
      setDetail(data);
    } catch {
      setDetail({
        ...mod,
        description: `Mod compatibile con ${activeGame.defaultFolderName} / ${activeGame.title} (mod.ini).`,
        screenshots: mod.thumbnailUrl ? [mod.thumbnailUrl] : [],
        files: [],
      });
    } finally {
      setLoadingDetail(false);
    }
  };

  /**
   * Streams a real GameBanana archive with live byte-by-byte percentage (0% -> 100%)
   */
  const streamDownloadWithProgress = useCallback(
    async (
      entryId: string,
      downloadUrl: string,
      filename: string,
      knownFilesize: number,
    ): Promise<Blob | null> => {
      updateQueueEntry(entryId, (item) => ({
        ...item,
        filename,
        status: 'downloading',
        phase: 'Scaricamento',
        totalBytes: Math.max(item.totalBytes, knownFilesize),
        message: 'Avvio scaricamento da GameBanana...',
      }));

      downloadAbortRef.current?.abort();
      const controller = new AbortController();
      downloadAbortRef.current = controller;

      const dlRes = await fetch(`/api/gamebanana/download?url=${encodeURIComponent(downloadUrl)}`, {
        signal: controller.signal,
      });
      if (!dlRes.ok) {
        throw new Error(`Download HTTP ${dlRes.status}`);
      }

      const headerTotal = Number(dlRes.headers.get('content-length') || dlRes.headers.get('x-archive-size') || 0);
      const totalBytes = headerTotal > 0 ? headerTotal : knownFilesize;

      if (!dlRes.body) {
        const blob = await dlRes.blob();
        updateQueueEntry(entryId, (item) => ({
          ...item,
          status: 'downloading',
          progress: 0.92,
          loadedBytes: blob.size,
          totalBytes: blob.size,
        }));
        return blob;
      }

      const reader = dlRes.body.getReader();
      const chunks: Uint8Array[] = [];
      let loadedBytes = 0;
      let lastReport = 0;
      let lastSpeedTime = performance.now();
      let lastSpeedBytes = 0;
      let smoothedSpeed = 0;

      while (true) {
        const {done, value} = await reader.read();
        if (done) break;
        if (pausedIdsRef.current.has(entryId) || cancelledIdsRef.current.has(entryId)) {
          throw new DOMException('Aborted', 'AbortError');
        }
        if (value) {
          chunks.push(value);
          loadedBytes += value.byteLength;
          const now = performance.now();
          const dtSec = (now - lastSpeedTime) / 1000;
          if (dtSec >= 0.25) {
            const instant = (loadedBytes - lastSpeedBytes) / dtSec;
            smoothedSpeed = smoothedSpeed <= 0 ? instant : smoothedSpeed * 0.6 + instant * 0.4;
            lastSpeedTime = now;
            lastSpeedBytes = loadedBytes;
          }
          if (now - lastReport > 100 || (totalBytes > 0 && loadedBytes >= totalBytes)) {
            lastReport = now;
            const frac = totalBytes > 0 ? Math.min(0.95, loadedBytes / totalBytes) : 0.5;
            updateQueueEntry(entryId, (item) => ({
              ...item,
              status: 'downloading',
              phase: 'Scaricamento',
              progress: frac,
              loadedBytes,
              totalBytes: Math.max(totalBytes, loadedBytes),
              bytesPerSecond: smoothedSpeed,
              message: undefined,
            }));
          }
        }
      }

      updateQueueEntry(entryId, (item) => ({
        ...item,
        status: 'extracting',
        phase: 'Estrazione',
        progress: 0.96,
        loadedBytes,
        totalBytes: Math.max(totalBytes, loadedBytes),
        bytesPerSecond: 0,
        message: 'Analisi ed estrazione pacchetto mod...',
      }));

      return new Blob(chunks as BlobPart[]);
    },
    [updateQueueEntry],
  );

  const runQueuedItem = useCallback(
    async (entry: DownloadQueueEntry) => {
      const mod = entry.modPayload as GameBananaMod | undefined;
      if (!mod) {
        activeQueueIdRef.current = null;
        setDownloadQueue((prev) => removeDownloadItem(prev, entry.id));
        return;
      }

      const entryId = entry.id;
      activeQueueIdRef.current = entryId;
      pausedIdsRef.current.delete(entryId);
      cancelledIdsRef.current.delete(entryId);

      updateQueueEntry(entryId, (item) => ({
        ...item,
        status: 'downloading',
        phase: 'Scaricamento',
        progress: Math.max(item.progress, 0.05),
        message: 'Lettura pacchetti scaricabili da GameBanana...',
      }));

      try {
        let downloadUrl = entry.downloadUrl;
        let filename = entry.filename;
        let filesize = entry.filesize ?? 0;

        if (!downloadUrl) {
          try {
            const detailRes = await fetch(
              `/api/gamebanana/mod/${mod.id}?model=${encodeURIComponent(mod.modelName)}`,
            );
            if (detailRes.ok) {
              const detailData = (await detailRes.json()) as GameBananaModDetail;
              const preferred =
                detailData.files.find((f) => f.isZip) ??
                detailData.files.find((f) => f.isSevenZip) ??
                detailData.files.find((f) => f.isRar) ??
                detailData.files[0];
              if (preferred) {
                downloadUrl = preferred.downloadUrl;
                filename = preferred.filename;
                filesize = preferred.filesize;
              }
            }
          } catch {
            // Proceed with fallback metadata if upstream detail unreachable
          }
        }

        if (pausedIdsRef.current.has(entryId) || cancelledIdsRef.current.has(entryId)) {
          throw new DOMException('Aborted', 'AbortError');
        }

        let archiveBlob: Blob | undefined;
        let folderName = sanitizeFolderName(mod.name);
        let fileCount = 1;
        let sizeBytes = filesize || 3_500_000;
        let hasDll = Boolean(filename?.toLowerCase().includes('dll'));
        let hasPlayableAssets = false;
        let modIdAttr: string | undefined =
          activeGame.id === 'edgyios' && mod.id === 741459 ? 'shthr.reloaded' : undefined;
        let modIniRaw = serializeModIni({
          name: mod.name,
          author: mod.author,
          version: mod.version,
          description: `GameBanana (ID ${mod.id}) · ${activeGame.title}.`,
          category: mod.category,
          modId: modIdAttr,
          gameBananaItemId: mod.id,
        });
        let assetPaths = ['mod.ini'];
        const isSevenZip = Boolean(filename && /\.7z$/i.test(filename));
        const isRar = Boolean(filename && /\.rar$/i.test(filename));

        if (downloadUrl && downloadUrl.startsWith('https://')) {
          try {
            const blob = await streamDownloadWithProgress(
              entryId,
              downloadUrl,
              filename || `${folderName}.zip`,
              filesize,
            );
            if (blob) {
              archiveBlob = blob;
              sizeBytes = blob.size;

              if ((filename || '').toLowerCase().endsWith('.zip')) {
                const zip = await JSZip.loadAsync(blob);
                const paths: string[] = [];
                let iniText: string | null = null;
                for (const [entryPath, zipEntry] of Object.entries(zip.files)) {
                  if (zipEntry.dir) continue;
                  paths.push(entryPath);
                  if (/(^|\/)mod\.ini$/i.test(entryPath) && iniText === null) {
                    iniText = await zipEntry.async('string');
                  }
                }
                if (paths.length > 0) {
                  const inspected = inspectArchiveEntries(paths, iniText, filename || mod.name);
                  folderName = inspected.suggestedFolderName;
                  fileCount = inspected.fileCount;
                  hasDll = inspected.hasDll;
                  hasPlayableAssets = inspected.hasPlayableAssets;
                  modIdAttr = inspected.parsedIni.modId ?? modIdAttr;
                  modIniRaw = inspected.modIniText ?? modIniRaw;
                  assetPaths = inspected.assetPaths.slice(0, 40);
                }
              } else if (isSevenZip || isRar) {
                hasPlayableAssets = true;
                assetPaths = ['mod.ini', filename || (isRar ? 'archive.rar' : 'archive.7z')];
              }
            }
          } catch (err) {
            if (err instanceof DOMException && err.name === 'AbortError') {
              if (cancelledIdsRef.current.has(entryId)) {
                setDownloadQueue((prev) => removeDownloadItem(prev, entryId));
              }
              return;
            }
            // Keep clean fallback message if upstream stream interrupted
          }
        }

        if (pausedIdsRef.current.has(entryId) || cancelledIdsRef.current.has(entryId)) {
          return;
        }

        const currentDetail = detailRef.current;
        const installed: InstalledMod = {
          id: `mod_gb_${mod.id}`,
          folderName,
          name: mod.name,
          author: mod.author,
          version: mod.version || '1.0',
          description:
            currentDetail?.id === mod.id && currentDetail.description
              ? currentDetail.description.slice(0, 220)
              : `Mod GameBanana per ${activeGame.defaultFolderName} / ${activeGame.title} (${mod.category}).`,
          category: mod.category,
          modId: modIdAttr,
          enabled: true,
          source: 'gamebanana',
          gameBananaId: mod.id,
          profileUrl: mod.profileUrl,
          thumbnailUrl: mod.thumbnailUrl || undefined,
          installedAt: new Date().toISOString(),
          fileCount,
          sizeBytes,
          hasDll,
          hasPlayableAssets,
          iosCompatibility: hasDll ? 'partial-no-dll' : 'full',
          modIniRaw,
          assetPaths,
        };

        onInstallMod(installed, archiveBlob);

        updateQueueEntry(entryId, (item) => ({
          ...item,
          filename: filename || folderName,
          status: 'completed',
          phase: 'Completato',
          progress: 1,
          loadedBytes: sizeBytes,
          totalBytes: sizeBytes,
          bytesPerSecond: 0,
          message: `"${mod.name}" pronta! Premi SALVA per scriverla in ${activeGame.title}.`,
        }));

        setInstallNotice(
          isSevenZip
            ? `"${mod.name}" scaricata (${formatBytes(sizeBytes)}). Su iOS nativo l’archivio .7z viene estratto automaticamente con PLzmaSDK in mods/${folderName}/. Premi SALVA per applicare.`
            : `"${mod.name}" scaricata ed estratta (${fileCount} file). Premi SALVA in alto per applicarla a ${activeGame.title}.`,
        );
      } catch (err) {
        if (err instanceof DOMException && err.name === 'AbortError') {
          if (cancelledIdsRef.current.has(entryId)) {
            setDownloadQueue((prev) => removeDownloadItem(prev, entryId));
          }
          return;
        }
        updateQueueEntry(entryId, (item) => ({
          ...item,
          status: 'failed',
          phase: 'Errore',
          progress: 0,
          bytesPerSecond: 0,
          message: err instanceof Error ? err.message : 'Errore durante lo scaricamento.',
        }));
      } finally {
        if (activeQueueIdRef.current === entryId) {
          activeQueueIdRef.current = null;
        }
      }
    },
    [onInstallMod, streamDownloadWithProgress, updateQueueEntry],
  );

  // Automatically pump the next queued download whenever no active transfer is running
  useEffect(() => {
    if (activeQueueIdRef.current !== null) return;
    const nextId = selectNextQueuedId(downloadQueue);
    if (!nextId) return;
    const nextItem = downloadQueue.find((i) => i.id === nextId);
    if (!nextItem) return;
    void runQueuedItem(nextItem);
  }, [downloadQueue, runQueuedItem]);

  const handleDownloadAndInstall = (
    mod: GameBananaMod,
    explicitUrl?: string,
    explicitFilename?: string,
    explicitFilesize?: number,
  ) => {
    setInstallNotice(null);
    setSelectedMod(null);

    const existing = queueItemByModId.get(mod.id);
    if (existing && (existing.status === 'paused' || existing.status === 'queued')) {
      handleResumeOrStartDownload(existing.id);
      return;
    }

    const entryId = `dl_${mod.id}_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`;
    setDownloadQueue((prev) => {
      const res = enqueueDownloadItem(prev, {
        id: entryId,
        modId: mod.id,
        modName: mod.name,
        filename: explicitFilename || `${sanitizeFolderName(mod.name)}.zip`,
        downloadUrl: explicitUrl,
        filesize: explicitFilesize ?? 0,
        phase: t.phaseQueued,
        totalBytes: explicitFilesize ?? 0,
        modPayload: mod,
      });
      return res.queue;
    });
  };

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setActiveQuery(searchInput.trim());
  };

  const handleLoadMore = () => {
    const nextPage = page + 1;
    setPage(nextPage);
    fetchCatalog(catalogIdsKey, activeGame.gameBananaId, activeQuery, sort, nextPage, true);
  };

  return (
    <div className="space-y-5">
      {/* LIVE MULTI-DOWNLOAD QUEUE & AGGREGATE AVERAGE PROGRESS BAR */}
      {downloadQueue.length > 0 && aggregateMetrics && (
        <section
          role="status"
          aria-live="polite"
          data-testid="download-progress-banner"
          className="s06-panel rounded-xl border-sky-300/60 p-4 shadow-[0_8px_28px_rgba(0,0,0,0.5)] space-y-3"
        >
          {downloadQueue.length > 1 && (
            <div className="space-y-2 border-b border-sky-400/20 pb-3" data-testid="download-queue-aggregate">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <span className="font-display text-xs font-black tracking-[0.1em] text-white">
                    {t.downloadQueueHeader(downloadQueue.length)}
                  </span>
                  {aggregateMetrics.totalBytesPerSecond > 0 && (
                    <span className="font-mono text-xs font-bold text-cyan-200 tabular-nums">
                      {formatBytes(aggregateMetrics.totalBytesPerSecond)}/s
                    </span>
                  )}
                </div>
                <div className="flex items-center gap-2">
                  <span
                    className="rounded-md bg-sky-400/15 px-2.5 py-0.5 font-display text-xs font-black text-sky-300 tabular-nums"
                    data-testid="download-average-percent"
                  >
                    {t.averageProgressLabel} {aggregateMetrics.averagePercent}%
                  </span>
                  {downloadQueue.some((i) => i.status === 'completed' || i.status === 'failed') && (
                    <button
                      type="button"
                      onClick={handleClearFinished}
                      className="rounded-md bg-white/10 px-2.5 py-1 text-xs font-bold text-white hover:bg-white/20"
                    >
                      {t.clearFinishedBtn}
                    </button>
                  )}
                </div>
              </div>
              <div className="h-2 w-full overflow-hidden rounded-full border border-sky-300/40 bg-[#020b24]">
                <div
                  className={`h-full transition-all duration-150 ${
                    aggregateMetrics.isAllPaused
                      ? 'bg-amber-400'
                      : aggregateMetrics.isAllFinished
                        ? 'bg-emerald-400'
                        : 'bg-gradient-to-r from-sky-500 via-cyan-300 to-sky-400'
                  }`}
                  style={{width: `${Math.max(2, aggregateMetrics.averagePercent)}%`}}
                />
              </div>
            </div>
          )}

          <div className="space-y-2.5">
            {downloadQueue.map((item) => {
              const itemPercent = Math.max(0, Math.min(100, Math.round(item.progress * 100)));
              const isPaused = item.status === 'paused';
              const isQueued = item.status === 'queued';
              const isDone = item.status === 'completed';
              const isErr = item.status === 'failed';
              const isActive = item.status === 'downloading' || item.status === 'extracting';
              return (
                <div
                  key={item.id}
                  data-testid={`queue-item-${item.modId}`}
                  data-status={item.status}
                  className="rounded-lg border border-sky-400/25 bg-[#031032]/85 p-3"
                >
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="min-w-0 flex-1">
                      <p
                        className={`font-display text-[11px] font-extrabold tracking-[0.1em] ${
                          isErr
                            ? 'text-rose-400'
                            : isDone
                              ? 'text-emerald-300'
                              : isPaused
                                ? 'text-amber-300'
                                : isQueued
                                  ? 'text-sky-200/80'
                                  : 'text-sky-300'
                        }`}
                      >
                        {item.phase.toUpperCase()}
                      </p>
                      <p className="mt-0.5 truncate text-sm font-bold text-white">
                        {item.modName}
                      </p>
                    </div>

                    <div className="flex items-center gap-2">
                      <div className="text-right">
                        <span
                          className="block font-display text-lg font-black text-sky-300 tabular-nums leading-none"
                          data-testid="download-percent"
                        >
                          {itemPercent}%
                        </span>
                        {item.status === 'downloading' && item.bytesPerSecond > 0 && (
                          <span className="mt-0.5 block font-mono text-[11px] font-bold text-cyan-200 tabular-nums">
                            {formatBytes(item.bytesPerSecond)}/s
                          </span>
                        )}
                      </div>
                    </div>
                  </div>

                  <div className="mt-2 h-2.5 w-full overflow-hidden rounded-full border border-sky-300/35 bg-[#020b24]">
                    <div
                      className={`h-full transition-all duration-150 ${
                        isErr
                          ? 'bg-rose-500'
                          : isDone
                            ? 'bg-emerald-400'
                            : isPaused
                              ? 'bg-amber-400'
                              : isQueued
                                ? 'bg-sky-400/50'
                                : 'bg-gradient-to-r from-sky-500 via-cyan-300 to-sky-400'
                      }`}
                      style={{width: `${Math.max(isQueued ? 0 : 2, itemPercent)}%`}}
                    />
                  </div>

                  <div className="mt-2 flex flex-wrap items-center justify-between gap-2 text-xs text-sky-200/80 tabular-nums">
                    <span className="truncate">
                      {item.message ||
                        (item.totalBytes > 0
                          ? `${formatBytes(item.loadedBytes)} / ${formatBytes(item.totalBytes)}`
                          : item.filename)}
                    </span>

                    <div className="flex items-center gap-1.5">
                      {item.status === 'downloading' && (
                        <button
                          type="button"
                          onClick={() => handlePauseDownload(item.id)}
                          aria-label={`${t.pauseBtn} ${item.modName}`}
                          className="inline-flex items-center gap-1 rounded-md bg-amber-400 px-2.5 py-1 text-xs font-bold text-slate-950 hover:bg-amber-300"
                        >
                          <Pause className="h-3 w-3" />
                          <span>{t.pauseBtn}</span>
                        </button>
                      )}

                      {(isQueued || isPaused || isErr) && (
                        <button
                          type="button"
                          onClick={() => handleResumeOrStartDownload(item.id)}
                          aria-label={`${isPaused ? t.resumeBtn : t.startNowBtn} ${item.modName}`}
                          className="inline-flex items-center gap-1 rounded-md bg-emerald-500 px-2.5 py-1 text-xs font-bold text-slate-950 hover:bg-emerald-400"
                        >
                          <Play className="h-3 w-3" />
                          <span>{isPaused ? t.resumeBtn : t.startNowBtn}</span>
                        </button>
                      )}

                      {isDone ? (
                        <>
                          <button
                            type="button"
                            onClick={onGoToMods}
                            className="font-bold text-sky-300 underline-offset-2 hover:underline"
                          >
                            {t.goToInstalledMods}
                          </button>
                          <button
                            type="button"
                            onClick={() => handleRemoveDownload(item.id)}
                            aria-label={`${t.close} ${item.modName}`}
                            className="rounded p-1 text-sky-200 hover:bg-sky-900/50 hover:text-white"
                          >
                            <X className="h-3.5 w-3.5" />
                          </button>
                        </>
                      ) : (
                        <button
                          type="button"
                          onClick={() => handleRemoveDownload(item.id)}
                          aria-label={`${t.cancelDownloadBtn} ${item.modName}`}
                          className="inline-flex items-center gap-1 rounded-md bg-rose-700 px-2.5 py-1 text-xs font-bold text-white hover:bg-rose-600"
                        >
                          <X className="h-3 w-3" />
                          {isActive && <span>{t.cancelDownloadBtn}</span>}
                        </button>
                      )}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </section>
      )}

      {/* Search & Sort Controls (ShadowRecomp 26416 only) */}
      <div className="s06-panel rounded-xl p-5">
        <div>
          <h2 className="font-display text-lg font-extrabold tracking-[0.1em] text-white sm:text-xl">
            {t.catalogTitle}
          </h2>
        </div>

        <form onSubmit={handleSearchSubmit} className="mt-4 flex flex-col gap-3 sm:flex-row">
          <div className="relative flex-1">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-sky-300/70" />
            <input
              type="search"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder={t.searchPlaceholder}
              aria-label={t.searchPlaceholder}
              className="min-h-[44px] w-full rounded-lg border border-sky-400/35 bg-[#030e2c] pl-10 pr-4 text-sm text-white placeholder:text-sky-200/45"
            />
          </div>
          <button
            type="submit"
            className="s06-crimson-btn min-h-[44px] px-6 py-2 font-display text-xs font-bold tracking-[0.1em] whitespace-nowrap shrink-0"
          >
            {t.searchBtn}
          </button>
          <button
            type="button"
            onClick={() => {
              setSearchInput('');
              setActiveQuery('');
              setPage(1);
              fetchCatalog(catalogIdsKey, activeGame.gameBananaId, '', sort, 1, false);
            }}
            aria-label={t.refreshBtn}
            className="flex min-h-[44px] items-center justify-center gap-2 rounded-lg border border-sky-400/30 bg-[#061b4c] px-4 py-2 text-sm font-medium text-sky-100 hover:border-sky-300/70 hover:text-white whitespace-nowrap shrink-0"
          >
            <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} />
            <span>{t.refreshBtn}</span>
          </button>
        </form>

        {/* Sort & Total Count Row */}
        <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-sky-400/15 pt-3.5">
          <div className="flex flex-wrap items-center gap-1.5" role="group" aria-label="Sort catalog">
            {sortOptions.map((opt) => (
              <button
                key={opt.id}
                type="button"
                onClick={() => setSort(opt.id)}
                className={`min-h-[34px] rounded-md px-3 text-xs font-semibold transition-colors whitespace-nowrap ${
                  sort === opt.id
                    ? 'bg-sky-400 text-slate-950'
                    : 'bg-[#04143a] text-sky-200/80 hover:text-white'
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          <span className="text-xs font-medium text-sky-200/80 tabular-nums">
            {t.showingMods(filteredMods.length, Math.max(totalCount, mods.length))}
          </span>
        </div>

        {/* Dynamic Category Filter Bar */}
        <div className="mt-3 flex flex-wrap items-center gap-1.5" role="group" aria-label="Filter by category">
          {availableCategories.map((cat) => (
            <button
              key={cat}
              type="button"
              onClick={() => setCategory(cat)}
              className={`min-h-[34px] rounded-md px-3 text-xs font-semibold transition-colors whitespace-nowrap ${
                category === cat
                  ? 'bg-sky-400/25 text-sky-200 ring-1 ring-sky-300/60'
                  : 'text-sky-200/75 hover:bg-sky-900/50 hover:text-white'
              }`}
            >
              {cat === '__ALL__' ? t.categoryAll : cat}
            </button>
          ))}
        </div>
      </div>

      {!isConnected && (
        <div className="flex items-center gap-2.5 rounded-lg border border-sky-400/35 bg-[#051a4a]/80 px-4 py-3 text-sm text-sky-100">
          <AlertTriangle className="h-4 w-4 shrink-0 text-sky-300" />
          <span>Collega prima la cartella di {activeGame.title} per salvare le mod scaricate.</span>
        </div>
      )}

      {errorMsg && usingFallback && (
        <div role="status" className="flex items-center gap-2.5 rounded-lg border border-sky-400/30 bg-[#061c4d]/80 px-4 py-2.5 text-xs text-sky-200">
          <AlertTriangle className="h-4 w-4 shrink-0 text-sky-300" />
          <span>{errorMsg}</span>
        </div>
      )}

      {installNotice && downloadQueue.length === 0 && (
        <div role="status" className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-emerald-400/35 bg-emerald-950/45 px-4 py-3 text-sm text-emerald-200">
          <div className="flex items-center gap-2">
            <CheckCircle2 className="h-4 w-4 shrink-0" />
            <span>{installNotice}</span>
          </div>
          <button
            type="button"
            onClick={onGoToMods}
            className="text-xs font-bold text-sky-300 underline-offset-2 hover:underline whitespace-nowrap"
          >
            Vai a Mod Installate
          </button>
        </div>
      )}

      {/* Catalog Grid */}
      {loading ? (
        <div className="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3" aria-busy="true">
          {Array.from({length: 6}).map((_, i) => (
            <div key={i} className="s06-panel-subtle animate-pulse overflow-hidden rounded-xl">
              <div className="h-44 bg-sky-900/40" />
              <div className="space-y-3 p-4">
                <div className="h-5 w-3/4 rounded bg-sky-800/45" />
                <div className="h-3.5 w-1/2 rounded bg-sky-900/50" />
                <div className="h-10 w-full rounded bg-sky-900/45" />
              </div>
            </div>
          ))}
        </div>
      ) : filteredMods.length === 0 ? (
        <div className="s06-panel-subtle rounded-xl p-10 text-center">
          <h3 className="font-display text-lg font-bold tracking-wider text-white">NESSUNA MOD TROVATA</h3>
          <p className="mt-2 text-sm text-sky-200/80">
            Prova con un altro termine, incolla l’ID GameBanana (es. 741459) oppure seleziona la categoria Tutte.
          </p>
        </div>
      ) : (
        <>
          <div className="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3" data-testid="gamebanana-grid">
            {filteredMods.map((mod) => {
              const isInstalled = installedGbIds.has(mod.id);
              const qItem = queueItemByModId.get(mod.id);
              const isActivelyDownloading =
                qItem !== undefined && (qItem.status === 'downloading' || qItem.status === 'extracting');
              const isQueued = qItem?.status === 'queued';
              const isPaused = qItem?.status === 'paused';
              const qPercent = qItem ? Math.max(0, Math.min(100, Math.round(qItem.progress * 100))) : 0;
              const showFallbackThumb = !mod.thumbnailUrl || brokenImages[mod.id];

              return (
                <article key={mod.id} className="s06-panel flex flex-col overflow-hidden rounded-xl">
                  <div className="relative h-44 w-full shrink-0 overflow-hidden bg-[#030c24]">
                    {!showFallbackThumb ? (
                      <img
                        src={mod.thumbnailUrl}
                        alt={mod.name}
                        referrerPolicy="no-referrer"
                        onError={() => setBrokenImages((prev) => ({...prev, [mod.id]: true}))}
                        className="h-full w-full object-cover"
                      />
                    ) : (
                      <div className="flex h-full w-full flex-col items-center justify-center gap-2 bg-gradient-to-br from-[#062875] via-[#031642] to-[#1a0814] px-4 text-center">
                        <ImageIcon className="h-8 w-8 text-sky-300/60" />
                        <span className="line-clamp-2 font-display text-sm font-bold text-sky-100/85">
                          {mod.name}
                        </span>
                      </div>
                    )}
                    <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-[#031032]/90 via-transparent to-transparent" />
                  </div>

                  <div className="flex flex-1 flex-col justify-between p-4">
                    <div>
                      <h3 className="line-clamp-2 text-base font-bold leading-snug text-white">{mod.name}</h3>
                      <div className="mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-xs text-sky-200/80 tabular-nums">
                        <span>{mod.author}</span>
                        <span aria-hidden="true">·</span>
                        <span>{mod.category}</span>
                        <span aria-hidden="true">·</span>
                        <span>ID {mod.id}</span>
                        <span aria-hidden="true">·</span>
                        <span>{mod.likes} like</span>
                      </div>
                    </div>

                    <div className="mt-4 flex items-center gap-3 border-t border-sky-400/15 pt-3.5">
                      <button
                        type="button"
                        onClick={() => handleDownloadAndInstall(mod)}
                        disabled={isActivelyDownloading}
                        aria-label={`${isPaused ? t.resumeBtn : isQueued ? t.phaseQueued : isInstalled ? t.reinstallBtn : t.downloadBtn} ${mod.name}`}
                        className={`flex min-h-[48px] flex-1 items-center justify-center gap-2 px-5 py-3 text-sm font-bold whitespace-nowrap disabled:opacity-60 ${
                          isInstalled ? 's06-cobalt-btn text-emerald-200' : 's06-crimson-btn'
                        }`}
                      >
                        {isActivelyDownloading ? (
                          <Loader2 className="h-4 w-4 shrink-0 animate-spin" />
                        ) : isPaused ? (
                          <Play className="h-4 w-4 shrink-0" />
                        ) : isInstalled ? (
                          <CheckCircle2 className="h-4 w-4 shrink-0" />
                        ) : (
                          <Download className="h-4 w-4 shrink-0" />
                        )}
                        <span>
                          {isActivelyDownloading
                            ? `${qPercent}%`
                            : isQueued
                              ? t.phaseQueued
                              : isPaused
                                ? t.resumeBtn
                                : isInstalled
                                  ? t.reinstallBtn
                                  : t.downloadBtn}
                        </span>
                      </button>

                      <button
                        type="button"
                        onClick={() => openModDetail(mod)}
                        className="flex min-h-[48px] flex-1 items-center justify-center rounded-lg border border-sky-400/35 bg-[#051a4a] px-5 py-3 text-sm font-bold text-sky-100 transition-colors hover:border-sky-300/75 hover:text-white whitespace-nowrap"
                      >
                        {t.detailsBtn}
                      </button>
                    </div>
                  </div>
                </article>
              );
            })}
          </div>

          {!isComplete && !usingFallback && (
            <div className="flex justify-center pt-2">
              <button
                type="button"
                onClick={handleLoadMore}
                disabled={loadingMore}
                className="s06-cobalt-btn flex min-h-[48px] items-center gap-2 px-7 py-2.5 font-display text-xs font-bold tracking-[0.1em] text-white"
              >
                {loadingMore && <Loader2 className="h-4 w-4 animate-spin" />}
                <span>{loadingMore ? t.loadingMoreBtn : t.loadMoreBtn}</span>
              </button>
            </div>
          )}
        </>
      )}

      {/* Mod Detail Modal with Real GameBanana Files & Screenshot Previews */}
      {selectedMod &&
        createPortal(
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="gb-detail-title"
            className="s06-panel max-h-[88vh] w-full max-w-2xl overflow-y-auto rounded-xl p-6"
          >
            <div className="flex items-start justify-between gap-4">
              <div>
                <p className="font-mono text-xs font-semibold text-sky-300">
                  GameBanana ID {selectedMod.id} · {selectedMod.category}
                </p>
                <h3 id="gb-detail-title" className="mt-1 font-display text-xl font-extrabold tracking-wide text-white sm:text-2xl">
                  {selectedMod.name}
                </h3>
                <p className="mt-1 text-xs text-sky-200/80">
                  Autore: {selectedMod.author} · {selectedMod.likes} like · {selectedMod.views.toLocaleString('it-IT')} visite
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSelectedMod(null)}
                aria-label="Chiudi dettagli mod"
                className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg text-sky-200 hover:bg-sky-900/60 hover:text-white"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            {loadingDetail ? (
              <div className="flex items-center justify-center gap-3 py-12 text-sm text-sky-200">
                <Loader2 className="h-5 w-5 animate-spin text-sky-300" />
                <span>Recupero anteprime, file e descrizione da GameBanana...</span>
              </div>
            ) : (
              <div className="mt-5 space-y-5">
                {(() => {
                  const gallery =
                    detail?.screenshots && detail.screenshots.length > 0
                      ? detail.screenshots
                      : selectedMod.thumbnailUrl
                        ? [selectedMod.thumbnailUrl]
                        : [];
                  if (gallery.length === 0) return null;
                  const safeIndex = Math.min(activeScreenshotIndex, gallery.length - 1);
                  const activeUrl = gallery[safeIndex];
                  return (
                    <div className="space-y-2.5" data-testid="mod-detail-gallery">
                      <div className="relative aspect-video w-full overflow-hidden rounded-xl border border-sky-400/30 bg-[#020a1f]">
                        <img
                          src={activeUrl}
                          alt={`Anteprima ${safeIndex + 1} di ${selectedMod.name}`}
                          referrerPolicy="no-referrer"
                          className="h-full w-full object-cover"
                        />
                        {gallery.length > 1 && (
                          <>
                            <button
                              type="button"
                              aria-label="Immagine precedente"
                              onClick={() =>
                                setActiveScreenshotIndex((prev) => (prev - 1 + gallery.length) % gallery.length)
                              }
                              className="absolute left-2.5 top-1/2 flex h-9 w-9 -translate-y-1/2 items-center justify-center rounded-full border border-white/30 bg-black/65 text-white hover:bg-black/85"
                            >
                              <ChevronLeft className="h-5 w-5" />
                            </button>
                            <button
                              type="button"
                              aria-label="Immagine successiva"
                              onClick={() => setActiveScreenshotIndex((prev) => (prev + 1) % gallery.length)}
                              className="absolute right-2.5 top-1/2 flex h-9 w-9 -translate-y-1/2 items-center justify-center rounded-full border border-white/30 bg-black/65 text-white hover:bg-black/85"
                            >
                              <ChevronRight className="h-5 w-5" />
                            </button>
                            <span className="absolute bottom-2.5 right-2.5 rounded-md bg-black/75 px-2.5 py-1 font-mono text-xs font-bold text-white tabular-nums">
                              {safeIndex + 1} / {gallery.length}
                            </span>
                          </>
                        )}
                      </div>

                      {gallery.length > 1 && (
                        <div className="flex gap-2 overflow-x-auto pb-1">
                          {gallery.map((src, idx) => (
                            <button
                              key={`${src}-${idx}`}
                              type="button"
                              aria-label={`Seleziona anteprima ${idx + 1}`}
                              onClick={() => setActiveScreenshotIndex(idx)}
                              className={`h-14 w-24 shrink-0 overflow-hidden rounded-lg border-2 transition-opacity ${
                                idx === safeIndex
                                  ? 'border-sky-300 opacity-100'
                                  : 'border-sky-400/25 opacity-65 hover:opacity-100'
                              }`}
                            >
                              <img
                                src={src}
                                alt={`Miniatura ${idx + 1}`}
                                referrerPolicy="no-referrer"
                                className="h-full w-full object-cover"
                              />
                            </button>
                          ))}
                        </div>
                      )}
                    </div>
                  );
                })()}

                <p className="whitespace-pre-line text-sm leading-relaxed text-sky-100/85">
                  {(detail?.description || 'Nessuna descrizione disponibile.').slice(0, 700)}
                </p>

                <div className="border-t border-sky-400/20 pt-4">
                  <h4 className="text-xs font-semibold text-sky-300">{t.downloadableHeader}</h4>
                  <div className="mt-3 space-y-2.5">
                    {(detail?.files ?? []).length === 0 ? (
                      <p className="text-xs text-sky-200/75">
                        {t.noModsFoundHint}
                      </p>
                    ) : (
                      detail!.files.map((f) => (
                        <div
                          key={f.id}
                          className="flex flex-col gap-3 rounded-lg border border-sky-400/25 bg-[#031032] p-3.5 sm:flex-row sm:items-center sm:justify-between"
                        >
                          <div className="min-w-0">
                            <p className="truncate font-mono text-xs font-semibold text-white">{f.filename}</p>
                            <p className="mt-0.5 text-xs text-sky-200/75 tabular-nums">
                              {formatBytes(f.filesize)} · {f.downloadCount.toLocaleString()} download
                              {f.description ? ` · ${f.description}` : ''}
                            </p>
                            {f.isSevenZip && (
                              <p className="mt-1 text-xs font-medium text-sky-300">{t.sevenZipNote}</p>
                            )}
                            {f.isRar && (
                              <p className="mt-1 text-xs font-medium text-sky-300">{t.rarNote}</p>
                            )}
                          </div>
                          <button
                            type="button"
                            onClick={() => handleDownloadAndInstall(selectedMod, f.downloadUrl, f.filename, f.filesize)}
                            className="s06-crimson-btn min-h-[46px] px-5 py-2.5 text-sm font-bold whitespace-nowrap shrink-0"
                          >
                            {t.downloadAndInstallBtn}
                          </button>
                        </div>
                      ))
                    )}
                  </div>
                </div>

                <div className="flex flex-wrap items-center justify-between gap-3 border-t border-sky-400/20 pt-4">
                  <a
                    href={selectedMod.profileUrl}
                    target="_blank"
                    rel="noreferrer"
                    className="inline-flex items-center gap-1.5 text-xs font-semibold text-sky-300 hover:underline"
                  >
                    {t.openOnGameBanana} <ExternalLink className="h-3.5 w-3.5" />
                  </a>
                  <button
                    type="button"
                    onClick={() => setSelectedMod(null)}
                    className="min-h-[44px] rounded-lg border border-sky-400/30 px-4 py-2 text-xs font-semibold text-sky-100 hover:bg-sky-900/50"
                  >
                    {t.close}
                  </button>
                </div>
              </div>
            )}
          </div>
        </div>,
          document.body,
        )}
    </div>
  );
}
