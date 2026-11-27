import JSZip from 'jszip';
import {
  AlertTriangle,
  ArrowDown,
  ArrowUp,
  Check,
  Code2,
  ExternalLink,
  FileArchive,
  FolderPlus,
  Search,
  Trash2,
  X,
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
  onGoToCatalog,
}: InstalledModsViewProps) {
  const zipInputRef = useRef<HTMLInputElement>(null);
  const [search, setSearch] = useState('');
  const [filterMode, setFilterMode] = useState<'all' | 'enabled' | 'disabled'>('all');
  const [showConfigPreview, setShowConfigPreview] = useState(false);
  const [showManualModal, setShowManualModal] = useState(false);
  const [importError, setImportError] = useState<string | null>(null);
  const [importing, setImporting] = useState(false);

  // Manual mod.ini creator form state
  const [manualName, setManualName] = useState('');
  const [manualAuthor, setManualAuthor] = useState('');
  const [manualCategory, setManualCategory] = useState('Models/Skins');
  const [manualDesc, setManualDesc] = useState('');
  const [manualFormError, setManualFormError] = useState<string | null>(null);

  const enabledCount = mods.filter((m) => m.enabled).length;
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
      if (file.name.toLowerCase().endsWith('.ini')) {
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
          enabled: true,
          source: 'local',
          gameBananaId: parsed.gameBananaItemId,
          installedAt: new Date().toISOString(),
          fileCount: 1,
          sizeBytes: file.size,
          hasDll,
          iosCompatibility: hasDll ? 'partial-no-dll' : 'full',
          modIniRaw: text,
          assetPaths: ['mod.ini'],
        };
        onImportMod(mod);
        return;
      }

      if (file.name.toLowerCase().endsWith('.zip')) {
        const zip = await JSZip.loadAsync(file);
        const paths: string[] = [];
        let modIniText: string | null = null;
        for (const [entryPath, entry] of Object.entries(zip.files)) {
          if (entry.dir) continue;
          paths.push(entryPath);
          if (entryPath.toLowerCase().endsWith('mod.ini') && modIniText === null) {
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
          enabled: true,
          source: 'local',
          gameBananaId: inspected.parsedIni.gameBananaItemId,
          installedAt: new Date().toISOString(),
          fileCount: inspected.fileCount,
          sizeBytes: file.size,
          hasDll: inspected.hasDll,
          iosCompatibility: inspected.iosCompatibility,
          modIniRaw: inspected.modIniText ?? serializeModIni(inspected.parsedIni),
          assetPaths: inspected.assetPaths.slice(0, 40),
        };
        onImportMod(mod, file);
        return;
      }

      setImportError('Formato non supportato. Seleziona un archivio .zip oppure un file mod.ini.');
    } catch {
      setImportError('Impossibile leggere l’archivio selezionato. Verifica che il file ZIP non sia corrotto.');
    } finally {
      setImporting(false);
      e.target.value = '';
    }
  };

  const handleManualCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!manualName.trim()) {
      setManualFormError('Inserisci un nome per la mod prima di procedere.');
      return;
    }
    setManualFormError(null);
    const folderName = sanitizeFolderName(manualName);
    const ini = serializeModIni({
      name: manualName.trim(),
      author: manualAuthor.trim() || 'Locale',
      version: '1.0',
      description: manualDesc.trim() || 'Mod personalizzata creata per EdgyiOS.',
      category: manualCategory,
    });
    const mod: InstalledMod = {
      id: `mod_custom_${Date.now()}`,
      folderName,
      name: manualName.trim(),
      author: manualAuthor.trim() || 'Locale',
      version: '1.0',
      description: manualDesc.trim() || 'Mod personalizzata creata per EdgyiOS.',
      category: manualCategory,
      enabled: true,
      source: 'local',
      installedAt: new Date().toISOString(),
      fileCount: 1,
      sizeBytes: new Blob([ini]).size,
      hasDll: false,
      iosCompatibility: 'full',
      modIniRaw: ini,
      assetPaths: ['mod.ini'],
    };
    onImportMod(mod);
    setManualName('');
    setManualAuthor('');
    setManualDesc('');
    setShowManualModal(false);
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
              className="min-h-[44px] w-full rounded-lg border border-sky-400/30 bg-[#081A3F] pl-10 pr-4 text-sm text-white placeholder:text-sky-200/50 focus:border-amber-400"
            />
          </div>

          <div className="flex items-center gap-1 rounded-lg border border-sky-400/25 bg-[#07183B] p-1">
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
                    ? 'bg-amber-400 text-slate-950'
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
            className="sa1-bevel-btn flex min-h-[44px] items-center gap-2 px-4 py-2 text-xs font-bold text-white whitespace-nowrap shrink-0 disabled:cursor-not-allowed disabled:opacity-45"
          >
            <FileArchive className="h-4 w-4" />
            <span>{importing ? 'Analisi archivio...' : 'Importa ZIP / mod.ini'}</span>
          </button>

          <button
            type="button"
            onClick={() => setShowManualModal(true)}
            disabled={!isConnected}
            className="flex min-h-[44px] items-center gap-2 rounded-lg border border-sky-400/30 bg-[#0B2352] px-4 py-2 text-xs font-semibold text-sky-100 transition-colors hover:border-amber-300/60 hover:text-white whitespace-nowrap shrink-0 disabled:cursor-not-allowed disabled:opacity-45"
          >
            <FolderPlus className="h-4 w-4" />
            <span>Nuova Mod</span>
          </button>

          <button
            type="button"
            onClick={() => setShowConfigPreview((v) => !v)}
            className="flex min-h-[44px] items-center gap-2 rounded-lg border border-sky-400/30 bg-[#091D46] px-4 py-2 text-xs font-semibold text-sky-100 transition-colors hover:border-amber-300/60 hover:text-white whitespace-nowrap shrink-0"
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
        <div className="sa1-panel-subtle grid grid-cols-1 gap-4 rounded-xl p-5 lg:grid-cols-2">
          <div>
            <h3 className="font-mono text-xs font-semibold text-amber-300">
              mods/.modloader/profiles/Default.json
            </h3>
            <pre className="mt-2 max-h-56 overflow-auto rounded-lg bg-[#040E24] p-3 font-mono text-xs text-sky-100">
              {generatedPreview.defaultProfileJson}
            </pre>
          </div>
          <div>
            <h3 className="font-mono text-xs font-semibold text-amber-300">
              ModsConfig.toml (Sync EdgyiOS)
            </h3>
            <pre className="mt-2 max-h-56 overflow-auto rounded-lg bg-[#040E24] p-3 font-mono text-xs text-sky-100">
              {generatedPreview.modsConfigToml}
            </pre>
          </div>
        </div>
      )}

      {/* Mod List */}
      {!isConnected ? (
        <div className="sa1-panel-subtle rounded-xl p-10 text-center">
          <h3 className="font-display text-2xl font-bold italic text-white">
            Nessuna cartella EdgyiOS collegata
          </h3>
          <p className="mx-auto mt-2 max-w-lg text-sm text-sky-200/80">
            Collega prima la cartella <span className="font-mono">ShadowRecomp</span> di EdgyiOS (oppure carica l’ambiente demo) qui sopra per gestire le mod, creare backup sicuri e salvare il profilo.
          </p>
        </div>
      ) : filteredMods.length === 0 ? (
        <div className="sa1-panel-subtle rounded-xl p-10 text-center">
          <h3 className="font-display text-2xl font-bold italic text-white">
            {mods.length === 0 ? 'Nessuna mod installata' : 'Nessun risultato per il filtro attuale'}
          </h3>
          <p className="mx-auto mt-2 max-w-md text-sm text-sky-200/80">
            {mods.length === 0
              ? 'Scarica automaticamente pacchetti compatibili dal Catalogo GameBanana oppure importa un archivio .zip locale.'
              : 'Prova a rimuovere la ricerca o cambiare filtro.'}
          </p>
          {mods.length === 0 && (
            <button
              type="button"
              onClick={onGoToCatalog}
              className="sa1-gold-btn mt-5 min-h-[44px] px-6 py-2.5 text-sm font-bold whitespace-nowrap"
            >
              Apri Catalogo GameBanana
            </button>
          )}
        </div>
      ) : (
        <div className="sa1-panel overflow-hidden rounded-xl" data-testid="installed-mods-list">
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
                    mod.enabled ? 'bg-[#0C275C]/45' : 'bg-transparent opacity-80'
                  }`}
                >
                  <div className="flex min-w-0 items-start gap-4">
                    {/* Priority Number + SA1 Checkbox */}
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
                            ? 'border-amber-300 bg-amber-400 text-slate-950'
                            : 'border-sky-400/40 bg-[#07183A] text-transparent hover:border-sky-300'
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

                      <p className="mt-1 line-clamp-2 text-sm text-sky-100/80">
                        {mod.description}
                      </p>

                      {/* Clean unboxed metadata (Zero-Pill Discipline) */}
                      <div className="mt-2 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-sky-300/80 tabular-nums">
                        <span className="font-mono text-sky-200/90">mods/{mod.folderName}</span>
                        <span aria-hidden="true">·</span>
                        <span>{mod.fileCount} file</span>
                        <span aria-hidden="true">·</span>
                        <span>{formatBytes(mod.sizeBytes)}</span>
                        <span aria-hidden="true">·</span>
                        <span>
                          {mod.source === 'gamebanana'
                            ? 'GameBanana'
                            : mod.source === 'local'
                              ? 'Importata localmente'
                              : 'Rilevata in cartella'}
                        </span>
                        {mod.profileUrl && (
                          <>
                            <span aria-hidden="true">·</span>
                            <a
                              href={mod.profileUrl}
                              target="_blank"
                              rel="noreferrer"
                              className="inline-flex items-center gap-1 text-amber-300 hover:underline"
                            >
                              Scheda <ExternalLink className="h-3 w-3" />
                            </a>
                          </>
                        )}
                      </div>

                      {mod.hasDll && (
                        <p className="mt-2 flex items-center gap-1.5 text-xs font-medium text-amber-300">
                          <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                          <span>
                            Contiene file .dll Windows: su iOS arm64 (Zero-JIT) verranno caricati solo gli asset (texture/modelli/audio). Usa la scheda Codici per le patch di codice.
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
                      className="flex h-11 w-11 items-center justify-center rounded-lg border border-sky-400/25 bg-[#091F4A] text-sky-100 transition-colors hover:border-amber-300/60 hover:text-amber-300 disabled:cursor-not-allowed disabled:opacity-35"
                    >
                      <ArrowUp className="h-4 w-4" />
                    </button>
                    <button
                      type="button"
                      onClick={() => onReorderMod(mod.id, 'down')}
                      disabled={absoluteIdx === mods.length - 1}
                      aria-label={`Sposta giù ${mod.name}`}
                      className="flex h-11 w-11 items-center justify-center rounded-lg border border-sky-400/25 bg-[#091F4A] text-sky-100 transition-colors hover:border-amber-300/60 hover:text-amber-300 disabled:cursor-not-allowed disabled:opacity-35"
                    >
                      <ArrowDown className="h-4 w-4" />
                    </button>
                    <button
                      type="button"
                      onClick={() => onRemoveMod(mod.id)}
                      aria-label={`Rimuovi ${mod.name}`}
                      className="flex h-11 w-11 items-center justify-center rounded-lg border border-sky-400/25 bg-[#091F4A] text-sky-200/80 transition-colors hover:border-rose-400/60 hover:text-rose-300"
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

      {/* Manual Mod Creator Modal */}
      {showManualModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-4 backdrop-blur-sm">
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="manual-mod-title"
            className="sa1-panel w-full max-w-lg rounded-xl p-6"
          >
            <div className="flex items-center justify-between gap-4">
              <h3 id="manual-mod-title" className="font-display text-2xl font-extrabold italic text-white">
                Crea pacchetto mod.ini per EdgyiOS
              </h3>
              <button
                type="button"
                onClick={() => setShowManualModal(false)}
                aria-label="Chiudi finestra nuova mod"
                className="flex h-10 w-10 items-center justify-center rounded-lg text-sky-200 hover:bg-sky-900/60 hover:text-white"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <form onSubmit={handleManualCreate} className="mt-5 space-y-4">
              <div>
                <label htmlFor="mod-name-input" className="block text-xs font-semibold text-sky-200">
                  Nome mod
                </label>
                <input
                  id="mod-name-input"
                  type="text"
                  value={manualName}
                  onChange={(e) => setManualName(e.target.value)}
                  placeholder="Es. Shadow Soap Shoes HD"
                  className="mt-1.5 min-h-[44px] w-full rounded-lg border border-sky-400/35 bg-[#061636] px-3.5 text-sm text-white placeholder:text-sky-300/40"
                />
              </div>

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div>
                  <label htmlFor="mod-author-input" className="block text-xs font-semibold text-sky-200">
                    Autore
                  </label>
                  <input
                    id="mod-author-input"
                    type="text"
                    value={manualAuthor}
                    onChange={(e) => setManualAuthor(e.target.value)}
                    placeholder="Il tuo nome"
                    className="mt-1.5 min-h-[44px] w-full rounded-lg border border-sky-400/35 bg-[#061636] px-3.5 text-sm text-white placeholder:text-sky-300/40"
                  />
                </div>
                <div>
                  <label htmlFor="mod-cat-select" className="block text-xs font-semibold text-sky-200">
                    Categoria
                  </label>
                  <select
                    id="mod-cat-select"
                    value={manualCategory}
                    onChange={(e) => setManualCategory(e.target.value)}
                    className="mt-1.5 min-h-[44px] w-full rounded-lg border border-sky-400/35 bg-[#061636] px-3 text-sm text-white"
                  >
                    <option value="Models/Skins">Models/Skins</option>
                    <option value="Effects/Graphics">Effects/Graphics</option>
                    <option value="GUIs">GUIs</option>
                    <option value="Audio">Audio</option>
                    <option value="Cutscenes/FMVs">Cutscenes/FMVs</option>
                    <option value="Translations">Translations</option>
                  </select>
                </div>
              </div>

              <div>
                <label htmlFor="mod-desc-input" className="block text-xs font-semibold text-sky-200">
                  Descrizione
                </label>
                <textarea
                  id="mod-desc-input"
                  rows={3}
                  value={manualDesc}
                  onChange={(e) => setManualDesc(e.target.value)}
                  placeholder="Breve descrizione dei file sostituiti in EdgyiOS..."
                  className="mt-1.5 w-full rounded-lg border border-sky-400/35 bg-[#061636] p-3 text-sm text-white placeholder:text-sky-300/40"
                />
              </div>

              {manualFormError && (
                <p role="alert" className="text-xs font-medium text-rose-300">
                  {manualFormError}
                </p>
              )}

              <div className="flex items-center justify-end gap-3 pt-2">
                <button
                  type="button"
                  onClick={() => setShowManualModal(false)}
                  className="min-h-[44px] rounded-lg border border-sky-400/30 px-4 py-2 text-sm font-medium text-sky-100 hover:bg-sky-900/50"
                >
                  Annulla
                </button>
                <button
                  type="submit"
                  className="sa1-gold-btn min-h-[44px] px-6 py-2 text-sm font-bold whitespace-nowrap"
                >
                  Aggiungi alla lista
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
