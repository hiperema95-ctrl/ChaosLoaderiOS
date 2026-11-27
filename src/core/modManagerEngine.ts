import {DEFAULT_SHADOW_RECOMP_CODES} from './games';
import type {
  BackupDiffSummary,
  BackupSnapshot,
  DirectoryDetectionResult,
  GameBananaMod,
  GeneratedConfigFiles,
  InstalledMod,
  ModIniData,
  ShadowRecompCode,
  WorkspaceState,
} from './types';

export const DEFAULT_CONFIG_TOML = `[Video]
Fullscreen = true
VSync = true
MaxRefreshRate = 120
AspectRatio = "19.5:9"

[Audio]
MasterVolume = 1.0
MusicVolume = 0.85
VoiceVolume = 1.0

[iOS]
TouchGamepad = true
CoreHaptics = true
`;

export function sanitizeFolderName(raw: string): string {
  const cleaned = raw
    .trim()
    .replace(/[^a-zA-Z0-9._-\s]/g, '')
    .replace(/\s+/g, '_')
    .replace(/_+/g, '_')
    .replace(/^[_.-]+|[_.-]+$/g, '');
  return cleaned.slice(0, 64) || 'Custom_Mod';
}

export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

/**
 * Parses standard SA Mod Manager / ShadowRecomp `mod.ini` files.
 * Supports both INI sections ([Desc], [Main], [Update]) and flat key=value lines
 * (matching EdgyiOS ios_mod_manager.mm and ShadowRecomp mod_loader.cpp).
 */
export function parseModIni(content: string, fallbackFolderName = 'Unnamed_Mod'): ModIniData {
  const data: ModIniData = {
    name: fallbackFolderName.replace(/_/g, ' '),
    author: 'Community',
    version: '1.0',
    description: '',
    category: 'Generale',
    raw: content,
  };

  const lines = content.split(/\r?\n/);
  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line || line.startsWith(';') || line.startsWith('#') || (line.startsWith('[') && line.endsWith(']'))) {
      continue;
    }
    const eqIndex = line.indexOf('=');
    if (eqIndex <= 0) continue;

    const key = line.slice(0, eqIndex).trim().toLowerCase();
    let value = line.slice(eqIndex + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
      value = value.slice(1, -1);
    }

    if (key === 'name' || key === 'title') {
      if (value) data.name = value;
    } else if (key === 'author') {
      if (value) data.author = value;
    } else if (key === 'version') {
      if (value) data.version = value;
    } else if (key === 'description') {
      data.description = value;
    } else if (key === 'category') {
      if (value) data.category = value;
    } else if (key === 'dllfile') {
      if (value) data.dllFile = value;
    } else if (key === 'gamebananaitemid' || key === 'itemid') {
      const parsed = Number.parseInt(value, 10);
      if (Number.isInteger(parsed) && parsed > 0) data.gameBananaItemId = parsed;
    } else if (key === 'includedir0') {
      if (value) data.includeDir0 = value;
    } else if (key === 'updateserver') {
      if (value) data.updateServer = value;
    }
  }

  return data;
}

export function serializeModIni(mod: Pick<ModIniData, 'name' | 'author' | 'version' | 'description' | 'category' | 'gameBananaItemId' | 'includeDir0'>): string {
  const lines = [
    `Name=${mod.name}`,
    `Author=${mod.author || 'Community'}`,
    `Version=${mod.version || '1.0'}`,
    `Description=${(mod.description || 'Mod installata tramite Sonic iOS Mod Manager').replace(/\r?\n/g, ' ').slice(0, 240)}`,
    `Category=${mod.category || 'Mod'}`,
    `IncludeDir0=${mod.includeDir0 || '.'}`,
  ];
  if (mod.gameBananaItemId) {
    lines.push(`GameBananaItemId=${mod.gameBananaItemId}`);
  }
  return lines.join('\n') + '\n';
}

export interface ArchiveInspection {
  suggestedFolderName: string;
  modIniText: string | null;
  parsedIni: ModIniData;
  hasDll: boolean;
  dllFiles: string[];
  assetPaths: string[];
  fileCount: number;
  iosCompatibility: 'full' | 'partial-no-dll';
}

/**
 * Inspects file paths from an unpacked ZIP or imported mod folder to locate mod.ini,
 * check for Windows-only .dll files (incompatible with iOS arm64 Zero-JIT), and normalize asset paths.
 */
