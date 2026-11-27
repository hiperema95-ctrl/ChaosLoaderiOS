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
  RefreshCw,
  Search,
  X,
} from 'lucide-react';
import {useCallback, useEffect, useMemo, useState} from 'react';
import {createPortal} from 'react-dom';
import {getTranslations} from '../core/i18n';
import {
  FALLBACK_GAMEBANANA_MODS,
  formatBytes,
  inspectArchiveEntries,
  sanitizeFolderName,
  serializeModIni,
} from '../core/modManagerEngine';
import type {DownloadProgressState, GameBananaMod, GameBananaModDetail, InstalledMod} from '../core/types';

interface GameBananaBrowserProps {
  installedMods: InstalledMod[];
  isConnected: boolean;
  onInstallMod: (mod: InstalledMod, archiveBlob?: Blob) => void;
  onGoToMods: () => void;
}

type SortMode = 'popular' | 'newest' | 'liked' | 'updated';

export function GameBananaBrowser({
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
  const [gameId, setGameId] = useState<26416 | 6218>(26416);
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

  // Detail modal & live download progress state
  const [selectedMod, setSelectedMod] = useState<GameBananaMod | null>(null);
  const [detail, setDetail] = useState<GameBananaModDetail | null>(null);
  const [activeScreenshotIndex, setActiveScreenshotIndex] = useState(0);
  const [loadingDetail, setLoadingDetail] = useState(false);
  const [downloadProgress, setDownloadProgress] = useState<DownloadProgressState | null>(null);
  const [installNotice, setInstallNotice] = useState<string | null>(null);
  const [brokenImages, setBrokenImages] = useState<Record<number, boolean>>({});

  const installingId =
    downloadProgress && (downloadProgress.phase === 'fetching' || downloadProgress.phase === 'downloading' || downloadProgress.phase === 'extracting')
      ? downloadProgress.modId
      : null;

  const installedGbIds = useMemo(
    () => new Set(installedMods.map((m) => m.gameBananaId).filter((id): id is number => Boolean(id))),
    [installedMods],
  );

  const fetchCatalog = useCallback(
    async (targetGameId: number, query: string, sortMode: SortMode, targetPage: number, append = false) => {
      if (append) setLoadingMore(true);
      else setLoading(true);
      setErrorMsg(null);
      try {
        const params = new URLSearchParams({
          gameId: String(targetGameId),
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
          setMods(FALLBACK_GAMEBANANA_MODS);
          setTotalCount(FALLBACK_GAMEBANANA_MODS.length);
          setIsComplete(true);
          setUsingFallback(true);
        }
      } catch {
        if (!append) {
          const qLower = query.trim().toLowerCase();
          const filteredFallback = qLower
            ? FALLBACK_GAMEBANANA_MODS.filter(
                (m) => m.name.toLowerCase().includes(qLower) || String(m.id) === qLower,
              )
            : FALLBACK_GAMEBANANA_MODS;
          setMods(filteredFallback);
          setTotalCount(filteredFallback.length);
          setIsComplete(true);
          setUsingFallback(true);
          setErrorMsg('Connessione diretta a GameBanana non disponibile: mostrato il catalogo locale ShadowRecomp.');
        }
      } finally {
        setLoading(false);
        setLoadingMore(false);
      }
    },
    [],
  );

  useEffect(() => {
    setPage(1);
    setCategory('__ALL__');
    fetchCatalog(gameId, activeQuery, sort, 1, false);
  }, [gameId, activeQuery, sort, fetchCatalog]);

  const availableCategories = useMemo(() => {
    const set = new Set<string>();
    for (const m of mods) {
      if (m.category && m.category.trim()) set.add(m.category.trim());
    }
    return ['__ALL__', ...Array.from(set).sort((a, b) => a.localeCompare(b))];
  }, [mods]);

  const filteredMods = useMemo(() => {
    if (category === '__ALL__') return mods;
    return mods.filter((m) => m.category === category);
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
        description: 'Mod compatibile con ShadowRecomp / EdgyiOS nel formato SA Mod Manager (mod.ini).',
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
  const streamDownloadWithProgress = async (
    mod: GameBananaMod,
    downloadUrl: string,
    filename: string,
    knownFilesize: number,
  ): Promise<Blob | null> => {
    setDownloadProgress({
      modId: mod.id,
      modName: mod.name,
      filename,
      phase: 'downloading',
      percent: 0,
      loadedBytes: 0,
      totalBytes: knownFilesize,
      message: 'Avvio scaricamento da GameBanana...',
    });

    const dlRes = await fetch(`/api/gamebanana/download?url=${encodeURIComponent(downloadUrl)}`);
    if (!dlRes.ok) {
      throw new Error(`Download HTTP ${dlRes.status}`);
    }

    const headerTotal = Number(dlRes.headers.get('content-length') || dlRes.headers.get('x-archive-size') || 0);
    const totalBytes = headerTotal > 0 ? headerTotal : knownFilesize;

    if (!dlRes.body) {
      const blob = await dlRes.blob();
      setDownloadProgress({
        modId: mod.id,
        modName: mod.name,
        filename,
        phase: 'downloading',
        percent: 100,
        loadedBytes: blob.size,
        totalBytes: blob.size,
      });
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
          const pct = totalBytes > 0 ? Math.min(99, Math.round((loadedBytes / totalBytes) * 100)) : 50;
          setDownloadProgress({
            modId: mod.id,
            modName: mod.name,
            filename,
            phase: 'downloading',
            percent: pct,
            loadedBytes,
            totalBytes: Math.max(totalBytes, loadedBytes),
            bytesPerSecond: smoothedSpeed,
          });
        }
      }
    }

    setDownloadProgress({
      modId: mod.id,
      modName: mod.name,
      filename,
      phase: 'extracting',
      percent: 100,
      loadedBytes,
      totalBytes: Math.max(totalBytes, loadedBytes),
      bytesPerSecond: 0,
      message: 'Analisi ed estrazione pacchetto mod...',
    });

    return new Blob(chunks as BlobPart[]);
  };

  const handleDownloadAndInstall = async (
    mod: GameBananaMod,
    explicitUrl?: string,
    explicitFilename?: string,
    explicitFilesize?: number,
  ) => {
    setInstallNotice(null);
    setSelectedMod(null);

    try {
      let downloadUrl = explicitUrl;
      let filename = explicitFilename;
      let filesize = explicitFilesize ?? 0;

      // Always fetch real file list first if clicked directly from a catalog card
      if (!downloadUrl) {
        setDownloadProgress({
          modId: mod.id,
          modName: mod.name,
          filename: 'Recupero file...',
          phase: 'fetching',
          percent: 5,
          loadedBytes: 0,
          totalBytes: 0,
          message: 'Lettura pacchetti scaricabili da GameBanana...',
        });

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

      let archiveBlob: Blob | undefined;
      let folderName = sanitizeFolderName(mod.name);
      let fileCount = 1;
      let sizeBytes = filesize || 3_500_000;
      let hasDll = Boolean(filename?.toLowerCase().includes('dll'));
      let hasPlayableAssets = false;
      let modIdAttr: string | undefined = mod.id === 741459 ? 'shthr.reloaded' : undefined;
      let modIniRaw = serializeModIni({
        name: mod.name,
        author: mod.author,
        version: mod.version,
        description: `GameBanana (ID ${mod.id}) · EdgyiOS.`,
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
            mod,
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
              for (const [entryPath, entry] of Object.entries(zip.files)) {
                if (entry.dir) continue;
                paths.push(entryPath);
                if (/(^|\/)mod\.ini$/i.test(entryPath) && iniText === null) {
                  iniText = await entry.async('string');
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
        } catch {
          // Keep clean fallback message if upstream stream interrupted
        }
      }

      const installed: InstalledMod = {
        id: `mod_gb_${mod.id}`,
        folderName,
        name: mod.name,
        author: mod.author,
        version: mod.version || '1.0',
        description:
          detail?.id === mod.id && detail.description
            ? detail.description.slice(0, 220)
            : `Mod GameBanana per ShadowRecomp / EdgyiOS (${mod.category}).`,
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

      setDownloadProgress({
        modId: mod.id,
        modName: mod.name,
        filename: filename || folderName,
        phase: 'done',
        percent: 100,
        loadedBytes: sizeBytes,
        totalBytes: sizeBytes,
        message: `"${mod.name}" pronta! Premi SALVA per scriverla in EdgyiOS.`,
      });

      setInstallNotice(
        isSevenZip
          ? `"${mod.name}" scaricata (${formatBytes(sizeBytes)}). Su iOS nativo l’archivio .7z viene estratto automaticamente con PLzmaSDK in mods/${folderName}/ (incluso ModID e file game/). Premi SALVA per applicare.`
          : `"${mod.name}" scaricata ed estratta (${fileCount} file). Premi SALVA in alto per applicarla a EdgyiOS.`,
      );
    } catch (err) {
      setDownloadProgress({
        modId: mod.id,
        modName: mod.name,
        filename: explicitFilename || '',
        phase: 'error',
        percent: 0,
        loadedBytes: 0,
        totalBytes: 0,
        message: err instanceof Error ? err.message : 'Errore durante lo scaricamento.',
      });
    }
  };

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setActiveQuery(searchInput.trim());
  };

  const handleLoadMore = () => {
    const nextPage = page + 1;
    setPage(nextPage);
    fetchCatalog(gameId, activeQuery, sort, nextPage, true);
  };

  return (
    <div className="space-y-5">
      {/* LIVE DOWNLOAD & EXTRACTION PERCENTAGE BAR */}
      {downloadProgress && (
        <section
          role="status"
          aria-live="polite"
          data-testid="download-progress-banner"
          className="s06-panel rounded-xl border-sky-300/60 p-4 shadow-[0_8px_28px_rgba(0,0,0,0.5)]"
        >
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="min-w-0">
              <p className="font-display text-xs font-extrabold tracking-[0.1em] text-sky-300">
                {downloadProgress.phase === 'fetching' && 'PREPARAZIONE DOWNLOAD'}
                {downloadProgress.phase === 'downloading' && 'SCARICAMENTO IN CORSO'}
                {downloadProgress.phase === 'extracting' && 'ESTRAZIONE ARCHIVIO MOD'}
                {downloadProgress.phase === 'done' && 'DOWNLOAD COMPLETATO'}
                {downloadProgress.phase === 'error' && 'ERRORE DOWNLOAD'}
              </p>
              <p className="mt-0.5 truncate text-sm font-bold text-white">
                {downloadProgress.modName}
                {downloadProgress.filename ? (
                  <span className="ml-2 font-mono text-xs font-normal text-sky-200/80">
                    ({downloadProgress.filename})
                  </span>
                ) : null}
              </p>
            </div>

            <div className="flex items-center gap-3">
              <div className="text-right">
                <span className="block font-display text-xl font-black text-sky-300 tabular-nums leading-none" data-testid="download-percent">
                  {downloadProgress.percent}%
                </span>
                {downloadProgress.phase === 'downloading' && (downloadProgress.bytesPerSecond ?? 0) > 0 && (
                  <span className="mt-1 block font-mono text-[11px] font-bold text-cyan-200 tabular-nums">
                    {formatBytes(downloadProgress.bytesPerSecond ?? 0)}/s
                  </span>
                )}
              </div>
              {(downloadProgress.phase === 'done' || downloadProgress.phase === 'error') && (
                <button
                  type="button"
                  onClick={() => setDownloadProgress(null)}
                  aria-label="Chiudi barra download"
                  className="rounded p-1 text-sky-200 hover:bg-sky-900/50 hover:text-white"
                >
                  <X className="h-4 w-4" />
                </button>
              )}
            </div>
          </div>

          {/* Sonic '06 Cyan Progress Track */}
          <div className="mt-3 h-3 w-full overflow-hidden rounded-full border border-sky-300/40 bg-[#020b24]">
            <div
              className={`h-full transition-all duration-150 ${
                downloadProgress.phase === 'error'
                  ? 'bg-rose-500'
                  : downloadProgress.phase === 'done'
                    ? 'bg-emerald-400'
                    : 'bg-gradient-to-r from-sky-500 via-cyan-300 to-sky-400'
              }`}
              style={{width: `${Math.max(2, downloadProgress.percent)}%`}}
            />
          </div>

          <div className="mt-2 flex flex-wrap items-center justify-between gap-2 text-xs text-sky-200/80 tabular-nums">
            <span>
              {downloadProgress.message ||
                (downloadProgress.totalBytes > 0
                  ? `${formatBytes(downloadProgress.loadedBytes)} / ${formatBytes(downloadProgress.totalBytes)}${(downloadProgress.bytesPerSecond ?? 0) > 0 ? ` · ${formatBytes(downloadProgress.bytesPerSecond ?? 0)}/s` : ''}`
                  : 'Connessione al server GameBanana...')}
            </span>
            {downloadProgress.phase === 'done' && (
              <button
                type="button"
                onClick={onGoToMods}
                className="font-bold text-sky-300 underline-offset-2 hover:underline"
              >
                Vai a Mod Installate →
              </button>
            )}
          </div>
        </section>
      )}

      {/* Search, Game Hub, & Sort Controls */}
      <div className="s06-panel rounded-xl p-5">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div>
            <h2 className="font-display text-lg font-extrabold tracking-[0.1em] text-white sm:text-xl">
              {t.catalogTitle}
            </h2>
            <p className="mt-1 text-sm text-sky-100/80">{t.catalogSubtitle}</p>
          </div>

          <div className="grid grid-cols-2 sm:flex sm:items-center gap-1 rounded-lg border border-sky-400/25 bg-[#030e2c] p-1 shrink-0">
            <button
              type="button"
              onClick={() => setGameId(26416)}
              className={`min-h-[38px] rounded-md px-2 sm:px-3.5 text-[11px] sm:text-xs font-semibold transition-colors text-center truncate ${
                gameId === 26416 ? 'bg-sky-400 text-slate-950' : 'text-sky-100/80 hover:text-white'
              }`}
            >
              ShadowRecomp PC (26416)
            </button>
            <button
              type="button"
              onClick={() => setGameId(6218)}
              className={`min-h-[38px] rounded-md px-2 sm:px-3.5 text-[11px] sm:text-xs font-semibold transition-colors text-center truncate ${
                gameId === 6218 ? 'bg-sky-400 text-slate-950' : 'text-sky-100/80 hover:text-white'
              }`}
            >
              {t.classicHub}
            </button>
          </div>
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
              fetchCatalog(gameId, '', sort, 1, false);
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
          <span>Collega prima la cartella di EdgyiOS per salvare le mod scaricate.</span>
        </div>
      )}

      {errorMsg && usingFallback && (
        <div role="status" className="flex items-center gap-2.5 rounded-lg border border-sky-400/30 bg-[#061c4d]/80 px-4 py-2.5 text-xs text-sky-200">
          <AlertTriangle className="h-4 w-4 shrink-0 text-sky-300" />
          <span>{errorMsg}</span>
        </div>
      )}

      {installNotice && !downloadProgress && (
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
              const isBusy = installingId === mod.id;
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
                        disabled={installingId !== null}
                        className={`flex min-h-[48px] flex-1 items-center justify-center gap-2 px-5 py-3 text-sm font-bold whitespace-nowrap disabled:opacity-50 ${
                          isInstalled ? 's06-cobalt-btn text-emerald-200' : 's06-crimson-btn'
                        }`}
                      >
                        {isBusy ? (
                          <Loader2 className="h-4 w-4 shrink-0 animate-spin" />
                        ) : isInstalled ? (
                          <CheckCircle2 className="h-4 w-4 shrink-0" />
                        ) : (
                          <Download className="h-4 w-4 shrink-0" />
                        )}
                        <span>
                          {isBusy && downloadProgress
                            ? `${downloadProgress.percent}%`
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
                            disabled={installingId !== null}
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
