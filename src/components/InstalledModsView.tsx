import JSZip from 'jszip';
import {
  AlertTriangle,
  ArrowDown,
  ArrowUp,
  Check,
  ChevronDown,
  ChevronUp,
  Code2,
  ExternalLink,
  FileArchive,
  RotateCcw,
  Search,
  SlidersHorizontal,
  Trash2,
} from 'lucide-react';
import {useMemo, useRef, useState} from 'react';
import {
  buildShadowRecompFiles,
  formatBytes,
  inspectArchiveEntries,
  parseModIni,
  sanitizeFolderName,
  serializeModIni,
} from '../core/modManagerEngine';
import type {InstalledMod, ShadowRecompCode} from '../core/types';

interface InstalledModsViewProps {
  mods: InstalledMod[];
  codes: ShadowRecompCode[];
  isConnected: boolean;
  onToggleMod: (id: string) => void;
  onReorderMod: (id: string, dir: 'up' | 'down') => void;
  onRemoveMod: (id: string) => void;
  onImportMod: (mod: InstalledMod, archiveBlob?: Blob) => void;
  onToggleCode: (id: string) => void;
  onRestoreBaseVersion: () => void;
  onGoToCatalog: () => void;
}

export function InstalledModsView({
  mods,
  codes,
  isConnected,
  onToggleMod,
  onReorderMod,
  onRemoveMod,
  onImportMod,
  onToggleCode,
  onRestoreBaseVersion,
  onGoToCatalog,
}: InstalledModsViewProps) {
  const zipInputRef = useRef<HTMLInputElement>(null);
  const [search, setSearch] = useState('');
  const [filterMode, setFilterMode] = useState<'all' | 'enabled' | 'disabled'>('all');
  const [showConfigPreview, setShowConfigPreview] = useState(false);
  const [showCodesSection, setShowCodesSection] = useState(false);
  const [confirmRestoreOpen, setConfirmRestoreOpen] = useState(false);
  const [importError, setImportError] = useState<string | null>(null);
  const [importing, setImporting] = useState(false);

  const enabledCount = mods.filter((m) => m.enabled).length;
  const enabledCodesCount = codes.filter((c) => c.enabled).length;
  const generatedPreview = useMemo(() => buildShadowRecompFiles(mods, codes), [mods, codes]);

  const filteredMods = useMemo(() => {
    const q = search.trim().toLowerCase();
    return mods.filter((m) => {
      if (filterMode === 'enabled' && !m.enabled) return false;
      if (filterMode === 'disabled' && m.enabled) return false;
      if (!q) return true;
      return (
        m.name.toLowerCase().includes(q) ||
        m.author.toLowerCase().includes(q) ||
        m.folderName.toLowerCase().includes(q) ||
        m.category.toLowerCase().includes(q)
      );
    });
  }, [mods, search, filterMode]);

  const handleImportArchive = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setImportError(null);
    setImporting(true);
    try {
      const lowName = file.name.toLowerCase();
      if (lowName.endsWith('.ini')) {
        const text = await file.text();
        const parsed = parseModIni(text, sanitizeFolderName(file.name.replace(/\.ini$/i, '')));
        const folderName = sanitizeFolderName(parsed.name);
        const hasDll = Boolean(parsed.dllFile);
        const mod: InstalledMod = {
          id: `mod_local_${Date.now()}`,
          folderName,
          name: parsed.name,
          author: parsed.author,
          version: parsed.version,
          description: parsed.description || 'Mod importata da file mod.ini locale.',
          category: parsed.category,
          modId: parsed.modId,
          enabled: true,
          source: 'local',
          gameBananaId: parsed.gameBananaItemId,
          installedAt: new Date().toISOString(),
          fileCount: 1,
          sizeBytes: file.size,
          hasDll,
          hasPlayableAssets: Boolean(parsed.modId),
          iosCompatibility: hasDll ? 'partial-no-dll' : 'full',
          modIniRaw: text,
          assetPaths: ['mod.ini'],
        };
        onImportMod(mod);
        return;
      }

      if (lowName.endsWith('.zip')) {
        const zip = await JSZip.loadAsync(file);
        const paths: string[] = [];
        let modIniText: string | null = null;
        for (const [entryPath, entry] of Object.entries(zip.files)) {
          if (entry.dir) continue;
          paths.push(entryPath);
          if (/(^|\/)mod\.ini$/i.test(entryPath) && modIniText === null) {
            modIniText = await entry.async('string');
          }
        }
        const inspected = inspectArchiveEntries(paths, modIniText, file.name);
        const mod: InstalledMod = {
          id: `mod_zip_${Date.now()}`,
          folderName: inspected.suggestedFolderName,
          name: inspected.parsedIni.name,
          author: inspected.parsedIni.author,
          version: inspected.parsedIni.version,
          description: inspected.parsedIni.description || 'Archivio ZIP importato per EdgyiOS.',
          category: inspected.parsedIni.category,
          modId: inspected.parsedIni.modId,
          enabled: true,
          source: 'local',
          gameBananaId: inspected.parsedIni.gameBananaItemId,
          installedAt: new Date().toISOString(),
          fileCount: inspected.fileCount,
          sizeBytes: file.size,
          hasDll: inspected.hasDll,
          hasPlayableAssets: inspected.hasPlayableAssets,
          iosCompatibility: inspected.iosCompatibility,
          modIniRaw: inspected.modIniText ?? serializeModIni(inspected.parsedIni),
          assetPaths: inspected.assetPaths.slice(0, 40),
        };
        onImportMod(mod, file);
        return;
      }

      setImportError('Formato non supportato nel browser. Usa .zip o mod.ini qui, oppure .zip / .7z nell’app iOS nativa.');
    } catch {
      setImportError('Impossibile leggere l’archivio selezionato. Verifica che il file non sia corrotto.');
    } finally {
      setImporting(false);
      e.target.value = '';
    }
  };

  return (
    <div className="space-y-5">
      <input
        ref={zipInputRef}
        type="file"
        accept=".zip,.ini"
        onChange={handleImportArchive}
        className="hidden"
        aria-label="Importa archivio mod ZIP o mod.ini"
      />

      {/* Toolbar */}
      <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
        <div className="flex flex-wrap items-center gap-3">
          <div className="relative min-w-[220px] flex-1 sm:w-72 sm:flex-none">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-sky-300/70" />
            <input
              type="search"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Cerca mod installate..."
              aria-label="Cerca mod installate"
              className="min-h-[44px] w-full rounded-lg border border-sky-400/35 bg-[#030e2c] pl-10 pr-4 text-sm text-white placeholder:text-sky-200/45"
            />
          </div>

          <div className="flex items-center gap-1 rounded-lg border border-sky-400/25 bg-[#030e2c] p-1">
            {(
              [
                {id: 'all', label: `Tutte (${mods.length})`},
                {id: 'enabled', label: `Attive (${enabledCount})`},
                {id: 'disabled', label: `Spente (${mods.length - enabledCount})`},
              ] as const
            ).map((tab) => (
              <button
                key={tab.id}
                type="button"
                onClick={() => setFilterMode(tab.id)}
                className={`min-h-[36px] rounded-md px-3 text-xs font-semibold transition-colors whitespace-nowrap shrink-0 tabular-nums ${
                  filterMode === tab.id
                    ? 'bg-sky-400 text-slate-950'
                    : 'text-sky-100/80 hover:text-white'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <button
            type="button"
            onClick={() => zipInputRef.current?.click()}
            disabled={!isConnected || importing}
            className="s06-cobalt-btn flex min-h-[44px] items-center gap-2 px-4 py-2 text-xs font-bold text-white whitespace-nowrap shrink-0 disabled:cursor-not-allowed disabled:opacity-45"
          >
            <FileArchive className="h-4 w-4" />
            <span>{importing ? 'Analisi archivio...' : 'Importa ZIP / mod.ini'}</span>
          </button>

          <button
            type="button"
            onClick={() => setShowConfigPreview((v) => !v)}
            className="flex min-h-[44px] items-center gap-2 rounded-lg border border-sky-400/30 bg-[#051a4a] px-4 py-2 text-xs font-semibold text-sky-100 transition-colors hover:border-sky-300/70 hover:text-white whitespace-nowrap shrink-0"
          >
            <Code2 className="h-4 w-4" />
            <span>{showConfigPreview ? 'Nascondi Default.json' : 'Anteprima Default.json'}</span>
          </button>
        </div>
      </div>

      {importError && (
        <div role="alert" className="flex items-center gap-2 rounded-lg border border-rose-400/40 bg-rose-950/45 px-4 py-3 text-sm text-rose-200">
          <AlertTriangle className="h-4 w-4 shrink-0" />
          <span>{importError}</span>
        </div>
      )}

      {/* Optional live Default.json + ModsConfig.toml preview */}
      {showConfigPreview && (
        <div className="s06-panel-subtle grid grid-cols-1 gap-4 rounded-xl p-5 lg:grid-cols-2">
          <div>
            <h3 className="font-mono text-xs font-semibold text-sky-300">
              ShadowRecomp/mods/.modloader/profiles/Default.json
            </h3>
            <pre className="mt-2 max-h-56 overflow-auto rounded-lg bg-[#020a1e] p-3 font-mono text-xs text-sky-100">
              {generatedPreview.defaultProfileJson}
            </pre>
          </div>
          <div>
            <h3 className="font-mono text-xs font-semibold text-sky-300">
              ShadowRecomp/ModsConfig.toml
            </h3>
            <pre className="mt-2 max-h-56 overflow-auto rounded-lg bg-[#020a1e] p-3 font-mono text-xs text-sky-100">
              {generatedPreview.modsConfigToml}
            </pre>
          </div>
        </div>
      )}

      {/* Mod List */}
      {filteredMods.length === 0 ? (
        <div className="s06-panel-subtle rounded-xl p-10 text-center">
          <h3 className="font-display text-lg font-bold tracking-wider text-white">
            {mods.length === 0 ? 'NESSUNA MOD INSTALLATA' : 'NESSUN RISULTATO'}
          </h3>
          <p className="mx-auto mt-2 max-w-md text-sm text-sky-200/80">
            {mods.length === 0
              ? 'Vai nel Catalogo Mod per scaricare mod da GameBanana (inclusa Shadow Reloaded) oppure importa un pacchetto locale.'
              : 'Prova a rimuovere la ricerca o cambiare filtro.'}
          </p>
          {mods.length === 0 && (
            <button
              type="button"
              onClick={onGoToCatalog}
              className="s06-crimson-btn mt-5 min-h-[44px] px-6 py-2.5 font-display text-xs font-bold tracking-[0.1em] whitespace-nowrap"
            >
              APRI CATALOGO MOD
            </button>
          )}
        </div>
      ) : (
        <div className="s06-panel overflow-hidden rounded-xl" data-testid="installed-mods-list">
          <div className="flex items-center justify-between border-b border-sky-400/20 px-5 py-3 text-xs font-semibold text-sky-300">
            <span>Ordine di priorità (le mod in alto prevalgono in caso di file duplicati)</span>
            <span className="tabular-nums">
              {enabledCount} / {mods.length} attive
            </span>
          </div>

          <ul className="divide-y divide-sky-400/15">
            {filteredMods.map((mod) => {
              const absoluteIdx = mods.findIndex((x) => x.id === mod.id);
              return (
                <li
                  key={mod.id}
                  className={`flex flex-col gap-4 px-5 py-4 transition-colors sm:flex-row sm:items-center sm:justify-between ${
                    mod.enabled ? 'bg-[#072158]/55' : 'bg-transparent opacity-80'
                  }`}
                >
                  <div className="flex min-w-0 items-start gap-4">
                    <div className="flex items-center gap-3 pt-0.5 shrink-0">
                      <span className="w-6 text-right font-mono text-xs font-semibold text-sky-300/80 tabular-nums">
                        {String(absoluteIdx + 1).padStart(2, '0')}
                      </span>
                      <button
                        type="button"
                        role="switch"
                        aria-checked={mod.enabled}
                        aria-label={`${mod.enabled ? 'Disattiva' : 'Attiva'} mod ${mod.name}`}
                        onClick={() => onToggleMod(mod.id)}
                        className={`flex h-10 w-10 items-center justify-center rounded-lg border transition-colors ${
                          mod.enabled
                            ? 'border-sky-300 bg-sky-400 text-slate-950'
                            : 'border-sky-400/40 bg-[#030e2c] text-transparent hover:border-sky-300'
                        }`}
                      >
                        <Check className="h-5 w-5 stroke-[3]" />
                      </button>
                    </div>

                    <div className="min-w-0">
                      <div className="flex flex-wrap items-baseline gap-x-2.5 gap-y-0.5">
                        <h3 className="text-base font-bold text-white">{mod.name}</h3>
                        <span className="text-xs font-medium text-sky-200/75">
                          v{mod.version} · {mod.author} · {mod.category}
                        </span>
                      </div>

                      <p className="mt-1 line-clamp-2 text-sm text-sky-100/80">{mod.description}</p>

                      <div className="mt-2 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-sky-300/80 tabular-nums">
                        <span className="font-mono text-sky-200/90">mods/{mod.folderName}</span>
                        {mod.modId && (
                          <>
                            <span aria-hidden="true">·</span>
                            <span className="font-mono text-emerald-300">ModID: {mod.modId}</span>
                          </>
                        )}
                        <span aria-hidden="true">·</span>
                        <span>{mod.fileCount} file</span>
                        <span aria-hidden="true">·</span>
                        <span>{formatBytes(mod.sizeBytes)}</span>
                        {mod.profileUrl && (
                          <>
                            <span aria-hidden="true">·</span>
                            <a
                              href={mod.profileUrl}
                              target="_blank"
                              rel="noreferrer"
                              className="inline-flex items-center gap-1 text-sky-300 hover:underline"
                            >
                              GameBanana <ExternalLink className="h-3 w-3" />
                            </a>
                          </>
                        )}
                      </div>

                      {mod.hasDll && (
                        <p className="mt-2 flex items-center gap-1.5 text-xs font-medium text-amber-300">
                          <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                          <span>
                            Contiene .dll Windows: su iOS arm64 EdgyiOS carica comunque asset (game/, replace.ini) e le patch native integrate.
                          </span>
                        </p>
                      )}
                    </div>
                  </div>

                  {/* Action Controls */}
                  <div className="flex items-center justify-end gap-1.5 shrink-0">
                    <button
                      type="button"
                      onClick={() => onReorderMod(mod.id, 'up')}
                      disabled={absoluteIdx === 0}
                      aria-label={`Sposta su ${mod.name}`}
                      className="flex h-11 w-11 items-center justify-center rounded-lg border border-sky-400/25 bg-[#051a4a] text-sky-100 transition-colors hover:border-sky-300 hover:text-white disabled:cursor-not-allowed disabled:opacity-35"
                    >
                      <ArrowUp className="h-4 w-4" />
                    </button>
                    <button
                      type="button"
                      onClick={() => onReorderMod(mod.id, 'down')}
                      disabled={absoluteIdx === mods.length - 1}
                      aria-label={`Sposta giù ${mod.name}`}
                      className="flex h-11 w-11 items-center justify-center rounded-lg border border-sky-400/25 bg-[#051a4a] text-sky-100 transition-colors hover:border-sky-300 hover:text-white disabled:cursor-not-allowed disabled:opacity-35"
                    >
                      <ArrowDown className="h-4 w-4" />
                    </button>
                    <button
                      type="button"
                      onClick={() => onRemoveMod(mod.id)}
                      aria-label={`Rimuovi ${mod.name}`}
                      className="flex h-11 w-11 items-center justify-center rounded-lg border border-sky-400/25 bg-[#051a4a] text-sky-200/80 transition-colors hover:border-rose-400/60 hover:text-rose-300"
                    >
                      <Trash2 className="h-4 w-4" />
                    </button>
                  </div>
                </li>
              );
            })}
          </ul>
        </div>
      )}

      {/* Optional Collapsible Real ShadowRecomp Codes (config_def.h) */}
      <section className="s06-panel-subtle overflow-hidden rounded-xl">
        <button
          type="button"
          onClick={() => setShowCodesSection((v) => !v)}
          aria-expanded={showCodesSection}
          className="flex min-h-[52px] w-full items-center justify-between gap-4 px-5 py-3.5 text-left hover:bg-sky-900/25"
        >
          <div className="flex items-center gap-3">
            <SlidersHorizontal className="h-4 w-4 text-sky-300" />
            <div>
              <p className="font-display text-xs font-extrabold tracking-[0.1em] text-white">
                CHEAT & CODICI SHADOWRECOMP ({enabledCodesCount} ATTIVI)
              </p>
              <p className="text-xs text-sky-200/75">
                Codici ufficiali nativi integrati in EdgyiOS (scritti in Default.json → EnabledCodes)
              </p>
            </div>
          </div>
          {showCodesSection ? (
            <ChevronUp className="h-4 w-4 text-sky-300 shrink-0" />
          ) : (
            <ChevronDown className="h-4 w-4 text-sky-300 shrink-0" />
          )}
        </button>

        {showCodesSection && (
          <div className="grid grid-cols-1 gap-3 border-t border-sky-400/20 p-4 md:grid-cols-2">
            {codes.map((code) => (
              <div
                key={code.id}
                className="flex items-start justify-between gap-3 rounded-lg border border-sky-400/20 bg-[#031032]/85 p-3.5"
              >
                <div className="min-w-0">
                  <h4 className="text-sm font-bold text-white">{code.name}</h4>
                  <p className="mt-0.5 text-xs text-sky-100/75">{code.description}</p>
                  <p className="mt-1 font-mono text-[11px] text-sky-300/80">{code.id}</p>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={code.enabled}
                  aria-label={`${code.enabled ? 'Disattiva' : 'Attiva'} codice ${code.name}`}
                  onClick={() => onToggleCode(code.id)}
                  className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border transition-colors ${
                    code.enabled
                      ? 'border-sky-300 bg-sky-400 text-slate-950'
                      : 'border-sky-400/40 bg-[#020b24] text-transparent hover:border-sky-300'
                  }`}
                >
                  <Check className="h-4 w-4 stroke-[3]" />
                </button>
              </div>
            ))}
          </div>
        )}
      </section>

      {/* Single Base Restore Footer Strip (No backup list!) */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-rose-400/25 bg-[#031032]/75 px-5 py-3.5">
        <p className="text-xs text-sky-200/80">
          Vuoi tornare al gioco pulito? Esiste un solo backup base per ripristinare EdgyiOS senza mod né cheat.
        </p>
        <button
          type="button"
          onClick={() => setConfirmRestoreOpen(true)}
          className="flex min-h-[40px] items-center gap-1.5 rounded-lg border border-rose-400/50 bg-rose-950/65 px-4 py-1.5 text-xs font-bold text-rose-100 hover:bg-rose-900/80 whitespace-nowrap"
        >
          <RotateCcw className="h-3.5 w-3.5" />
          <span>Ripristina Versione Base</span>
        </button>
      </div>

      {confirmRestoreOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="mods-restore-base-title"
            className="s06-panel w-full max-w-md rounded-xl p-6"
          >
            <h3 id="mods-restore-base-title" className="font-display text-lg font-extrabold tracking-wide text-white">
              RIPRISTINA VERSIONE BASE
            </h3>
            <p className="mt-2.5 text-sm leading-relaxed text-sky-100/85">
              Rimuoverà tutte le mod e disattiverà tutti i cheat per riportare EdgyiOS allo stato originale pulito. Le mod potrai riscaricarle quando vuoi.
            </p>
            <div className="mt-6 flex items-center justify-end gap-3">
              <button
                type="button"
                onClick={() => setConfirmRestoreOpen(false)}
                className="min-h-[42px] rounded-lg border border-sky-400/35 px-4 py-2 text-xs font-semibold text-sky-100 hover:bg-sky-900/50"
              >
                Annulla
              </button>
              <button
                type="button"
                onClick={() => {
                  onRestoreBaseVersion();
                  setConfirmRestoreOpen(false);
                }}
                className="s06-crimson-btn min-h-[42px] px-5 py-2 text-xs font-bold text-white"
              >
                Conferma Ripristino
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
