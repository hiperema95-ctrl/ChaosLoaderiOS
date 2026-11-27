import {AlertTriangle, CheckCircle2, FileSearch, FolderOpen, HardDrive, RefreshCw} from 'lucide-react';
import {useRef, useState} from 'react';
import type {DirectoryDetectionResult} from '../core/types';

interface DirectoryConnectorProps {
  directory: DirectoryDetectionResult;
  onConnectFolderFiles: (folderName: string, files: FileList | Array<{relativePath: string; file: File}>, dirHandle?: FileSystemDirectoryHandle) => Promise<void>;
  onConnectSentinelFile: (file: File) => Promise<{valid: boolean; message: string}>;
  onLoadDemo: () => void;
  onDisconnect: () => void;
}

interface DirectoryPickerWindow extends Window {
  showDirectoryPicker?: (options?: {mode?: 'read' | 'readwrite'}) => Promise<FileSystemDirectoryHandle>;
}

async function walkDirectoryHandle(
  handle: FileSystemDirectoryHandle,
  prefix = '',
  maxDepth = 4,
): Promise<Array<{relativePath: string; file: File}>> {
  if (maxDepth < 0) return [];
  const results: Array<{relativePath: string; file: File}> = [];
  const entries = (handle as unknown as {entries(): AsyncIterable<[string, FileSystemHandle]>}).entries();
  for await (const [name, entry] of entries) {
    const rel = prefix ? `${prefix}/${name}` : name;
    if (entry.kind === 'file') {
      try {
        const file = await (entry as FileSystemFileHandle).getFile();
        results.push({relativePath: rel, file});
      } catch {
        // Ignore unreadable system files
      }
    } else if (entry.kind === 'directory' && name !== '.git') {
      const nested = await walkDirectoryHandle(entry as FileSystemDirectoryHandle, rel, maxDepth - 1);
      results.push(...nested);
    }
  }
  return results;
}

