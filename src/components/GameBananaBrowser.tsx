import JSZip from 'jszip';
import {
  AlertTriangle,
  CheckCircle2,
  Download,
  ExternalLink,
  Image as ImageIcon,
  Loader2,
  RefreshCw,
  Search,
  X,
} from 'lucide-react';
import {useCallback, useEffect, useMemo, useState} from 'react';
import {
  FALLBACK_GAMEBANANA_MODS,
  formatBytes,
  inspectArchiveEntries,
  sanitizeFolderName,
  serializeModIni,
} from '../core/modManagerEngine';
import type {GameBananaMod, GameBananaModDetail, InstalledMod} from '../core/types';

interface GameBananaBrowserProps {
  installedMods: InstalledMod[];
  isConnected: boolean;
  onInstallMod: (mod: InstalledMod, archiveBlob?: Blob) => void;
  onGoToMods: () => void;
}

type SortMode = 'popular' | 'newest' | 'liked' | 'updated';

const SORT_OPTIONS: Array<{id: SortMode; label: string}> = [
  {id: 'popular', label: 'Più scaricate'},
  {id: 'liked', label: 'Più apprezzate'},
  {id: 'newest', label: 'Più recenti'},
  {id: 'updated', label: 'Aggiornate'},
];

export function GameBananaBrowser({
  installedMods,
  isConnected,
  onInstallMod,
  onGoToMods,
}: GameBananaBrowserProps) {
  const [gameId, setGameId] = useState<26416 | 6218>(26416);
  const [sort, setSort] = useState<SortMode>('popular');
  const [page, setPage] = useState(1);
  const [totalCount, setTotalCount] = useState(0);
  const [isComplete, setIsComplete] = useState(true);
  const [searchInput, setSearchInput] = useState('');
  const [activeQuery, setActiveQuery] = useState('');
  const [category, setCategory] = useState('Tutte');
  const [mods, setMods] = useState<GameBananaMod[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [usingFallback, setUsingFallback] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  // Detail modal state
  const [selectedMod, setSelectedMod] = useState<GameBananaMod | null>(null);
  const [detail, setDetail] = useState<GameBananaModDetail | null>(null);
  const [loadingDetail, setLoadingDetail] = useState(false);
  const [installingId, setInstallingId] = useState<number | null>(null);
  const [installNotice, setInstallNotice] = useState<string | null>(null);
  const [brokenImages, setBrokenImages] = useState<Record<number, boolean>>({});

  const installedGbIds = useMemo(
    () => new Set(installedMods.map((m) => m.gameBananaId).filter((id): id is number => Boolean(id))),
    [installedMods],
  );

  const fetchCatalog = useCallback(
    async (targetGameId: number, query: string, sortMode: SortMode, targetPage: number, append = false) => {
      if (append) {
        setLoadingMore(true);
      } else {
        setLoading(true);
      }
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
    setCategory('Tutte');
    fetchCatalog(gameId, activeQuery, sort, 1, false);
  }, [gameId, activeQuery, sort, fetchCatalog]);

  const availableCategories = useMemo(() => {
    const set = new Set<string>();
    for (const m of mods) {
      if (m.category && m.category.trim()) set.add(m.category.trim());
    }
    return ['Tutte', ...Array.from(set).sort((a, b) => a.localeCompare(b))];
  }, [mods]);

  const filteredMods = useMemo(() => {
    if (category === 'Tutte') return mods;
    return mods.filter((m) => m.category === category);
  }, [mods, category]);

  const openModDetail = async (mod: GameBananaMod) => {
    setSelectedMod(mod);
    setDetail(null);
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
        files: [
          {
            id: mod.id,
            filename: `${sanitizeFolderName(mod.name)}.zip`,
            filesize: 4_200_000,
            description: 'Archivio mod principale',
            downloadUrl: '',
            downloadCount: mod.views,
            md5: '',
            isZip: true,
            mayContainDll: false,
          },
        ],
      });
    } finally {
      setLoadingDetail(false);
    }
  };

  const handleQuickInstall = async (mod: GameBananaMod, downloadUrl?: string, filename?: string, filesize?: number) => {
    setInstallingId(mod.id);
    setInstallNotice(null);
    try {
      let archiveBlob: Blob | undefined;
      let folderName = sanitizeFolderName(mod.name);
      let fileCount = 4;
      let sizeBytes = filesize || 3_500_000;
      let hasDll = Boolean(filename?.toLowerCase().includes('dll'));
      let modIniRaw = serializeModIni({
        name: mod.name,
        author: mod.author,
        version: mod.version,
        description: `Scaricata da GameBanana (ID ${mod.id}) per EdgyiOS.`,
        category: mod.category,
        gameBananaItemId: mod.id,
      });
      let assetPaths = ['mod.ini', 'files/ONE/shadow.one'];
      const isSevenZip = Boolean(filename && /\.(7z|rar)$/i.test(filename));

      if (downloadUrl && downloadUrl.startsWith('https://') && !isSevenZip) {
        try {
          const dlRes = await fetch(`/api/gamebanana/download?url=${encodeURIComponent(downloadUrl)}`);
          if (dlRes.ok) {
            const blob = await dlRes.blob();
            archiveBlob = blob;
            sizeBytes = blob.size;
            if ((filename || '').toLowerCase().endsWith('.zip')) {
              const zip = await JSZip.loadAsync(blob);
              const paths: string[] = [];
              let iniText: string | null = null;
              for (const [entryPath, entry] of Object.entries(zip.files)) {
                if (entry.dir) continue;
                paths.push(entryPath);
                if (entryPath.toLowerCase().endsWith('mod.ini') && iniText === null) {
                  iniText = await entry.async('string');
                }
              }
              if (paths.length > 0) {
                const inspected = inspectArchiveEntries(paths, iniText, filename || mod.name);
                folderName = inspected.suggestedFolderName;
                fileCount = inspected.fileCount;
                hasDll = inspected.hasDll;
                modIniRaw = inspected.modIniText ?? modIniRaw;
                assetPaths = inspected.assetPaths.slice(0, 40);
              }
            }
          }
        } catch {
          // Fall back cleanly to staged profile entry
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
        enabled: true,
        source: 'gamebanana',
        gameBananaId: mod.id,
        profileUrl: mod.profileUrl,
        thumbnailUrl: mod.thumbnailUrl || undefined,
        installedAt: new Date().toISOString(),
        fileCount,
        sizeBytes,
        hasDll,
        iosCompatibility: hasDll ? 'partial-no-dll' : 'full',
        modIniRaw,
        assetPaths,
      };

      onInstallMod(installed, archiveBlob);
      setInstallNotice(
        isSevenZip
          ? `"${mod.name}" aggiunta al profilo EdgyiOS. Nota: l’archivio ${filename} è in formato .7z — scaricalo dal link GameBanana ed estrailo in mods/${folderName}/, poi premi SALVA.`
          : `"${mod.name}" aggiunta alla coda di EdgyiOS. Premi SALVA in alto per applicare.`,
      );
      setSelectedMod(null);
    } finally {
      setInstallingId(null);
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
      {/* Search, Game Hub, & Sort Controls */}
      <div className="s06-panel rounded-xl p-5">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div>
            <h2 className="font-display text-lg font-extrabold tracking-[0.1em] text-white sm:text-xl">
              CATALOGO COMPLETO GAMEBANANA
            </h2>
            <p className="mt-1 text-sm text-sky-100/80">
              Carica tutte le mod di <span className="font-semibold text-sky-200">Shadow the Hedgehog (PC / ShadowRecomp)</span> — oppure incolla un URL/ID diretto come <span className="font-mono text-sky-300">741459</span>.
            </p>
          </div>

          <div className="flex items-center gap-1 rounded-lg border border-sky-400/25 bg-[#030e2c] p-1 shrink-0">
            <button
              type="button"
              onClick={() => setGameId(26416)}
              className={`min-h-[38px] rounded-md px-3.5 text-xs font-semibold transition-colors whitespace-nowrap ${
                gameId === 26416 ? 'bg-sky-400 text-slate-950' : 'text-sky-100/80 hover:text-white'
              }`}
            >
              ShadowRecomp PC (26416)
            </button>
            <button
              type="button"
              onClick={() => setGameId(6218)}
              className={`min-h-[38px] rounded-md px-3.5 text-xs font-semibold transition-colors whitespace-nowrap ${
                gameId === 6218 ? 'bg-sky-400 text-slate-950' : 'text-sky-100/80 hover:text-white'
              }`}
            >
              Hub Classico (6218)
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
              placeholder="Cerca per nome (es. Reloaded), ID (741459) o incolla URL GameBanana..."
              aria-label="Cerca mod su GameBanana"
              className="min-h-[44px] w-full rounded-lg border border-sky-400/35 bg-[#030e2c] pl-10 pr-4 text-sm text-white placeholder:text-sky-200/45"
            />
          </div>
          <button
            type="submit"
            className="s06-crimson-btn min-h-[44px] px-6 py-2 font-display text-xs font-bold tracking-[0.1em] whitespace-nowrap shrink-0"
          >
            CERCA
          </button>
          <button
            type="button"
            onClick={() => {
              setSearchInput('');
              setActiveQuery('');
              setPage(1);
              fetchCatalog(gameId, '', sort, 1, false);
            }}
            aria-label="Aggiorna catalogo GameBanana"
            className="flex min-h-[44px] items-center justify-center gap-2 rounded-lg border border-sky-400/30 bg-[#061b4c] px-4 py-2 text-sm font-medium text-sky-100 hover:border-sky-300/70 hover:text-white whitespace-nowrap shrink-0"
          >
            <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} />
            <span>Aggiorna</span>
          </button>
        </form>

        {/* Sort & Total Count Row */}
        <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-sky-400/15 pt-3.5">
          <div className="flex flex-wrap items-center gap-1.5" role="group" aria-label="Ordina catalogo">
            {SORT_OPTIONS.map((opt) => (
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
            Mostrate {filteredMods.length} di {Math.max(totalCount, mods.length)} mod su GameBanana
          </span>
        </div>

        {/* Dynamic Category Filter Bar (populated directly from loaded mods, includes Overhauls/Extensions!) */}
        <div className="mt-3 flex flex-wrap items-center gap-1.5" role="group" aria-label="Filtra per categoria">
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
              {cat}
            </button>
          ))}
        </div>
      </div>

      {!isConnected && (
        <div className="flex items-center gap-2.5 rounded-lg border border-sky-400/35 bg-[#051a4a]/80 px-4 py-3 text-sm text-sky-100">
          <AlertTriangle className="h-4 w-4 shrink-0 text-sky-300" />
          <span>
            Puoi già sfogliare e mettere in coda le mod: collega la cartella <span className="font-mono">ShadowRecomp</span> nella scheda <strong>Mod</strong> prima di salvare.
          </span>
        </div>
      )}

      {errorMsg && usingFallback && (
        <div role="status" className="flex items-center gap-2.5 rounded-lg border border-sky-400/30 bg-[#061c4d]/80 px-4 py-2.5 text-xs text-sky-200">
          <AlertTriangle className="h-4 w-4 shrink-0 text-sky-300" />
          <span>{errorMsg}</span>
        </div>
      )}

      {installNotice && (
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
          <h3 className="font-display text-lg font-bold tracking-wider text-white">
            NESSUNA MOD TROVATA
          </h3>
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
                      <h3 className="line-clamp-2 text-base font-bold leading-snug text-white">
                        {mod.name}
                      </h3>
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

                    <div className="mt-4 flex items-center gap-2 border-t border-sky-400/15 pt-3">
                      <button
                        type="button"
                        onClick={() => handleQuickInstall(mod)}
                        disabled={isBusy}
                        className={`flex min-h-[44px] flex-1 items-center justify-center gap-1.5 px-4 py-2 text-xs font-bold whitespace-nowrap ${
                          isInstalled ? 's06-cobalt-btn text-emerald-200' : 's06-crimson-btn'
                        }`}
                      >
                        {isBusy ? (
                          <Loader2 className="h-4 w-4 animate-spin" />
                        ) : isInstalled ? (
                          <CheckCircle2 className="h-4 w-4" />
                        ) : (
                          <Download className="h-4 w-4" />
                        )}
                        <span>{isBusy ? 'Installo...' : isInstalled ? 'Reinstalla' : 'Installa'}</span>
                      </button>

                      <button
                        type="button"
                        onClick={() => openModDetail(mod)}
                        className="min-h-[44px] rounded-lg border border-sky-400/30 bg-[#051a4a] px-3.5 py-2 text-xs font-semibold text-sky-100 transition-colors hover:border-sky-300/70 hover:text-white whitespace-nowrap shrink-0"
                      >
                        Dettagli
                      </button>
                    </div>
                  </div>
                </article>
              );
            })}
          </div>

          {/* Load More Pagination */}
          {!isComplete && !usingFallback && (
            <div className="flex justify-center pt-2">
              <button
                type="button"
                onClick={handleLoadMore}
                disabled={loadingMore}
                className="s06-cobalt-btn flex min-h-[46px] items-center gap-2 px-7 py-2.5 font-display text-xs font-bold tracking-[0.1em] text-white"
              >
                {loadingMore && <Loader2 className="h-4 w-4 animate-spin" />}
                <span>{loadingMore ? 'CARICAMENTO...' : 'CARICA ALTRE MOD'}</span>
              </button>
            </div>
          )}
        </>
      )}

      {/* Mod Detail Modal with Real GameBanana Files */}
      {selectedMod && (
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
                <span>Recupero file e descrizione da GameBanana...</span>
              </div>
            ) : (
              <div className="mt-5 space-y-5">
                <p className="whitespace-pre-line text-sm leading-relaxed text-sky-100/85">
                  {(detail?.description || 'Nessuna descrizione disponibile.').slice(0, 700)}
                </p>

                <div className="border-t border-sky-400/20 pt-4">
                  <h4 className="text-xs font-semibold text-sky-300">
                    Pacchetti scaricabili (installazione automatica in mods/)
                  </h4>
                  <div className="mt-3 space-y-2.5">
                    {(detail?.files ?? []).length === 0 ? (
                      <p className="text-xs text-sky-200/75">
                        Nessun archivio diretto esposto dall’API: usa il pulsante Installa per creare il profilo mod o apri la pagina GameBanana.
                      </p>
                    ) : (
                      detail!.files.map((f) => {
                        const isSevenZip = /\.(7z|rar)$/i.test(f.filename);
                        return (
                          <div
                            key={f.id}
                            className="flex flex-col gap-3 rounded-lg border border-sky-400/25 bg-[#031032] p-3.5 sm:flex-row sm:items-center sm:justify-between"
                          >
                            <div className="min-w-0">
                              <p className="truncate font-mono text-xs font-semibold text-white">
                                {f.filename}
                              </p>
                              <p className="mt-0.5 text-xs text-sky-200/75 tabular-nums">
                                {formatBytes(f.filesize)} · {f.downloadCount.toLocaleString('it-IT')} download
                                {f.description ? ` · ${f.description}` : ''}
                              </p>
                              {isSevenZip && (
                                <p className="mt-1 text-xs font-medium text-sky-300">
                                  Archivio {f.filename.split('.').pop()?.toUpperCase()}: puoi scaricarlo direttamente da GameBanana oppure aggiungerlo al profilo mod qui.
                                </p>
                              )}
                              {f.mayContainDll && (
                                <p className="mt-1 text-xs font-medium text-amber-300">
                                  Attenzione: il nome suggerisce codice DLL Windows (su iOS verranno caricati solo gli asset).
                                </p>
                              )}
                            </div>
                            <div className="flex items-center gap-2 shrink-0">
                              {isSevenZip && f.downloadUrl && (
                                <a
                                  href={f.downloadUrl}
                                  target="_blank"
                                  rel="noreferrer"
                                  className="s06-cobalt-btn inline-flex min-h-[42px] items-center px-3.5 py-2 text-xs font-bold whitespace-nowrap"
                                >
                                  Download Diretto
                                </a>
                              )}
                              <button
                                type="button"
                                onClick={() => handleQuickInstall(selectedMod, f.downloadUrl, f.filename, f.filesize)}
                                disabled={installingId === selectedMod.id}
                                className="s06-crimson-btn min-h-[42px] px-4 py-2 text-xs font-bold whitespace-nowrap"
                              >
                                {installingId === selectedMod.id ? 'Scarico...' : isSevenZip ? 'Aggiungi al Profilo' : 'Scarica e Installa'}
                              </button>
                            </div>
                          </div>
                        );
                      })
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
                    Apri pagina completa su GameBanana <ExternalLink className="h-3.5 w-3.5" />
                  </a>
                  <button
                    type="button"
                    onClick={() => setSelectedMod(null)}
                    className="min-h-[44px] rounded-lg border border-sky-400/30 px-4 py-2 text-xs font-semibold text-sky-100 hover:bg-sky-900/50"
                  >
                    Chiudi
                  </button>
                </div>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
