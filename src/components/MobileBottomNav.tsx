import {Globe, History, Layers, SlidersHorizontal, Smartphone} from 'lucide-react';
import type {ActiveTab} from '../core/types';

interface MobileBottomNavProps {
  activeTab: ActiveTab;
  onSelectTab: (tab: ActiveTab) => void;
}

const ITEMS: Array<{id: ActiveTab; label: string; icon: typeof Layers}> = [
  {id: 'mods', label: 'Mod', icon: Layers},
  {id: 'catalog', label: 'Catalogo', icon: Globe},
  {id: 'codes', label: 'Codici', icon: SlidersHorizontal},
  {id: 'backups', label: 'Backup', icon: History},
  {id: 'sideload', label: 'IPA iOS', icon: Smartphone},
];

export function MobileBottomNav({activeTab, onSelectTab}: MobileBottomNavProps) {
  return (
    <nav
      aria-label="Navigazione mobile"
      className="fixed bottom-0 left-0 right-0 z-40 border-t border-slate-300/30 bg-[#02091d]/95 backdrop-blur-md md:hidden"
    >
      <div className="grid h-14 grid-cols-5 items-center pb-safe">
        {ITEMS.map((item) => {
          const Icon = item.icon;
          const active = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectTab(item.id)}
              aria-current={active ? 'page' : undefined}
              className={`flex min-h-[44px] flex-col items-center justify-center gap-0.5 text-[11px] font-semibold transition-colors ${
                active ? 'text-sky-300' : 'text-slate-300/75 hover:text-white'
              }`}
            >
              <Icon className="h-5 w-5" />
              <span className="truncate">{item.label}</span>
            </button>
          );
        })}
      </div>
    </nav>
  );
}
