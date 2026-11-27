import {Save} from 'lucide-react';
import type {ActiveTab} from '../core/types';

interface SA1TopBarProps {
  activeTab: ActiveTab;
  onSelectTab: (tab: ActiveTab) => void;
  onReturnToGameSelect: () => void;
  onSave: () => void;
  hasUnsavedChanges: boolean;
  isConnected: boolean;
}

const NAV_ITEMS: Array<{id: ActiveTab; label: string}> = [
  {id: 'mods', label: 'Mod'},
  {id: 'catalog', label: 'Catalogo'},
  {id: 'codes', label: 'Codici'},
  {id: 'backups', label: 'Backup'},
  {id: 'sideload', label: 'Sideload iOS'},
];

export function SA1TopBar({
  activeTab,
  onSelectTab,
  onReturnToGameSelect,
  onSave,
  hasUnsavedChanges,
  isConnected,
}: SA1TopBarProps) {
  return (
    <header className="sticky top-0 z-30 border-b border-sky-400/25 bg-[#061638]/92 backdrop-blur-md">
      <div className="mx-auto flex h-14 max-w-7xl items-center justify-between gap-3 px-4 sm:h-16 sm:px-6 md:gap-8">
        {/* Zone 1: Single-line Brand Wordmark */}
        <button
          type="button"
          onClick={onReturnToGameSelect}
          className="font-display text-lg font-extrabold italic tracking-wide text-white transition-colors hover:text-amber-300 whitespace-nowrap shrink-0 sm:text-2xl"
          title="Torna alla selezione gioco"
        >
          Sonic iOS Mod Manager
        </button>

        {/* Zone 2: 5 concise single-line text nav links (desktop/tablet) */}
        <nav className="hidden h-full items-center gap-6 md:flex" aria-label="Navigazione principale">
          {NAV_ITEMS.map((item) => {
            const active = activeTab === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => onSelectTab(item.id)}
                aria-current={active ? 'page' : undefined}
                className={`relative flex h-full items-center px-1 text-sm font-semibold transition-colors whitespace-nowrap shrink-0 ${
                  active ? 'text-amber-300' : 'text-sky-100/80 hover:text-white'
                }`}
              >
                {item.label}
                {active && (
                  <span
                    aria-hidden="true"
                    className="absolute inset-x-0 bottom-0 h-[3px] bg-amber-400"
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
            className={`flex min-h-[40px] items-center gap-2 px-4 py-2 font-display text-sm font-extrabold italic tracking-wide whitespace-nowrap shrink-0 disabled:cursor-not-allowed disabled:opacity-45 sm:px-5 sm:text-base ${
              hasUnsavedChanges ? 'sa1-gold-btn' : 'sa1-bevel-btn text-white'
            }`}
          >
            <Save className="h-4 w-4 shrink-0" />
            <span>{hasUnsavedChanges ? 'Salva Modifiche*' : 'Salva Modifiche'}</span>
          </button>
        </div>
      </div>
    </header>
  );
}