export function DirectoryConnector({
  directory,
  onConnectFolderFiles,
  onConnectSentinelFile,
  onLoadDemo,
  onDisconnect,
}: DirectoryConnectorProps) {
  const folderInputRef = useRef<HTMLInputElement>(null);
  const sentinelInputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [feedback, setFeedback] = useState<{type: 'ok' | 'error'; text: string} | null>(null);

  const handleChooseDirectory = async () => {
    setFeedback(null);
    const pickerWin = window as DirectoryPickerWindow;
    if (typeof pickerWin.showDirectoryPicker === 'function') {
      try {
        setBusy(true);
        const dirHandle = await pickerWin.showDirectoryPicker({mode: 'readwrite'});
        const collected = await walkDirectoryHandle(dirHandle);
        await onConnectFolderFiles(dirHandle.name, collected, dirHandle);
        setFeedback({type: 'ok', text: `Cartella "${dirHandle.name}" scansionata e collegata.`});
        return;
      } catch (err) {
        if (err instanceof DOMException && err.name === 'AbortError') {
          return;
        }
        // Fall back to standard folder input (e.g. inside iframe or iOS Safari)
      } finally {
        setBusy(false);
      }
    }
    folderInputRef.current?.click();
  };

  const handleFolderInputChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const list = e.target.files;
    if (!list || list.length === 0) return;
    setBusy(true);
    setFeedback(null);
    try {
      const firstPath = (list[0] as File & {webkitRelativePath?: string}).webkitRelativePath || 'ShadowRecomp';
      const rootFolder = firstPath.split('/')[0] || 'ShadowRecomp';
      await onConnectFolderFiles(rootFolder, list);
      setFeedback({type: 'ok', text: `Cartella "${rootFolder}" importata e verificata.`});
    } catch {
      setFeedback({type: 'error', text: 'Errore durante la lettura della cartella selezionata.'});
    } finally {
      setBusy(false);
      e.target.value = '';
    }
  };

  const handleSentinelChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setBusy(true);
    setFeedback(null);
    try {
      const result = await onConnectSentinelFile(file);
      setFeedback({type: result.valid ? 'ok' : 'error', text: result.message});
    } finally {
      setBusy(false);
      e.target.value = '';
    }
  };

  return (
    <section className="sa1-panel rounded-xl p-5 sm:p-6" aria-label="Collegamento cartella EdgyiOS">
      <input
        ref={folderInputRef}
        type="file"
        multiple
        {...({webkitdirectory: '', directory: ''} as Record<string, string>)}
        onChange={handleFolderInputChange}
        className="hidden"
        aria-label="Seleziona cartella ShadowRecomp"
      />
      <input
        ref={sentinelInputRef}
        type="file"
        accept=".toml,.xbe,.json,.one"
        onChange={handleSentinelChange}
        className="hidden"
        aria-label="Scegli file marcatore EdgyiOS"
      />

      {!directory.connected ? (
        <div className="flex flex-col gap-5 lg:flex-row lg:items-center lg:justify-between">
          <div className="max-w-2xl">
            <h2 className="font-display text-2xl font-extrabold italic tracking-wide text-white">
              Collega la cartella EdgyiOS (LiveContainer)
            </h2>
            <p className="mt-1.5 text-sm leading-relaxed text-sky-100/85">
              Seleziona la cartella <span className="font-mono text-amber-200">ShadowRecomp</span> dentro LiveContainer oppure scegli un singolo file identificativo (<span className="font-mono">config.toml</span>, <span className="font-mono">default.xbe</span>, <span className="font-mono">Default.json</span>). Prima di applicare qualsiasi mod verrà creato automaticamente un backup originale.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-3 shrink-0">
            <button
              type="button"
              onClick={handleChooseDirectory}
              disabled={busy}
              className="sa1-gold-btn flex min-h-[44px] items-center gap-2 px-5 py-2.5 text-sm font-bold whitespace-nowrap shrink-0"
            >
              <FolderOpen className="h-4 w-4" />
              <span>Seleziona Cartella</span>
            </button>

            <button
              type="button"
              onClick={() => sentinelInputRef.current?.click()}
              disabled={busy}
              className="sa1-bevel-btn flex min-h-[44px] items-center gap-2 px-5 py-2.5 text-sm font-semibold text-white whitespace-nowrap shrink-0"
            >
              <FileSearch className="h-4 w-4" />
              <span>Scegli File Marcatore</span>
            </button>

            <button
              type="button"
              onClick={onLoadDemo}
              disabled={busy}
              className="flex min-h-[44px] items-center gap-2 rounded-lg border border-sky-400/35 bg-[#09204A]/80 px-4 py-2 text-sm font-medium text-sky-100 transition-colors hover:border-amber-300/60 hover:text-amber-200 whitespace-nowrap shrink-0"
            >
              <HardDrive className="h-4 w-4" />
              <span>Carica Demo EdgyiOS</span>
            </button>
          </div>
        </div>
      ) : (
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div className="min-w-0">
            <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
              <CheckCircle2 className="h-5 w-5 shrink-0 text-emerald-400" />
              <h2 className="font-display text-2xl font-extrabold italic tracking-wide text-white">
                {directory.folderLabel}
              </h2>
              <span className="text-xs font-medium text-emerald-300">
                Collegata · Riconoscimento {directory.confidence === 'high' ? 'completo' : 'parziale'}
              </span>
            </div>
            <p className="mt-1 truncate font-mono text-xs text-sky-200/80">
              {directory.containerPathHint}
            </p>
            <div className="mt-2 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-sky-200/80">
              <span>Marcatori rilevati:</span>
              <span className="font-mono text-amber-200">
                {directory.detectedSentinels.length > 0 ? directory.detectedSentinels.join(' · ') : 'Nuova struttura mods/'}
              </span>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2.5 shrink-0">
            <button
              type="button"
              onClick={handleChooseDirectory}
              disabled={busy}
              className="flex min-h-[44px] items-center gap-2 rounded-lg border border-sky-400/35 bg-[#0B2352] px-4 py-2 text-xs font-semibold text-sky-100 transition-colors hover:border-amber-300/60 hover:text-white whitespace-nowrap shrink-0"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              <span>Cambia Cartella</span>
            </button>
            <button
              type="button"
              onClick={onDisconnect}
              className="flex min-h-[44px] items-center rounded-lg border border-sky-400/25 px-4 py-2 text-xs font-medium text-sky-200/80 transition-colors hover:border-rose-400/50 hover:text-rose-200 whitespace-nowrap shrink-0"
            >
              Scollega
            </button>
          </div>
        </div>
      )}

      {feedback && (
        <div
          role="status"
          className={`mt-4 flex items-center gap-2 rounded-lg border px-4 py-2.5 text-sm ${
            feedback.type === 'ok'
              ? 'border-emerald-400/35 bg-emerald-950/40 text-emerald-200'
              : 'border-rose-400/40 bg-rose-950/45 text-rose-200'
          }`}
        >
          {feedback.type === 'error' ? (
            <AlertTriangle className="h-4 w-4 shrink-0" />
          ) : (
            <CheckCircle2 className="h-4 w-4 shrink-0" />
          )}
          <span>{feedback.text}</span>
        </div>
      )}
    </section>
  );
}
