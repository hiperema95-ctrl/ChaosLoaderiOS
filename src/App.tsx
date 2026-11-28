import JSZip from 'jszip';
import {Volume2, VolumeX, WifiOff} from 'lucide-react';
import {useEffect, useRef, useState} from 'react';
import {GameBananaBrowser} from './components/GameBananaBrowser';
import {InstalledModsView} from './components/InstalledModsView';
import {MobileBottomNav} from './components/MobileBottomNav';
import {SA1GameSelect} from './components/SA1GameSelect';
import {SA1TopBar} from './components/SA1TopBar';
import {SaveConfirmModal} from './components/SaveConfirmModal';
import {COVER_IMAGES, getGameProfile} from './core/games';
import {
  buildShadowRecompFiles,
  createDemoEdgyWorkspace,
  createInitialDisconnectedState,
  removeMod,
  reorderMod,
  stageInstallMod,
  toggleCode,
  toggleMod,
} from './core/modManagerEngine';
import {getTranslations} from './core/i18n';
import {sa1Audio} from './core/sa1Audio';
import type {ActiveTab, AppFlowStep, GameProfile, InstalledMod, WorkspaceState} from './core/types';
import {useOnlineStatus} from './hooks/usePWAInstall';

const STORAGE_KEY = 'sonic_ios_mod_manager_state_v3';

function createPersistentWorkspace(): WorkspaceState {
  const base = createInitialDisconnectedState();
  return {
    ...base,
    directory: {
      ...base.directory,
      connected: true,
      mode: 'folder',
      folderLabel: 'Area Persistente EdgyiOS',
      resolvedSubpath: 'ShadowRecomp',
      containerPathHint: 'Area Persistente (Feather & LiveContainer)',
      confidence: 'high',
    },
  };
}

function loadPersistedState(): WorkspaceState | null {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as WorkspaceState;
    if (parsed && parsed.directory && Array.isArray(parsed.mods) && Array.isArray(parsed.codes)) {
      return {
        ...parsed,
        directory: {
          ...parsed.directory,
          connected: true,
          folderLabel: parsed.directory.folderLabel || 'Area Persistente EdgyiOS',
        },
      };
    }
  } catch {
    // Ignore storage read errors
  }
  return null;
}

