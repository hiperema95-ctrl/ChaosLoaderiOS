import {Volume2, VolumeX} from 'lucide-react';
import {useEffect, useState} from 'react';
import {COVER_IMAGES, SUPPORTED_GAMES} from '../core/games';
import {sa1Audio} from '../core/sa1Audio';
import type {ActiveTab, GameProfile} from '../core/types';

interface SA1GameSelectProps {
  onSelectGame: (game: GameProfile, loadDemo?: boolean, initialTab?: ActiveTab) => void;
  soundMuted: boolean;
  onToggleSound: () => void;
}

interface Sonic06MenuItem {
  id: string;
  label: string;
  description: string;
  tab: ActiveTab;
  loadDemo?: boolean;
}

const MENU_ITEMS: Sonic06MenuItem[] = [
  {
    id: 'edgyios-mods',
    label: 'EDGYIOS MODS',
    description: 'EdgyiOS: Collega la cartella ShadowRecomp in LiveContainer e gestisci le mod installate.',
    tab: 'mods',
  },
  {
    id: 'catalog',
    label: 'CATALOGO GAMEBANANA',
    description: 'Catalogo GameBanana: Sfoglia tutte le mod ShadowRecomp (inclusa Reloaded 741459) e scaricale.',
    tab: 'catalog',
  },
  {
    id: 'codes',
    label: 'CODICI SHADOWRECOMP',
    description: 'Codici ShadowRecomp: Attiva patch native compatibili iOS arm64 senza file .dll Windows.',
    tab: 'codes',
  },
  {
    id: 'backups',
    label: 'BACKUP & RIPRISTINO',
    description: 'Backup & Ripristino: Ripristina i valori originali salvati automaticamente prima di ogni modifica.',
    tab: 'backups',
  },
  {
    id: 'demo',
    label: 'AMBIENTE DEMO',
    description: 'Ambiente Demo: Prova subito il mod manager con una configurazione EdgyiOS precaricata.',
    tab: 'mods',
    loadDemo: true,
  },
  {
    id: 'sideload',
    label: 'SIDELOAD & IPA iOS',
    description: 'Sideload iOS: Esporta il progetto SwiftUI e il workflow GitHub Actions per generare il file .ipa.',
    tab: 'sideload',
  },
];

function Sonic06Chevrons() {
  return (
    <svg
      width="34"
      height="20"
      viewBox="0 0 34 20"
      fill="none"
      aria-hidden="true"
      className="shrink-0"
    >
      <path d="M2 2L10 10L2 18H6.5L14.5 10L6.5 2H2Z" fill="#0ea5e9" fillOpacity="0.65" />
      <path d="M10.5 2L18.5 10L10.5 18H15L23 10L15 2H10.5Z" fill="#38bdf8" fillOpacity="0.88" />
      <path d="M19 2L27 10L19 18H23.5L31.5 10L23.5 2H19Z" fill="#7dd3fc" />
    </svg>
  );
}

