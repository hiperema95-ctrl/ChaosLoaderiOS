import {AlertTriangle, CheckCircle2, Download, History, RotateCcw, ShieldCheck} from 'lucide-react';
import {useState} from 'react';
import {computeBackupDiff} from '../core/modManagerEngine';
import type {BackupSnapshot, InstalledMod, ShadowRecompCode} from '../core/types';

interface BackupRestoreViewProps {
  backups: BackupSnapshot[];
  currentMods: InstalledMod[];
  currentCodes: ShadowRecompCode[];
  isConnected: boolean;
  onCreateManualBackup: () => void;
  onRestoreBackup: (snapshot: BackupSnapshot) => void;
}

function formatItalianDate(iso: string): string {
  try {
    return new Intl.DateTimeFormat('it-IT', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    }).format(new Date(iso));
  } catch {
    return iso;
  }
}

export function BackupRestoreView({
  backups,
  currentMods,
  currentCodes,
  isConnected,
  onCreateManualBackup,
  onRestoreBackup,
}: BackupRestoreViewProps) {
  const [confirming, setConfirming] = useState<BackupSnapshot | null>(null);
  const [restoredNotice, setRestoredNotice] = useState<string | null>(null);

  const handleDownloadSnapshot = (snap: BackupSnapshot) => {
    const blob = new Blob([JSON.stringify(snap, null, 2)], {type: 'application/json'});
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `EdgyiOS_${snap.id}.json`;
    a.click();
    URL.revokeObjectURL(url);
  };

  const handleConfirmRestore = () => {
    if (!confirming) return;
    onRestoreBackup(confirming);
    setRestoredNotice(`Ripristinato "${confirming.label}". Ricorda di avviare EdgyiOS manualmente da LiveContainer.`);
    setConfirming(null);
  };

  return (
    <div className="space-y-5">
      <section className="sa1-panel rounded-xl p-5 sm:p-6">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div className="max-w-2xl">
            <h2 className="font-display text-2xl font-extrabold italic tracking-wide text-white">
              Backup Automatici &amp; Ripristino Sicuro
            </h2>
            <p className="mt-1.5 text-sm leading-relaxed text-sky-100/85">
              Ogni volta che colleghi EdgyiOS o salvi nuove modifiche, il manager salva una copia immutabile di <span className="font-mono text-amber-200">profiles.json</span>, <span className="font-mono text-amber-200">Default.json</span>, <span className="font-mono text-amber-200">ModsConfig.toml</span> e <span className="font-mono text-amber-200">config.toml</span> prima di sovrascrivere.
            </p>
          </div>

          <button
            type="button"
            onClick={onCreateManualBackup}
            disabled={!isConnected}
            className="sa1-gold-btn flex min-h-[44px] items-center gap-2 px-5 py-2.5 text-sm font-bold whitespace-nowrap shrink-0 disabled:cursor-not-allowed disabled:opacity-45"
          >
            <ShieldCheck className="h-4 w-4" />
            <span>Crea Backup Ora</span>
          </button>
        </div>
      </section>

      {restoredNotice && (
        <div role="status" className="flex items-center gap-2 rounded-lg border border-emerald-400/35 bg-emerald-950/45 px-4 py-3 text-sm text-emerald-200">
          <CheckCircle2 className="h-4 w-4 shrink-0" />
          <span>{restoredNotice}</span>
        </div>
      )}

      {backups.length === 0 ? (
        <div className="sa1-panel-subtle rounded-xl p-10 text-center">
          <History className="mx-auto h-8 w-8 text-sky-300/60" />
          <h3 className="mt-3 font-display text-2xl font-bold italic text-white">
            Nessuno snapshot ancora presente
          </h3>
          <p className="mx-auto mt-2 max-w-md text-sm text-sky-200/80">
            Collega la cartella <span className="font-mono">ShadowRecomp</span> nella scheda Mod: il backup originale verrà creato automaticamente.
          </p>
        </div>
      ) : (
        <div className="sa1-panel overflow-hidden rounded-xl" data-testid="backups-list">
          <ul className="divide-y divide-sky-400/15">
            {backups.map((snap) => {
              const diff = computeBackupDiff(currentMods, currentCodes, snap);
              const totalChanges =
                diff.addedMods.length +
                diff.removedMods.length +
                diff.enabledChanged.length +
                diff.codesAdded.length +
                diff.codesRemoved.length +
                (diff.orderChanged ? 1 : 0);

              return (
                <li
                  key={snap.id}
                  className="flex flex-col gap-4 px-5 py-4 lg:flex-row lg:items-center lg:justify-between"
                >
                  <div className="min-w-0">
                    <div className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
                      <h3 className="text-base font-bold text-white">{snap.label}</h3>
                      <span className="text-xs font-medium text-amber-300">
                        {snap.isOriginal ? 'Originale protetto' : snap.reason === 'pre-save' ? 'Pre-salvataggio automatico' : 'Snapshot manuale'}
                      </span>
                    </div>

                    <div className="mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-sky-200/80 tabular-nums">
                      <span>{formatItalianDate(snap.createdAt)}</span>
                      <span aria-hidden="true">·</span>
                      <span>{snap.enabledModFolders.length} mod attive</span>
                      <span aria-hidden="true">·</span>
                      <span>{snap.enabledCodeIds.length} codici attivi</span>
                      <span aria-hidden="true">·</span>
                      <span className="font-mono text-sky-300/80">{snap.id}</span>
                    </div>

                    <p className="mt-1.5 text-xs text-sky-300/85">
                      {totalChanges === 0
                        ? 'Corrisponde esattamente alla configurazione attiva attuale.'
                        : `Differenze rispetto allo stato attuale: ${diff.enabledChanged.length} mod cambiate · ${diff.addedMods.length} nuove mod · ${diff.codesAdded.length + diff.codesRemoved.length} codici modificati${diff.orderChanged ? ' · ordine cambiato' : ''}.`}
                    </p>
                  </div>

                  <div className="flex flex-wrap items-center gap-2 shrink-0">
                    <button
                      type="button"
                      onClick={() => handleDownloadSnapshot(snap)}
                      className="flex min-h-[44px] items-center gap-1.5 rounded-lg border border-sky-400/30 bg-[#0A204C] px-3.5 py-2 text-xs font-semibold text-sky-100 transition-colors hover:border-amber-300/60 hover:text-white whitespace-nowrap"
                    >
                      <Download className="h-3.5 w-3.5" />
                      <span>Esporta JSON</span>
                    </button>

                    <button
                      type="button"
                      onClick={() => setConfirming(snap)}
                      disabled={!isConnected}
                      aria-label={`Ripristina ${snap.label}`}
                      className="sa1-bevel-btn flex min-h-[44px] items-center gap-1.5 px-4 py-2 text-xs font-bold text-white whitespace-nowrap disabled:cursor-not-allowed disabled:opacity-45"
                    >
                      <RotateCcw className="h-3.5 w-3.5" />
                      <span>Ripristina</span>
                    </button>
                  </div>
                </li>
              );
            })}
          </ul>
        </div>
      )}

      {/* Restore Confirmation Dialog */}
      {confirming && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="restore-dialog-title"
            className="sa1-panel w-full max-w-md rounded-xl p-6"
          >
            <div className="flex items-start gap-3">
              <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-amber-300" />
              <div>
                <h3 id="restore-dialog-title" className="font-display text-2xl font-extrabold italic text-white">
                  Conferma ripristino sicuro
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-sky-100/85">
                  Stai per riportare EdgyiOS allo stato salvato in <strong>{confirming.label}</strong> ({confirming.enabledModFolders.length} mod attive, {confirming.enabledCodeIds.length} codici attivi). I pacchetti scaricati restano intatti.
                </p>
              </div>
            </div>

            <div className="mt-6 flex items-center justify-end gap-3">
              <button
                type="button"
                onClick={() => setConfirming(null)}
                className="min-h-[44px] rounded-lg border border-sky-400/30 px-4 py-2 text-sm font-medium text-sky-100 hover:bg-sky-900/50"
              >
                Annulla
              </button>
              <button
                type="button"
                onClick={handleConfirmRestore}
                className="sa1-gold-btn min-h-[44px] px-5 py-2 text-sm font-bold whitespace-nowrap"
              >
                Ripristina Ora
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