export default function App() {
  const isOnline = useOnlineStatus();
  const stagedBlobsRef = useRef<Map<string, Blob>>(new Map());

  const [workspace, setWorkspace] = useState<WorkspaceState>(() => {
    const saved = loadPersistedState();
    if (saved) return saved;
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('autostart') === '1') return createDemoEdgyWorkspace();
    }
    return createPersistentWorkspace();
  });

  const committedWorkspaceRef = useRef<WorkspaceState>(workspace);

  const [flowStep, setFlowStep] = useState<AppFlowStep>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('autostart') === '1') return 'hub';
    }
    return 'game-select';
  });

  const [soundMuted, setSoundMuted] = useState(false);
  const [saveModalOpen, setSaveModalOpen] = useState(false);
  const [downloadingZip, setDownloadingZip] = useState(false);

  const activeGame = getGameProfile(workspace.activeGameId);
  const activeTab: ActiveTab = flowStep === 'catalog' ? 'catalog' : 'mods';
  const t = getTranslations();

  useEffect(() => {
    sa1Audio.initBackgroundMusic();
  }, []);

  const handleToggleSound = () => {
    const next = !soundMuted;
    setSoundMuted(next);
    sa1Audio.setMuted(next);
    if (!next) sa1Audio.play('move');
  };

  // Step 1 -> EdgyiOS Hub directly (auto persistent workspace, no Step 2 folder picker)
  const handleSelectGame = (_game: GameProfile) => {
    setWorkspace((prev) =>
      prev.directory.connected
        ? prev
        : {
            ...prev,
            directory: {
              ...prev.directory,
              connected: true,
              mode: 'folder',
              folderLabel: 'Area Persistente EdgyiOS',
              resolvedSubpath: 'ShadowRecomp',
              confidence: 'high',
            },
          },
    );
    setFlowStep('hub');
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

  const handleDiscardChanges = () => {
    sa1Audio.play('back');
    setWorkspace(committedWorkspaceRef.current);
  };

  const handleSaveChanges = async () => {
    const savedState: WorkspaceState = {
      ...workspace,
      hasUnsavedChanges: false,
      lastSavedAt: new Date().toISOString(),
    };
    setWorkspace(savedState);
    committedWorkspaceRef.current = savedState;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(savedState));
    } catch {
      // Ignore quota exceeded
    }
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

  // Sequential Sonic '06 Screens: Game Select -> EdgyiOS Hub (auto persistent area)
  if (flowStep === 'game-select' || flowStep === 'hub') {
    return (
      <SA1GameSelect
        step={flowStep}
        installedModsCount={workspace.mods.length}
        enabledModsCount={workspace.mods.filter((m) => m.enabled).length}
        soundMuted={soundMuted}
        onToggleSound={handleToggleSound}
        onSelectGame={handleSelectGame}
        onBackToGameSelect={() => setFlowStep('game-select')}
        onOpenInstalledMods={() => setFlowStep('mods')}
        onOpenCatalog={() => setFlowStep('catalog')}
      />
    );
  }

  // Sub-views: Mod Installate | Catalogo Mod
  return (
    <div className="s06-workspace-bg relative min-h-screen w-full overflow-x-hidden pb-20 text-slate-100 md:pb-12">
      <SA1TopBar
        activeTab={activeTab}
        onSelectTab={(tab) => {
          sa1Audio.play('move');
          setFlowStep(tab);
        }}
        onReturnToHub={() => {
          sa1Audio.play('back');
          setFlowStep('hub');
        }}
        onSave={handleSaveChanges}
        hasUnsavedChanges={workspace.hasUnsavedChanges}
        isConnected={workspace.directory.connected}
      />

      <main className="relative z-10 mx-auto max-w-7xl space-y-6 px-4 pt-6 sm:px-6">
        <div className="flex items-start justify-between gap-3 border-b border-sky-300/25 pb-4 sm:items-center">
          <div className="flex min-w-0 items-center gap-3.5">
            <img
              src={COVER_IMAGES.edgyiosLogoLocal}
              alt="Logo ufficiale EdgyiOS"
              referrerPolicy="no-referrer"
              className="h-12 w-12 shrink-0 rounded-lg border border-slate-200/50 object-cover shadow-md"
            />
            <div className="min-w-0">
              <h1 className="font-display text-lg font-extrabold tracking-[0.1em] text-white sm:text-2xl">
                {activeTab === 'mods' ? t.installedModsMenu : t.modCatalogMenu} · {activeGame.title.toUpperCase()}
              </h1>
              <p className="mt-0.5 truncate text-xs text-sky-200/85 tabular-nums">
                {t.activeModsOf(workspace.mods.filter((m) => m.enabled).length, workspace.mods.length)}
                {workspace.hasUnsavedChanges ? t.unsavedSuffix : ''}
              </p>
            </div>
          </div>

          <div className="flex items-center shrink-0">
            <button
              type="button"
              onClick={handleToggleSound}
              aria-label={soundMuted ? t.audioOn : t.audioOff}
              className="flex min-h-[40px] items-center gap-1.5 rounded-lg border border-sky-300/30 bg-[#04143a]/85 px-3 py-1.5 text-xs font-medium text-sky-100 hover:border-sky-300/70 hover:text-white whitespace-nowrap"
            >
              {soundMuted ? <VolumeX className="h-3.5 w-3.5" /> : <Volume2 className="h-3.5 w-3.5" />}
              <span className="hidden sm:inline">{soundMuted ? t.audioOff : t.audioOn}</span>
            </button>
          </div>
        </div>

        <div key={activeTab} className="sa1-panel-enter">
          {activeTab === 'mods' ? (
            <InstalledModsView
              mods={workspace.mods}
              codes={workspace.codes}
              isConnected={workspace.directory.connected}
              hasUnsavedChanges={workspace.hasUnsavedChanges}
              onDiscardChanges={handleDiscardChanges}
              onToggleMod={handleToggleMod}
              onReorderMod={handleReorderMod}
              onRemoveMod={handleRemoveMod}
              onImportMod={handleInstallOrImportMod}
              onToggleCode={handleToggleCode}
              onGoToCatalog={() => {
                sa1Audio.play('move');
                setFlowStep('catalog');
              }}
            />
          ) : (
            <GameBananaBrowser
              installedMods={workspace.mods}
              isConnected={workspace.directory.connected}
              onInstallMod={handleInstallOrImportMod}
              onGoToMods={() => {
                sa1Audio.play('move');
                setFlowStep('mods');
              }}
            />
          )}
        </div>
      </main>

      {!isOnline && (
        <div
          role="status"
          className="fixed bottom-16 left-4 z-50 flex items-center gap-2 rounded-lg border border-amber-300/50 bg-amber-950/95 px-3.5 py-2 text-xs font-semibold text-amber-100 shadow-lg md:bottom-4"
        >
          <WifiOff className="h-4 w-4 text-amber-300" />
          <span>{t.offlineBanner}</span>
        </div>
      )}

      <MobileBottomNav
        activeTab={activeTab}
        onSelectTab={(tab) => {
          sa1Audio.play('move');
          setFlowStep(tab);
        }}
      />

      <SaveConfirmModal
        open={saveModalOpen}
        onClose={() => setSaveModalOpen(false)}
        onDownloadBundleZip={handleDownloadBundleZip}
        enabledModsCount={workspace.mods.filter((m) => m.enabled).length}
        enabledCodesCount={workspace.codes.filter((c) => c.enabled).length}
        wroteDirectlyToDisk={false}
        downloadingZip={downloadingZip}
      />
    </div>
  );
}
