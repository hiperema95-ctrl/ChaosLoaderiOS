import {CheckCircle2, Download, Info, ShieldCheck, X} from 'lucide-react';

interface SaveConfirmModalProps {
  open: boolean;
  onClose: () => void;
  onDownloadBundleZip: () => Promise<void>;
  enabledModsCount: number;
  enabledCodesCount: number;
  backupId: string | null;
  wroteDirectlyToDisk: boolean;
  downloadingZip: boolean;
}

export function SaveConfirmModal({
  open,
  onClose,
  onDownloadBundleZip,
  enabledModsCount,
  enabledCodesCount,
  backupId,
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
        className="sa1-panel w-full max-w-lg rounded-xl border-t-2 border-t-amber-300/70 p-6 sm:p-7"
      >
        <div className="flex items-start justify-between gap-4">
          <div className="flex items-center gap-3">
            <CheckCircle2 className="h-7 w-7 shrink-0 text-emerald-400" />
            <div>
              <h3 id="save-confirm-title" className="font-display text-3xl font-extrabold italic text-white">
                Modifiche salvate su EdgyiOS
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
          <div className="flex items-start gap-2.5 rounded-lg border border-sky-400/25 bg-[#07183B] p-3.5">
            <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-amber-300" />
            <div>
              <p className="font-semibold text-white">Backup pre-sovrascrittura registrato</p>
              <p className="mt-0.5 font-mono text-xs text-sky-200/80">
                Snapshot: {backupId ?? 'Salvato nella cronologia'} · File aggiornati: profiles.json, Default.json, ModsConfig.toml
              </p>
            </div>
          </div>

          <div className="flex items-start gap-2.5 rounded-lg border border-amber-400/35 bg-amber-950/30 p-3.5 text-amber-100">
            <Info className="mt-0.5 h-4 w-4 shrink-0 text-amber-300" />
            <p className="text-xs leading-relaxed">
              <strong>Avvio manuale in LiveContainer:</strong> questa app non avvia direttamente EdgyiOS perché LiveContainer non gestisce il passaggio tra app. Apri <strong>LiveContainer</strong> e avvia <strong>EdgyiOS</strong> per giocare con le mod appena salvate.
            </p>
          </div>

          {wroteDirectlyToDisk ? (
            <p className="text-xs text-emerald-300">
              I file di configurazione sono stati scritti direttamente nella cartella selezionata.
            </p>
          ) : (
            <p className="text-xs text-sky-200/80">
              Su iOS Safari o in modalità demo puoi scaricare il pacchetto pronto <span className="font-mono text-amber-200">ShadowRecomp_ModApply.zip</span> ed estrarlo nella cartella <span className="font-mono">ShadowRecomp</span> di EdgyiOS tramite l’app File.
            </p>
          )}
        </div>

        <div className="mt-6 flex flex-wrap items-center justify-end gap-3">
          <button
            type="button"
            onClick={onDownloadBundleZip}
            disabled={downloadingZip}
            className="sa1-bevel-btn flex min-h-[44px] items-center gap-2 px-4 py-2 text-xs font-bold text-white whitespace-nowrap"
          >
            <Download className="h-4 w-4" />
            <span>{downloadingZip ? 'Preparazione ZIP...' : 'Esporta Pacchetto ZIP per File iOS'}</span>
          </button>

          <button
            type="button"
            onClick={onClose}
            className="sa1-gold-btn min-h-[44px] px-6 py-2 text-sm font-bold whitespace-nowrap"
          >
            Fatto
          </button>
        </div>
      </div>
    </div>
  );
}