export function inspectArchiveEntries(
  relativePaths: string[],
  modIniContent: string | null,
  archiveTitle: string,
): ArchiveInspection {
  const cleanPaths = relativePaths
    .map((p) => p.replace(/\\/g, '/').replace(/^\/+/, ''))
    .filter((p) => p.length > 0 && !p.endsWith('/') && !p.startsWith('__MACOSX/'));

  const dllFiles = cleanPaths.filter((p) => p.toLowerCase().endsWith('.dll'));
  const hasDll = dllFiles.length > 0;

  // Detect if archive wraps everything inside a single top-level folder
  const topSegments = new Set(cleanPaths.map((p) => p.split('/')[0]));
  let strippedPaths = cleanPaths;
  let folderCandidate = sanitizeFolderName(archiveTitle.replace(/\.(zip|7z|rar)$/i, ''));

  if (topSegments.size === 1) {
    const soleRoot = [...topSegments][0];
    if (cleanPaths.every((p) => p.includes('/'))) {
      folderCandidate = sanitizeFolderName(soleRoot);
      strippedPaths = cleanPaths.map((p) => p.slice(soleRoot.length + 1));
    }
  }

  const parsedIni = modIniContent
    ? parseModIni(modIniContent, folderCandidate)
    : {
        name: archiveTitle.replace(/\.(zip|7z|rar)$/i, '').replace(/[_-]+/g, ' '),
        author: 'Community',
        version: '1.0',
        description: 'Pacchetto mod importato per EdgyiOS / ShadowRecomp.',
        category: 'Mod',
      };

  const iniMentionsDll = Boolean(parsedIni.dllFile && parsedIni.dllFile.trim().length > 0);
  const effectiveHasDll = hasDll || iniMentionsDll;

  return {
    suggestedFolderName: folderCandidate,
    modIniText: modIniContent ?? serializeModIni(parsedIni),
    parsedIni,
    hasDll: effectiveHasDll,
    dllFiles,
    assetPaths: strippedPaths,
    fileCount: strippedPaths.length,
    iosCompatibility: effectiveHasDll ? 'partial-no-dll' : 'full',
  };
}

/**
 * Inspects relative paths from a picked directory to recognize an EdgyiOS / ShadowRecomp installation.
 * Oriented strictly around https://github.com/hiperema95-ctrl/edgyios file layout.
 */
export function detectEdgyIOSFiles(
  folderName: string,
  relativePaths: string[],
): DirectoryDetectionResult {
  const normalized = relativePaths.map((p) => p.replace(/\\/g, '/').replace(/^\/+/, ''));
  const lowerSet = new Set(normalized.map((p) => p.toLowerCase()));

  const hasExactOrNested = (suffix: string) => {
    const low = suffix.toLowerCase();
    for (const p of lowerSet) {
      if (p === low || p.endsWith('/' + low)) return true;
    }
    return false;
  };

  const sentinelCandidates = [
    'config.toml',
    'default.xbe',
    'GameData/default.xbe',
    'files/ONE/shadow.one',
    'files/ONE/stage0100.one',
    'files/ADX/s_bgm.afs',
    'mods/.modloader/profiles/profiles.json',
    'mods/.modloader/profiles/Default.json',
    'ModsConfig.toml',
  ];

  const detectedSentinels = sentinelCandidates.filter((s) => hasExactOrNested(s));

  const requiredAssets = ['default.xbe', 'files/ONE/shadow.one', 'files/ADX/s_bgm.afs'];
  const missingCoreAssets = requiredAssets.filter((req) => !hasExactOrNested(req));

  // Discover mod folders under mods/<Folder>/mod.ini
  const modFolderSet = new Set<string>();
  for (const p of normalized) {
    const match = p.match(/(?:^|\/)mods\/([^/]+)\/mod\.ini$/i);
    if (match && match[1] && match[1] !== '.modloader') {
      modFolderSet.add(match[1]);
    }
  }

  const hasExistingProfiles =
    hasExactOrNested('mods/.modloader/profiles/Default.json') ||
    hasExactOrNested('mods/.modloader/profiles/profiles.json');
  const hasExistingConfigToml = hasExactOrNested('config.toml');

  const isShadowFolderName = /shadowrecomp|edgyios|gamedata|mods/i.test(folderName);
  let confidence: 'high' | 'medium' | 'low' = 'low';
  if (detectedSentinels.length >= 2 || (detectedSentinels.length >= 1 && isShadowFolderName)) {
    confidence = 'high';
  } else if (detectedSentinels.length === 1 || modFolderSet.size > 0 || isShadowFolderName) {
    confidence = 'medium';
  }

  return {
    connected: true,
    mode: 'folder',
    folderLabel: folderName || 'ShadowRecomp',
    containerPathHint: `LiveContainer/Data/Application/<EdgyiOS-UUID>/Documents/${folderName || 'ShadowRecomp'}`,
    detectedSentinels,
    missingCoreAssets,
    confidence,
    hasExistingProfiles,
    hasExistingConfigToml,
    detectedModFolders: [...modFolderSet].sort(),
  };
}