export function SA1GameSelect({onSelectGame, soundMuted, onToggleSound}: SA1GameSelectProps) {
  const edgyGame = SUPPORTED_GAMES[0];
  const [focusedIndex, setFocusedIndex] = useState(0);
  const [logoSrc, setLogoSrc] = useState<string>(COVER_IMAGES.edgyiosLogoLocal);
  const activeItem = MENU_ITEMS[focusedIndex] ?? MENU_ITEMS[0];

  const activateItem = (item: Sonic06MenuItem) => {
    sa1Audio.play('confirm');
    onSelectGame(edgyGame, Boolean(item.loadDemo), item.tab);
  };

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'ArrowDown') {
        e.preventDefault();
        sa1Audio.play('move');
        setFocusedIndex((prev) => (prev + 1) % MENU_ITEMS.length);
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        sa1Audio.play('move');
        setFocusedIndex((prev) => (prev - 1 + MENU_ITEMS.length) % MENU_ITEMS.length);
      } else if (e.key === 'Enter') {
        const tag = (document.activeElement?.tagName || '').toLowerCase();
        if (tag !== 'button' && tag !== 'a') {
          e.preventDefault();
          activateItem(MENU_ITEMS[focusedIndex] ?? MENU_ITEMS[0]);
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [focusedIndex]);

  return (
    <div className="flex min-h-screen w-full flex-col overflow-x-hidden bg-[#020818] text-white select-none">
      {/* ============================================================
          SONIC '06 TOP BRUSHED CHROME BEZEL + METALLIC CRIMSON BAR
         ============================================================ */}
      <header className="relative z-20 w-full shrink-0">
        {/* Top brushed metallic silver bar */}
        <div className="s06-chrome-bar h-7 w-full sm:h-9" />

        {/* Stepped angled notch into metallic crimson title strip */}
        <div className="relative -mt-2 flex items-stretch bg-[#030916] pb-[2px] sm:-mt-3">
          {/* Left chrome bevel tail */}
          <div
            className="s06-chrome-bar hidden w-16 shrink-0 sm:block md:w-28"
            style={{clipPath: 'polygon(0 0, 100% 0, 74% 100%, 0 100%)'}}
          />

          {/* Metallic Crimson Scanline Bar */}
          <div
            className="s06-crimson-strip flex flex-1 items-center justify-between gap-4 border-t border-white/40 px-5 py-2 sm:-ml-6 sm:pl-10 sm:pr-8"
            style={{clipPath: 'polygon(18px 0, 100% 0, 100% 100%, 0 100%)'}}
          >
            <h1 className="font-display text-lg font-extrabold tracking-[0.14em] text-white drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-2xl">
              MAIN MENU
            </h1>

            <div className="flex items-center gap-3">
              <span className="hidden text-xs font-semibold tracking-wider text-rose-100/90 sm:inline">
                SONIC iOS MOD MANAGER
              </span>
              <button
                type="button"
                onClick={onToggleSound}
                aria-label={soundMuted ? 'Attiva suoni menu' : 'Silenzia suoni menu'}
                className="flex min-h-[34px] items-center gap-1.5 rounded border border-white/30 bg-black/45 px-3 py-1 text-xs font-semibold text-white transition-colors hover:bg-black/70 whitespace-nowrap shrink-0"
              >
                {soundMuted ? <VolumeX className="h-3.5 w-3.5" /> : <Volume2 className="h-3.5 w-3.5" />}
                <span>{soundMuted ? 'Audio Off' : 'Audio'}</span>
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* ============================================================
          SONIC '06 VIBRANT COBALT-BLUE CHEVRON MAIN STAGE
         ============================================================ */}
      <main className="s06-blue-field relative flex flex-1 items-center border-y-2 border-[#030b22]">
        <div className="mx-auto grid w-full max-w-6xl grid-cols-1 items-center gap-10 px-6 py-8 lg:grid-cols-12 lg:px-10 lg:py-12">
          {/* Left Column (7 cols): Authentic Sonic '06 Stepped Selection Menu */}
          <section className="lg:col-span-7" aria-label="Menu principale EdgyiOS">
            {/* Section Title matching "SINGLE PLAYER" in reference */}
            <div className="mb-5 pl-1">
              <p className="font-display text-xl font-extrabold tracking-[0.14em] text-white drop-shadow-[0_2px_4px_rgba(0,0,0,0.65)] sm:text-2xl">
                EDGYIOS
              </p>
              <p className="text-xs font-medium text-sky-100/85">
                Shadow The Hedgehog Recompiled · LiveContainer
              </p>
            </div>

            {/* Sonic '06 Menu List */}
            <nav className="space-y-1.5" aria-label="Azioni EdgyiOS">
              {MENU_ITEMS.map((item, idx) => {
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
                    onClick={() => activateItem(item)}
                    className={`group relative flex min-h-[52px] w-full items-center gap-3.5 py-2.5 pl-5 pr-8 text-left transition-transform duration-150 ${
                      isFocused
                        ? 's06-menu-active translate-x-1 text-white'
                        : 'pl-14 text-white/90 hover:text-white'
                    }`}
                  >
                    {isFocused && <Sonic06Chevrons />}
                    <span
                      className={`font-display text-sm font-bold tracking-[0.12em] drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-base ${
                        isFocused ? 'text-white' : 'text-white/95'
                      }`}
                    >
                      {item.label}
                    </span>
                  </button>
                );
              })}
            </nav>
          </section>

          {/* Right Column (5 cols): Official EdgyiOS GitHub Emblem & Info (ONLY EdgyiOS!) */}
          <aside
            className="flex flex-col items-center text-center lg:col-span-5"
            aria-label="Scheda gioco EdgyiOS"
          >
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
            <p className="mt-1 text-sm font-medium text-sky-100/90">
              {edgyGame.subtitle}
            </p>
            <p className="mt-2 font-mono text-xs text-sky-200/80">
              hiperema95-ctrl/edgyios · GameBanana ID {edgyGame.gameBananaId}
            </p>

            <div className="mt-5 flex flex-wrap items-center justify-center gap-3">
              <button
                type="button"
                onClick={() => activateItem(MENU_ITEMS[0])}
                className="s06-crimson-btn min-h-[46px] px-7 py-2.5 font-display text-xs font-extrabold tracking-[0.12em] text-white whitespace-nowrap"
              >
                APRI EDGYIOS
              </button>
              <a
                href={edgyGame.repoUrl}
                target="_blank"
                rel="noreferrer"
                className="s06-cobalt-btn inline-flex min-h-[46px] items-center px-5 py-2.5 font-display text-xs font-bold tracking-[0.1em] text-white whitespace-nowrap"
              >
                GITHUB EDGYIOS
              </a>
            </div>
          </aside>
        </div>
      </main>

      {/* ============================================================
          SONIC '06 BOTTOM DESCRIPTION STRIP & BRUSHED CHROME BEZEL
         ============================================================ */}
      <footer className="relative z-20 shrink-0 bg-[#020817]">
        {/* Centered Royal-Blue Glass Description Bar (exact reference match) */}
        <div className="mx-auto max-w-5xl px-4 pb-3 pt-3.5 sm:px-8">
          <div className="s06-desc-bar rounded px-4 py-2 text-center">
            <p className="text-xs font-medium tracking-wide text-white drop-shadow-[0_1px_2px_rgba(0,0,0,0.8)] sm:text-sm">
              {activeItem.description}
            </p>
          </div>
        </div>

        {/* Bottom Brushed Silver-Chrome Bezel with Dark Console Prompt Pill */}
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
              <span className="inline-flex items-center gap-1.5 text-slate-300">
                <span className="inline-flex h-4 w-4 items-center justify-center rounded-full border border-rose-400/70 bg-rose-950 text-[10px] font-bold text-rose-300">
                  ↑↓
                </span>
                Naviga
              </span>
            </div>
          </div>
        </div>
        <div className="s06-chrome-bar h-2.5 w-full sm:h-3.5" />
      </footer>
    </div>
  );
}
