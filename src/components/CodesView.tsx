import {Check, Cpu} from 'lucide-react';
import {useMemo, useState} from 'react';
import type {ShadowRecompCode} from '../core/types';

interface CodesViewProps {
  codes: ShadowRecompCode[];
  isConnected: boolean;
  onToggleCode: (id: string) => void;
}

const CODE_CATEGORIES = ['Tutti', 'Grafica', 'Gameplay', 'Audio', 'Qualità della vita'] as const;

export function CodesView({codes, isConnected, onToggleCode}: CodesViewProps) {
  const [category, setCategory] = useState<(typeof CODE_CATEGORIES)[number]>('Tutti');

  const filtered = useMemo(() => {
    if (category === 'Tutti') return codes;
    return codes.filter((c) => c.category === category);
  }, [codes, category]);

  const activeCount = codes.filter((c) => c.enabled).length;

  return (
    <div className="space-y-5">
      <section className="sa1-panel rounded-xl p-5 sm:p-6">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div className="max-w-2xl">
            <h2 className="font-display text-2xl font-extrabold italic tracking-wide text-white">
              Codici Integrati ShadowRecomp (Compatibili iOS arm64)
            </h2>
            <p className="mt-1.5 text-sm leading-relaxed text-sky-100/85">
              Poiché iOS in esecuzione nativa Zero-JIT non può caricare librerie Windows <span className="font-mono">.dll</span>, ShadowRecomp ed EdgyiOS includono queste patch direttamente nel binario e le attivano tramite <span className="font-mono text-amber-200">Default.json → EnabledCodes</span>.
            </p>
          </div>

          <div className="flex items-center gap-2 text-sm font-semibold text-amber-300 tabular-nums shrink-0">
            <Cpu className="h-4 w-4" />
            <span>{activeCount} / {codes.length} codici attivi</span>
          </div>
        </div>

        <div className="mt-4 flex flex-wrap items-center gap-1.5">
          {CODE_CATEGORIES.map((cat) => (
            <button
              key={cat}
              type="button"
              onClick={() => setCategory(cat)}
              className={`min-h-[36px] rounded-md px-3 text-xs font-semibold transition-colors whitespace-nowrap ${
                category === cat
                  ? 'bg-amber-400 text-slate-950'
                  : 'text-sky-200/80 hover:bg-sky-900/50 hover:text-white'
              }`}
            >
              {cat}
            </button>
          ))}
        </div>
      </section>

      <div className="sa1-panel overflow-hidden rounded-xl" data-testid="codes-list">
        <ul className="divide-y divide-sky-400/15">
          {filtered.map((code) => (
            <li
              key={code.id}
              className={`flex items-start justify-between gap-4 px-5 py-4 transition-colors ${
                code.enabled ? 'bg-[#0C275C]/45' : ''
              }`}
            >
              <div className="min-w-0">
                <div className="flex flex-wrap items-baseline gap-x-2.5 gap-y-0.5">
                  <h3 className="text-base font-bold text-white">{code.name}</h3>
                  <span className="text-xs text-sky-200/75">
                    {code.category} · {code.author}
                  </span>
                </div>
                <p className="mt-1 text-sm text-sky-100/80">{code.description}</p>
                <p className="mt-1.5 font-mono text-xs text-sky-300/75">ID: {code.id}</p>
              </div>

              <button
                type="button"
                role="switch"
                aria-checked={code.enabled}
                aria-label={`${code.enabled ? 'Disattiva' : 'Attiva'} codice ${code.name}`}
                disabled={!isConnected}
                onClick={() => onToggleCode(code.id)}
                className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-lg border transition-colors disabled:cursor-not-allowed disabled:opacity-40 ${
                  code.enabled
                    ? 'border-amber-300 bg-amber-400 text-slate-950'
                    : 'border-sky-400/40 bg-[#07183A] text-transparent hover:border-sky-300'
                }`}
              >
                <Check className="h-5 w-5 stroke-[3]" />
              </button>
            </li>
          ))}
        </ul>
      </div>
    </div>
  );
}
