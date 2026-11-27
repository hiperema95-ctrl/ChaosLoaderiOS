import JSZip from 'jszip';
import {Volume2, VolumeX, WifiOff} from 'lucide-react';
import {useEffect, useRef, useState} from 'react';
import {BackupRestoreView} from './components/BackupRestoreView';
import {CodesView} from './components/CodesView';
import {DirectoryConnector} from './components/DirectoryConnector';
import {GameBananaBrowser} from './components/GameBananaBrowser';
import {InstalledModsView} from './components/InstalledModsView';
import {MobileBottomNav} from './components/MobileBottomNav';
import {SA1GameSelect} from './components/SA1GameSelect';
import {SA1TopBar} from './components/SA1TopBar';
import {SaveConfirmModal} from './components/SaveConfirmModal';
import {SideloadIOSView} from './components/SideloadIOSView';
import {COVER_IMAGES, getGameProfile} from './core/games';
import {
  buildShadowRecompFiles,
  createBackupSnapshot,
  createDemoEdgyWorkspace,
  createInitialDisconnectedState,
  detectEdgyIOSFiles,
  detectSentinelFile,
  parseModIni,
  removeMod,
  reorderMod,
  restoreBackupSnapshot,
  stageInstallMod,
  toggleCode,
  toggleMod,
} from './core/modManagerEngine';
import {sa1Audio} from './core/sa1Audio';
import type {ActiveTab, BackupSnapshot, GameProfile, InstalledMod, WorkspaceState} from './core/types';
import {useOnlineStatus} from './hooks/usePWAInstall';

const STORAGE_KEY = 'sonic_ios_mod_manager_state_v1';

function loadPersistedState(): WorkspaceState | null {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as WorkspaceState;
    if (parsed && parsed.directory && Array.isArray(parsed.mods) && Array.isArray(parsed.codes)) {
      return parsed;
    }
  } catch {
    // Ignore storage read errors
  }
  return null;
}

async function writeTextToNestedPath(
  root: FileSystemDirectoryHandle,
  segments: string[],
  filename: string,
  content: string,
) {
  let dir = root;
  for (const seg of segments) {
    dir = await dir.getDirectoryHandle(seg, {create: true});
  }
  const fileHandle = await dir.getFileHandle(filename, {create: true});
  const writable = await fileHandle.createWritable();
  await writable.write(content);
  await writable.close();
}

