import {getDefaultCodesForGame, getGameProfile} from './games';
import type {
  BackupSnapshot,
  DirectoryDetectionResult,
  GameBananaMod,
  GameId,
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
 * Preserves ModID (e.g. `shthr.reloaded` for Shadow The Hedgehog Reloaded native patches).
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
    } else if (key === 'modid') {
      if (value) data.modId = value;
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

export function serializeModIni(
  mod: Pick<ModIniData, 'name' | 'author' | 'version' | 'description' | 'category' | 'modId' | 'gameBananaItemId' | 'includeDir0'>,
): string {
  const lines = [
    `Name=${mod.name}`,
    `Author=${mod.author || 'Community'}`,
    `Version=${mod.version || '1.0'}`,
    `Description=${(mod.description || 'Mod installata tramite Sonic iOS Mod Manager').replace(/\r?\n/g, ' ').slice(0, 240)}`,
    `Category=${mod.category || 'Mod'}`,
    `IncludeDir0=${mod.includeDir0 || '.'}`,
  ];
  if (mod.modId) {
    lines.push(`ModID=${mod.modId}`);
  }
  if (mod.gameBananaItemId) {
    lines.push(`GameBananaItemId=${mod.gameBananaItemId}`);
  }
  return lines.join('\n') + '\n';
}

export interface ArchiveInspection {
  suggestedFolderName: string;
  /** Sub-path inside the archive that contains mod.ini (e.g. "ShadowReloaded/" or "") */
  modRootPrefix: string;
  modIniText: string | null;
  parsedIni: ModIniData;
  hasDll: boolean;
  hasPlayableAssets: boolean;
  dllFiles: string[];
  assetPaths: string[];
  fileCount: number;
  iosCompatibility: 'full' | 'partial-no-dll';
}

/**
 * Inspects file paths from an unpacked archive to locate the real `mod.ini` directory,
 * verify ShadowRecomp playable assets (`game/`, `replace.ini`, `IncludeDir*`, `ModID`),
 * and flag Windows-only `.dll` files.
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

  // Locate shallowest mod.ini to normalize wrapper directories (e.g. ShadowReloaded/mod.ini or mods/ShadowReloaded/mod.ini)
  const modIniMatches = cleanPaths
    .filter((p) => /(^|\/)mod\.ini$/i.test(p))
    .sort((a, b) => a.split('/').length - b.split('/').length);

  let modRootPrefix = '';
  let strippedPaths = cleanPaths;
  let folderCandidate = sanitizeFolderName(archiveTitle.replace(/\.(zip|7z|rar)$/i, ''));

  if (modIniMatches.length > 0) {
    const iniPath = modIniMatches[0];
    const slashIdx = iniPath.lastIndexOf('/');
    if (slashIdx >= 0) {
      modRootPrefix = iniPath.slice(0, slashIdx + 1);
      const parts = modRootPrefix.slice(0, -1).split('/');
      const leaf = parts[parts.length - 1];
      if (leaf && leaf.toLowerCase() !== 'mods') {
        folderCandidate = sanitizeFolderName(leaf);
      }
      strippedPaths = cleanPaths
        .filter((p) => p.startsWith(modRootPrefix))
        .map((p) => p.slice(modRootPrefix.length));
    }
  } else {
    const topSegments = new Set(cleanPaths.map((p) => p.split('/')[0]));
    if (topSegments.size === 1) {
      const soleRoot = [...topSegments][0];
      if (cleanPaths.every((p) => p.includes('/'))) {
        modRootPrefix = `${soleRoot}/`;
        folderCandidate = sanitizeFolderName(soleRoot);
        strippedPaths = cleanPaths.map((p) => p.slice(soleRoot.length + 1));
      }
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

  const hasPlayableAssets =
    Boolean(parsedIni.modId) ||
    strippedPaths.some((p) => {
      const low = p.toLowerCase();
      return (
        low.startsWith('game/') ||
        low.includes('/game/') ||
        low.startsWith('xenon/') ||
        low.includes('/xenon/') ||
        low.startsWith('disk/') ||
        low.includes('/disk/') ||
        low.startsWith('work/') ||
        low.includes('/work/') ||
        low === 'replace.ini' ||
        low.endsWith('/replace.ini') ||
        low === 'colors.ini' ||
        low.endsWith('/colors.ini') ||
        low === 'config.ini' ||
        low.endsWith('/config.ini') ||
        low.endsWith('.one') ||
        low.endsWith('.afs') ||
        low.endsWith('.txd') ||
        low.endsWith('.arc') ||
        low.endsWith('.xma') ||
        low.endsWith('.wmv')
      );
    });

  return {
    suggestedFolderName: folderCandidate,
    modRootPrefix,
    modIniText: modIniContent ?? serializeModIni(parsedIni),
    parsedIni,
    hasDll: effectiveHasDll,
    hasPlayableAssets,
    dllFiles,
    assetPaths: strippedPaths,
    fileCount: strippedPaths.length,
    iosCompatibility: effectiveHasDll ? 'partial-no-dll' : 'full',
  };
}

/**
 * Resolves the real ShadowRecomp root subpath regardless of where the user picked:
 * - Feather standalone: `On My iPhone / EdgyiOS` (contains `ShadowRecomp/...`)
 * - LiveContainer: `LiveContainer / Data / Application / <UUID>` (contains `Documents/ShadowRecomp/...`) or `Documents` or `ShadowRecomp`
 * - Direct `ShadowRecomp` folder or `mods` subfolder
 */
export function resolveEdgyRootSubpath(folderName: string, relativePaths: string[]): string {
  const normalized = relativePaths.map((p) => p.replace(/\\/g, '/').replace(/^\/+/, ''));

  for (const p of normalized) {
    const matchDocs = p.match(/(?:^|\/)(Documents\/ShadowRecomp)(?:\/|$)/i);
    if (matchDocs) {
      const idx = p.toLowerCase().indexOf('documents/shadowrecomp');
      const prefix = p.slice(0, idx + 'Documents/ShadowRecomp'.length);
      // Strip top-level folderName if webkitRelativePath prepended it
      if (folderName && prefix.toLowerCase().startsWith(folderName.toLowerCase() + '/')) {
        return prefix.slice(folderName.length + 1);
      }
      return prefix;
    }
  }

  for (const p of normalized) {
    const matchSR = p.match(/(?:^|\/)(ShadowRecomp)(?:\/|$)/i);
    if (matchSR) {
      const idx = p.toLowerCase().indexOf('shadowrecomp');
      const prefix = p.slice(0, idx + 'ShadowRecomp'.length);
      if (folderName && prefix.toLowerCase() === folderName.toLowerCase()) {
        return '';
      }
      if (folderName && prefix.toLowerCase().startsWith(folderName.toLowerCase() + '/')) {
        return prefix.slice(folderName.length + 1);
      }
      return prefix;
    }
  }

  return '';
}

/**
 * Inspects relative paths from any picked EdgyiOS directory (Feather, LiveContainer, TrollStore, App File)
 * and resolves the exact ShadowRecomp root automatically.
 */
export function detectEdgyIOSFiles(
  folderName: string,
  relativePaths: string[],
): DirectoryDetectionResult {
  const normalized = relativePaths.map((p) => p.replace(/\\/g, '/').replace(/^\/+/, ''));
  const resolvedSubpath = resolveEdgyRootSubpath(folderName, normalized);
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

  const isShadowFolderName = /shadowrecomp|edgyios|gamedata|documents|mods/i.test(folderName);
  let confidence: 'high' | 'medium' | 'low' = 'low';
  if (detectedSentinels.length >= 2 || (detectedSentinels.length >= 1 && isShadowFolderName) || resolvedSubpath !== '') {
    confidence = 'high';
  } else if (detectedSentinels.length === 1 || modFolderSet.size > 0 || isShadowFolderName) {
    confidence = 'medium';
  }

  const displayLabel = resolvedSubpath ? `${folderName}/${resolvedSubpath}` : folderName || 'ShadowRecomp';

  return {
    connected: true,
    mode: 'folder',
    folderLabel: displayLabel,
    resolvedSubpath,
    containerPathHint: resolvedSubpath
      ? `${folderName}/${resolvedSubpath} (risolto automaticamente)`
      : `${folderName || 'ShadowRecomp'} (cartella EdgyiOS)`,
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
      resolvedSubpath: '',
      containerPathHint: 'Cartella EdgyiOS / ShadowRecomp (rilevata automaticamente)',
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

/**
 * Creates the single clean Base Restore Backup when EdgyiOS is first linked.
 */
export function createBaseBackupSnapshot(
  configToml = DEFAULT_CONFIG_TOML,
  nowIso?: string,
): BackupSnapshot {
  const createdAt = nowIso ?? new Date().toISOString();
  const baseFiles = buildShadowRecompFiles([], []);

  return {
    id: 'backup_base_originale',
    createdAt,
    label: 'Backup Base Originale (Versione Pulita)',
    isOriginal: true,
    reason: 'initial-scan',
    enabledModFolders: [],
    enabledCodeIds: [],
    modOrder: [],
    files: {
      profilesJson: baseFiles.profilesJson,
      defaultProfileJson: baseFiles.defaultProfileJson,
      modsConfigToml: baseFiles.modsConfigToml,
      configToml,
    },
  };
}

/**
 * Restores EdgyiOS cleanly back to the single Base Restore Backup:
 * removes all installed mods from the active list and disables all cheats/codes.
 * Users can re-download mods or re-enable codes whenever they want.
 */
export function restoreToBaseVersion(
  codes: ShadowRecompCode[],
  baseBackup: BackupSnapshot | null,
): {mods: InstalledMod[]; codes: ShadowRecompCode[]; configToml: string} {
  return {
    mods: [],
    codes: codes.map((c) => ({...c, enabled: false})),
    configToml: baseBackup?.files.configToml ?? DEFAULT_CONFIG_TOML,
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

/**
 * Deterministic fallback catalog based on real GameBanana Marathon Recompiled (23176) & Sonic '06 (6836) mods
 * in case upstream GameBanana is unreachable or offline.
 */
export const FALLBACK_KRONOS_GAMEBANANA_MODS: GameBananaMod[] = [
  {
    id: 50076,
    modelName: 'Mod',
    name: 'Sonic 2006 Legacy of Solaris',
    author: 'Legacy of Solaris Team',
    category: 'Overhauls',
    version: '1.3',
    likes: 842,
    views: 198400,
    dateAdded: '2026-08-15T12:00:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/50076',
    hasFiles: true,
  },
  {
    id: 416640,
    modelName: 'Mod',
    name: 'Complete Physics Overhaul',
    author: 'Sonic06Modding',
    category: 'Gameplay',
    version: '2.0',
    likes: 410,
    views: 64200,
    dateAdded: '2026-09-10T10:00:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/416640',
    hasFiles: true,
  },
  {
    id: 616041,
    modelName: 'Mod',
    name: 'Higher Quality FMVs (MarathonRecomp)',
    author: 'MarathonCommunity',
    category: 'Cutscenes',
    version: '1.0',
    likes: 128,
    views: 12450,
    dateAdded: '2026-10-02T14:00:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/616041',
    hasFiles: true,
  },
  {
    id: 458821,
    modelName: 'Mod',
    name: 'Khronos - Modding Helper',
    author: 'Brianuuu',
    category: 'Tools/Libraries',
    version: '1.5',
    likes: 265,
    views: 48300,
    dateAdded: '2026-09-22T09:00:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/458821',
    hasFiles: true,
  },
  {
    id: 493899,
    modelName: 'Mod',
    name: 'Reimagined Lighting',
    author: 'SoleannaVisuals',
    category: 'Effects/Graphics',
    version: '1.4',
    likes: 319,
    views: 51200,
    dateAdded: '2026-09-30T16:30:00.000Z',
    thumbnailUrl: '',
    profileUrl: 'https://gamebanana.com/mods/493899',
    hasFiles: true,
  },
];

export function getFallbackCatalogForGame(gameId: GameId): GameBananaMod[] {
  return gameId === 'kronosios' ? FALLBACK_KRONOS_GAMEBANANA_MODS : FALLBACK_GAMEBANANA_MODS;
}

export function createInitialDisconnectedState(gameId: GameId = 'edgyios'): WorkspaceState {
  const profile = getGameProfile(gameId);
  return {
    activeGameId: profile.id,
    directory: {
      connected: false,
      mode: 'none',
      folderLabel: '',
      resolvedSubpath: '',
      containerPathHint: profile.liveContainerHint,
      detectedSentinels: [],
      missingCoreAssets: [],
      confidence: 'low',
      hasExistingProfiles: false,
      hasExistingConfigToml: false,
      detectedModFolders: [],
    },
    mods: [],
    codes: getDefaultCodesForGame(profile.id),
    baseBackup: null,
    originalConfigToml: DEFAULT_CONFIG_TOML,
    hasUnsavedChanges: false,
    lastSavedAt: null,
  };
}

export function createDemoEdgyWorkspace(): WorkspaceState {
  const demoMods: InstalledMod[] = [
    {
      id: 'mod_demo_reloaded',
      folderName: 'Shadow_Reloaded',
      name: 'Shadow The Hedgehog Reloaded',
      author: 'dreamsyntax',
      version: '1.2.1',
      description: 'Overhaul completo di fisica, gameplay, telecamera e missioni con patch nativa ShadowRecomp (ModID=shthr.reloaded).',
      category: 'Overhauls/Extensions',
      modId: 'shthr.reloaded',
      enabled: true,
      source: 'gamebanana',
      gameBananaId: 741459,
      profileUrl: 'https://gamebanana.com/mods/741459',
      installedAt: '2026-11-22T15:30:00.000Z',
      fileCount: 142,
      sizeBytes: 124_186_588,
      hasDll: false,
      hasPlayableAssets: true,
      iosCompatibility: 'full',
      modIniRaw: serializeModIni({
        name: 'Shadow The Hedgehog Reloaded',
        author: 'dreamsyntax',
        version: '1.2.1',
        description: 'Overhaul completo per ShadowRecomp / EdgyiOS.',
        category: 'Overhauls/Extensions',
        modId: 'shthr.reloaded',
        gameBananaItemId: 741459,
      }),
      assetPaths: ['mod.ini', 'replace.ini', 'game/files/ONE/shadow.one'],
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
      hasPlayableAssets: true,
      iosCompatibility: 'full',
      modIniRaw: serializeModIni({
        name: '2A Shadow Improved (Game/Events)',
        author: 'ShadowRecomp Community',
        version: '1.4',
        description: 'Modello 3D migliorato per Shadow in gameplay ed eventi.',
        category: 'Models/Skins',
        gameBananaItemId: 744120,
      }),
      assetPaths: ['mod.ini', 'game/files/ONE/shadow.one', 'game/files/ONE/shadow_event.one'],
    },
  ];

  const demoCodes = getDefaultCodesForGame('edgyios');
  const baseBackup = createBaseBackupSnapshot(DEFAULT_CONFIG_TOML, '2026-11-26T18:00:00.000Z');

  return {
    activeGameId: 'edgyios',
    directory: {
      connected: true,
      mode: 'demo',
      folderLabel: 'EdgyiOS / ShadowRecomp (Demo)',
      resolvedSubpath: 'ShadowRecomp',
      containerPathHint: 'Su iPhone / EdgyiOS / ShadowRecomp (Feather o LiveContainer)',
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
    baseBackup,
    originalConfigToml: DEFAULT_CONFIG_TOML,
    hasUnsavedChanges: false,
    lastSavedAt: null,
  };
}

export interface OneClickModLink {
  targetGameId: GameId;
  downloadUrl: string;
  fileId: number | null;
  itemType: string;
  itemId: number | null;
}

const ONE_CLICK_SCHEME_MAP: ReadonlyArray<{prefix: string; gameId: GameId}> = [
  {prefix: 'shthrmm:', gameId: 'edgyios'},
  {prefix: 'sonic06mm:', gameId: 'kronosios'},
  {prefix: 'hedgemm:', gameId: 'kronosios'},
];

/**
 * Parses GameBanana 1-Click Install URLs for both EdgyiOS and KronosiOS:
 * - EdgyiOS: `shthrmm:https://gamebanana.com/mmdl/1900841,gb_itemtype:Mod,gb_itemid:741459`
 * - KronosiOS: `sonic06mm://https://gamebanana.com/mmdl/1870843,Mod,616041` or `hedgemm:...`
 */
export function parseOneClickModUrl(rawInput: string): OneClickModLink | null {
  const trimmed = rawInput.trim();
  if (!trimmed) return null;

  let decoded = trimmed;
  try {
    decoded = decodeURIComponent(trimmed);
  } catch {
    decoded = trimmed;
  }

  const lowerDecoded = decoded.toLowerCase();
  const matchedScheme = ONE_CLICK_SCHEME_MAP.find((entry) => lowerDecoded.startsWith(entry.prefix));
  if (!matchedScheme) return null;

  let payload = decoded.slice(matchedScheme.prefix.length);
  if (payload.toLowerCase().startsWith('//http://') || payload.toLowerCase().startsWith('//https://')) {
    payload = payload.slice(2);
  }

  const segments = payload
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);

  if (segments.length === 0) return null;

  let rawUrl = segments[0];
  if (rawUrl.toLowerCase().startsWith('http://')) {
    rawUrl = 'https://' + rawUrl.slice('http://'.length);
  }

  let parsedUrl: URL;
  try {
    parsedUrl = new URL(rawUrl);
  } catch {
    return null;
  }

  const host = parsedUrl.hostname.toLowerCase();
  if (parsedUrl.protocol !== 'https:' || (host !== 'gamebanana.com' && !host.endsWith('.gamebanana.com'))) {
    return null;
  }

  let itemType = 'Mod';
  let itemId: number | null = null;

  segments.slice(1).forEach((token, idx) => {
    const low = token.toLowerCase();
    if (low.startsWith('gb_itemtype:')) {
      const candidate = token.slice('gb_itemtype:'.length).trim();
      if (/^[a-zA-Z]+$/.test(candidate)) itemType = candidate;
    } else if (low.startsWith('gb_itemid:')) {
      const num = Number.parseInt(token.slice('gb_itemid:'.length).trim(), 10);
      if (Number.isFinite(num) && num > 0) itemId = num;
    } else if (idx === 0 && /^[a-zA-Z]+$/.test(token)) {
      itemType = token;
    } else if (/^\d+$/.test(token) && itemId === null) {
      const num = Number.parseInt(token, 10);
      if (Number.isFinite(num) && num > 0) itemId = num;
    }
  });

  let fileId: number | null = null;
  const pathParts = parsedUrl.pathname.split('/').filter(Boolean);
  if (pathParts.length >= 2) {
    const marker = pathParts[pathParts.length - 2].toLowerCase();
    const last = pathParts[pathParts.length - 1];
    if ((marker === 'mmdl' || marker === 'dl') && /^\d+$/.test(last)) {
      const num = Number.parseInt(last, 10);
      if (Number.isFinite(num) && num > 0) fileId = num;
    }
  }

  return {
    targetGameId: matchedScheme.gameId,
    downloadUrl: parsedUrl.toString(),
    fileId,
    itemType,
    itemId,
  };
}

