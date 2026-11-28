import {Check, ChevronLeft, ChevronRight, Globe, Info, X} from 'lucide-react';
import {useEffect, useRef, useState} from 'react';
import {
  getAppLanguage,
  getTranslations,
  LANGUAGE_OPTIONS,
  type LanguagePreference,
  type SupportedLang,
} from '../core/i18n';
import {sa1Audio} from '../core/sa1Audio';

interface LanguageCreditsModalProps {
  open: boolean;
  preference: LanguagePreference;
  onSelectPreference: (pref: LanguagePreference) => void;
  onClose: () => void;
}

export function LanguageCreditsModal({
  open,
  preference,
  onSelectPreference,
  onClose,
}: LanguageCreditsModalProps) {
  const [view, setView] = useState<'language' | 'credits'>('language');
  const scrollRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    if (scrollRef.current) {
      scrollRef.current.scrollTop = 0;
    }
  }, [view, open]);

  if (!open) return null;

  const activeLang: SupportedLang = getAppLanguage();
  const t = getTranslations(activeLang);

  const handleClose = () => {
    setView('language');
    onClose();
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm"
      role="dialog"
      aria-modal="true"
      aria-label={view === 'language' ? t.languageTitle : t.creditsTitle}
      onClick={handleClose}
    >
      <div
        className="s06-panel relative flex max-h-[88vh] w-full max-w-lg flex-col overflow-hidden rounded-2xl border border-sky-300/40 bg-[#030d27] shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="s06-crimson-strip flex shrink-0 items-center justify-between gap-3 border-b border-white/25 px-5 py-3.5">
          <div className="flex items-center gap-2">
            {view === 'credits' ? (
              <button
                type="button"
                onClick={() => {
                  sa1Audio.play('back');
                  setView('language');
                }}
                aria-label={t.backHint}
                className="flex h-8 w-8 items-center justify-center rounded-md border border-white/30 bg-black/35 text-white hover:bg-black/60"
              >
                <ChevronLeft className="h-4 w-4" />
              </button>
            ) : (
              <Globe className="h-4 w-4 text-sky-200" />
            )}
            <h2 className="font-display text-sm font-extrabold tracking-[0.12em] text-white sm:text-base">
              {view === 'language' ? t.languageTitle.toUpperCase() : t.creditsTitle.toUpperCase()}
            </h2>
          </div>

          <button
            type="button"
            onClick={handleClose}
            aria-label={t.close}
            className="flex h-8 w-8 items-center justify-center rounded-md border border-white/30 bg-black/35 text-white hover:bg-black/60"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div ref={scrollRef} className="flex-1 space-y-4 overflow-y-auto p-5">
          {view === 'language' ? (
            <div className="space-y-2">
              <button
                type="button"
                onClick={() => {
                  sa1Audio.play('move');
                  onSelectPreference('auto');
                }}
                className={`flex w-full items-center justify-between gap-3 rounded-xl border px-3.5 py-2.5 text-left transition-colors ${
                  preference === 'auto'
                    ? 'border-sky-300/75 bg-sky-900/50 text-white'
                    : 'border-sky-400/20 bg-[#041133] text-sky-100/90 hover:border-sky-300/50'
                }`}
              >
                <span className="flex items-center gap-3">
                  <span className="text-lg">🌐</span>
                  <span className="text-sm font-bold">{t.languageAuto}</span>
                </span>
                {preference === 'auto' && <Check className="h-4 w-4 text-emerald-400" />}
              </button>

              {LANGUAGE_OPTIONS.map((opt) => {
                const selected = preference === opt.code;
                return (
                  <button
                    key={opt.code}
                    type="button"
                    onClick={() => {
                      sa1Audio.play('move');
                      onSelectPreference(opt.code);
                    }}
                    className={`flex w-full items-center justify-between gap-3 rounded-xl border px-3.5 py-2.5 text-left transition-colors ${
                      selected
                        ? 'border-sky-300/75 bg-sky-900/50 text-white'
                        : 'border-sky-400/20 bg-[#041133] text-sky-100/90 hover:border-sky-300/50'
                    }`}
                  >
                    <span className="flex items-center gap-3">
                      <span className="text-lg">{opt.flag}</span>
                      <span className="text-sm font-bold">{opt.label}</span>
                    </span>
                    {selected && <Check className="h-4 w-4 text-emerald-400" />}
                  </button>
                );
              })}
            </div>
          ) : (
            <div className="space-y-4">
              <div className="flex flex-col items-center rounded-xl border border-sky-300/25 bg-[#041133] p-4 text-center">
                <img
                  src="/pwa-192x192.png"
                  alt="ChaosLoaderiOS"
                  className="h-16 w-16 rounded-2xl border border-emerald-400/40 shadow-lg"
                />
                <h3 className="mt-3 font-display text-lg font-black tracking-[0.1em] text-white">
                  ChaosLoaderiOS
                </h3>
                <p className="font-mono text-xs text-sky-300">v1.0.0 · com.hiperema.chaosloader.ios</p>
              </div>

              <div className="rounded-xl border border-sky-300/20 bg-[#041133] p-4">
                <h4 className="text-sm font-extrabold text-white">{t.creditsHowBuiltTitle}</h4>
                <p className="mt-1.5 text-xs leading-relaxed text-sky-100/85">{t.creditsHowBuiltBody}</p>
              </div>

              <div className="space-y-2.5 rounded-xl border border-sky-300/20 bg-[#041133] p-4">
                <h4 className="text-sm font-extrabold text-white">{t.creditsReposTitle}</h4>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">FoxWorkshop / ShadowRecomp</p>
                  <p className="text-xs text-sky-100/75">{t.creditsRepoShadowRecomp}</p>
                </div>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">X-Hax / SA-Mod-Manager</p>
                  <p className="text-xs text-sky-100/75">{t.creditsRepoSAModManager}</p>
                </div>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">GameBanana API v11</p>
                  <p className="text-xs text-sky-100/75">{t.creditsRepoGameBanana}</p>
                </div>
              </div>

              <div className="space-y-2.5 rounded-xl border border-sky-300/20 bg-[#041133] p-4">
                <h4 className="text-sm font-extrabold text-white">{t.creditsLibrariesTitle}</h4>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">OlehKulykov / PLzmaSDK</p>
                  <p className="text-xs text-sky-100/75">{t.creditsLibPlzma}</p>
                </div>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">mtgto / Unrar.swift</p>
                  <p className="text-xs text-sky-100/75">{t.creditsLibUnrar}</p>
                </div>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">SwiftUI · ActivityKit · WidgetKit</p>
                  <p className="text-xs text-sky-100/75">{t.creditsLibAppleFrameworks}</p>
                </div>
                <div>
                  <p className="font-mono text-xs font-bold text-sky-300">AVFoundation · XcodeGen · GitHub Actions</p>
                  <p className="text-xs text-sky-100/75">{t.creditsLibBuildTools}</p>
                </div>
              </div>

              <div className="rounded-xl border border-emerald-400/35 bg-[#05183d] py-3.5 text-center">
                <p className="font-display text-sm font-extrabold tracking-wide text-white">{t.creditsFooter}</p>
              </div>
            </div>
          )}
        </div>

        {view === 'language' && (
          <div className="shrink-0 border-t border-sky-300/20 bg-[#020a1f] px-5 py-3.5">
            <button
              type="button"
              onClick={() => {
                sa1Audio.play('confirm');
                setView('credits');
              }}
              className="flex w-full items-center justify-between gap-3 rounded-xl border border-sky-300/45 bg-[#061c52] px-4 py-3 text-left transition-colors hover:border-sky-300/80 hover:bg-[#082468]"
            >
              <span className="flex items-center gap-3">
                <Info className="h-5 w-5 shrink-0 text-sky-300" />
                <span>
                  <span className="block text-sm font-extrabold text-white">{t.creditsBtn}</span>
                  <span className="block text-xs text-sky-200/75">ChaosLoaderiOS v1.0.0 · hiperema</span>
                </span>
              </span>
              <ChevronRight className="h-4 w-4 shrink-0 text-sky-300" />
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