/**
 * Validates a single sentinel file selected from the iOS Files picker to identify the EdgyiOS game directory.
 */
export function detectSentinelFile(filename: string): {
  valid: boolean;
  reason: string;
  detection?: DirectoryDetectionResult;
} {
  const clean = filename.trim();
  const lower = clean.toLowerCase();
  const accepted = ['config.toml', 'default.xbe', 'profiles.json', 'default.json', 'modsconfig.toml', 'shadow.one'];

  if (!accepted.includes(lower)) {
    return {
      valid: false,
      reason: `File "${clean}" non riconosciuto come marcatore EdgyiOS. Scegli config.toml, default.xbe, Default.json, profiles.json oppure ModsConfig.toml.`,
    };
  }

  return {
    valid: true,
    reason: `Cartella EdgyiOS identificata tramite il file marcatore ${clean}.`,
    detection: {
      connected: true,
      mode: 'sentinel-file',
      folderLabel: 'ShadowRecomp (via ' + clean + ')',
      containerPathHint: 'LiveContainer/Data/Application/<EdgyiOS-UUID>/Documents/ShadowRecomp',
      detectedSentinels: [clean],
      missingCoreAssets: lower === 'default.xbe' ? [] : ['Verifica file Xbox in GameData/'],
      confidence: 'high',
      hasExistingProfiles: lower === 'default.json' || lower === 'profiles.json',
      hasExistingConfigToml: lower === 'config.toml',
      detectedModFolders: [],
    },
  };
}

/**
 * Generates the exact configuration files read by FoxWorkshop/ShadowRecomp & EdgyiOS:
 * - mods/.modloader/profiles/profiles.json
 * - mods/.modloader/profiles/Default.json  ({ "EnabledMods": [...], "EnabledCodes": [...] })
 * - ModsConfig.toml (for ShadowRecompLauncherView.swift sync)
 */
export function buildShadowRecompFiles(
  mods: InstalledMod[],
  codes: ShadowRecompCode[],
): GeneratedConfigFiles {
  const enabledMods = mods.filter((m) => m.enabled).map((m) => m.folderName);
  const enabledCodes = codes.filter((c) => c.enabled).map((c) => c.id);

  const profilesJson = JSON.stringify(
    {
      ProfileIndex: 0,
      ProfilesList: [
        {
          Name: 'Default',
          Filename: 'Default.json',
        },
      ],
    },
    null,
    2,
  );

  const defaultProfileJson = JSON.stringify(
    {
      EnabledMods: enabledMods,
      EnabledCodes: enabledCodes,
    },
    null,
    2,
  );

  const activeListToml = enabledMods.map((folder) => `  "${folder}"`).join(',\n');
  const modsConfigToml = `[System]
MaxRefreshRate = 120
Widescreen19_5_9 = true
TouchGamepad = true

[Mods]
ActiveMods = [
${activeListToml}
]
`;

  return {
    profilesJson,
    defaultProfileJson,
    modsConfigToml,
  };
}

export function createBackupSnapshot(
  mods: InstalledMod[],
  codes: ShadowRecompCode[],
  options: {
    label: string;
    isOriginal: boolean;
    reason: BackupSnapshot['reason'];
    configToml?: string;
    nowIso?: string;
  },
): BackupSnapshot {
  const generated = buildShadowRecompFiles(mods, codes);
  const createdAt = options.nowIso ?? new Date().toISOString();
  const shortId = createdAt.replace(/[^0-9]/g, '').slice(0, 14) + '_' + Math.random().toString(36).slice(2, 6);

  return {
    id: `bkp_${shortId}`,
    createdAt,
    label: options.label,
    isOriginal: options.isOriginal,
    reason: options.reason,
    enabledModFolders: mods.filter((m) => m.enabled).map((m) => m.folderName),
    enabledCodeIds: codes.filter((c) => c.enabled).map((c) => c.id),
    modOrder: mods.map((m) => m.folderName),
    files: {
      profilesJson: generated.profilesJson,
      defaultProfileJson: generated.defaultProfileJson,
      modsConfigToml: generated.modsConfigToml,
      configToml: options.configToml ?? DEFAULT_CONFIG_TOML,
    },
  };
}