export default function App() {
  const isOnline = useOnlineStatus();
  const dirHandleRef = useRef<FileSystemDirectoryHandle | null>(null);
  const stagedBlobsRef = useRef<Map<string, Blob>>(new Map());

  const [inWorkspace, setInWorkspace] = useState<boolean>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('autostart') === '1') return true;
    }
    return false;
  });

  const [workspace, setWorkspace] = useState<WorkspaceState>(() => {
    const saved = loadPersistedState();
    if (saved) return saved;
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('autostart') === '1') return createDemoEdgyWorkspace();
    }
    return createInitialDisconnectedState();
  });

  const [activeTab, setActiveTab] = useState<ActiveTab>('mods');
  const [soundMuted, setSoundMuted] = useState(false);
  const [saveModalOpen, setSaveModalOpen] = useState(false);
  const [wroteDirectlyToDisk, setWroteDirectlyToDisk] = useState(false);
  const [downloadingZip, setDownloadingZip] = useState(false);

  const activeGame = getGameProfile(workspace.activeGameId);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(workspace));
    } catch {
      // Ignore quota exceeded
    }
  }, [workspace]);

  const handleToggleSound = () => {
    const next = !soundMuted;
    setSoundMuted(next);
    sa1Audio.setMuted(next);
    if (!next) sa1Audio.play('move');
  };

  const handleSelectGame = (_game: GameProfile, loadDemo = false) => {
    if (loadDemo) {
      setWorkspace(createDemoEdgyWorkspace());
    }
    setInWorkspace(true);
    setActiveTab('mods');
  };

  const handleSelectTab = (tab: ActiveTab) => {
    sa1Audio.play('move');
    setActiveTab(tab);
  };

  const handleConnectFolderFiles = async (
    folderName: string,
    files: FileList | Array<{relativePath: string; file: File}>,
    dirHandle?: FileSystemDirectoryHandle,
  ) => {
    dirHandleRef.current = dirHandle ?? null;
    const entries: Array<{relativePath: string; file: File}> = Array.isArray(files)
      ? files
      : Array.from(files).map((f) => ({
          relativePath: (f as File & {webkitRelativePath?: string}).webkitRelativePath || f.name,
          file: f,
        }));

    const detection = detectEdgyIOSFiles(
      folderName,
      entries.map((e) => e.relativePath),
    );

    // Read existing Default.json & config.toml if present
    let enabledFolders = new Set<string>();
    let enabledCodeIds = new Set<string>();
    let configTomlText = workspace.originalConfigToml;

    const defaultJsonEntry = entries.find((e) =>
      e.relativePath.toLowerCase().endsWith('mods/.modloader/profiles/default.json'),
    );
    if (defaultJsonEntry) {
      try {
        const parsed = JSON.parse(await defaultJsonEntry.file.text()) as {
          EnabledMods?: string[];
          EnabledCodes?: string[];
        };
        if (Array.isArray(parsed.EnabledMods)) enabledFolders = new Set(parsed.EnabledMods);
        if (Array.isArray(parsed.EnabledCodes)) enabledCodeIds = new Set(parsed.EnabledCodes);
      } catch {
        // Ignore malformed JSON
      }
    }

    const configEntry = entries.find((e) => e.relativePath.toLowerCase().endsWith('config.toml'));
    if (configEntry) {
      try {
        configTomlText = await configEntry.file.text();
      } catch {
        // Ignore unreadable config
      }
    }

    // Parse discovered mod.ini files
    const discoveredMods: InstalledMod[] = [];
    for (const modFolder of detection.detectedModFolders) {
      const iniEntry = entries.find(
        (e) => e.relativePath.toLowerCase().endsWith(`mods/${modFolder.toLowerCase()}/mod.ini`),
      );
      const rawIni = iniEntry ? await iniEntry.file.text() : '';
      const parsedIni = parseModIni(rawIni, modFolder);
      const folderFiles = entries.filter((e) =>
        e.relativePath.toLowerCase().includes(`mods/${modFolder.toLowerCase()}/`),
      );
      const hasDll =
        Boolean(parsedIni.dllFile) ||
        folderFiles.some((e) => e.relativePath.toLowerCase().endsWith('.dll'));

      discoveredMods.push({
        id: `mod_disk_${modFolder}`,
        folderName: modFolder,
        name: parsedIni.name,
        author: parsedIni.author,
        version: parsedIni.version,
        description: parsedIni.description || 'Mod rilevata nella cartella EdgyiOS.',
        category: parsedIni.category,
        enabled: enabledFolders.size > 0 ? enabledFolders.has(modFolder) : true,
        source: 'existing',
        gameBananaId: parsedIni.gameBananaItemId,
        installedAt: new Date().toISOString(),
        fileCount: Math.max(1, folderFiles.length),
        sizeBytes: folderFiles.reduce((acc, f) => acc + f.file.size, 0),
        hasDll,
        iosCompatibility: hasDll ? 'partial-no-dll' : 'full',
        modIniRaw: rawIni,
        assetPaths: folderFiles.map((f) => f.relativePath).slice(0, 30),
      });
    }

    const updatedCodes = workspace.codes.map((c) => ({
      ...c,
      enabled: enabledCodeIds.size > 0 ? enabledCodeIds.has(c.id) : c.enabled,
    }));

    const originalSnapshot = createBackupSnapshot(discoveredMods, updatedCodes, {
      label: 'Backup Originale (Pre-Modifiche)',
      isOriginal: true,
      reason: 'initial-scan',
      configToml: configTomlText,
    });

    sa1Audio.play('confirm');
    setWorkspace((prev) => ({
      ...prev,
      directory: detection,
      mods: discoveredMods,
      codes: updatedCodes,
      backups: [originalSnapshot, ...prev.backups.filter((b) => !b.isOriginal)],
      originalConfigToml: configTomlText,
      hasUnsavedChanges: false,
      lastBackupId: originalSnapshot.id,
    }));
  };

  const handleConnectSentinelFile = async (file: File) => {
    const result = detectSentinelFile(file.name);
    if (!result.valid || !result.detection) {
      sa1Audio.play('error');
      return {valid: false, message: result.reason};
    }

    let configTomlText = workspace.originalConfigToml;
    if (file.name.toLowerCase().endsWith('.toml')) {
      try {
        configTomlText = await file.text();
      } catch {
        // Keep default
      }
    }

    const originalSnapshot = createBackupSnapshot(workspace.mods, workspace.codes, {
      label: `Backup Originale (via ${file.name})`,
      isOriginal: true,
      reason: 'initial-scan',
      configToml: configTomlText,
    });

    sa1Audio.play('confirm');
    setWorkspace((prev) => ({
      ...prev,
      directory: result.detection!,
      backups: [originalSnapshot, ...prev.backups.filter((b) => !b.isOriginal)],
      originalConfigToml: configTomlText,
      hasUnsavedChanges: false,
      lastBackupId: originalSnapshot.id,
    }));

    return {valid: true, message: result.reason};
  };

  const handleLoadDemo = () => {
    dirHandleRef.current = null;
    sa1Audio.play('confirm');
    setWorkspace(createDemoEdgyWorkspace());
  };

  const handleDisconnect = () => {
    dirHandleRef.current = null;
    sa1Audio.play('back');
    setWorkspace(createInitialDisconnectedState());
  };

  const handleToggleMod = (id: string) => {
    sa1Audio.play('move');
    setWorkspace((prev) => ({
      ...prev,
      mods: toggleMod(prev.mods, id),
      hasUnsavedChanges: true,
    }));
  };

  const handleReorderMod = (id: string, dir: 'up' | 'down') => {
    sa1Audio.play('move');
    setWorkspace((prev) => ({
      ...prev,
      mods: reorderMod(prev.mods, id, dir),
      hasUnsavedChanges: true,
    }));
  };

  const handleRemoveMod = (id: string) => {
    sa1Audio.play('back');
    setWorkspace((prev) => ({
      ...prev,
      mods: removeMod(prev.mods, id),
      hasUnsavedChanges: true,
    }));
  };

  const handleInstallOrImportMod = (mod: InstalledMod, archiveBlob?: Blob) => {
    if (archiveBlob) {
      stagedBlobsRef.current.set(mod.folderName, archiveBlob);
    }
    sa1Audio.play('confirm');
    setWorkspace((prev) => ({
      ...prev,
      mods: stageInstallMod(prev.mods, mod),
      hasUnsavedChanges: true,
    }));
  };

  const handleToggleCode = (id: string) => {
    sa1Audio.play('move');
    setWorkspace((prev) => ({
      ...prev,
      codes: toggleCode(prev.codes, id),
      hasUnsavedChanges: true,
    }));
  };

  const handleCreateManualBackup = () => {
    const snap = createBackupSnapshot(workspace.mods, workspace.codes, {
      label: `Backup Manuale (${workspace.mods.filter((m) => m.enabled).length} mod attive)`,
      isOriginal: false,
      reason: 'manual',
      configToml: workspace.originalConfigToml,
    });
    sa1Audio.play('confirm');
    setWorkspace((prev) => ({
      ...prev,
      backups: [snap, ...prev.backups],
      lastBackupId: snap.id,
    }));
  };

  const handleRestoreBackup = (snapshot: BackupSnapshot) => {
    const restored = restoreBackupSnapshot(workspace.mods, workspace.codes, snapshot);
    sa1Audio.play('save');
    setWorkspace((prev) => ({
      ...prev,
      mods: restored.mods,
      codes: restored.codes,
      hasUnsavedChanges: true,
    }));
  };

  const handleSaveChanges = async () => {
    if (!workspace.directory.connected) return;

    // 1. Always create an automatic pre-overwrite backup snapshot before writing
    const preSaveBackup = createBackupSnapshot(workspace.mods, workspace.codes, {
      label: `Backup pre-salvataggio (${workspace.mods.filter((m) => m.enabled).length} mod attive)`,
      isOriginal: false,
      reason: 'pre-save',
      configToml: workspace.originalConfigToml,
    });

    const generated = buildShadowRecompFiles(workspace.mods, workspace.codes);
    let diskWriteOk = false;

    // 2. If connected via File System Access API, physically write backup + profiles to disk
    if (dirHandleRef.current) {
      try {
        await writeTextToNestedPath(
          dirHandleRef.current,
          ['mods', '.modloader', 'backups'],
          `${preSaveBackup.id}.json`,
          JSON.stringify(preSaveBackup, null, 2),
        );
        await writeTextToNestedPath(
          dirHandleRef.current,
          ['mods', '.modloader', 'profiles'],
          'profiles.json',
          generated.profilesJson,
        );
        await writeTextToNestedPath(
          dirHandleRef.current,
          ['mods', '.modloader', 'profiles'],
          'Default.json',
          generated.defaultProfileJson,
        );
        await writeTextToNestedPath(dirHandleRef.current, [], 'ModsConfig.toml', generated.modsConfigToml);

        for (const mod of workspace.mods) {
          await writeTextToNestedPath(dirHandleRef.current, ['mods', mod.folderName], 'mod.ini', mod.modIniRaw);
        }
        diskWriteOk = true;
      } catch {
        diskWriteOk = false;
      }
    }

    sa1Audio.play('save');
    setWroteDirectlyToDisk(diskWriteOk);
    setWorkspace((prev) => ({
      ...prev,
      backups: [preSaveBackup, ...prev.backups],
      hasUnsavedChanges: false,
      lastSavedAt: new Date().toISOString(),
      lastBackupId: preSaveBackup.id,
    }));
    setSaveModalOpen(true);
  };

  const handleDownloadBundleZip = async () => {
    setDownloadingZip(true);
    try {
      const zip = new JSZip();
      const generated = buildShadowRecompFiles(workspace.mods, workspace.codes);

      zip.file('mods/.modloader/profiles/profiles.json', generated.profilesJson);
      zip.file('mods/.modloader/profiles/Default.json', generated.defaultProfileJson);
      zip.file('ModsConfig.toml', generated.modsConfigToml);

      const latestBackup = workspace.backups[0];
      if (latestBackup) {
        zip.file(`mods/.modloader/backups/${latestBackup.id}.json`, JSON.stringify(latestBackup, null, 2));
      }

      for (const mod of workspace.mods) {
        const blob = stagedBlobsRef.current.get(mod.folderName);
        if (blob) {
          try {
            const innerZip = await JSZip.loadAsync(blob);
            const entries = Object.entries(innerZip.files).filter(([, f]) => !f.dir);
            for (const [entryPath, entry] of entries) {
              const content = await entry.async('uint8array');
              const cleanRel = entryPath.replace(/^[^/]+\//, '');
              zip.file(`mods/${mod.folderName}/${cleanRel || entryPath}`, content);
            }
          } catch {
            zip.file(`mods/${mod.folderName}/mod.ini`, mod.modIniRaw);
          }
        } else {
          zip.file(`mods/${mod.folderName}/mod.ini`, mod.modIniRaw);
        }
      }

      const outBlob = await zip.generateAsync({type: 'blob'});
      const url = URL.createObjectURL(outBlob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'ShadowRecomp_EdgyiOS_ModApply.zip';
      a.click();
      URL.revokeObjectURL(url);
    } finally {
      setDownloadingZip(false);
    }
  };

  if (!inWorkspace) {
    return (
      <SA1GameSelect
        onSelectGame={handleSelectGame}
        soundMuted={soundMuted}
        onToggleSound={handleToggleSound}
      />
    );
  }

  return (
    <div className="relative min-h-screen w-full overflow-x-hidden bg-[#06142E] pb-20 text-slate-100 md:pb-12">
      {/* Subtle Dreamcast Cobalt Backdrop */}
      <div className="pointer-events-none fixed inset-0 z-0">
        <img
          src={COVER_IMAGES.sa1Backdrop}
          alt=""
          aria-hidden="true"
          referrerPolicy="no-referrer"
          className="h-full w-full object-cover opacity-20"
        />
        <div className="absolute inset-0 bg-gradient-to-b from-[#06142E]/90 via-[#07183B]/92 to-[#040E24]/96" />
        <div className="sa1-grid-bg absolute inset-0" />
      </div>

      {/* Strict 3-Zone Top Bar */}
      <SA1TopBar
        activeTab={activeTab}
        onSelectTab={handleSelectTab}
        onReturnToGameSelect={() => {
          sa1Audio.play('back');
          setInWorkspace(false);
        }}
        onSave={handleSaveChanges}
        hasUnsavedChanges={workspace.hasUnsavedChanges}
        isConnected={workspace.directory.connected}
      />

      {/* Main Content */}
      <main className="relative z-10 mx-auto max-w-7xl space-y-6 px-4 pt-6 sm:px-6">
        {/* Compact Workspace Context Strip */}
        <div className="flex items-start justify-between gap-3 border-b border-sky-400/20 pb-4 sm:items-center">
          <div className="min-w-0">
            <h1 className="font-display text-2xl font-extrabold italic tracking-wide text-white sm:text-4xl">
              {activeGame.title} · {activeGame.subtitle}
            </h1>
            <p className="mt-0.5 text-xs text-sky-200/80 tabular-nums">
              {workspace.mods.filter((m) => m.enabled).length} mod attive · {workspace.codes.filter((c) => c.enabled).length} codici attivi · {workspace.backups.length} backup salvati
              {workspace.hasUnsavedChanges ? ' · Modifiche non ancora salvate' : ''}
            </p>
          </div>

          <div className="flex items-center shrink-0">
            <button
              type="button"
              onClick={handleToggleSound}
              aria-label={soundMuted ? 'Attiva suoni menu SA1' : 'Silenzia suoni menu SA1'}
              className="flex min-h-[40px] items-center gap-1.5 rounded-lg border border-sky-400/25 bg-[#091D46]/80 px-3 py-1.5 text-xs font-medium text-sky-100 hover:border-amber-300/60 hover:text-amber-200 whitespace-nowrap"
            >
              {soundMuted ? <VolumeX className="h-3.5 w-3.5" /> : <Volume2 className="h-3.5 w-3.5" />}
              <span className="hidden sm:inline">{soundMuted ? 'Audio off' : 'Audio SA1'}</span>
            </button>
          </div>
        </div>

        {/* Directory Connector (visible on Mods tab) */}
        {activeTab === 'mods' && (
          <DirectoryConnector
            directory={workspace.directory}
            onConnectFolderFiles={handleConnectFolderFiles}
            onConnectSentinelFile={handleConnectSentinelFile}
            onLoadDemo={handleLoadDemo}
            onDisconnect={handleDisconnect}
          />
        )}

        {/* Animated SA1 Dynamic Tab Panels */}
        <div key={activeTab} className="sa1-panel-enter">
          {activeTab === 'mods' && (
            <InstalledModsView
              mods={workspace.mods}
              codes={workspace.codes}
              isConnected={workspace.directory.connected}
              onToggleMod={handleToggleMod}
              onReorderMod={handleReorderMod}
              onRemoveMod={handleRemoveMod}
              onImportMod={handleInstallOrImportMod}
              onGoToCatalog={() => handleSelectTab('catalog')}
            />
          )}

          {activeTab === 'catalog' && (
            <GameBananaBrowser
              installedMods={workspace.mods}
              isConnected={workspace.directory.connected}
              onInstallMod={handleInstallOrImportMod}
              onGoToMods={() => handleSelectTab('mods')}
            />
          )}

          {activeTab === 'codes' && (
            <CodesView
              codes={workspace.codes}
              isConnected={workspace.directory.connected}
              onToggleCode={handleToggleCode}
            />
          )}

          {activeTab === 'backups' && (
            <BackupRestoreView
              backups={workspace.backups}
              currentMods={workspace.mods}
              currentCodes={workspace.codes}
              isConnected={workspace.directory.connected}
              onCreateManualBackup={handleCreateManualBackup}
              onRestoreBackup={handleRestoreBackup}
            />
          )}

          {activeTab === 'sideload' && <SideloadIOSView />}
        </div>
      </main>

      {/* Offline Banner */}
      {!isOnline && (
        <div
          role="status"
          className="fixed bottom-16 left-4 z-50 flex items-center gap-2 rounded-lg border border-amber-300/50 bg-amber-950/95 px-3.5 py-2 text-xs font-semibold text-amber-100 shadow-lg md:bottom-4"
        >
          <WifiOff className="h-4 w-4 text-amber-300" />
          <span>Modalità offline — Dati locali e catalogo in cache attivi.</span>
        </div>
      )}

      {/* Mobile Fixed Thumb-Zone Bottom Bar */}
      <MobileBottomNav activeTab={activeTab} onSelectTab={handleSelectTab} />

      {/* Post-Save Confirmation Modal */}
      <SaveConfirmModal
        open={saveModalOpen}
        onClose={() => setSaveModalOpen(false)}
        onDownloadBundleZip={handleDownloadBundleZip}
        enabledModsCount={workspace.mods.filter((m) => m.enabled).length}
        enabledCodesCount={workspace.codes.filter((c) => c.enabled).length}
        backupId={workspace.lastBackupId}
        wroteDirectlyToDisk={wroteDirectlyToDisk}
        downloadingZip={downloadingZip}
      />
    </div>
  );
}
