import {Volume2, VolumeX} from 'lucide-react';
import {useEffect, useState} from 'react';
import {COVER_IMAGES, SUPPORTED_GAMES} from '../core/games';
import {getTranslations} from '../core/i18n';
import {sa1Audio} from '../core/sa1Audio';
import type {AppFlowStep, GameProfile} from '../core/types';

interface Sonic06SequentialMenuProps {
  step: Extract<AppFlowStep, 'game-select' | 'hub'>;
  installedModsCount: number;
  enabledModsCount: number;
  soundMuted: boolean;
  onToggleSound: () => void;
  onSelectGame: (game: GameProfile) => void;
  onBackToGameSelect: () => void;
  onOpenInstalledMods: () => void;
  onOpenCatalog: () => void;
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
  subtitle?: string;
  action: () => void;
}

export function SA1GameSelect({
  step,
  installedModsCount,
  enabledModsCount,
  soundMuted,
  onToggleSound,
  onSelectGame,
  onBackToGameSelect,
  onOpenInstalledMods,
  onOpenCatalog,
}: Sonic06SequentialMenuProps) {
  const t = getTranslations();
  const edgyGame = SUPPORTED_GAMES[0];
  const [focusedIndex, setFocusedIndex] = useState(0);
  const [logoSrc, setLogoSrc] = useState<string>(COVER_IMAGES.edgyiosLogoLocal);

  useEffect(() => {
    setFocusedIndex(0);
  }, [step]);

  const headerTitle = step === 'game-select' ? t.gameSelectHeader : t.edgyMenuHeader;

  const stepOptions: MenuOption[] =
    step === 'game-select'
      ? [
          {
            id: 'edgyios',
            label: 'EDGYIOS',
            subtitle: 'Shadow The Hedgehog Recompiled · iOS',
            action: () => {
              sa1Audio.play('confirm');
              onSelectGame(edgyGame);
            },
          },
        ]
      : [
          {
            id: 'installed-mods',
            label: t.installedModsMenu,
            action: () => {
              sa1Audio.play('confirm');
              onOpenInstalledMods();
            },
          },
          {
            id: 'catalog',
            label: t.modCatalogMenu,
            action: () => {
              sa1Audio.play('confirm');
              onOpenCatalog();
            },
          },
        ];

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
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
        if (step === 'hub') {
          sa1Audio.play('back');
          onBackToGameSelect();
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [focusedIndex, step, stepOptions, onBackToGameSelect]);

  return (
    <div className="flex min-h-screen w-full flex-col overflow-x-hidden bg-[#020818] text-white select-none">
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
              {step === 'hub' && (
                <button
                  type="button"
                  onClick={() => {
                    sa1Audio.play('back');
                    onBackToGameSelect();
                  }}
                  aria-label={t.backHint}
                  className="rounded border border-white/35 bg-black/45 px-2 py-1 text-xs font-bold tracking-wider text-white hover:bg-black/70 whitespace-nowrap shrink-0 sm:px-2.5"
                >
                  ←<span className="hidden sm:inline"> {t.gamesBack}</span>
                </button>
              )}
              <h1 className="truncate whitespace-nowrap font-display text-sm font-extrabold tracking-[0.12em] text-white drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-2xl sm:tracking-[0.14em]">
                {headerTitle}
              </h1>
            </div>

            <div className="flex shrink-0 items-center gap-2 sm:gap-3">
              <button
                type="button"
                onClick={onToggleSound}
                aria-label={soundMuted ? t.audioOn : t.audioOff}
                className="flex min-h-[32px] items-center gap-1.5 rounded border border-white/30 bg-black/45 px-2.5 py-1 text-xs font-semibold text-white transition-colors hover:bg-black/70 whitespace-nowrap shrink-0 sm:min-h-[34px] sm:px-3"
              >
                {soundMuted ? <VolumeX className="h-3.5 w-3.5" /> : <Volume2 className="h-3.5 w-3.5" />}
                <span className="hidden sm:inline">{soundMuted ? t.audioOff : t.audioOn}</span>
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
          {/* Left Column: Sonic '06 Stepped Selection Menu */}
          <section className={step === 'game-select' ? 'mx-auto w-full max-w-2xl lg:col-span-12' : 'lg:col-span-7'} aria-label={headerTitle}>
            <div className="mb-5 pl-1">
              <p className="font-display text-xl font-extrabold tracking-[0.14em] text-white drop-shadow-[0_2px_4px_rgba(0,0,0,0.65)] sm:text-2xl">
                {step === 'game-select' ? t.chooseGame : 'EDGYIOS'}
              </p>
              {step === 'hub' && (
                <p className="mt-0.5 text-xs font-medium text-sky-100/85 tabular-nums">
                  {t.activeModsOf(enabledModsCount, installedModsCount)}
                </p>
              )}
            </div>

            <nav className="space-y-2.5" aria-label="Opzioni menu">
              {stepOptions.map((item, idx) => {
                const isFocused = idx === focusedIndex;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onMouseEnter={() => {
                      if (focusedIndex !== idx) {
                        setFocusedIndex(idx);
                        sa1Audio.play('move');
                      }
                    }}
                    onFocus={() => setFocusedIndex(idx)}
                    onClick={item.action}
                    className={`group relative flex min-h-[60px] w-full items-center gap-3.5 py-3.5 pl-5 pr-8 text-left transition-transform duration-150 ${
                      isFocused
                        ? 's06-menu-active translate-x-1 text-white'
                        : 'pl-14 text-white/90 hover:text-white'
                    }`}
                  >
                    {isFocused && <Sonic06Chevrons />}
                    {step === 'game-select' && (
                      <img
                        src={logoSrc}
                        alt="Icona ufficiale EdgyiOS"
                        referrerPolicy="no-referrer"
                        onError={() => {
                          if (logoSrc !== COVER_IMAGES.edgyiosLogoGithub) {
                            setLogoSrc(COVER_IMAGES.edgyiosLogoGithub);
                          }
                        }}
                        className="h-12 w-12 shrink-0 rounded-lg border border-slate-200/55 object-cover shadow-md"
                      />
                    )}
                    <div className="min-w-0">
                      <span className="block font-display text-sm font-bold tracking-[0.12em] drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-base">
                        {item.label}
                      </span>
                      {item.subtitle && (
                        <span className="mt-0.5 block text-xs font-medium text-sky-200/80">
                          {item.subtitle}
                        </span>
                      )}
                    </div>
                  </button>
                );
              })}
            </nav>
          </section>

          {/* Right Column (only shown in Hub after selecting EdgyiOS!) */}
          {step === 'hub' && (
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
            </aside>
          )}
        </div>
      </main>

      {/* ============================================================
          SONIC '06 BRUSHED CHROME FOOTER BEZEL (No bottom description box)
         ============================================================ */}
      <footer className="relative z-20 shrink-0 bg-[#020817] pt-2">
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
                {t.selectHint}
              </span>
              {step === 'hub' && (
                <span className="inline-flex items-center gap-1.5 text-slate-300">
                  <span className="inline-flex h-4 w-4 items-center justify-center rounded-full border border-rose-400/70 bg-rose-950 text-[10px] font-bold text-rose-300">
                    B
                  </span>
                  {t.backHint}
                </span>
              )}
            </div>
          </div>
        </div>
        <div className="s06-chrome-bar h-2.5 w-full sm:h-3.5" />
      </footer>
    </div>
  );
}
