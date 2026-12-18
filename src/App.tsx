import JSZip from 'jszip';
import {Globe, Volume2, VolumeX, WifiOff} from 'lucide-react';
import {useEffect, useRef, useState} from 'react';
import {GameBananaBrowser} from './components/GameBananaBrowser';
import {InstalledModsView} from './components/InstalledModsView';
import {LanguageCreditsModal} from './components/LanguageCreditsModal';
import {MobileBottomNav} from './components/MobileBottomNav';
import {SA1GameSelect} from './components/SA1GameSelect';
import {SA1TopBar} from './components/SA1TopBar';
import {SaveConfirmModal} from './components/SaveConfirmModal';
import {getGameProfile} from './core/games';
import {
  getAppLanguage,
  getLanguagePreference,
  getTranslations,
  setLanguagePreference,
  type LanguagePreference,
} from './core/i18n';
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
import {sa1Audio} from './core/sa1Audio';
import type {ActiveTab, AppFlowStep, GameId, GameProfile, InstalledMod, WorkspaceState} from './core/types';
import {useOnlineStatus} from './hooks/usePWAInstall';

const LEGACY_STORAGE_KEY = 'sonic_ios_mod_manager_state_v3';
const STORAGE_KEY = 'chaosloader_workspaces_v4';

function createPersistentWorkspace(gameId: GameId): WorkspaceState {
  const profile = getGameProfile(gameId);
  const base = createInitialDisconnectedState(gameId);
  return {
    ...base,
    directory: {
      ...base.directory,
      connected: true,
      mode: 'folder',
      folderLabel: `Area Persistente ${profile.title}`,
      resolvedSubpath: profile.defaultFolderName,
      containerPathHint: profile.liveContainerHint,
      confidence: 'high',
    },
  };
}

function hydrateWorkspace(raw: Partial<WorkspaceState> | undefined, gameId: GameId): WorkspaceState {
  const fallback = createPersistentWorkspace(gameId);
  if (!raw || !raw.directory || !Array.isArray(raw.mods) || !Array.isArray(raw.codes)) {
    return fallback;
  }
  return {
    ...fallback,
    ...raw,
    activeGameId: gameId,
    codes: gameId === 'kronosios' ? [] : raw.codes,
    directory: {
      ...fallback.directory,
      ...raw.directory,
      connected: true,
      folderLabel: raw.directory.folderLabel || fallback.directory.folderLabel,
    },
  };
}

function loadInitialWorkspaces(): Record<GameId, WorkspaceState> {
  const defaults: Record<GameId, WorkspaceState> = {
    edgyios: createPersistentWorkspace('edgyios'),
    kronosios: createPersistentWorkspace('kronosios'),
  };

  try {
    const rawV4 = localStorage.getItem(STORAGE_KEY);
    if (rawV4) {
      const parsed = JSON.parse(rawV4) as Partial<Record<GameId, WorkspaceState>>;
      return {
        edgyios: hydrateWorkspace(parsed.edgyios, 'edgyios'),
        kronosios: hydrateWorkspace(parsed.kronosios, 'kronosios'),
      };
    }

    const legacyRaw = localStorage.getItem(LEGACY_STORAGE_KEY);
    if (legacyRaw) {
      const parsedLegacy = JSON.parse(legacyRaw) as WorkspaceState;
      defaults.edgyios = hydrateWorkspace(parsedLegacy, 'edgyios');
    }
  } catch {
    // Ignore storage read errors
  }

  if (typeof window !== 'undefined') {
    const params = new URLSearchParams(window.location.search);
    if (params.get('autostart') === '1' && defaults.edgyios.mods.length === 0) {
      defaults.edgyios = createDemoEdgyWorkspace();
    }
  }

  return defaults;
}

