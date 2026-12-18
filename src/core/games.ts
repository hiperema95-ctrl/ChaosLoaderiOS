import type {GameId, GameProfile, ShadowRecompCode} from './types';

export const COVER_IMAGES = {
  edgyiosLogoLocal: '/assets/edgyios-logo.jpg',
  edgyiosLogoGithub: 'https://raw.githubusercontent.com/hiperema95-ctrl/edgyios/main/ios/AppIcon.jpg',
  kronosiosLogoLocal: '/assets/kronosios-logo.jpg',
  kronosiosLogoGithub: 'https://raw.githubusercontent.com/hiperema95-ctrl/KronosiOS/main/ios/AppIcon.jpg',
  edgyiosCover: '/src/assets/images/edgyios_cover_art_1795788582534.jpg',
  appIcon: '/assets/chaosloader-logo.jpg',
} as const;

export const SUPPORTED_GAMES: GameProfile[] = [
  {
    id: 'edgyios',
    title: 'EdgyiOS',
    subtitle: 'Shadow The Hedgehog Recompiled · iOS',
    engine: 'FoxWorkshop/ShadowRecomp · SA Mod Manager',
    repoUrl: 'https://github.com/hiperema95-ctrl/edgyios',
    upstreamUrl: 'https://github.com/FoxWorkshop/ShadowRecomp',
    status: 'active',
    gameBananaId: 26416,
    gameBananaCatalogIds: [26416],
    gameBananaAltId: 6218,
    coverImage: COVER_IMAGES.edgyiosLogoLocal,
    coverImageFallback: COVER_IMAGES.edgyiosLogoGithub,
    accentColor: '#CC1414',
    defaultFolderName: 'ShadowRecomp',
    exportZipName: 'ShadowRecomp_EdgyiOS_ModApply.zip',
    oneClickSchemes: ['shthrmm'],
    liveContainerHint:
      'Feather (Su iPhone / EdgyiOS / ShadowRecomp) · LiveContainer (Documents / ShadowRecomp)',
    sentinelFiles: [
      'config.toml',
      'default.xbe',
      'GameData/default.xbe',
      'files/ONE/shadow.one',
      'mods/.modloader/profiles/profiles.json',
      'mods/.modloader/profiles/Default.json',
      'ModsConfig.toml',
    ],
    modLoaderFormat: 'sa-mod-manager',
  },
  {
    id: 'kronosios',
    title: 'KronosiOS',
    subtitle: "Sonic '06 Recompiled · iOS",
    engine: 'sonicnext-dev/MarathonRecomp · UMM / HMM',
    repoUrl: 'https://github.com/hiperema95-ctrl/KronosiOS',
    upstreamUrl: 'https://github.com/sonicnext-dev/MarathonRecomp',
    status: 'active',
    gameBananaId: 23176,
    gameBananaCatalogIds: [23176, 6836],
    gameBananaAltId: 6836,
    coverImage: COVER_IMAGES.kronosiosLogoLocal,
    coverImageFallback: COVER_IMAGES.kronosiosLogoGithub,
    accentColor: '#D97706',
    defaultFolderName: 'MarathonRecomp',
    exportZipName: 'MarathonRecomp_KronosiOS_ModApply.zip',
    oneClickSchemes: ['sonic06mm', 'hedgemm'],
    liveContainerHint:
      'Feather (Su iPhone / KronosiOS / MarathonRecomp) · LiveContainer (Documents / MarathonRecomp)',
    sentinelFiles: [
      'config.toml',
      'default.xex',
      'game/default.xex',
      'game/xenon/archives/system.arc',
      'mods/.modloader/profiles/profiles.json',
      'mods/.modloader/profiles/Default.json',
      'ModsConfig.toml',
    ],
    modLoaderFormat: 'hedgemodmanager',
  },
];

/**
 * REAL hidden Codes from FoxWorkshop/ShadowRecomp/ShadowRecomp/user/config_def.h
 * Read directly by ShadowRecomp ModLoader::Init() from Default.json -> EnabledCodes.
 */
export const DEFAULT_SHADOW_RECOMP_CODES: ShadowRecompCode[] = [
  {
    id: 'QuickBoot',
    name: 'Avvio Rapido (Quick Boot)',
    author: 'ShadowRecomp',
    category: 'Qualità della vita',
    description: 'Salta i loghi iniziali e carica subito il menu principale di Shadow The Hedgehog.',
    enabled: false,
  },
  {
    id: 'InfiniteLives',
    name: 'Vite Infinite',
    author: 'ShadowRecomp',
    category: 'Gameplay',
    description: 'Mantiene costanti le vite di Shadow durante tutta la partita.',
    enabled: false,
  },
  {
    id: 'InfiniteAmmo',
    name: 'Munizioni Infinite',
    author: 'ShadowRecomp',
    category: 'Gameplay',
    description: 'Le armi equipaggiate non consumano mai colpi.',
    enabled: false,
  },
  {
    id: 'AllStagesUnlocked',
    name: 'Tutti gli Stage Sbloccati',
    author: 'ShadowRecomp',
    category: 'Gameplay',
    description: 'Rende immediatamente selezionabili tutti gli stage in Select Mode.',
    enabled: false,
  },
  {
    id: 'EasyLastStoryUnlock',
    name: 'Sblocco Rapido Last Story',
    author: 'ShadowRecomp',
    category: 'Qualità della vita',
    description: 'Sblocca la Last Story senza dover completare tutti i 10 finali.',
    enabled: false,
  },
  {
    id: 'FillChaosControlGaugeOnInput',
    name: 'Ricarica Chaos Control',
    author: 'ShadowRecomp',
    category: 'Gameplay',
    description: 'Consente di riempire istantaneamente la barra Hero (Chaos Control).',
    enabled: false,
  },
  {
    id: 'FillChaosBlastGaugeOnInput',
    name: 'Ricarica Chaos Blast',
    author: 'ShadowRecomp',
    category: 'Gameplay',
    description: 'Consente di riempire istantaneamente la barra Dark (Chaos Blast).',
    enabled: false,
  },
  {
    id: 'AllPartnersCanHomingAttack',
    name: 'Homing Attack per Tutti i Partner',
    author: 'ShadowRecomp',
    category: 'Gameplay',
    description: 'Permette a tutti i personaggi partner di eseguire l’Homing Attack.',
    enabled: false,
  },
];

export function getDefaultCodesForGame(gameId: GameId): ShadowRecompCode[] {
  if (gameId === 'kronosios') {
    return [];
  }
  return DEFAULT_SHADOW_RECOMP_CODES.map((c) => ({...c}));
}

export function getGameProfile(id: string): GameProfile {
  return SUPPORTED_GAMES.find((g) => g.id === id) ?? SUPPORTED_GAMES[0];
}
