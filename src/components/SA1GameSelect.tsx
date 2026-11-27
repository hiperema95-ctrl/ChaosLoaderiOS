import {AlertTriangle, CheckCircle2, FileSearch, FolderOpen, HardDrive, RotateCcw, Volume2, VolumeX} from 'lucide-react';
import {useEffect, useRef, useState} from 'react';
import {COVER_IMAGES, SUPPORTED_GAMES} from '../core/games';
import {sa1Audio} from '../core/sa1Audio';
import type {AppFlowStep, DirectoryDetectionResult, GameProfile} from '../core/types';

interface Sonic06SequentialMenuProps {
  step: Extract<AppFlowStep, 'game-select' | 'folder-select' | 'hub'>;
  directory: DirectoryDetectionResult;
  installedModsCount: number;
  enabledModsCount: number;
  hasBaseBackup: boolean;
  baseBackupDate: string | null;
  soundMuted: boolean;
  onToggleSound: () => void;
  onSelectGame: (game: GameProfile) => void;
  onConnectFolderFiles: (
    folderName: string,
    files: FileList | Array<{relativePath: string; file: File}>,
    dirHandle?: FileSystemDirectoryHandle,
  ) => Promise<void>;
  onConnectSentinelFile: (file: File) => Promise<{valid: boolean; message: string}>;
  onLoadDemo: () => void;
  onProceedToHub: () => void;
  onBackToGameSelect: () => void;
  onChangeFolder: () => void;
  onOpenInstalledMods: () => void;
  onOpenCatalog: () => void;
  onRestoreBaseVersion: () => void;
}

interface DirectoryPickerWindow extends Window {
  showDirectoryPicker?: (options?: {mode?: 'read' | 'readwrite'}) => Promise<FileSystemDirectoryHandle>;
}

async function walkDirectoryHandle(
  handle: FileSystemDirectoryHandle,
  prefix = '',
  maxDepth = 5,
): Promise<Array<{relativePath: string; file: File}>> {
  if (maxDepth < 0) return [];
  const results: Array<{relativePath: string; file: File}> = [];
  const entries = (handle as unknown as {entries(): AsyncIterable<[string, FileSystemHandle]>}).entries();
  for await (const [name, entry] of entries) {
    const rel = prefix ? `${prefix}/${name}` : name;
    if (entry.kind === 'file') {
      try {
        const file = await (entry as FileSystemFileHandle).getFile();
        results.push({relativePath: rel, file});
      } catch {
        // Ignore unreadable system files
      }
    } else if (entry.kind === 'directory' && name !== '.git') {
      const nested = await walkDirectoryHandle(entry as FileSystemDirectoryHandle, rel, maxDepth - 1);
      results.push(...nested);
    }
  }
  return results;
}

function Sonic06Chevrons() {
  return (
    <svg width="34" height="20" viewBox="0 0 34 20" fill="none" aria-hidden="true" className="shrink-0">
      <path d="M2 2L10 10L2 18H6.5L14.5 10L6.5 2H2Z" fill="#0ea5e9" fillOpacity="0.65" />
      <path d="M10.5 2L18.5 10L10.5 18H15L23 10L15 2H10.5Z" fill="#38bdf8" fillOpacity="0.88" />
      <path d="M19 2L27 10L19 18H23.5L31.5 10L23.5 2H19Z" fill="#7dd3fc" />
    </svg>
  );
}

interface MenuOption {
  id: string;
  label: string;
  description: string;
  action: () => void;
}

