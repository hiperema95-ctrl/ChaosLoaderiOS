import JSZip from 'jszip';
import {CheckCircle2, Download, FileCode2, FolderTree, Smartphone, X} from 'lucide-react';
import {useMemo, useState} from 'react';
import {generateLiveContainerIOSProject} from '../core/iosProjectGenerator';
import {usePWAInstall} from '../hooks/usePWAInstall';

export function SideloadIOSView() {
  const {isInstallable, isInstalled, isIOS, install} = usePWAInstall();
  const [showIOSPwaGuide, setShowIOSPwaGuide] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [exportedDone, setExportedDone] = useState(false);

  const iosFiles = useMemo(() => generateLiveContainerIOSProject(), []);
  const [selectedPath, setSelectedPath] = useState(iosFiles[0].path);
  const activeFile = iosFiles.find((f) => f.path === selectedPath) ?? iosFiles[0];

  const handleExportXcodeProjectZip = async () => {
    setExporting(true);
    setExportedDone(false);
    try {
      const zip = new JSZip();
      for (const file of iosFiles) {
        zip.file(file.path, file.content);
      }
      const blob = await zip.generateAsync({type: 'blob'});
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'SonicModManager_iOS_LiveContainer_Project.zip';
      a.click();
      URL.revokeObjectURL(url);
      setExportedDone(true);
    } finally {
      setExporting(false);
    }
  };

  return (
    <div className="space-y-6">
      {/* LiveContainer Workflow & PWA Install Card */}
      <section className="sa1-panel rounded-xl p-5 sm:p-6">
        <div className="flex flex-col gap-5 lg:flex-row lg:items-start lg:justify-between">
          <div className="max-w-2xl">
            <h2 className="font-display text-3xl font-extrabold italic tracking-wide text-white">
              Sideload iOS tramite LiveContainer
            </h2>
            <p className="mt-2 text-sm leading-relaxed text-sky-100/85">
              Usa quest’app direttamente su iPhone come Web App (PWA) oppure esporta il progetto nativo SwiftUI + GitHub Actions per generare un file <span className="font-mono text-amber-200">.ipa</span> unsigned da installare dentro <strong>LiveContainer</strong> senza bisogno di un Mac.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-3 shrink-0">
            <button
              type="button"
              onClick={handleExportXcodeProjectZip}
              disabled={exporting}
              className="sa1-gold-btn flex min-h-[46px] items-center gap-2 px-5 py-2.5 text-sm font-bold whitespace-nowrap shrink-0"
            >
              <Download className="h-4 w-4" />
              <span>{exporting ? 'Creo pacchetto...' : 'Esporta Progetto IPA (.zip)'}</span>
            </button>

            {!isInstalled && isInstallable && (
              <button
                type="button"
                onClick={install}
                className="sa1-bevel-btn flex min-h-[46px] items-center gap-2 px-5 py-2.5 text-sm font-semibold text-white whitespace-nowrap shrink-0"
              >
                <Smartphone className="h-4 w-4" />
                <span>Installa App</span>
              </button>
            )}

            {!isInstalled && !isInstallable && (
              <button
                type="button"
                onClick={() => setShowIOSPwaGuide(true)}
                className="flex min-h-[46px] items-center gap-2 rounded-lg border border-sky-400/35 bg-[#0A204C] px-4 py-2 text-sm font-semibold text-sky-100 hover:border-amber-300/60 hover:text-white whitespace-nowrap shrink-0"
              >
                <Smartphone className="h-4 w-4" />
                <span>{isIOS ? 'Aggiungi a Home iOS' : 'Guida Installazione iOS'}</span>
              </button>
            )}
          </div>
        </div>

        {exportedDone && (
          <div role="status" className="mt-4 flex items-center gap-2 rounded-lg border border-emerald-400/35 bg-emerald-950/45 px-4 py-3 text-sm text-emerald-200">
            <CheckCircle2 className="h-4 w-4 shrink-0" />
            <span>
              Archivio <span className="font-mono">SonicModManager_iOS_LiveContainer_Project.zip</span> scaricato: caricalo su GitHub e lancia la GitHub Action per ottenere l’IPA unsigned.
            </span>
          </div>
        )}

        {/* 3 Clear Steps for LiveContainer */}
        <div className="mt-6 grid grid-cols-1 gap-4 border-t border-sky-400/20 pt-6 md:grid-cols-3">
          <div className="space-y-1.5">
            <h3 className="font-display text-lg font-bold italic text-amber-300">
              01. Percorso EdgyiOS in LiveContainer
            </h3>
            <p className="text-xs leading-relaxed text-sky-100/80">
              Apri l’app File su iPhone e raggiungi <span className="font-mono text-sky-200">LiveContainer / Data / Application / &lt;UUID-EdgyiOS&gt; / Documents / ShadowRecomp</span>.
            </p>
          </div>
          <div className="space-y-1.5">
            <h3 className="font-display text-lg font-bold italic text-amber-300">
              02. Scrittura Profilo SA Mod Manager
            </h3>
            <p className="text-xs leading-relaxed text-sky-100/80">
              Quando salvi, il manager crea un backup in <span className="font-mono text-sky-200">mods/.modloader/backups/</span> e aggiorna <span className="font-mono text-sky-200">Default.json</span> e <span className="font-mono text-sky-200">profiles.json</span>.
            </p>
          </div>
          <div className="space-y-1.5">
            <h3 className="font-display text-lg font-bold italic text-amber-300">
              03. Avvio Manuale da LiveContainer
            </h3>
            <p className="text-xs leading-relaxed text-sky-100/80">
              LiveContainer non gestisce il passaggio diretto tra container: dopo il salvataggio chiudi il Mod Manager e avvia <strong>EdgyiOS</strong> manualmente dentro LiveContainer.
            </p>
          </div>
        </div>
      </section>

      {/* Native iOS Project Inspector */}
      <section className="sa1-panel overflow-hidden rounded-xl" aria-label="Anteprima codice progetto iOS">
        <div className="flex items-center justify-between border-b border-sky-400/20 px-5 py-3.5">
          <div className="flex items-center gap-2 text-sm font-bold text-white">
            <FolderTree className="h-4 w-4 text-amber-300" />
            <span>Sorgenti Nativo iOS SwiftUI + GitHub Actions IPA</span>
          </div>
          <span className="font-mono text-xs text-sky-300/80 tabular-nums">
            {iosFiles.length} file pronti
          </span>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12">
          <div className="border-b border-sky-400/20 bg-[#07183B]/70 p-3 lg:col-span-4 lg:border-b-0 lg:border-r">
            <ul className="space-y-1">
              {iosFiles.map((file) => {
                const active = file.path === activeFile.path;
                return (
                  <li key={file.path}>
                    <button
                      type="button"
                      onClick={() => setSelectedPath(file.path)}
                      className={`flex min-h-[44px] w-full items-center gap-2.5 rounded-lg px-3 py-2 text-left text-xs transition-colors ${
                        active
                          ? 'bg-amber-400/20 font-semibold text-amber-200 ring-1 ring-amber-400/45'
                          : 'text-sky-100/80 hover:bg-sky-900/45 hover:text-white'
                      }`}
                    >
                      <FileCode2 className="h-4 w-4 shrink-0 text-sky-300" />
                      <span className="truncate font-mono">{file.path}</span>
                    </button>
                  </li>
                );
              })}
            </ul>
          </div>

          <div className="p-4 lg:col-span-8">
            <p className="text-xs text-sky-200/85">{activeFile.summary}</p>
            <pre className="mt-3 max-h-[380px] overflow-auto rounded-lg bg-[#040E24] p-4 font-mono text-xs leading-relaxed text-sky-100">
              {activeFile.content}
            </pre>
          </div>
        </div>
      </section>

      {/* iOS Safari Add to Home Screen Modal */}
      {showIOSPwaGuide && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="ios-pwa-guide-title"
            className="sa1-panel w-full max-w-sm rounded-xl p-6"
          >
            <div className="flex items-center justify-between">
              <h3 id="ios-pwa-guide-title" className="font-display text-2xl font-extrabold italic text-white">
                Installa su iPhone / iPad
              </h3>
              <button
                type="button"
                onClick={() => setShowIOSPwaGuide(false)}
                aria-label="Chiudi guida installazione iOS"
                className="flex h-10 w-10 items-center justify-center rounded-lg text-sky-200 hover:bg-sky-900/60"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <ol className="mt-4 space-y-2.5 text-sm leading-relaxed text-sky-100/85">
              <li>1. Apri questa pagina in <strong>Safari</strong> su iPhone o iPad.</li>
              <li>2. Tocca l’icona <strong>Condividi</strong> nella barra inferiore.</li>
              <li>3. Scorri e scegli <strong>Aggiungi alla schermata Home</strong> per usarla a schermo intero come app nativa.</li>
            </ol>
            <button
              type="button"
              onClick={() => setShowIOSPwaGuide(false)}
              className="sa1-gold-btn mt-6 min-h-[44px] w-full py-2.5 text-sm font-bold"
            >
              Ho capito
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
