import type {GameProfile, ShadowRecompCode} from './types';

export const COVER_IMAGES = {
  edgyiosLogoLocal: '/assets/edgyios-logo.jpg',
  edgyiosLogoGithub: 'https://raw.githubusercontent.com/hiperema95-ctrl/edgyios/main/ios/AppIcon.jpg',
  edgyiosCover: '/src/assets/images/edgyios_cover_art_1795788582534.jpg',
  appIcon: '/assets/edgyios-logo.jpg',
} as const;

export const SUPPORTED_GAMES: GameProfile[] = [
  {
    id: 'edgyios',
    title: 'EdgyiOS',
    subtitle: 'Shadow The Hedgehog Recompiled (iOS)',
    engine: 'FoxWorkshop/ShadowRecomp · SA Mod Manager',
    repoUrl: 'https://github.com/hiperema95-ctrl/edgyios',
    upstreamUrl: 'https://github.com/FoxWorkshop/ShadowRecomp',
    status: 'active',
    gameBananaId: 26416,
    gameBananaAltId: 6218,
    coverImage: COVER_IMAGES.edgyiosLogoLocal,
    accentColor: '#CC1414',
    defaultFolderName: 'ShadowRecomp',
    liveContainerHint: 'Feather (Su iPhone / EdgyiOS) · LiveContainer (Documents / ShadowRecomp) · qualsiasi cartella iOS',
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

export function getGameProfile(id: string): GameProfile {
  return SUPPORTED_GAMES.find((g) => g.id === id) ?? SUPPORTED_GAMES[0];
}