export function restoreBackupSnapshot(
  currentMods: InstalledMod[],
  currentCodes: ShadowRecompCode[],
  snapshot: BackupSnapshot,
): {mods: InstalledMod[]; codes: ShadowRecompCode[]} {
  const enabledModSet = new Set(snapshot.enabledModFolders);
  const enabledCodeSet = new Set(snapshot.enabledCodeIds);
  const orderIndex = new Map(snapshot.modOrder.map((folder, idx) => [folder, idx]));

  const restoredMods = [...currentMods]
    .sort((a, b) => {
      const ia = orderIndex.has(a.folderName) ? orderIndex.get(a.folderName)! : Number.MAX_SAFE_INTEGER;
      const ib = orderIndex.has(b.folderName) ? orderIndex.get(b.folderName)! : Number.MAX_SAFE_INTEGER;
      return ia - ib;
    })
    .map((m) => ({
      ...m,
      enabled: enabledModSet.has(m.folderName),
    }));

  const restoredCodes = currentCodes.map((c) => ({
    ...c,
    enabled: enabledCodeSet.has(c.id),
  }));

  return {mods: restoredMods, codes: restoredCodes};
}

export function computeBackupDiff(
  currentMods: InstalledMod[],
  currentCodes: ShadowRecompCode[],
  snapshot: BackupSnapshot,
): BackupDiffSummary {
  const snapModSet = new Set(snapshot.modOrder);
  const snapEnabledSet = new Set(snapshot.enabledModFolders);
  const snapCodeSet = new Set(snapshot.enabledCodeIds);

  const curModFolders = currentMods.map((m) => m.folderName);
  const curModSet = new Set(curModFolders);
  const curCodeEnabled = new Set(currentCodes.filter((c) => c.enabled).map((c) => c.id));

  const addedMods = curModFolders.filter((f) => !snapModSet.has(f));
  const removedMods = snapshot.modOrder.filter((f) => !curModSet.has(f));

  const enabledChanged: BackupDiffSummary['enabledChanged'] = [];
  for (const m of currentMods) {
    if (snapModSet.has(m.folderName)) {
      const before = snapEnabledSet.has(m.folderName);
      if (before !== m.enabled) {
        enabledChanged.push({folderName: m.folderName, before, after: m.enabled});
      }
    }
  }

  const codesAdded = [...curCodeEnabled].filter((id) => !snapCodeSet.has(id));
  const codesRemoved = [...snapCodeSet].filter((id) => !curCodeEnabled.has(id));

  const commonCur = curModFolders.filter((f) => snapModSet.has(f));
  const commonSnap = snapshot.modOrder.filter((f) => curModSet.has(f));
  const orderChanged = commonCur.join('|') !== commonSnap.join('|');

  return {
    addedMods,
    removedMods,
    enabledChanged,
    codesAdded,
    codesRemoved,
    orderChanged,
  };
}

export function reorderMod(mods: InstalledMod[], id: string, direction: 'up' | 'down'): InstalledMod[] {
  const index = mods.findIndex((m) => m.id === id);
  if (index === -1) return mods;
  const targetIndex = direction === 'up' ? index - 1 : index + 1;
  if (targetIndex < 0 || targetIndex >= mods.length) return mods;
  const next = [...mods];
  const [moved] = next.splice(index, 1);
  next.splice(targetIndex, 0, moved);
  return next;
}

export function toggleMod(mods: InstalledMod[], id: string): InstalledMod[] {
  return mods.map((m) => (m.id === id ? {...m, enabled: !m.enabled} : m));
}

export function toggleCode(codes: ShadowRecompCode[], id: string): ShadowRecompCode[] {
  return codes.map((c) => (c.id === id ? {...c, enabled: !c.enabled} : c));
}

export function stageInstallMod(existingMods: InstalledMod[], newMod: InstalledMod): InstalledMod[] {
  const existingIdx = existingMods.findIndex(
    (m) =>
      (newMod.gameBananaId && m.gameBananaId === newMod.gameBananaId) ||
      m.folderName.toLowerCase() === newMod.folderName.toLowerCase(),
  );
  if (existingIdx >= 0) {
    const next = [...existingMods];
    next[existingIdx] = {...newMod, id: existingMods[existingIdx].id};
    return next;
  }
  return [newMod, ...existingMods];
}

