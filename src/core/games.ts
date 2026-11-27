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
    liveContainerHint: 'Su iPhone / LiveContainer / Data / Application / <UUID-EdgyiOS> / Documents / ShadowRecomp',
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
 * Built-in codes embedded directly in FoxWorkshop/ShadowRecomp (toggled via SA Mod Manager Codes tab).
 * Critical for iOS arm64 Zero-JIT where external Windows x86/x64 .dll code mods cannot execute.
 */
export const DEFAULT_SHADOW_RECOMP_CODES: ShadowRecompCode[] = [
  {
    id: 'Widescreen16_9_Fix',
    name: 'Correzione Widescreen & HUD 19.5:9',
    author: 'ShadowRecomp Team',
    category: 'Grafica',
    description: 'Adatta campo visivo e proporzioni HUD agli schermi moderni iPhone e iPad senza deformare gli elementi 2D.',
    enabled: true,
  },
  {
    id: 'DisableMotionBlur',
    name: 'Disattiva Motion Blur Xbox',
    author: 'ShadowRecomp Team',
    category: 'Grafica',
    description: 'Rimuove la scia blur originale Xbox per una nitidezza massima su display ProMotion a 120Hz.',
    enabled: false,
  },
  {
    id: 'Unlock120FPSCap',
    name: 'Frame Rate Sbloccato (ProMotion 120Hz)',
    author: 'EdgyiOS / ShadowRecomp',
    category: 'Grafica',
    description: 'Consente il rendering fluido oltre i 60 FPS sui dispositivi iOS compatibili con Metal 3.',
    enabled: true,
  },
  {
    id: 'InstantHomingAttack',
    name: 'Homing Attack Reattivo',
    author: 'Community Codes',
    category: 'Gameplay',
    description: 'Riduce il ritardo di aggancio del bersaglio rendendo i salti concatenati più precisi col controller touch.',
    enabled: false,
  },
  {
    id: 'KeepWeaponsAcrossStages',
    name: 'Mantieni Armi tra gli Stage',
    author: 'Community Codes',
    category: 'Gameplay',
    description: 'Conserva l’arma equipaggiata al passaggio di livello invece di azzerarla al caricamento.',
    enabled: false,
  },
  {
    id: 'NoMissionHints',
    name: 'Disattiva Interruzioni Suggerimenti',
    author: 'Community Codes',
    category: 'Qualità della vita',
    description: 'Silenzia i dialoghi ripetitivi dei partner durante il completamento delle missioni Hero/Dark.',
    enabled: false,
  },
  {
    id: 'RestoreBetaAudioMix',
    name: 'Bilanciamento Audio Musica/Voci',
    author: 'Community Codes',
    category: 'Audio',
    description: 'Bilancia il volume della colonna sonora rispetto agli effetti sonori per l’ascolto in cuffia su iOS.',
    enabled: false,
  },
];

export function getGameProfile(id: string): GameProfile {
  return SUPPORTED_GAMES.find((g) => g.id === id) ?? SUPPORTED_GAMES[0];
}
