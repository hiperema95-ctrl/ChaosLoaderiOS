export type GameId = 'edgyios' | 'kronosios';

export type AppFlowStep = 'game-select' | 'mods' | 'catalog';

export type ActiveTab = 'mods' | 'catalog';

export interface GameProfile {
  id: GameId;
  title: string;
  subtitle: string;
  engine: string;
  repoUrl: string;
  upstreamUrl: string;
  status: 'active' | 'coming-soon';
  gameBananaId: number;
  gameBananaCatalogIds: number[];
  gameBananaAltId?: number;
  coverImage: string;
  coverImageFallback: string;
  accentColor: string;
  defaultFolderName: string;
  exportZipName: string;
  oneClickSchemes: string[];
  liveContainerHint: string;
  sentinelFiles: string[];
  modLoaderFormat: 'sa-mod-manager' | 'hedgemodmanager';
}

export interface ModIniData {
  name: string;
  author: string;
  version: string;
  description: string;
  category: string;
  modId?: string;
  dllFile?: string;
  gameBananaItemId?: number;
  includeDir0?: string;
  updateServer?: string;
  raw?: string;
}

export interface InstalledMod {
  id: string;
  folderName: string;
  name: string;
  author: string;
  version: string;
  description: string;
  category: string;
  modId?: string;
  enabled: boolean;
  source: 'local' | 'gamebanana' | 'existing';
  gameBananaId?: number;
  profileUrl?: string;
  thumbnailUrl?: string;
  installedAt: string;
  fileCount: number;
  sizeBytes: number;
  hasDll: boolean;
  /** True when the mod folder contains actual ShadowRecomp game/, replace.ini, IncludeDir*, or known ModID */
  hasPlayableAssets?: boolean;
  iosCompatibility: 'full' | 'partial-no-dll' | 'unknown';
  modIniRaw: string;
  /** Optional relative paths inside the mod folder (e.g. game/files/ONE/shadow.one) */
  assetPaths: string[];
}

export interface ShadowRecompCode {
  id: string;
  name: string;
  author: string;
  category: 'Grafica' | 'Gameplay' | 'Audio' | 'Qualità della vita';
  description: string;
  enabled: boolean;
}

export interface DirectoryDetectionResult {
  connected: boolean;
  mode: 'none' | 'folder' | 'sentinel-file' | 'demo';
  folderLabel: string;
  /** Resolved relative sub-path to ShadowRecomp inside the picked folder (e.g. "" or "ShadowRecomp" or "Documents/ShadowRecomp") */
  resolvedSubpath: string;
  containerPathHint: string;
  detectedSentinels: string[];
  missingCoreAssets: string[];
  confidence: 'high' | 'medium' | 'low';
  hasExistingProfiles: boolean;
  hasExistingConfigToml: boolean;
  detectedModFolders: string[];
}

export interface GeneratedConfigFiles {
  profilesJson: string;
  defaultProfileJson: string;
  modsConfigToml: string;
}

export interface BackupSnapshot {
  id: string;
  createdAt: string;
  label: string;
  isOriginal: boolean;
  reason: 'initial-scan' | 'pre-save' | 'manual';
  enabledModFolders: string[];
  enabledCodeIds: string[];
  modOrder: string[];
  files: {
    profilesJson: string;
    defaultProfileJson: string;
    modsConfigToml: string;
    configToml?: string;
  };
}

export interface DownloadProgressState {
  modId: number;
  modName: string;
  filename: string;
  phase: 'fetching' | 'downloading' | 'extracting' | 'done' | 'error';
  percent: number;
  loadedBytes: number;
  totalBytes: number;
  bytesPerSecond?: number;
  message?: string;
}

export interface GameBananaMod {
  id: number;
  modelName: string;
  name: string;
  author: string;
  category: string;
  version: string;
  likes: number;
  views: number;
  dateAdded: string;
  thumbnailUrl: string;
  profileUrl: string;
  hasFiles: boolean;
}

export interface GameBananaFile {
  id: number;
  filename: string;
  filesize: number;
  description: string;
  downloadUrl: string;
  downloadCount: number;
  md5: string;
  isZip: boolean;
  isSevenZip?: boolean;
  isRar?: boolean;
  mayContainDll: boolean;
}

export interface GameBananaModDetail extends GameBananaMod {
  description: string;
  screenshots: string[];
  files: GameBananaFile[];
}

export interface WorkspaceState {
  activeGameId: GameId;
  directory: DirectoryDetectionResult;
  mods: InstalledMod[];
  codes: ShadowRecompCode[];
  /** Single base restore backup created once when connecting EdgyiOS */
  baseBackup: BackupSnapshot | null;
  originalConfigToml: string;
  hasUnsavedChanges: boolean;
  lastSavedAt: string | null;
}