export function removeMod(mods: InstalledMod[], id: string): InstalledMod[] {
  return mods.filter((m) => m.id !== id);
}

/**
 * Deterministic fallback catalog based on real GameBanana Shadow the Hedgehog (PC) ID 26416 mods
 * in case upstream GameBanana is unreachable or offline.
 */
export const FALLBACK_GAMEBANANA_MODS: GameBananaMod[] = [
  {
    id: 741459,
    modelName: 'Mod',
    name: 'Shadow The Hedgehog Reloaded',
    author: 'dreamsyntax',
    category: 'Overhauls/Extensions',
    version: '1.2.1',
    likes: 312,
    views: 19450,
    dateAdded: '2026-11-18T12:00:00.000Z',
    thumbnailUrl: 'https://images.gamebanana.com/img/ss/mods/530-90_6afaa95099008.jpg',
    profileUrl: 'https://gamebanana.com/mods/741459',
    hasFiles: true,
  },
  {
    id: 744120,
    modelName: 'Mod',
    name: '2A Shadow Improved (Game/Events)',
    author: 'Community ShadowRecomp',
    category: 'Models/Skins',
    version: '1.4',
    likes: 184,
    views: 9420,
    dateAdded: '2026-09-12T10:00:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/744120',
    hasFiles: true,
  },
  {
    id: 742851,
    modelName: 'Mod',
    name: 'GLOSS or NO GLOSS Material Pack',
    author: 'ChaosTextures',
    category: 'Effects/Graphics',
    version: '2.0',
    likes: 142,
    views: 7110,
    dateAdded: '2026-08-29T14:30:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/742851',
    hasFiles: true,
  },
  {
    id: 746280,
    modelName: 'Mod',
    name: 'Demo Intro + Who I Am Restoration',
    author: 'ARKArchives',
    category: 'Cutscenes/FMVs',
    version: '1.1',
    likes: 96,
    views: 4230,
    dateAdded: '2026-10-05T18:15:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/746280',
    hasFiles: true,
  },
  {
    id: 745724,
    modelName: 'Mod',
    name: 'Shadow Retranslated Recomp Port',
    author: 'TranslationTeam',
    category: 'Translations',
    version: '1.3',
    likes: 215,
    views: 11850,
    dateAdded: '2026-10-01T09:00:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/745724',
    hasFiles: true,
  },
  {
    id: 96216,
    modelName: 'Sound',
    name: 'Radio Filter Restoration',
    author: 'AudioForge',
    category: 'Other/Misc',
    version: '1.0',
    likes: 78,
    views: 3190,
    dateAdded: '2026-09-21T16:45:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/sounds/96216',
    hasFiles: true,
  },
  {
    id: 741742,
    modelName: 'Mod',
    name: 'Beta Voicelines Restored Pack',
    author: 'WestopolisModder',
    category: 'Cutscenes/FMVs',
    version: '1.2',
    likes: 163,
    views: 8340,
    dateAdded: '2026-08-18T11:20:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/741742',
    hasFiles: true,
  },
];

export function createInitialDisconnectedState(): WorkspaceState {
  return {
    activeGameId: 'edgyios',
    directory: {
      connected: false,
      mode: 'none',
      folderLabel: '',
      containerPathHint: 'LiveContainer/Data/Application/<EdgyiOS-UUID>/Documents/ShadowRecomp',
      detectedSentinels: [],
      missingCoreAssets: [],
      confidence: 'low',
      hasExistingProfiles: false,
      hasExistingConfigToml: false,
      detectedModFolders: [],
    },
    mods: [],
    codes: DEFAULT_SHADOW_RECOMP_CODES.map((c) => ({...c})),
    backups: [],
    originalConfigToml: DEFAULT_CONFIG_TOML,
    hasUnsavedChanges: false,
    lastSavedAt: null,
    lastBackupId: null,
  };
}

