import {Globe, Layers} from 'lucide-react';
import {getTranslations} from '../core/i18n';
import type {ActiveTab} from '../core/types';

interface MobileBottomNavProps {
  activeTab: ActiveTab;
  onSelectTab: (tab: ActiveTab) => void;
}

export function MobileBottomNav({activeTab, onSelectTab}: MobileBottomNavProps) {
  const t = getTranslations();
  const items: Array<{id: ActiveTab; label: string; icon: typeof Layers}> = [
    {id: 'mods', label: t.installedModsLabel, icon: Layers},
    {id: 'catalog', label: t.modCatalogLabel, icon: Globe},
  ];

  return (
    <nav
      aria-label="Mobile navigation"
      className="fixed bottom-0 left-0 right-0 z-40 border-t border-slate-300/30 bg-[#02091d]/95 backdrop-blur-md md:hidden"
    >
      <div className="grid h-14 grid-cols-2 items-center pb-safe">
        {items.map((item) => {
          const Icon = item.icon;
          const active = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectTab(item.id)}
              aria-current={active ? 'page' : undefined}
              className={`flex min-h-[44px] flex-col items-center justify-center gap-0.5 text-xs font-semibold transition-colors ${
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
