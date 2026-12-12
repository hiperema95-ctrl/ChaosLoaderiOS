import {Save} from 'lucide-react';
import {getTranslations} from '../core/i18n';
import type {ActiveTab, GameProfile} from '../core/types';

interface SA1TopBarProps {
  activeGame: GameProfile;
  activeTab: ActiveTab;
  onSelectTab: (tab: ActiveTab) => void;
  onReturnToHub: () => void;
  onSave: () => void;
  hasUnsavedChanges: boolean;
  isConnected: boolean;
}

export function SA1TopBar({
  activeGame,
  activeTab,
  onSelectTab,
  onReturnToHub,
  onSave,
  hasUnsavedChanges,
  isConnected,
}: SA1TopBarProps) {
  const t = getTranslations();
  const navItems: Array<{id: ActiveTab; label: string}> = [
    {id: 'mods', label: t.installedModsMenu},
    {id: 'catalog', label: t.modCatalogMenu},
  ];

  return (
    <header className="sticky top-0 z-30 shadow-[0_6px_22px_rgba(0,0,0,0.55)]">
      {/* Thin Sonic '06 Brushed Silver-Chrome Top Trim */}
      <div className="s06-chrome-bar h-2 w-full" />

      {/* Sonic '06 Metallic Crimson Top Bar */}
      <div className="s06-crimson-strip border-b border-slate-300/35">
        <div className="mx-auto flex h-13 max-w-7xl items-center justify-between gap-3 px-4 sm:h-15 sm:px-6 md:gap-8">
          {/* Zone 1: Active Game Brand Mark */}
          <button
            type="button"
            onClick={onReturnToHub}
            className="flex items-center gap-2.5 font-display text-sm font-extrabold tracking-[0.14em] text-white drop-shadow-[0_2px_3px_rgba(0,0,0,0.7)] transition-colors hover:text-sky-200 whitespace-nowrap shrink-0 sm:text-base"
            title={activeGame.title}
          >
            <img
              src={activeGame.coverImage}
              alt={activeGame.title}
              className="h-7 w-7 rounded-md border border-slate-200/60 object-cover shadow"
            />
            <span>{activeGame.title.toUpperCase()}</span>
          </button>

          {/* Zone 2: Strictly 2 main workspace sections */}
          <nav className="hidden h-full items-center gap-8 md:flex" aria-label={`Navigazione ${activeGame.title}`}>
            {navItems.map((item) => {
              const active = activeTab === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => onSelectTab(item.id)}
                  aria-current={active ? 'page' : undefined}
                  className={`relative flex h-full items-center px-2 font-display text-xs font-bold tracking-[0.1em] transition-colors whitespace-nowrap shrink-0 ${
                    active ? 'text-white' : 'text-rose-100/80 hover:text-white'
                  }`}
                >
                  {item.label}
                  {active && (
                    <span
                      aria-hidden="true"
                      className="absolute inset-x-0 bottom-0 h-[3px] bg-sky-300 shadow-[0_0_8px_rgba(56,189,248,0.85)]"
                    />
                  )}
                </button>
              );
            })}
          </nav>

          {/* Zone 3: Single Primary Action */}
          <div className="flex items-center shrink-0">
            <button
              type="button"
              onClick={onSave}
              disabled={!isConnected}
              className={`flex min-h-[38px] items-center gap-2 px-4 py-1.5 font-display text-xs font-extrabold tracking-[0.08em] whitespace-nowrap shrink-0 disabled:cursor-not-allowed disabled:opacity-45 sm:px-5 ${
                hasUnsavedChanges
                  ? 's06-cobalt-btn ring-1 ring-sky-300/80'
                  : 'rounded border border-white/35 bg-black/45 text-white hover:bg-black/65'
              }`}
            >
              <Save className="h-3.5 w-3.5 shrink-0" />
              <span>{hasUnsavedChanges ? t.saveDirty : t.save}</span>
            </button>
          </div>
        </div>
      </div>
    </header>
  );
}
