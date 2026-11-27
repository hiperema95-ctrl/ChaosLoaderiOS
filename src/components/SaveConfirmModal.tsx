import {CheckCircle2, Download, Info, ShieldCheck, X} from 'lucide-react';

interface SaveConfirmModalProps {
  open: boolean;
  onClose: () => void;
  onDownloadBundleZip: () => Promise<void>;
  enabledModsCount: number;
  enabledCodesCount: number;
  wroteDirectlyToDisk: boolean;
  downloadingZip: boolean;
}

export function SaveConfirmModal({
  open,
  onClose,
  onDownloadBundleZip,
  enabledModsCount,
  enabledCodesCount,
  wroteDirectlyToDisk,
  downloadingZip,
}: SaveConfirmModalProps) {
  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="save-confirm-title"
        className="s06-panel w-full max-w-lg rounded-xl border-t-2 border-t-sky-300/70 p-6 sm:p-7"
      >
        <div className="flex items-start justify-between gap-4">
          <div className="flex items-center gap-3">
            <CheckCircle2 className="h-7 w-7 shrink-0 text-emerald-400" />
            <div>
              <h3 id="save-confirm-title" className="font-display text-xl font-extrabold tracking-wide text-white">
                MODIFICHE SALVATE SU EDGYIOS
              </h3>
              <p className="text-xs text-sky-200/80 tabular-nums">
                {enabledModsCount} mod attive · {enabledCodesCount} codici attivi
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Chiudi conferma salvataggio"
            className="flex h-10 w-10 items-center justify-center rounded-lg text-sky-200 hover:bg-sky-900/60"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="mt-5 space-y-3 text-sm text-sky-100/90">
          <div className="flex items-start gap-2.5 rounded-lg border border-sky-400/25 bg-[#031032] p-3.5">
            <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
            <div>
              <p className="font-semibold text-white">Profilo ShadowRecomp aggiornato</p>
              <p className="mt-0.5 font-mono text-xs text-sky-200/80">
                File scritti in ShadowRecomp/: mods/.modloader/profiles/profiles.json, Default.json, ModsConfig.toml
              </p>
            </div>
          </div>

          <div className="flex items-start gap-2.5 rounded-lg border border-sky-300/35 bg-[#051a4a]/65 p-3.5 text-sky-100">
            <Info className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
            <p className="text-xs leading-relaxed">
              <strong>Avvio manuale:</strong> apri <strong>EdgyiOS</strong> direttamente dalla Home (se installato con Feather) oppure da <strong>LiveContainer</strong> per giocare con le mod salvate. Il backup base unico resta disponibile per tornare alla versione pulita in qualsiasi momento.
            </p>
          </div>

          {wroteDirectlyToDisk ? (
            <p className="text-xs text-emerald-300">
              I file di configurazione sono stati scritti direttamente nella cartella ShadowRecomp.
            </p>
          ) : (
            <p className="text-xs text-sky-200/80">
              Dal browser puoi scaricare il pacchetto <span className="font-mono text-sky-300">ShadowRecomp_EdgyiOS_ModApply.zip</span> ed estrarlo nella cartella <span className="font-mono">ShadowRecomp</span> di EdgyiOS.
            </p>
          )}
        </div>

        <div className="mt-6 flex flex-wrap items-center justify-end gap-3">
          <button
            type="button"
            onClick={onDownloadBundleZip}
            disabled={downloadingZip}
            className="s06-cobalt-btn flex min-h-[44px] items-center gap-2 px-4 py-2 text-xs font-bold text-white whitespace-nowrap"
          >
            <Download className="h-4 w-4" />
            <span>{downloadingZip ? 'Preparazione ZIP...' : 'Esporta ZIP per File iOS'}</span>
          </button>

          <button
            type="button"
            onClick={onClose}
            className="s06-crimson-btn min-h-[44px] px-6 py-2 text-xs font-bold whitespace-nowrap"
          >
            FATTO
          </button>
        </div>
      </div>
    </div>
  );
}