export function SA1GameSelect({
  step,
  directory,
  installedModsCount,
  enabledModsCount,
  hasBaseBackup,
  baseBackupDate,
  soundMuted,
  onToggleSound,
  onSelectGame,
  onConnectFolderFiles,
  onConnectSentinelFile,
  onLoadDemo,
  onProceedToHub,
  onBackToGameSelect,
  onChangeFolder,
  onOpenInstalledMods,
  onOpenCatalog,
  onRestoreBaseVersion,
}: Sonic06SequentialMenuProps) {
  const edgyGame = SUPPORTED_GAMES[0];
  const [focusedIndex, setFocusedIndex] = useState(0);
  const [logoSrc, setLogoSrc] = useState<string>(COVER_IMAGES.edgyiosLogoLocal);
  const [busyFolder, setBusyFolder] = useState(false);
  const [folderError, setFolderError] = useState<string | null>(null);
  const [confirmRestoreOpen, setConfirmRestoreOpen] = useState(false);
  const [restoreToast, setRestoreToast] = useState<string | null>(null);

  const folderInputRef = useRef<HTMLInputElement>(null);
  const sentinelInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    setFocusedIndex(0);
    setFolderError(null);
  }, [step]);

  const handleChooseDirectory = async () => {
    setFolderError(null);
    const pickerWin = window as DirectoryPickerWindow;
    if (typeof pickerWin.showDirectoryPicker === 'function') {
      try {
        setBusyFolder(true);
        const dirHandle = await pickerWin.showDirectoryPicker({mode: 'readwrite'});
        const collected = await walkDirectoryHandle(dirHandle);
        await onConnectFolderFiles(dirHandle.name, collected, dirHandle);
        return;
      } catch (err) {
        if (err instanceof DOMException && err.name === 'AbortError') {
          return;
        }
        // Fallback to standard directory input
      } finally {
        setBusyFolder(false);
      }
    }
    folderInputRef.current?.click();
  };

  const handleFolderInputChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const list = e.target.files;
    if (!list || list.length === 0) return;
    setBusyFolder(true);
    setFolderError(null);
    try {
      const firstPath = (list[0] as File & {webkitRelativePath?: string}).webkitRelativePath || 'ShadowRecomp';
      const rootFolder = firstPath.split('/')[0] || 'ShadowRecomp';
      await onConnectFolderFiles(rootFolder, list);
    } catch {
      setFolderError('Errore durante la lettura della cartella selezionata.');
    } finally {
      setBusyFolder(false);
      e.target.value = '';
    }
  };

  const handleSentinelChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setBusyFolder(true);
    setFolderError(null);
    try {
      const res = await onConnectSentinelFile(file);
      if (!res.valid) setFolderError(res.message);
    } finally {
      setBusyFolder(false);
      e.target.value = '';
    }
  };

  const headerTitle =
    step === 'game-select'
      ? 'GAME SELECT'
      : step === 'folder-select'
        ? 'SELECT FOLDER'
        : 'EDGYIOS MENU';

  const stepOptions: MenuOption[] =
    step === 'game-select'
      ? [
          {
            id: 'edgyios',
            label: 'EDGYIOS',
            description:
              'EdgyiOS (Shadow The Hedgehog Recompiled): Seleziona il gioco per collegare la cartella su Feather, LiveContainer o App File.',
            action: () => {
              sa1Audio.play('confirm');
              onSelectGame(edgyGame);
            },
          },
        ]
      : step === 'folder-select'
        ? [
            ...(directory.connected
              ? [
                  {
                    id: 'continue-existing',
                    label: 'CONTINUA CON CARTELLA COLLEGATA',
                    description: `Usa subito la cartella già rilevata (${directory.folderLabel}) e vai alle opzioni di modding.`,
                    action: () => {
                      sa1Audio.play('confirm');
                      onProceedToHub();
                    },
                  },
                ]
              : []),
            {
              id: 'pick-folder',
              label: busyFolder ? 'SCANSIONE CARTELLA...' : 'SELEZIONA CARTELLA EDGYIOS',
              description:
                'Scegli la cartella di EdgyiOS ovunque sia installata (Feather, LiveContainer, TrollStore o App File): ShadowRecomp viene rilevata in automatico.',
              action: () => {
                sa1Audio.play('confirm');
                void handleChooseDirectory();
              },
            },
            {
              id: 'pick-sentinel',
              label: 'SCEGLI FILE MARCATORE',
              description:
                'In alternativa seleziona config.toml, default.xbe o Default.json per individuare la cartella di gioco.',
              action: () => {
                sa1Audio.play('confirm');
                sentinelInputRef.current?.click();
              },
            },
            {
              id: 'load-demo',
              label: 'CARICA DEMO EDGYIOS',
              description:
                'Avvia subito l’ambiente di prova con EdgyiOS e Shadow Reloaded preconfigurati.',
              action: () => {
                sa1Audio.play('confirm');
                onLoadDemo();
              },
            },
          ]
        : [
            {
              id: 'installed-mods',
              label: 'MOD INSTALLATE',
              description: `Mod Installate (${enabledModsCount}/${installedModsCount} attive): Attiva, disattiva, riordina, salva o gestisci i codici di EdgyiOS.`,
              action: () => {
                sa1Audio.play('confirm');
                onOpenInstalledMods();
              },
            },
            {
              id: 'catalog',
              label: 'CATALOGO MOD',
              description:
                'Catalogo Mod GameBanana: Sfoglia tutte le mod di ShadowRecomp (inclusa Reloaded 741459) e scaricale con percentuale in tempo reale.',
              action: () => {
                sa1Audio.play('confirm');
                onOpenCatalog();
              },
            },
          ];

  const activeOption = stepOptions[focusedIndex] ?? stepOptions[0];

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (confirmRestoreOpen) return;
      if (e.key === 'ArrowDown') {
        e.preventDefault();
        sa1Audio.play('move');
        setFocusedIndex((prev) => (prev + 1) % stepOptions.length);
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        sa1Audio.play('move');
        setFocusedIndex((prev) => (prev - 1 + stepOptions.length) % stepOptions.length);
      } else if (e.key === 'Enter') {
        const tag = (document.activeElement?.tagName || '').toLowerCase();
        if (tag !== 'button' && tag !== 'a') {
          e.preventDefault();
          (stepOptions[focusedIndex] ?? stepOptions[0])?.action();
        }
      } else if (e.key === 'Escape' || e.key === 'Backspace') {
        if (step === 'folder-select') {
          sa1Audio.play('back');
          onBackToGameSelect();
        } else if (step === 'hub') {
          sa1Audio.play('back');
          onChangeFolder();
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [focusedIndex, step, stepOptions, confirmRestoreOpen, onBackToGameSelect, onChangeFolder]);

  return (
    <div className="flex min-h-screen w-full flex-col overflow-x-hidden bg-[#020818] text-white select-none">
      {/* Hidden native inputs for Step 2 */}
      <input
        ref={folderInputRef}
        type="file"
        multiple
        {...({webkitdirectory: '', directory: ''} as Record<string, string>)}
        onChange={handleFolderInputChange}
        className="hidden"
        aria-label="Seleziona cartella EdgyiOS"
      />
      <input
        ref={sentinelInputRef}
        type="file"
        accept=".toml,.xbe,.json,.one"
        onChange={handleSentinelChange}
        className="hidden"
        aria-label="Scegli file marcatore EdgyiOS"
      />

      {/* ============================================================
          SONIC '06 TOP BRUSHED CHROME BEZEL + METALLIC CRIMSON BAR
         ============================================================ */}
      <header className="relative z-20 w-full shrink-0">
        <div className="s06-chrome-bar h-7 w-full sm:h-9" />

        <div className="relative -mt-2 flex items-stretch bg-[#030916] pb-[2px] sm:-mt-3">
          <div
            className="s06-chrome-bar hidden w-16 shrink-0 sm:block md:w-28"
            style={{clipPath: 'polygon(0 0, 100% 0, 74% 100%, 0 100%)'}}
          />

          <div
            className="s06-crimson-strip flex flex-1 items-center justify-between gap-2 border-t border-white/40 pl-6 pr-3 py-2 sm:-ml-6 sm:gap-4 sm:pl-10 sm:pr-8"
            style={{clipPath: 'polygon(18px 0, 100% 0, 100% 100%, 0 100%)'}}
          >
            <div className="flex min-w-0 items-center gap-2 sm:gap-3">
              {step !== 'game-select' && (
                <button
                  type="button"
                  onClick={() => {
                    sa1Audio.play('back');
                    if (step === 'folder-select') onBackToGameSelect();
                    else onChangeFolder();
                  }}
                  aria-label="Indietro"
                  className="rounded border border-white/35 bg-black/45 px-2 py-1 text-xs font-bold tracking-wider text-white hover:bg-black/70 whitespace-nowrap shrink-0 sm:px-2.5"
                >
                  ←<span className="hidden sm:inline"> INDIETRO</span>
                </button>
              )}
              <h1 className="truncate whitespace-nowrap font-display text-sm font-extrabold tracking-[0.12em] text-white drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-2xl sm:tracking-[0.14em]">
                {headerTitle}
              </h1>
            </div>

            <div className="flex shrink-0 items-center gap-2 sm:gap-3">
              <span className="hidden font-mono text-xs font-semibold tracking-wider text-rose-100/90 sm:inline">
                {step === 'game-select' ? 'STEP 1/3' : step === 'folder-select' ? 'STEP 2/3' : 'STEP 3/3'}
              </span>
              <button
                type="button"
                onClick={onToggleSound}
                aria-label={soundMuted ? 'Attiva suoni menu' : 'Silenzia suoni menu'}
                className="flex min-h-[32px] items-center gap-1.5 rounded border border-white/30 bg-black/45 px-2.5 py-1 text-xs font-semibold text-white transition-colors hover:bg-black/70 whitespace-nowrap shrink-0 sm:min-h-[34px] sm:px-3"
              >
                {soundMuted ? <VolumeX className="h-3.5 w-3.5" /> : <Volume2 className="h-3.5 w-3.5" />}
                <span className="hidden sm:inline">{soundMuted ? 'Audio Off' : 'Audio'}</span>
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* ============================================================
          SONIC '06 VIBRANT COBALT-BLUE CHEVRON STAGE
         ============================================================ */}
      <main className="s06-blue-field relative flex flex-1 items-center border-y-2 border-[#030b22]">
        <div className="mx-auto grid w-full max-w-6xl grid-cols-1 items-center gap-10 px-6 py-8 lg:grid-cols-12 lg:px-10 lg:py-12">
          {/* Left Column (7 cols): Sequential Sonic '06 Stepped Selection Menu */}
          <section className="lg:col-span-7" aria-label={headerTitle}>
            <div className="mb-5 pl-1">
              <p className="font-display text-xl font-extrabold tracking-[0.14em] text-white drop-shadow-[0_2px_4px_rgba(0,0,0,0.65)] sm:text-2xl">
                {step === 'game-select'
                  ? 'SCEGLI GIOCO'
                  : step === 'folder-select'
                    ? 'CARTELLA EDGYIOS'
                    : 'EDGYIOS'}
              </p>
              <p className="mt-0.5 text-xs font-medium text-sky-100/85">
                {step === 'game-select' && 'Unico titolo supportato: EdgyiOS (Shadow The Hedgehog Recompiled)'}
                {step === 'folder-select' &&
                  'Rilevamento automatico ovunque sia installato: Feather, LiveContainer, TrollStore o App File'}
                {step === 'hub' && `Cartella collegata: ${directory.folderLabel}`}
              </p>
            </div>

            {/* Stepped Sonic '06 Menu Choices */}
            <nav className="space-y-2" aria-label="Opzioni menu">
              {stepOptions.map((item, idx) => {
                const isFocused = idx === focusedIndex;
                return (
                  <button
                    key={item.id}
                    type="button"
                    disabled={busyFolder && item.id === 'pick-folder'}
                    onMouseEnter={() => {
                      if (focusedIndex !== idx) {
                        setFocusedIndex(idx);
                        sa1Audio.play('move');
                      }
                    }}
                    onFocus={() => setFocusedIndex(idx)}
                    onClick={item.action}
                    className={`group relative flex min-h-[56px] w-full items-center gap-3.5 py-3 pl-5 pr-8 text-left transition-transform duration-150 ${
                      isFocused
                        ? 's06-menu-active translate-x-1 text-white'
                        : 'pl-14 text-white/90 hover:text-white'
                    }`}
                  >
                    {isFocused && <Sonic06Chevrons />}
                    <span className="font-display text-sm font-bold tracking-[0.12em] drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-base">
                      {item.label}
                    </span>
                  </button>
                );
              })}
            </nav>

            {/* Step 2 Feedback / Error */}
            {step === 'folder-select' && folderError && (
              <div
                role="alert"
                className="mt-4 flex items-center gap-2 rounded-lg border border-rose-400/50 bg-rose-950/70 px-4 py-2.5 text-xs text-rose-100"
              >
                <AlertTriangle className="h-4 w-4 shrink-0 text-rose-300" />
                <span>{folderError}</span>
              </div>
            )}

            {/* Step 2 Quick Hint */}
            {step === 'folder-select' && (
              <div className="mt-5 grid grid-cols-1 gap-2 text-xs text-sky-100/85 sm:grid-cols-3">
                <div className="flex items-center gap-2 rounded-lg border border-sky-300/20 bg-[#031032]/70 px-3 py-2">
                  <FolderOpen className="h-4 w-4 shrink-0 text-sky-300" />
                  <span>Feather: Su iPhone / EdgyiOS</span>
                </div>
                <div className="flex items-center gap-2 rounded-lg border border-sky-300/20 bg-[#031032]/70 px-3 py-2">
                  <HardDrive className="h-4 w-4 shrink-0 text-sky-300" />
                  <span>LiveContainer: ShadowRecomp</span>
                </div>
                <div className="flex items-center gap-2 rounded-lg border border-sky-300/20 bg-[#031032]/70 px-3 py-2">
                  <FileSearch className="h-4 w-4 shrink-0 text-sky-300" />
                  <span>Auto-rilevazione mods/</span>
                </div>
              </div>
            )}

            {/* Step 3: Single Clean Base Restore Action (NO multi-backup list, NO separate menu!) */}
            {step === 'hub' && (
              <div className="mt-7 border-t border-sky-200/25 pt-5">
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <div>
                    <p className="text-xs font-semibold text-sky-100">
                      Backup di ripristino unico {hasBaseBackup ? 'pronto' : 'attivo'}
                    </p>
                    <p className="mt-0.5 text-xs text-sky-200/75">
                      {baseBackupDate
                        ? `Salvato il ${new Date(baseBackupDate).toLocaleDateString('it-IT')} · Riporta EdgyiOS alla versione base senza mod né cheat.`
                        : 'Riporta EdgyiOS alla versione base pulita in un tocco.'}
                    </p>
                  </div>

                  <div className="flex items-center gap-2.5">
                    <button
                      type="button"
                      onClick={() => {
                        sa1Audio.play('move');
                        onChangeFolder();
                      }}
                      className="min-h-[42px] rounded-lg border border-sky-300/35 bg-[#031032]/85 px-3.5 py-2 text-xs font-semibold text-sky-100 hover:border-sky-300/70 hover:text-white whitespace-nowrap"
                    >
                      Cambia Cartella
                    </button>

                    <button
                      type="button"
                      onClick={() => {
                        sa1Audio.play('move');
                        setConfirmRestoreOpen(true);
                      }}
                      className="flex min-h-[42px] items-center gap-1.5 rounded-lg border border-rose-400/50 bg-rose-950/65 px-4 py-2 text-xs font-bold text-rose-100 hover:bg-rose-900/80 whitespace-nowrap"
                    >
                      <RotateCcw className="h-3.5 w-3.5" />
                      <span>Ripristina Versione Base</span>
                    </button>
                  </div>
                </div>

                {restoreToast && (
                  <div
                    role="status"
                    className="mt-3 flex items-center gap-2 rounded-lg border border-emerald-400/40 bg-emerald-950/60 px-3.5 py-2 text-xs text-emerald-100"
                  >
                    <CheckCircle2 className="h-4 w-4 shrink-0 text-emerald-300" />
                    <span>{restoreToast}</span>
                  </div>
                )}
              </div>
            )}
          </section>

          {/* Right Column (5 cols): Official EdgyiOS GitHub Emblem (ONLY EdgyiOS!) */}
          <aside className="flex flex-col items-center text-center lg:col-span-5" aria-label="Scheda gioco EdgyiOS">
            <div className="relative rounded-2xl border-2 border-slate-200/55 bg-[#030b20]/75 p-2.5 shadow-[0_18px_42px_rgba(0,0,0,0.55)]">
              <img
                src={logoSrc}
                alt="Icona ufficiale EdgyiOS da GitHub"
                referrerPolicy="no-referrer"
                onError={() => {
                  if (logoSrc !== COVER_IMAGES.edgyiosLogoGithub) {
                    setLogoSrc(COVER_IMAGES.edgyiosLogoGithub);
                  }
                }}
                className="h-44 w-44 rounded-xl object-cover sm:h-52 sm:w-52"
              />
            </div>

            <h2 className="mt-5 font-display text-2xl font-black tracking-[0.16em] text-white drop-shadow-[0_2px_6px_rgba(0,0,0,0.7)]">
              {edgyGame.title.toUpperCase()}
            </h2>
            <p className="mt-1 text-sm font-medium text-sky-100/90">{edgyGame.subtitle}</p>
            <p className="mt-2 font-mono text-xs text-sky-200/80">
              hiperema95-ctrl/edgyios · GameBanana ID {edgyGame.gameBananaId}
            </p>

            {step === 'game-select' && (
              <div className="mt-5 flex flex-wrap items-center justify-center gap-3">
                <button
                  type="button"
                  onClick={() => {
                    sa1Audio.play('confirm');
                    onSelectGame(edgyGame);
                  }}
                  className="s06-crimson-btn min-h-[46px] px-7 py-2.5 font-display text-xs font-extrabold tracking-[0.12em] text-white whitespace-nowrap"
                >
                  SELEZIONA EDGYIOS
                </button>
              </div>
            )}
          </aside>
        </div>
      </main>

      {/* ============================================================
          SONIC '06 BOTTOM DESCRIPTION STRIP & BRUSHED CHROME BEZEL
         ============================================================ */}
      <footer className="relative z-20 shrink-0 bg-[#020817]">
        <div className="mx-auto max-w-5xl px-4 pb-3 pt-3.5 sm:px-8">
          <div className="s06-desc-bar rounded px-4 py-2 text-center">
            <p className="text-xs font-medium tracking-wide text-white drop-shadow-[0_1px_2px_rgba(0,0,0,0.8)] sm:text-sm">
              {activeOption?.description}
            </p>
          </div>
        </div>

        <div className="relative flex items-end justify-between">
          <div
            className="s06-chrome-bar h-7 w-1/4 sm:h-9 sm:w-1/3"
            style={{clipPath: 'polygon(0 0, 82% 0, 100% 100%, 0 100%)'}}
          />

          <div className="flex items-center justify-end gap-4 px-4 pb-1.5 sm:px-8">
            <div className="flex items-center gap-4 rounded-full border border-slate-400/50 bg-[#050b19]/95 px-4 py-1 text-xs font-semibold text-slate-100 shadow-inner">
              <span className="inline-flex items-center gap-1.5">
                <span className="inline-flex h-4 w-4 items-center justify-center rounded-full border border-sky-400/70 bg-sky-950 text-[10px] font-bold text-sky-300">
                  A
                </span>
                Seleziona
              </span>
              {step !== 'game-select' && (
                <span className="inline-flex items-center gap-1.5 text-slate-300">
                  <span className="inline-flex h-4 w-4 items-center justify-center rounded-full border border-rose-400/70 bg-rose-950 text-[10px] font-bold text-rose-300">
                    B
                  </span>
                  Indietro
                </span>
              )}
            </div>
          </div>
        </div>
        <div className="s06-chrome-bar h-2.5 w-full sm:h-3.5" />
      </footer>

      {/* Confirm Single Base Restore Modal */}
      {confirmRestoreOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="restore-base-title"
            className="s06-panel w-full max-w-md rounded-xl p-6"
          >
            <h3 id="restore-base-title" className="font-display text-lg font-extrabold tracking-wide text-white">
              RIPRISTINA VERSIONE BASE
            </h3>
            <p className="mt-2.5 text-sm leading-relaxed text-sky-100/85">
              Vuoi riportare <strong>EdgyiOS</strong> alla versione originale pulita? Tutte le mod e i cheat attivi verranno rimossi dal profilo (potrai riscaricarli in qualsiasi momento).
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
                  setRestoreToast('EdgyiOS ripristinato alla versione base pulita.');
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