export default function App() {
  const isOnline = useOnlineStatus();
  const stagedBlobsRef = useRef<Map<string, Blob>>(new Map());
  const touchStartRef = useRef<{x: number; y: number} | null>(null);

  const [workspacesByGame, setWorkspacesByGame] = useState<Record<GameId, WorkspaceState>>(loadInitialWorkspaces);
  const [activeGameId, setActiveGameId] = useState<GameId>(() => {
    if (typeof window !== 'undefined') {
      const g = new URLSearchParams(window.location.search).get('game')?.toLowerCase();
      if (g === 'kronosios') return 'kronosios';
    }
    return 'edgyios';
  });

  const committedWorkspacesRef = useRef<Record<GameId, WorkspaceState>>(workspacesByGame);

  const [flowStep, setFlowStep] = useState<AppFlowStep>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('autostart') === '1') return 'mods';
    }
    return 'game-select';
  });

  const [soundMuted, setSoundMuted] = useState(false);
  const [saveModalOpen, setSaveModalOpen] = useState(false);
  const [downloadingZip, setDownloadingZip] = useState(false);
  const [languageModalOpen, setLanguageModalOpen] = useState(false);
  const [langPref, setLangPref] = useState<LanguagePreference>(() => getLanguagePreference());

  const activeGame = getGameProfile(activeGameId);
  const workspace = workspacesByGame[activeGameId];
  const activeTab: ActiveTab = flowStep === 'catalog' ? 'catalog' : 'mods';
  const activeLang = langPref === 'auto' ? getAppLanguage() : langPref;
  const t = getTranslations(activeLang);

  useEffect(() => {
    sa1Audio.initBackgroundMusic();
  }, []);

  const updateActiveWorkspace = (updater: (prev: WorkspaceState) => WorkspaceState) => {
    setWorkspacesByGame((all) => ({
      ...all,
      [activeGameId]: updater(all[activeGameId]),
    }));
  };

  const handleSelectLanguage = (pref: LanguagePreference) => {
    setLanguagePreference(pref);
    setLangPref(pref);
  };

  const handleToggleSound = () => {
    const next = !soundMuted;
    setSoundMuted(next);
    sa1Audio.setMuted(next);
    if (!next) sa1Audio.play('move');
  };

  // Game Select -> Directly into chosen game's Mod Manager (EdgyiOS or KronosiOS)
  const handleSelectGame = (game: GameProfile) => {
    setActiveGameId(game.id);
    setWorkspacesByGame((all) => {
      const current = all[game.id];
      if (current.directory.connected) return all;
      return {
        ...all,
        [game.id]: createPersistentWorkspace(game.id),
      };
    });
    setFlowStep('mods');
  };

  const handleToggleMod = (id: string) => {
    sa1Audio.play('move');
    updateActiveWorkspace((prev) => ({
      ...prev,
      mods: toggleMod(prev.mods, id),
      hasUnsavedChanges: true,
    }));
  };

  const handleReorderMod = (id: string, dir: 'up' | 'down') => {
    sa1Audio.play('move');
    updateActiveWorkspace((prev) => ({
      ...prev,
      mods: reorderMod(prev.mods, id, dir),
      hasUnsavedChanges: true,
    }));
  };

  const handleRemoveMod = (id: string) => {
    sa1Audio.play('back');
    updateActiveWorkspace((prev) => ({
      ...prev,
      mods: removeMod(prev.mods, id),
      hasUnsavedChanges: true,
    }));
  };

  const handleInstallOrImportMod = (mod: InstalledMod, archiveBlob?: Blob) => {
    if (archiveBlob) {
      stagedBlobsRef.current.set(`${activeGameId}:${mod.folderName}`, archiveBlob);
    }
    sa1Audio.play('confirm');
    updateActiveWorkspace((prev) => ({
      ...prev,
      mods: stageInstallMod(prev.mods, mod),
      hasUnsavedChanges: true,
    }));
  };

  const handleToggleCode = (id: string) => {
    sa1Audio.play('move');
    updateActiveWorkspace((prev) => ({
      ...prev,
      codes: toggleCode(prev.codes, id),
      hasUnsavedChanges: true,
    }));
  };

  const handleDiscardChanges = () => {
    sa1Audio.play('back');
    setWorkspacesByGame((all) => ({
      ...all,
      [activeGameId]: committedWorkspacesRef.current[activeGameId],
    }));
  };

  const handleSaveChanges = async () => {
    const savedState: WorkspaceState = {
      ...workspace,
      hasUnsavedChanges: false,
      lastSavedAt: new Date().toISOString(),
    };
    const nextAll: Record<GameId, WorkspaceState> = {
      ...workspacesByGame,
      [activeGameId]: savedState,
    };
    setWorkspacesByGame(nextAll);
    committedWorkspacesRef.current = nextAll;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(nextAll));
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
        const blob = stagedBlobsRef.current.get(`${activeGameId}:${mod.folderName}`);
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
      a.download = activeGame.exportZipName;
      a.click();
      URL.revokeObjectURL(url);
    } finally {
      setDownloadingZip(false);
    }
  };

  // Screen 1: Game Select (EdgyiOS & KronosiOS)
  if (flowStep === 'game-select') {
    return (
      <>
        <SA1GameSelect
          soundMuted={soundMuted}
          onToggleSound={handleToggleSound}
          onOpenLanguage={() => setLanguageModalOpen(true)}
          onSelectGame={handleSelectGame}
        />
        <LanguageCreditsModal
          open={languageModalOpen}
          preference={langPref}
          onSelectPreference={handleSelectLanguage}
          onClose={() => setLanguageModalOpen(false)}
        />
      </>
    );
  }

  // Direct Game Mod Manager (Mod Installate | Catalogo Mod) — Swipe Left-to-Right returns to Game Select
  return (
    <div
      className="s06-workspace-bg relative min-h-screen w-full overflow-x-hidden pb-20 text-slate-100 md:pb-12"
      onTouchStart={(e) => {
        const touch = e.touches[0];
        if (touch && touch.clientX < 85) {
          touchStartRef.current = {x: touch.clientX, y: touch.clientY};
        } else {
          touchStartRef.current = null;
        }
      }}
      onTouchEnd={(e) => {
        const start = touchStartRef.current;
        touchStartRef.current = null;
        const touch = e.changedTouches[0];
        if (!start || !touch) return;
        const dx = touch.clientX - start.x;
        const dy = Math.abs(touch.clientY - start.y);
        if (dx > 75 && dx > dy * 1.4) {
          sa1Audio.play('back');
          setFlowStep('game-select');
        }
      }}
    >
      <SA1TopBar
        activeGame={activeGame}
        activeTab={activeTab}
        onSelectTab={(tab) => {
          sa1Audio.play('move');
          setFlowStep(tab);
        }}
        onReturnToHub={() => {
          sa1Audio.play('back');
          setFlowStep('game-select');
        }}
        onSave={handleSaveChanges}
        hasUnsavedChanges={workspace.hasUnsavedChanges}
        isConnected={workspace.directory.connected}
      />

      <main className="relative z-10 mx-auto max-w-7xl space-y-6 px-4 pt-6 sm:px-6">
        <div className="flex items-start justify-between gap-3 border-b border-sky-300/25 pb-4 sm:items-center">
          <div className="flex min-w-0 items-center gap-3.5">
            <img
              src={activeGame.coverImage}
              alt={`Logo ufficiale ${activeGame.title}`}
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

          <div className="flex items-center gap-2 shrink-0">
            <button
              type="button"
              onClick={() => {
                sa1Audio.play('move');
                setLanguageModalOpen(true);
              }}
              aria-label={t.languageTitle}
              className="flex min-h-[40px] items-center gap-1.5 rounded-lg border border-sky-300/30 bg-[#04143a]/85 px-3 py-1.5 text-xs font-medium text-sky-100 hover:border-sky-300/70 hover:text-white whitespace-nowrap"
            >
              <Globe className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">{t.languageTitle}</span>
            </button>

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

        <div key={`${activeGameId}-${activeTab}`} className="sa1-panel-enter">
          {activeTab === 'mods' ? (
            <InstalledModsView
              activeGame={activeGame}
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
              activeGame={activeGame}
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
        activeGame={activeGame}
        onClose={() => setSaveModalOpen(false)}
        onDownloadBundleZip={handleDownloadBundleZip}
        enabledModsCount={workspace.mods.filter((m) => m.enabled).length}
        enabledCodesCount={workspace.codes.filter((c) => c.enabled).length}
        showCodes={workspace.codes.length > 0}
        wroteDirectlyToDisk={false}
        downloadingZip={downloadingZip}
      />

      <LanguageCreditsModal
        open={languageModalOpen}
        preference={langPref}
        onSelectPreference={handleSelectLanguage}
        onClose={() => setLanguageModalOpen(false)}
      />
    </div>
  );
}
