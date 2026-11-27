export type GameId = 'edgyios' | 'sadx-ios' | 'sa2-ios' | 'unleashed-ios';

export interface GameProfile {
  id: GameId;
  title: string;
  subtitle: string;
  engine: string;
  repoUrl: string;
  upstreamUrl: string;
  status: 'active' | 'coming-soon';
  gameBananaId: number;
  gameBananaAltId?: number;
  coverImage: string;
  accentColor: string;
  defaultFolderName: string;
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
  enabled: boolean;
  source: 'local' | 'gamebanana' | 'existing';
  gameBananaId?: number;
  profileUrl?: string;
  thumbnailUrl?: string;
  installedAt: string;
  fileCount: number;
  sizeBytes: number;
  hasDll: boolean;
  iosCompatibility: 'full' | 'partial-no-dll' | 'unknown';
  modIniRaw: string;
  /** Optional relative paths inside the mod folder (e.g. files/ONE/shadow.one) */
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

export interface BackupDiffSummary {
  addedMods: string[];
  removedMods: string[];
  enabledChanged: {folderName: string; before: boolean; after: boolean}[];
  codesAdded: string[];
  codesRemoved: string[];
  orderChanged: boolean;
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
  backups: BackupSnapshot[];
  originalConfigToml: string;
  hasUnsavedChanges: boolean;
  lastSavedAt: string | null;
  lastBackupId: string | null;
}

export type ActiveTab = 'mods' | 'catalog' | 'codes' | 'backups' | 'sideload';