export function createDemoEdgyWorkspace(): WorkspaceState {
  const demoMods: InstalledMod[] = [
    {
      id: 'mod_demo_hd_ui',
      folderName: 'EdgyiOS_HD_HUD_Pack',
      name: 'HD HUD & Icone ProMotion',
      author: 'Community EdgyiOS',
      version: '1.2',
      description: 'Texture ad alta definizione per HUD, icone Chaos Blast e indicatori di missione ottimizzate per schermi Retina.',
      category: 'GUIs',
      enabled: true,
      source: 'existing',
      installedAt: '2026-11-20T12:00:00.000Z',
      fileCount: 18,
      sizeBytes: 14_820_000,
      hasDll: false,
      iosCompatibility: 'full',
      modIniRaw: serializeModIni({
        name: 'HD HUD & Icone ProMotion',
        author: 'Community EdgyiOS',
        version: '1.2',
        description: 'Texture ad alta definizione per HUD, icone Chaos Blast e indicatori di missione.',
        category: 'GUIs',
      }),
      assetPaths: ['mod.ini', 'files/TXD/hud_main.txd', 'files/TXD/chaos_gauge.txd'],
    },
    {
      id: 'mod_demo_2a_shadow',
      folderName: '2A_Shadow_Improved',
      name: '2A Shadow Improved (Game/Events)',
      author: 'ShadowRecomp Community',
      version: '1.4',
      description: 'Migliora il modello 3D di Shadow, i riflessi delle Air Shoes e le espressioni facciali in gioco e nelle cutscene.',
      category: 'Models/Skins',
      enabled: true,
      source: 'gamebanana',
      gameBananaId: 744120,
      profileUrl: 'https://gamebanana.com/mods/744120',
      installedAt: '2026-11-22T15:30:00.000Z',
      fileCount: 12,
      sizeBytes: 8_450_000,
      hasDll: false,
      iosCompatibility: 'full',
      modIniRaw: serializeModIni({
        name: '2A Shadow Improved (Game/Events)',
        author: 'ShadowRecomp Community',
        version: '1.4',
        description: 'Modello 3D migliorato per Shadow in gameplay ed eventi.',
        category: 'Models/Skins',
        gameBananaItemId: 744120,
      }),
      assetPaths: ['mod.ini', 'files/ONE/shadow.one', 'files/ONE/shadow_event.one'],
    },
    {
      id: 'mod_demo_radio_audio',
      folderName: 'Radio_Filter_Restoration',
      name: 'Radio Filter Restoration',
      author: 'AudioForge',
      version: '1.0',
      description: 'Ripristina l’effetto filtro radio originale sulle comunicazioni GUN e Dr. Eggman durante i livelli.',
      category: 'Audio',
      enabled: false,
      source: 'gamebanana',
      gameBananaId: 96216,
      profileUrl: 'https://gamebanana.com/sounds/96216',
      installedAt: '2026-11-24T09:15:00.000Z',
      fileCount: 6,
      sizeBytes: 4_120_000,
      hasDll: false,
      iosCompatibility: 'full',
      modIniRaw: serializeModIni({
        name: 'Radio Filter Restoration',
        author: 'AudioForge',
        version: '1.0',
        description: 'Filtro radio originale per le comunicazioni in missione.',
        category: 'Audio',
        gameBananaItemId: 96216,
      }),
      assetPaths: ['mod.ini', 'files/ADX/s_voice_radio.afs'],
    },
  ];

  const demoCodes = DEFAULT_SHADOW_RECOMP_CODES.map((c) => ({...c}));
  const initialBackup = createBackupSnapshot(demoMods, demoCodes, {
    label: 'Backup Originale (Pre-Modifiche)',
    isOriginal: true,
    reason: 'initial-scan',
    configToml: DEFAULT_CONFIG_TOML,
    nowIso: '2026-11-26T18:00:00.000Z',
  });

  return {
    activeGameId: 'edgyios',
    directory: {
      connected: true,
      mode: 'demo',
      folderLabel: 'ShadowRecomp (Ambiente Demo EdgyiOS)',
      containerPathHint: 'LiveContainer/Data/Application/EDGY-10S-DEMO/Documents/ShadowRecomp',
      detectedSentinels: [
        'config.toml',
        'default.xbe',
        'files/ONE/shadow.one',
        'mods/.modloader/profiles/profiles.json',
        'mods/.modloader/profiles/Default.json',
      ],
      missingCoreAssets: [],
      confidence: 'high',
      hasExistingProfiles: true,
      hasExistingConfigToml: true,
      detectedModFolders: demoMods.map((m) => m.folderName),
    },
    mods: demoMods,
    codes: demoCodes,
    backups: [initialBackup],
    originalConfigToml: DEFAULT_CONFIG_TOML,
    hasUnsavedChanges: false,
    lastSavedAt: null,
    lastBackupId: initialBackup.id,
  };
}
