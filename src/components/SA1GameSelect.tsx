import {ChevronRight, FolderCheck, ShieldCheck, Volume2, VolumeX} from 'lucide-react';
import {useState} from 'react';
import {COVER_IMAGES, SUPPORTED_GAMES} from '../core/games';
import {sa1Audio} from '../core/sa1Audio';
import type {GameProfile} from '../core/types';

interface SA1GameSelectProps {
  onSelectGame: (game: GameProfile, loadDemo?: boolean) => void;
  soundMuted: boolean;
  onToggleSound: () => void;
}

export function SA1GameSelect({onSelectGame, soundMuted, onToggleSound}: SA1GameSelectProps) {
  const [focusedIndex, setFocusedIndex] = useState(0);
  const focusedGame = SUPPORTED_GAMES[focusedIndex] ?? SUPPORTED_GAMES[0];

  const handleCardSelect = (index: number) => {
    setFocusedIndex(index);
    sa1Audio.play('move');
  };

  const handleConfirm = (loadDemo = false) => {
    if (focusedGame.status !== 'active') {
      sa1Audio.play('error');
      return;
    }
    sa1Audio.play('confirm');
    onSelectGame(focusedGame, loadDemo);
  };

  return (
    <div className="relative min-h-screen w-full overflow-x-hidden bg-[#06142E] text-slate-100">
      {/* Authentic SA1 Aquatic Cobalt Backdrop */}
      <div className="pointer-events-none fixed inset-0 z-0">
        <img
          src={COVER_IMAGES.sa1Backdrop}
          alt=""
          aria-hidden="true"
          referrerPolicy="no-referrer"
          className="h-full w-full object-cover opacity-35"
        />
        <div className="absolute inset-0 bg-gradient-to-b from-[#05122B]/80 via-[#071A40]/85 to-[#040E24]/95" />
        <div className="sa1-grid-bg absolute inset-0" />
      </div>

      {/* Minimal Title Header */}
      <header className="relative z-10 mx-auto flex max-w-7xl items-center justify-between gap-6 px-6 py-5">
        <div className="flex items-center gap-3">
          <img
            src={COVER_IMAGES.appIcon}
            alt="Logo Sonic iOS Mod Manager"
            referrerPolicy="no-referrer"
            className="h-10 w-10 rounded-lg object-cover ring-1 ring-amber-300/60"
          />
          <span className="font-display text-2xl font-extrabold italic tracking-wide text-white whitespace-nowrap">
            Sonic iOS Mod Manager
          </span>
        </div>

        <button
          type="button"
          onClick={onToggleSound}
          aria-label={soundMuted ? 'Attiva effetti sonori menu' : 'Disattiva effetti sonori menu'}
          className="flex min-h-[44px] items-center gap-2 rounded-lg border border-sky-400/30 bg-[#0B2352]/80 px-4 py-2 text-sm font-medium text-sky-100 transition-colors hover:border-amber-300/60 hover:text-amber-200 whitespace-nowrap shrink-0"
        >
          {soundMuted ? <VolumeX className="h-4 w-4" /> : <Volume2 className="h-4 w-4" />}
          <span>{soundMuted ? 'Audio spento' : 'Audio SA1 attivo'}</span>
        </button>
      </header>

      {/* Main SA1 Dynamic Selection Stage */}
      <main className="relative z-10 mx-auto max-w-7xl px-6 pb-16 pt-4 md:pt-8">
        <div className="grid grid-cols-1 items-stretch gap-8 lg:grid-cols-12">
          {/* Left Column: SA1 Angled Menu Wheel */}
          <section className="flex flex-col justify-between lg:col-span-5" aria-label="Selezione gioco iOS">
            <div>
              <p className="text-sm font-medium text-amber-300">
                Selezione Titolo · LiveContainer &amp; SA Mod Manager
              </p>
              <h1 className="mt-2 font-display text-5xl font-extrabold italic leading-[0.98] tracking-tight text-white [text-wrap:balance] sm:text-6xl">
                Scegli il porting Sonic da moddare su iOS
              </h1>
              <p className="mt-4 max-w-xl text-base leading-relaxed text-sky-100/85">
                Rileva la cartella del gioco, scarica le mod compatibili da GameBanana, crea backup automatici prima di ogni scrittura e prepara i profili per LiveContainer.
              </p>

              {/* Dynamic SA1 Menu Buttons */}
              <div className="mt-8 space-y-3" role="listbox" aria-label="Giochi supportati">
                {SUPPORTED_GAMES.map((game, index) => {
                  const isSelected = index === focusedIndex;
                  const isActive = game.status === 'active';
                  return (
                    <button
                      key={game.id}
                      type="button"
                      role="option"
                      aria-selected={isSelected}
                      onClick={() => handleCardSelect(index)}
                      className={`group relative flex min-h-[72px] w-full items-center justify-between gap-4 px-6 py-4 text-left transition-transform duration-150 ${
                        isSelected
                          ? 'translate-x-2 text-white'
                          : 'text-sky-100/80 hover:translate-x-1 hover:text-white'
                      }`}
                      style={{
                        clipPath: 'polygon(14px 0, 100% 0, calc(100% - 14px) 100%, 0 100%)',
                        background: isSelected
                          ? 'linear-gradient(90deg, rgba(225,29,72,0.92) 0%, rgba(16,66,158,0.96) 58%, rgba(10,36,92,0.96) 100%)'
                          : 'linear-gradient(90deg, rgba(14,44,104,0.88) 0%, rgba(9,27,68,0.92) 100%)',
                        boxShadow: isSelected
                          ? 'inset 0 1px 0 rgba(254,240,138,0.7), inset 0 -2px 0 rgba(250,204,21,0.85)'
                          : 'inset 0 1px 0 rgba(147,197,253,0.28)',
                      }}
                    >
                      <div className="min-w-0">
                        <div className="flex items-baseline gap-3">
                          <span className="font-display text-2xl font-extrabold italic tracking-wide">
                            {game.title}
                          </span>
                          <span className="text-xs font-medium text-sky-200/85">
                            {isActive ? 'Attivo ora' : 'Prossimo aggiornamento'}
                          </span>
                        </div>
                        <p className="mt-0.5 truncate text-xs text-sky-100/75">
                          {game.subtitle} · {game.engine}
                        </p>
                      </div>
                      <ChevronRight
                        className={`h-5 w-5 shrink-0 transition-transform ${
                          isSelected ? 'translate-x-1 text-amber-300' : 'text-sky-300/60'
                        }`}
                      />
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="mt-8 grid grid-cols-2 gap-4 border-t border-sky-400/20 pt-6 text-sm text-sky-200/85">
              <div className="flex items-start gap-2.5">
                <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-amber-300" />
                <span>Backup automatico prima di ogni sovrascrittura</span>
              </div>
              <div className="flex items-start gap-2.5">
                <FolderCheck className="mt-0.5 h-4 w-4 shrink-0 text-amber-300" />
                <span>Nessun avvio diretto: sicuro per LiveContainer</span>
              </div>
            </div>
          </section>

          {/* Right Column: Spotlight Detail Panel */}
          <section
            key={focusedGame.id}
            className="sa1-panel sa1-spotlight-enter flex flex-col overflow-hidden rounded-xl border-t-2 border-t-sky-300/60 lg:col-span-7"
            aria-label="Dettagli titolo selezionato"
          >
            <div className="relative h-64 w-full shrink-0 overflow-hidden bg-[#040D22] sm:h-72">
              <img
                src={focusedGame.coverImage}
                alt={`Copertina ${focusedGame.title}`}
                referrerPolicy="no-referrer"
                className="h-full w-full object-cover"
              />
              <div className="absolute inset-0 bg-gradient-to-t from-[#081C44] via-[#081C44]/40 to-transparent" />
              <div className="absolute bottom-5 left-6 right-6">
                <p className="text-xs font-medium text-amber-300">
                  {focusedGame.engine}
                </p>
                <h2 className="mt-1 font-display text-4xl font-extrabold italic tracking-wide text-white sm:text-5xl">
                  {focusedGame.title}
                </h2>
                <p className="mt-1 text-sm text-sky-100/90">{focusedGame.subtitle}</p>
              </div>
            </div>

            <div className="flex flex-1 flex-col justify-between p-6 sm:p-8">
              <div className="space-y-5">
                <div>
                  <h3 className="text-xs font-semibold text-sky-300">Percorso LiveContainer atteso</h3>
                  <p className="mt-1.5 break-all font-mono text-xs text-sky-100/90">
                    {focusedGame.liveContainerHint}
                  </p>
                </div>

                <div className="grid grid-cols-1 gap-4 border-t border-sky-400/20 pt-5 sm:grid-cols-2">
                  <div>
                    <h3 className="text-xs font-semibold text-sky-300">File identificativi riconosciuti</h3>
                    <p className="mt-1.5 font-mono text-xs leading-relaxed text-sky-100/85">
                      {focusedGame.sentinelFiles.slice(0, 4).join(' · ')}
                    </p>
                  </div>
                  <div>
                    <h3 className="text-xs font-semibold text-sky-300">Integrazione Mod</h3>
                    <p className="mt-1.5 text-sm text-sky-100/90">
                      GameBanana ID <span className="font-mono tabular-nums text-amber-300">{focusedGame.gameBananaId}</span> · Formato <span className="font-mono">mod.ini</span> + <span className="font-mono">Default.json</span>
                    </p>
                  </div>
                </div>
              </div>

              <div className="mt-8 flex flex-wrap items-center gap-3 border-t border-sky-400/20 pt-6">
                {focusedGame.status === 'active' ? (
                  <>
                    <button
                      type="button"
                      onClick={() => handleConfirm(false)}
                      className="sa1-gold-btn min-h-[48px] px-7 py-3 font-display text-lg font-extrabold italic tracking-wide whitespace-nowrap shrink-0"
                    >
                      Gestisci EdgyiOS
                    </button>
                    <button
                      type="button"
                      onClick={() => handleConfirm(true)}
                      className="sa1-bevel-btn min-h-[48px] px-6 py-3 font-display text-base font-bold italic tracking-wide text-white whitespace-nowrap shrink-0"
                    >
                      Prova con Ambiente Demo
                    </button>
                  </>
                ) : (
                  <p className="text-sm text-sky-200/80">
                    Questo titolo sarà attivato nei prossimi aggiornamenti del Mod Manager. Seleziona <strong>EdgyiOS</strong> per iniziare subito.
                  </p>
                )}
              </div>
            </div>
          </section>
        </div>
      </main>
    </div>
  );
}
