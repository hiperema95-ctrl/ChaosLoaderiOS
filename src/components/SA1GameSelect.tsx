import {Globe, Volume2, VolumeX} from 'lucide-react';
import {useEffect, useState} from 'react';
import {SUPPORTED_GAMES} from '../core/games';
import {getTranslations} from '../core/i18n';
import {sa1Audio} from '../core/sa1Audio';
import type {GameProfile} from '../core/types';

interface SA1GameSelectProps {
  soundMuted: boolean;
  onToggleSound: () => void;
  onOpenLanguage: () => void;
  onSelectGame: (game: GameProfile) => void;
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

export function SA1GameSelect({
  soundMuted,
  onToggleSound,
  onOpenLanguage,
  onSelectGame,
}: SA1GameSelectProps) {
  const t = getTranslations();
  const [selectedIndex, setSelectedIndex] = useState(0);
  const [fallbackLogos, setFallbackLogos] = useState<Record<string, boolean>>({});

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'ArrowDown') {
        e.preventDefault();
        sa1Audio.play('move');
        setSelectedIndex((prev) => (prev + 1) % SUPPORTED_GAMES.length);
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        sa1Audio.play('move');
        setSelectedIndex((prev) => (prev - 1 + SUPPORTED_GAMES.length) % SUPPORTED_GAMES.length);
      } else if (e.key === 'Enter') {
        const tag = (document.activeElement?.tagName || '').toLowerCase();
        if (tag !== 'button' && tag !== 'a') {
          e.preventDefault();
          sa1Audio.play('confirm');
          onSelectGame(SUPPORTED_GAMES[selectedIndex] ?? SUPPORTED_GAMES[0]);
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [selectedIndex, onSelectGame]);

  return (
    <div className="flex min-h-screen w-full flex-col overflow-x-hidden bg-[#020818] text-white select-none">
      {/* SONIC '06 TOP BRUSHED CHROME BEZEL + METALLIC CRIMSON BAR */}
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
            <h1 className="truncate whitespace-nowrap font-display text-sm font-extrabold tracking-[0.12em] text-white drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-2xl sm:tracking-[0.14em]">
              {t.gameSelectHeader}
            </h1>

            <div className="flex shrink-0 items-center gap-2">
              <button
                type="button"
                onClick={() => {
                  sa1Audio.play('move');
                  onOpenLanguage();
                }}
                aria-label={t.languageTitle}
                className="flex min-h-[32px] items-center gap-1.5 rounded border border-white/30 bg-black/45 px-2.5 py-1 text-xs font-semibold text-white transition-colors hover:bg-black/70 whitespace-nowrap shrink-0 sm:min-h-[34px] sm:px-3"
              >
                <Globe className="h-3.5 w-3.5" />
                <span className="hidden sm:inline">{t.languageTitle}</span>
              </button>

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

      {/* SONIC '06 VIBRANT COBALT-BLUE CHEVRON STAGE */}
      <main className="s06-blue-field relative flex flex-1 items-center border-y-2 border-[#030b22]">
        <div className="mx-auto w-full max-w-2xl px-6 py-8 lg:px-10 lg:py-12">
          <section aria-label={t.gameSelectHeader}>
            <div className="mb-5 pl-1">
              <p className="font-display text-xl font-extrabold tracking-[0.14em] text-white drop-shadow-[0_2px_4px_rgba(0,0,0,0.65)] sm:text-2xl">
                {t.chooseGame}
              </p>
            </div>

            <nav className="space-y-3" aria-label="Opzioni menu">
              {SUPPORTED_GAMES.map((game, idx) => {
                const isSelected = idx === selectedIndex;
                const imgSrc = fallbackLogos[game.id] ? game.coverImageFallback : game.coverImage;
                return (
                  <button
                    key={game.id}
                    type="button"
                    data-testid={`game-select-${game.id}`}
                    onMouseEnter={() => {
                      if (selectedIndex !== idx) {
                        setSelectedIndex(idx);
                      }
                    }}
                    onFocus={() => setSelectedIndex(idx)}
                    onClick={() => {
                      sa1Audio.play('confirm');
                      onSelectGame(game);
                    }}
                    className={`group relative flex min-h-[68px] w-full items-center gap-3.5 py-3.5 pl-5 pr-8 text-left text-white transition-all duration-150 ${
                      isSelected
                        ? 's06-menu-active translate-x-1'
                        : 'rounded-lg border border-sky-300/25 bg-[#030e2c]/80 hover:border-sky-300/60 hover:bg-[#051845]/90'
                    }`}
                  >
                    <Sonic06Chevrons />
                    <img
                      src={imgSrc}
                      alt={`Icona ufficiale ${game.title}`}
                      referrerPolicy="no-referrer"
                      onError={() => {
                        if (!fallbackLogos[game.id]) {
                          setFallbackLogos((prev) => ({...prev, [game.id]: true}));
                        }
                      }}
                      className="h-12 w-12 shrink-0 rounded-lg border border-slate-200/55 object-cover shadow-md"
                    />
                    <div className="min-w-0">
                      <span className="block font-display text-sm font-bold tracking-[0.12em] drop-shadow-[0_2px_3px_rgba(0,0,0,0.75)] sm:text-base">
                        {game.title.toUpperCase()}
                      </span>
                      <span className="mt-0.5 block text-xs font-medium text-sky-200/80">
                        {game.subtitle}
                      </span>
                    </div>
                  </button>
                );
              })}
            </nav>
          </section>
        </div>
      </main>

      {/* SONIC '06 BRUSHED CHROME FOOTER BEZEL */}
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
            </div>
          </div>
        </div>
        <div className="s06-chrome-bar h-2.5 w-full sm:h-3.5" />
      </footer>
    </div>
  );
}
