export type SupportedLang = 'it' | 'en' | 'es' | 'fr' | 'de' | 'pt' | 'ja' | 'zh' | 'ko' | 'ru';
export type LanguagePreference = 'auto' | SupportedLang;

export const LANGUAGE_STORAGE_KEY = 'chaosloaderios_language_override';

export const LANGUAGE_OPTIONS: ReadonlyArray<{code: SupportedLang; flag: string; label: string}> = [
  {code: 'it', flag: '🇮🇹', label: 'Italiano'},
  {code: 'en', flag: '🇬🇧', label: 'English'},
  {code: 'es', flag: '🇪🇸', label: 'Español'},
  {code: 'fr', flag: '🇫🇷', label: 'Français'},
  {code: 'de', flag: '🇩🇪', label: 'Deutsch'},
  {code: 'pt', flag: '🇧🇷', label: 'Português'},
  {code: 'ja', flag: '🇯🇵', label: '日本語'},
  {code: 'zh', flag: '🇨🇳', label: '中文'},
  {code: 'ko', flag: '🇰🇷', label: '한국어'},
  {code: 'ru', flag: '🇷🇺', label: 'Русский'},
];

const REGION_TO_LANG: Record<string, SupportedLang> = {
  IT: 'it',
  SM: 'it',
  VA: 'it',
  ES: 'es',
  MX: 'es',
  AR: 'es',
  CO: 'es',
  CL: 'es',
  PE: 'es',
  VE: 'es',
  EC: 'es',
  FR: 'fr',
  MC: 'fr',
  DE: 'de',
  AT: 'de',
  LI: 'de',
  BR: 'pt',
  PT: 'pt',
  JP: 'ja',
  CN: 'zh',
  TW: 'zh',
  HK: 'zh',
  MO: 'zh',
  KR: 'ko',
  RU: 'ru',
  BY: 'ru',
  KZ: 'ru',
  US: 'en',
  GB: 'en',
  AU: 'en',
  NZ: 'en',
  IE: 'en',
};

const LANG_CODES: ReadonlySet<string> = new Set(['it', 'en', 'es', 'fr', 'de', 'pt', 'ja', 'zh', 'ko', 'ru']);

export function resolveLanguageFromLocale(localeTag: string): SupportedLang {
  const cleaned = localeTag.trim();
  if (!cleaned) return 'en';

  const parts = cleaned.replace(/_/g, '-').split('-');
  const langPart = (parts[0] || '').toLowerCase();
  const regionPart = parts.find((p, idx) => idx > 0 && p.length === 2)?.toUpperCase();

  if (regionPart === 'CH') {
    if (langPart === 'it') return 'it';
    if (langPart === 'fr') return 'fr';
    return 'de';
  }
  if (regionPart === 'CA') {
    return langPart === 'fr' ? 'fr' : 'en';
  }
  if (regionPart && REGION_TO_LANG[regionPart]) {
    return REGION_TO_LANG[regionPart];
  }
  if (LANG_CODES.has(langPart)) {
    return langPart as SupportedLang;
  }
  return 'en';
}

export function getLanguagePreference(): LanguagePreference {
  if (typeof window !== 'undefined') {
    try {
      const saved = window.localStorage.getItem(LANGUAGE_STORAGE_KEY)?.toLowerCase();
      if (saved && saved !== 'auto' && LANG_CODES.has(saved)) {
        return saved as SupportedLang;
      }
    } catch {
      // Ignore storage errors
    }
  }
  return 'auto';
}

export function setLanguagePreference(pref: LanguagePreference): void {
  if (typeof window !== 'undefined') {
    try {
      window.localStorage.setItem(LANGUAGE_STORAGE_KEY, pref);
    } catch {
      // Ignore storage errors
    }
  }
}

export function getAppLanguage(): SupportedLang {
  if (typeof window !== 'undefined') {
    const pref = getLanguagePreference();
    if (pref !== 'auto') {
      return pref;
    }
    const queryLang = new URLSearchParams(window.location.search).get('lang')?.toLowerCase();
    if (queryLang && LANG_CODES.has(queryLang)) {
      return queryLang as SupportedLang;
    }
    const navLocale = window.navigator.languages?.[0] || window.navigator.language || '';
    if (navLocale) {
      return resolveLanguageFromLocale(navLocale);
    }
  }
  return 'en';
}

export interface WebTranslations {
  gameSelectHeader: string;
  edgyMenuHeader: string;
  chooseGame: string;
  gamesBack: string;
  installedModsMenu: string;
  modCatalogMenu: string;
  installedModsLabel: string;
  modCatalogLabel: string;
  activeModsOf: (enabled: number, total: number) => string;
  unsavedSuffix: string;
  audioOn: string;
  audioOff: string;
  selectHint: string;
  backHint: string;
  save: string;
  saveDirty: string;
  close: string;
  done: string;
  // Catalog
  catalogTitle: string;
  catalogSubtitle: string;
  searchPlaceholder: string;
  searchBtn: string;
  refreshBtn: string;
  sortPopular: string;
  sortLiked: string;
  sortNewest: string;
  sortUpdated: string;
  categoryAll: string;
  showingMods: (shown: number, total: number) => string;
  noModsFound: string;
  noModsFoundHint: string;
  downloadBtn: string;
  reinstallBtn: string;
  detailsBtn: string;
  loadMoreBtn: string;
  loadingMoreBtn: string;
  goToInstalledMods: string;
  downloadableHeader: string;
  downloadAndInstallBtn: string;
  sevenZipNote: string;
  rarNote: string;
  openOnGameBanana: string;
  // Installed Mods
  searchInstalledPlaceholder: string;
  filterAll: (n: number) => string;
  filterActive: (n: number) => string;
  filterOff: (n: number) => string;
  importBtn: string;
  importingBtn: string;
  showDefaultJson: string;
  hideDefaultJson: string;
  noInstalledMods: string;
  noInstalledModsHint: string;
  openCatalogBtn: string;
  priorityHeader: string;
  codesHeader: (active: number) => string;
  codesSubtitle: string;
  codesSubtitleFor: (gameTitle: string) => string;
  unsavedChangesPending: string;
  undoChangesBtn: string;
  // Save modal
  savedTitle: string;
  savedTitleFor: (gameTitle: string) => string;
  savedStats: (mods: number, codes: number) => string;
  savedModsOnly: (mods: number) => string;
  profileUpdated: string;
  profileUpdatedFor: (folderName: string) => string;
  manualLaunchTitle: string;
  manualLaunchBody: string;
  manualLaunchBodyFor: (gameTitle: string) => string;
  exportZipBtn: string;
  preparingZipBtn: string;
  offlineBanner: string;
  cancelDownloadBtn: string;
  phaseQueued: string;
  phasePaused: string;
  pauseBtn: string;
  resumeBtn: string;
  startNowBtn: string;
  downloadQueueHeader: (count: number) => string;
  clearFinishedBtn: string;
  averageProgressLabel: string;
  languageTitle: string;
  languageAuto: string;
  creditsBtn: string;
  creditsTitle: string;
  creditsHowBuiltTitle: string;
  creditsHowBuiltBody: string;
  creditsReposTitle: string;
  creditsRepoEdgyiOS: string;
  creditsRepoKronosiOS: string;
  creditsRepoShadowRecomp: string;
  creditsRepoMarathonRecomp: string;
  creditsRepoSAModManager: string;
  creditsRepoITorrent: string;
  creditsRepoGameBanana: string;
  creditsLibrariesTitle: string;
  creditsLibPlzma: string;
  creditsLibUnrar: string;
  creditsLibAppleFrameworks: string;
  creditsLibBuildTools: string;
  creditsFooter: string;
  diagnosticLogsBtn: string;
  diagnosticLogsSubtitle: string;
  shareLogBtn: string;
  copyLogBtn: string;
  copiedLogBtn: string;
  refreshLogBtn: string;
  emptyLogPlaceholder: string;
}

const IT: WebTranslations = {
  gameSelectHeader: 'GAME SELECT',
  edgyMenuHeader: 'EDGYIOS MENU',
  chooseGame: 'SCEGLI GIOCO',
  gamesBack: 'GIOCHI',
  installedModsMenu: 'MOD INSTALLATE',
  modCatalogMenu: 'CATALOGO MOD',
  installedModsLabel: 'Mod Installate',
  modCatalogLabel: 'Catalogo Mod',
  activeModsOf: (e, t) => `${e} mod attive su ${t}`,
  unsavedSuffix: ' · Modifiche da salvare',
  audioOn: 'Audio',
  audioOff: 'Audio Off',
  selectHint: 'Seleziona',
  backHint: 'Indietro',
  save: 'SALVA',
  saveDirty: 'SALVA*',
  close: 'Chiudi',
  done: 'FATTO',
  catalogTitle: 'CATALOGO MOD GAMEBANANA',
  catalogSubtitle: 'Seleziona una mod per scaricarla con avanzamento in percentuale. Supporta .zip, .7z, .rar, ID (741459) o link diretto.',
  searchPlaceholder: 'Cerca per nome (es. Reloaded), ID (741459) o link GameBanana...',
  searchBtn: 'CERCA',
  refreshBtn: 'Aggiorna',
  sortPopular: 'Più scaricate',
  sortLiked: 'Più apprezzate',
  sortNewest: 'Più recenti',
  sortUpdated: 'Aggiornate',
  categoryAll: 'Tutte',
  showingMods: (s, t) => `Mostrate ${s} di ${t} mod su GameBanana`,
  noModsFound: 'NESSUNA MOD TROVATA',
  noModsFoundHint: 'Prova con un altro termine, incolla l’ID GameBanana (es. 741459) oppure seleziona la categoria Tutte.',
  downloadBtn: 'Scarica',
  reinstallBtn: 'Reinstalla',
  detailsBtn: 'Dettagli',
  loadMoreBtn: 'CARICA ALTRE MOD',
  loadingMoreBtn: 'CARICAMENTO...',
  goToInstalledMods: 'Vai a Mod Installate →',
  downloadableHeader: 'Pacchetti scaricabili (.zip, .7z e .rar supportati nativamente su iOS)',
  downloadAndInstallBtn: 'Scarica e Installa',
  sevenZipNote: 'Archivio .7z: estratto automaticamente con PLzmaSDK nell’app iOS nativa.',
  rarNote: 'Archivio .rar: estratto automaticamente (RAR/RAR5) nell’app iOS nativa.',
  openOnGameBanana: 'Apri pagina completa su GameBanana',
  searchInstalledPlaceholder: 'Cerca mod installate...',
  filterAll: (n) => `Tutte (${n})`,
  filterActive: (n) => `Attive (${n})`,
  filterOff: (n) => `Spente (${n})`,
  importBtn: 'Importa ZIP / mod.ini',
  importingBtn: 'Analisi archivio...',
  showDefaultJson: 'Anteprima Default.json',
  hideDefaultJson: 'Nascondi Default.json',
  noInstalledMods: 'NESSUNA MOD INSTALLATA',
  noInstalledModsHint: 'Vai nel Catalogo Mod per scaricare mod da GameBanana (inclusa Shadow Reloaded) oppure importa un pacchetto locale.',
  openCatalogBtn: 'APRI CATALOGO MOD',
  priorityHeader: 'Ordine di priorità (le mod in alto prevalgono in caso di file duplicati)',
  codesHeader: (n) => `CHEAT (${n} ATTIVI)`,
  codesSubtitle: 'Codici ufficiali nativi integrati in EdgyiOS (scritti in Default.json → EnabledCodes)',
  codesSubtitleFor: (game) => `Codici ufficiali nativi integrati in ${game} (scritti in Default.json → EnabledCodes)`,
  unsavedChangesPending: 'Modifiche non salvate: premi SALVA per confermare ed esportare.',
  undoChangesBtn: 'Annulla',
  savedTitle: 'MODIFICHE SALVATE SU EDGYIOS',
  savedTitleFor: (game) => `MODIFICHE SALVATE SU ${game.toUpperCase()}`,
  savedStats: (m, c) => `${m} mod attive · ${c} codici attivi`,
  savedModsOnly: (m) => `${m} mod attive`,
  profileUpdated: 'Profilo ShadowRecomp aggiornato',
  profileUpdatedFor: (folder) => `Profilo ${folder} aggiornato`,
  manualLaunchTitle: 'Avvio manuale:',
  manualLaunchBody: 'apri EdgyiOS direttamente dalla Home (Feather) oppure da LiveContainer per giocare con le mod salvate.',
  manualLaunchBodyFor: (game) =>
    `apri ${game} direttamente dalla Home (Feather) oppure da LiveContainer per giocare con le mod salvate.`,
  exportZipBtn: 'Esporta ZIP per File iOS',
  preparingZipBtn: 'Preparazione ZIP...',
  offlineBanner: 'Modalità offline — Dati locali e catalogo in cache attivi.',
  cancelDownloadBtn: 'Annulla',
  phaseQueued: 'In coda',
  phasePaused: 'In pausa',
  pauseBtn: 'Pausa',
  resumeBtn: 'Riprendi',
  startNowBtn: 'Avvia',
  downloadQueueHeader: (n) => `Coda download (${n})`,
  clearFinishedBtn: 'Pulisci',
  averageProgressLabel: 'Media',
  languageTitle: 'Lingua',
  languageAuto: 'Automatica (Dispositivo)',
  creditsBtn: 'Crediti del Progetto',
  creditsTitle: 'Crediti',
  creditsHowBuiltTitle: 'Come è stato sviluppato',
  creditsHowBuiltBody:
    "ChaosLoaderiOS è un'app iOS nativa scritta in SwiftUI e Swift 5.9, generata con XcodeGen e compilata tramite GitHub Actions per Feather e LiveContainer. Supporta EdgyiOS e KronosiOS con download in background (URLSession), Dynamic Island (ActivityKit/WidgetKit), 1-Click GameBanana (shthrmm:, sonic06mm:, hedgemm:) ed editor nativo configschema.xml.",
  creditsReposTitle: 'Repository e Progetti di Riferimento',
  creditsRepoEdgyiOS: 'Port nativo iOS di Shadow The Hedgehog creato da hiperema (app companion di ChaosLoaderiOS)',
  creditsRepoKronosiOS: "Port nativo iOS di Sonic the Hedgehog (2006) creato da hiperema (app companion di ChaosLoaderiOS)",
  creditsRepoShadowRecomp: 'Motore EdgyiOS e formato profili ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "Motore KronosiOS (Sonic '06) e codici/mod MarathonRecomp compatibili con ChaosLoaderiOS",
  creditsRepoSAModManager: 'Standard mod.ini, configschema.xml, config.ini e protocolli 1-Click (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Ispirazione architetturale per il keep-alive in background e aggiornamenti Dynamic Island in tempo reale',
  creditsRepoGameBanana: "Cataloghi live ShadowRecomp (26416), MarathonRecomp (23176) e Sonic '06 (6836), anteprime e download diretti",
  creditsLibrariesTitle: 'Librerie e Tecnologie Utilizzate',
  creditsLibPlzma: 'Decompressione nativa archivi .7z (LZMA / LZMA2) su iOS',
  creditsLibUnrar: 'Decompressione nativa archivi .rar (RAR4 / RAR5) su iOS (sola decompressione)',
  creditsLibAppleFrameworks: 'Interfaccia nativa iOS, URLSession in background e Dynamic Island',
  creditsLibBuildTools: 'Musica menu originale (Google Flow Music), sviluppo assistito (Google AI Studio) e build cloud IPA',
  creditsFooter: 'Creato con ❤️ da hiperema',
  diagnosticLogsBtn: 'Log Diagnostici',
  diagnosticLogsSubtitle: 'Dynamic Island, background e coda download (.log)',
  shareLogBtn: 'Esporta / Scarica .log',
  copyLogBtn: 'Copia',
  copiedLogBtn: 'Copiato!',
  refreshLogBtn: 'Aggiorna',
  emptyLogPlaceholder: 'Nessun evento registrato ancora.',
};

const EN: WebTranslations = {
  gameSelectHeader: 'GAME SELECT',
  edgyMenuHeader: 'EDGYIOS MENU',
  chooseGame: 'CHOOSE GAME',
  gamesBack: 'GAMES',
  installedModsMenu: 'INSTALLED MODS',
  modCatalogMenu: 'MOD CATALOG',
  installedModsLabel: 'Installed Mods',
  modCatalogLabel: 'Mod Catalog',
  activeModsOf: (e, t) => `${e} active mods of ${t}`,
  unsavedSuffix: ' · Unsaved changes',
  audioOn: 'Audio',
  audioOff: 'Audio Off',
  selectHint: 'Select',
  backHint: 'Back',
  save: 'SAVE',
  saveDirty: 'SAVE*',
  close: 'Close',
  done: 'DONE',
  catalogTitle: 'GAMEBANANA MOD CATALOG',
  catalogSubtitle: 'Select a mod to download with live percentage progress. Supports .zip, .7z, .rar, ID (741459), or direct URL.',
  searchPlaceholder: 'Search by name (e.g. Reloaded), ID (741459) or GameBanana link...',
  searchBtn: 'SEARCH',
  refreshBtn: 'Refresh',
  sortPopular: 'Most Downloaded',
  sortLiked: 'Most Liked',
  sortNewest: 'Newest',
  sortUpdated: 'Updated',
  categoryAll: 'All',
  showingMods: (s, t) => `Showing ${s} of ${t} mods on GameBanana`,
  noModsFound: 'NO MODS FOUND',
  noModsFoundHint: 'Try another keyword, paste a GameBanana ID (e.g. 741459), or reset the category filter.',
  downloadBtn: 'Download',
  reinstallBtn: 'Reinstall',
  detailsBtn: 'Details',
  loadMoreBtn: 'LOAD MORE MODS',
  loadingMoreBtn: 'LOADING...',
  goToInstalledMods: 'Go to Installed Mods →',
  downloadableHeader: 'Downloadable packages (.zip, .7z & .rar natively supported on iOS)',
  downloadAndInstallBtn: 'Download & Install',
  sevenZipNote: '.7z archive: automatically extracted via PLzmaSDK in the native iOS app.',
  rarNote: '.rar archive: automatically extracted (RAR/RAR5) in the native iOS app.',
  openOnGameBanana: 'Open full page on GameBanana',
  searchInstalledPlaceholder: 'Search installed mods...',
  filterAll: (n) => `All (${n})`,
  filterActive: (n) => `Active (${n})`,
  filterOff: (n) => `Disabled (${n})`,
  importBtn: 'Import ZIP / mod.ini',
  importingBtn: 'Reading archive...',
  showDefaultJson: 'Preview Default.json',
  hideDefaultJson: 'Hide Default.json',
  noInstalledMods: 'NO MODS INSTALLED',
  noInstalledModsHint: 'Open the Mod Catalog to download GameBanana mods (including Shadow Reloaded) or import a local package.',
  openCatalogBtn: 'OPEN MOD CATALOG',
  priorityHeader: 'Load priority order (higher mods override duplicate files)',
  codesHeader: (n) => `CHEAT (${n} ACTIVE)`,
  codesSubtitle: 'Official native codes built into EdgyiOS (written to Default.json → EnabledCodes)',
  codesSubtitleFor: (game) => `Official native codes built into ${game} (written to Default.json → EnabledCodes)`,
  unsavedChangesPending: 'Unsaved changes: tap SAVE to apply and export.',
  undoChangesBtn: 'Undo',
  savedTitle: 'CHANGES SAVED FOR EDGYIOS',
  savedTitleFor: (game) => `CHANGES SAVED FOR ${game.toUpperCase()}`,
  savedStats: (m, c) => `${m} active mods · ${c} active codes`,
  savedModsOnly: (m) => `${m} active mods`,
  profileUpdated: 'ShadowRecomp profile updated',
  profileUpdatedFor: (folder) => `${folder} profile updated`,
  manualLaunchTitle: 'Manual launch:',
  manualLaunchBody: 'open EdgyiOS directly from Home Screen (Feather) or via LiveContainer to play with your saved mods.',
  manualLaunchBodyFor: (game) =>
    `open ${game} directly from Home Screen (Feather) or via LiveContainer to play with your saved mods.`,
  exportZipBtn: 'Export ZIP for iOS Files',
  preparingZipBtn: 'Preparing ZIP...',
  offlineBanner: 'Offline mode — Local data and cached catalog active.',
  cancelDownloadBtn: 'Cancel',
  phaseQueued: 'Queued',
  phasePaused: 'Paused',
  pauseBtn: 'Pause',
  resumeBtn: 'Resume',
  startNowBtn: 'Start',
  downloadQueueHeader: (n) => `Download Queue (${n})`,
  clearFinishedBtn: 'Clear',
  averageProgressLabel: 'Avg',
  languageTitle: 'Language',
  languageAuto: 'Automatic (Device)',
  creditsBtn: 'Project Credits',
  creditsTitle: 'Credits',
  creditsHowBuiltTitle: 'How It Was Built',
  creditsHowBuiltBody:
    'ChaosLoaderiOS is a native iOS app written in SwiftUI & Swift 5.9, generated with XcodeGen and built via GitHub Actions for Feather and LiveContainer. It supports EdgyiOS and KronosiOS with background URLSession downloads, Dynamic Island Live Activities (ActivityKit/WidgetKit), GameBanana 1-Click (shthrmm:, sonic06mm:, hedgemm:) links, and native configschema.xml editing.',
  creditsReposTitle: 'Repositories & Reference Projects',
  creditsRepoEdgyiOS: 'Native iOS port of Shadow The Hedgehog created by hiperema (ChaosLoaderiOS companion app)',
  creditsRepoKronosiOS: "Native iOS port of Sonic the Hedgehog (2006) created by hiperema (ChaosLoaderiOS companion app)",
  creditsRepoShadowRecomp: 'EdgyiOS engine & ShadowRecomp profile format (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "KronosiOS engine (Sonic '06) & MarathonRecomp native codes/mods compatibility",
  creditsRepoSAModManager: 'mod.ini, configschema.xml, config.ini standard & 1-Click protocols (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Architectural inspiration for background download keep-alive & real-time Dynamic Island updates',
  creditsRepoGameBanana: "Live ShadowRecomp (26416), MarathonRecomp (23176) & Sonic '06 (6836) catalogs, previews & downloads",
  creditsLibrariesTitle: 'Libraries & Technologies Used',
  creditsLibPlzma: 'Native .7z (LZMA / LZMA2) archive decompression on iOS',
  creditsLibUnrar: 'Native .rar (RAR4 / RAR5) archive decompression on iOS (decompression-only)',
  creditsLibAppleFrameworks: 'Native iOS interface, background URLSession & Dynamic Island',
  creditsLibBuildTools: 'Original menu music (Google Flow Music), AI-assisted development (Google AI Studio) & cloud IPA builds',
  creditsFooter: 'Made with ❤️ by hiperema',
  diagnosticLogsBtn: 'Diagnostic Logs',
  diagnosticLogsSubtitle: 'Dynamic Island, background & download queue (.log)',
  shareLogBtn: 'Export / Download .log',
  copyLogBtn: 'Copy',
  copiedLogBtn: 'Copied!',
  refreshLogBtn: 'Refresh',
  emptyLogPlaceholder: 'No events recorded yet.',
};

const ES: WebTranslations = {
  ...EN,
  gameSelectHeader: 'SELECCIONAR JUEGO',
  edgyMenuHeader: 'MENÚ EDGYIOS',
  chooseGame: 'ELIGE UN JUEGO',
  gamesBack: 'JUEGOS',
  installedModsMenu: 'MODS INSTALADOS',
  modCatalogMenu: 'CATÁLOGO DE MODS',
  installedModsLabel: 'Mods Instalados',
  modCatalogLabel: 'Catálogo',
  activeModsOf: (e, t) => `${e} mods activos de ${t}`,
  selectHint: 'Seleccionar',
  backHint: 'Atrás',
  save: 'GUARDAR',
  saveDirty: 'GUARDAR*',
  close: 'Cerrar',
  done: 'LISTO',
  searchBtn: 'BUSCAR',
  refreshBtn: 'Actualizar',
  downloadBtn: 'Descargar',
  reinstallBtn: 'Reinstalar',
  detailsBtn: 'Detalles',
  downloadAndInstallBtn: 'Descargar e Instalar',
  cancelDownloadBtn: 'Cancelar',
  phaseQueued: 'En cola',
  phasePaused: 'En pausa',
  pauseBtn: 'Pausar',
  resumeBtn: 'Reanudar',
  startNowBtn: 'Iniciar',
  downloadQueueHeader: (n) => `Cola de descargas (${n})`,
  clearFinishedBtn: 'Limpiar',
  averageProgressLabel: 'Media',
  languageTitle: 'Idioma',
  languageAuto: 'Automático (Dispositivo)',
  creditsBtn: 'Créditos del Proyecto',
  creditsTitle: 'Créditos',
  creditsHowBuiltTitle: 'Cómo se desarrolló',
  creditsHowBuiltBody:
    'ChaosLoaderiOS es una app nativa de iOS escrita en SwiftUI y Swift 5.9, generada con XcodeGen y compilada mediante GitHub Actions para Feather y LiveContainer. Integra descargas en segundo plano (URLSession), Dynamic Island con ActivityKit/WidgetKit, 1-Click de GameBanana (shthrmm:) y editor nativo configschema.xml.',
  creditsReposTitle: 'Repositorios y Proyectos de Referencia',
  creditsRepoEdgyiOS: 'Port nativo de iOS de Shadow The Hedgehog creado por hiperema (app compañera de ChaosLoaderiOS)',
  creditsRepoKronosiOS: "Port nativo de iOS de Sonic the Hedgehog (2006) creado por hiperema (app compañera de ChaosLoaderiOS)",
  creditsRepoShadowRecomp: 'Motor EdgyiOS y formato de perfiles ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "Motor KronosiOS (Sonic '06) y compatibilidad nativa con mods y códigos de MarathonRecomp",
  creditsRepoSAModManager: 'Estándar mod.ini, configschema.xml, config.ini y protocolos 1-Click (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Inspiración arquitectónica para mantener descargas en segundo plano y Dynamic Island en tiempo real',
  creditsRepoGameBanana: "Catálogos en vivo ShadowRecomp (26416), MarathonRecomp (23176) y Sonic '06 (6836)",
  creditsLibrariesTitle: 'Librerías y Tecnologías Utilizadas',
  creditsLibPlzma: 'Descompresión nativa de archivos .7z (LZMA / LZMA2) en iOS',
  creditsLibUnrar: 'Descompresión nativa de archivos .rar (RAR4 / RAR5) en iOS (solo descompresión)',
  creditsLibAppleFrameworks: 'Interfaz nativa de iOS, URLSession en segundo plano y Dynamic Island',
  creditsLibBuildTools: 'Música original del menú (Google Flow Music), desarrollo con Google AI Studio y compilación IPA en la nube',
  creditsFooter: 'Creado con ❤️ por hiperema',
  diagnosticLogsBtn: 'Registro de Diagnóstico',
  diagnosticLogsSubtitle: 'Dynamic Island, segundo plano y cola (.log)',
  shareLogBtn: 'Exportar / Descargar .log',
  copyLogBtn: 'Copiar',
  copiedLogBtn: '¡Copiado!',
  refreshLogBtn: 'Actualizar',
  emptyLogPlaceholder: 'Aún no hay eventos registrados.',
};

const FR: WebTranslations = {
  ...EN,
  gameSelectHeader: 'CHOIX DU JEU',
  edgyMenuHeader: 'MENU EDGYIOS',
  chooseGame: 'CHOISIR UN JEU',
  gamesBack: 'JEUX',
  installedModsMenu: 'MODS INSTALLÉS',
  modCatalogMenu: 'CATALOGUE DE MODS',
  installedModsLabel: 'Mods Installés',
  modCatalogLabel: 'Catalogue',
  activeModsOf: (e, t) => `${e} mods actifs sur ${t}`,
  selectHint: 'Sélectionner',
  backHint: 'Retour',
  save: 'SAUVER',
  saveDirty: 'SAUVER*',
  close: 'Fermer',
  done: 'TERMINÉ',
  searchBtn: 'CHERCHER',
  refreshBtn: 'Actualiser',
  downloadBtn: 'Télécharger',
  reinstallBtn: 'Réinstaller',
  detailsBtn: 'Détails',
  downloadAndInstallBtn: 'Télécharger & Installer',
  cancelDownloadBtn: 'Annuler',
  phaseQueued: 'En file',
  phasePaused: 'En pause',
  pauseBtn: 'Pause',
  resumeBtn: 'Reprendre',
  startNowBtn: 'Lancer',
  downloadQueueHeader: (n) => `File de téléchargement (${n})`,
  clearFinishedBtn: 'Effacer',
  averageProgressLabel: 'Moy.',
  languageTitle: 'Langue',
  languageAuto: 'Automatique (Appareil)',
  creditsBtn: 'Crédits du Projet',
  creditsTitle: 'Crédits',
  creditsHowBuiltTitle: 'Développement',
  creditsHowBuiltBody:
    "ChaosLoaderiOS est une application iOS native écrite en SwiftUI et Swift 5.9, générée avec XcodeGen et compilée via GitHub Actions pour Feather et LiveContainer. Elle intègre les téléchargements en arrière-plan (URLSession), Dynamic Island via ActivityKit/WidgetKit, le protocole 1-Click GameBanana (shthrmm:) et l'éditeur natif configschema.xml.",
  creditsReposTitle: 'Dépôts et Projets de Référence',
  creditsRepoEdgyiOS: 'Portage iOS natif de Shadow The Hedgehog créé par hiperema (application compagnon de ChaosLoaderiOS)',
  creditsRepoKronosiOS: "Portage iOS natif de Sonic the Hedgehog (2006) créé par hiperema (application compagnon de ChaosLoaderiOS)",
  creditsRepoShadowRecomp: 'Moteur EdgyiOS et format de profils ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "Moteur KronosiOS (Sonic '06) et compatibilité native des mods et codes MarathonRecomp",
  creditsRepoSAModManager: 'Standard mod.ini, configschema.xml, config.ini et protocoles 1-Click (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Inspiration architecturale pour le maintien en arrière-plan et Dynamic Island en temps réel',
  creditsRepoGameBanana: "Catalogues en direct ShadowRecomp (26416), MarathonRecomp (23176) et Sonic '06 (6836)",
  creditsLibrariesTitle: 'Bibliothèques et Technologies Utilisées',
  creditsLibPlzma: 'Décompression native des archives .7z (LZMA / LZMA2) sur iOS',
  creditsLibUnrar: 'Décompression native des archives .rar (RAR4 / RAR5) sur iOS (décompression seule)',
  creditsLibAppleFrameworks: 'Interface iOS native, URLSession en arrière-plan et Dynamic Island',
  creditsLibBuildTools: 'Musique originale du menu (Google Flow Music), développement avec Google AI Studio et builds IPA cloud',
  creditsFooter: 'Créé avec ❤️ par hiperema',
  diagnosticLogsBtn: 'Journaux de Diagnostic',
  diagnosticLogsSubtitle: 'Dynamic Island, arrière-plan et file (.log)',
  shareLogBtn: 'Exporter / Télécharger .log',
  copyLogBtn: 'Copier',
  copiedLogBtn: 'Copié !',
  refreshLogBtn: 'Actualiser',
  emptyLogPlaceholder: 'Aucun événement enregistré pour le moment.',
};

const DE: WebTranslations = {
  ...EN,
  gameSelectHeader: 'SPIELAUSWAHL',
  edgyMenuHeader: 'EDGYIOS-MENÜ',
  chooseGame: 'SPIEL WÄHLEN',
  gamesBack: 'SPIELE',
  installedModsMenu: 'INSTALLIERTE MODS',
  modCatalogMenu: 'MOD-KATALOG',
  installedModsLabel: 'Installierte Mods',
  modCatalogLabel: 'Mod-Katalog',
  activeModsOf: (e, t) => `${e} von ${t} Mods aktiv`,
  selectHint: 'Auswählen',
  backHint: 'Zurück',
  save: 'SPEICHERN',
  saveDirty: 'SPEICHERN*',
  close: 'Schließen',
  done: 'FERTIG',
  searchBtn: 'SUCHEN',
  refreshBtn: 'Aktualisieren',
  downloadBtn: 'Laden',
  reinstallBtn: 'Neu laden',
  detailsBtn: 'Details',
  downloadAndInstallBtn: 'Laden & Installieren',
  cancelDownloadBtn: 'Abbrechen',
  phaseQueued: 'Warteschlange',
  phasePaused: 'Pausiert',
  pauseBtn: 'Pause',
  resumeBtn: 'Fortsetzen',
  startNowBtn: 'Starten',
  downloadQueueHeader: (n) => `Download-Warteschlange (${n})`,
  clearFinishedBtn: 'Leeren',
  averageProgressLabel: 'Ø',
  languageTitle: 'Sprache',
  languageAuto: 'Automatisch (Gerät)',
  creditsBtn: 'Projekt-Credits',
  creditsTitle: 'Credits',
  creditsHowBuiltTitle: 'Entwicklung',
  creditsHowBuiltBody:
    'ChaosLoaderiOS ist eine native iOS-App in SwiftUI & Swift 5.9, erstellt mit XcodeGen und gebaut über GitHub Actions für Feather und LiveContainer. Sie integriert Hintergrund-Downloads (URLSession), Dynamic Island über ActivityKit/WidgetKit, GameBanana 1-Click (shthrmm:) und nativen configschema.xml-Support.',
  creditsReposTitle: 'Repositories & Referenzprojekte',
  creditsRepoEdgyiOS: 'Nativer iOS-Port von Shadow The Hedgehog von hiperema (Begleit-App für ChaosLoaderiOS)',
  creditsRepoKronosiOS: "Nativer iOS-Port von Sonic the Hedgehog (2006) von hiperema (Begleit-App für ChaosLoaderiOS)",
  creditsRepoShadowRecomp: 'EdgyiOS-Engine & ShadowRecomp-Profilformat (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "KronosiOS-Engine (Sonic '06) & native MarathonRecomp-Mod-/Code-Kompatibilität",
  creditsRepoSAModManager: 'mod.ini-, configschema.xml-, config.ini-Standard & 1-Click-Protokolle (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Architektur-Inspiration für Hintergrund-Keep-Alive & Echtzeit-Dynamic-Island-Updates',
  creditsRepoGameBanana: "Live-Kataloge für ShadowRecomp (26416), MarathonRecomp (23176) & Sonic '06 (6836)",
  creditsLibrariesTitle: 'Verwendete Bibliotheken & Technologien',
  creditsLibPlzma: 'Native .7z-Archiv-Entpackung (LZMA / LZMA2) auf iOS',
  creditsLibUnrar: 'Native .rar-Entpackung (RAR4 / RAR5) auf iOS (nur Dekompression)',
  creditsLibAppleFrameworks: 'Native iOS-Oberfläche, Hintergrund-URLSession & Dynamic Island',
  creditsLibBuildTools: 'Originale Menümusik (Google Flow Music), Entwicklung mit Google AI Studio & Cloud-IPA-Builds',
  creditsFooter: 'Mit ❤️ erstellt von hiperema',
  diagnosticLogsBtn: 'Diagnose-Protokoll',
  diagnosticLogsSubtitle: 'Dynamic Island, Hintergrund & Warteschlange (.log)',
  shareLogBtn: 'Exportieren / Laden .log',
  copyLogBtn: 'Kopieren',
  copiedLogBtn: 'Kopiert!',
  refreshLogBtn: 'Aktualisieren',
  emptyLogPlaceholder: 'Noch keine Ereignisse aufgezeichnet.',
};

const PT: WebTranslations = {
  ...EN,
  gameSelectHeader: 'SELECIONAR JOGO',
  edgyMenuHeader: 'MENU EDGYIOS',
  chooseGame: 'ESCOLHER JOGO',
  gamesBack: 'JOGOS',
  installedModsMenu: 'MODS INSTALADOS',
  modCatalogMenu: 'CATÁLOGO DE MODS',
  installedModsLabel: 'Mods Instalados',
  modCatalogLabel: 'Catálogo',
  activeModsOf: (e, t) => `${e} mods ativos de ${t}`,
  selectHint: 'Selecionar',
  backHint: 'Voltar',
  save: 'SALVAR',
  saveDirty: 'SALVAR*',
  close: 'Fechar',
  done: 'CONCLUÍDO',
  searchBtn: 'BUSCAR',
  refreshBtn: 'Atualizar',
  downloadBtn: 'Baixar',
  reinstallBtn: 'Reinstalar',
  detailsBtn: 'Detalhes',
  downloadAndInstallBtn: 'Baixar e Instalar',
  cancelDownloadBtn: 'Cancelar',
  phaseQueued: 'Na fila',
  phasePaused: 'Pausado',
  pauseBtn: 'Pausar',
  resumeBtn: 'Retomar',
  startNowBtn: 'Iniciar',
  downloadQueueHeader: (n) => `Fila de downloads (${n})`,
  clearFinishedBtn: 'Limpar',
  averageProgressLabel: 'Média',
  languageTitle: 'Idioma',
  languageAuto: 'Automático (Dispositivo)',
  creditsBtn: 'Créditos do Projeto',
  creditsTitle: 'Créditos',
  creditsHowBuiltTitle: 'Como foi desenvolvido',
  creditsHowBuiltBody:
    'ChaosLoaderiOS é um app iOS nativo escrito em SwiftUI e Swift 5.9, gerado com XcodeGen e compilado via GitHub Actions para Feather e LiveContainer. Integra downloads em segundo plano (URLSession), Dynamic Island com ActivityKit/WidgetKit, 1-Click do GameBanana (shthrmm:) e editor nativo configschema.xml.',
  creditsReposTitle: 'Repositórios e Projetos de Referência',
  creditsRepoEdgyiOS: 'Port nativo de iOS de Shadow The Hedgehog criado por hiperema (app companheiro do ChaosLoaderiOS)',
  creditsRepoKronosiOS: "Port nativo de iOS de Sonic the Hedgehog (2006) criado por hiperema (app companheiro do ChaosLoaderiOS)",
  creditsRepoShadowRecomp: 'Motor EdgyiOS e formato de perfis ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "Motor KronosiOS (Sonic '06) e compatibilidade nativa com mods e códigos do MarathonRecomp",
  creditsRepoSAModManager: 'Padrão mod.ini, configschema.xml, config.ini e protocolos 1-Click (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Inspiração arquitetural para keep-alive em segundo plano e Dynamic Island em tempo real',
  creditsRepoGameBanana: "Catálogos ao vivo ShadowRecomp (26416), MarathonRecomp (23176) e Sonic '06 (6836)",
  creditsLibrariesTitle: 'Bibliotecas e Tecnologias Utilizadas',
  creditsLibPlzma: 'Descompressão nativa de arquivos .7z (LZMA / LZMA2) no iOS',
  creditsLibUnrar: 'Descompressão nativa de arquivos .rar (RAR4 / RAR5) no iOS (apenas descompressão)',
  creditsLibAppleFrameworks: 'Interface nativa iOS, URLSession em segundo plano e Dynamic Island',
  creditsLibBuildTools: 'Música original do menu (Google Flow Music), desenvolvimento com Google AI Studio e builds IPA na nuvem',
  creditsFooter: 'Criado com ❤️ por hiperema',
  diagnosticLogsBtn: 'Logs de Diagnóstico',
  diagnosticLogsSubtitle: 'Dynamic Island, segundo plano e fila (.log)',
  shareLogBtn: 'Exportar / Baixar .log',
  copyLogBtn: 'Copiar',
  copiedLogBtn: 'Copiado!',
  refreshLogBtn: 'Atualizar',
  emptyLogPlaceholder: 'Nenhum evento registrado ainda.',
};

const JA: WebTranslations = {
  ...EN,
  gameSelectHeader: 'ゲーム選択',
  edgyMenuHeader: 'EDGYIOS メニュー',
  chooseGame: 'ゲームを選択',
  gamesBack: 'ゲーム',
  installedModsMenu: '導入済みMOD',
  modCatalogMenu: 'MODカタログ',
  installedModsLabel: '導入済みMOD',
  modCatalogLabel: 'MODカタログ',
  activeModsOf: (e, t) => `${t}件中 ${e}件有効`,
  selectHint: '決定',
  backHint: '戻る',
  save: '保存',
  saveDirty: '保存*',
  close: '閉じる',
  done: '完了',
  searchBtn: '検索',
  refreshBtn: '更新',
  downloadBtn: 'ダウンロード',
  reinstallBtn: '再導入',
  detailsBtn: '詳細',
  downloadAndInstallBtn: 'ダウンロード＆導入',
  cancelDownloadBtn: 'キャンセル',
  phaseQueued: '待機中',
  phasePaused: '一時停止',
  pauseBtn: '一時停止',
  resumeBtn: '再開',
  startNowBtn: '開始',
  downloadQueueHeader: (n) => `ダウンロードキュー (${n})`,
  clearFinishedBtn: 'クリア',
  averageProgressLabel: '平均',
  languageTitle: '言語',
  languageAuto: '自動（デバイス設定）',
  creditsBtn: 'プロジェクトクレジット',
  creditsTitle: 'クレジット',
  creditsHowBuiltTitle: '開発構成',
  creditsHowBuiltBody:
    'ChaosLoaderiOS は SwiftUI と Swift 5.9 で開発され、XcodeGen と GitHub Actions でビルドされたネイティブ iOS アプリです。バックグラウンドダウンロード (URLSession)、Dynamic Island (ActivityKit/WidgetKit)、GameBanana 1-Click (shthrmm:)、ネイティブ configschema.xml 設定に対応しています。',
  creditsReposTitle: 'リポジトリ・参照プロジェクト',
  creditsRepoEdgyiOS: 'hiperema 制作の Shadow The Hedgehog ネイティブ iOS ポート（ChaosLoaderiOS 連携アプリ）',
  creditsRepoKronosiOS: 'hiperema 制作の Sonic the Hedgehog (2006) ネイティブ iOS ポート（ChaosLoaderiOS 連携アプリ）',
  creditsRepoShadowRecomp: 'EdgyiOS エンジンおよび ShadowRecomp プロファイル形式 (profiles.json / Default.json / ModsConfig.toml)',
  creditsRepoMarathonRecomp: "KronosiOS エンジン (Sonic '06) および MarathonRecomp MOD・コード互換",
  creditsRepoSAModManager: 'mod.ini・configschema.xml・config.ini 規格および 1-Click プロトコル (shthrmm: / sonic06mm: / hedgemm:)',
  creditsRepoITorrent: 'バックグラウンド継続処理およびリアルタイム Dynamic Island 更新の設計着想',
  creditsRepoGameBanana: "ShadowRecomp (26416)・MarathonRecomp (23176)・Sonic '06 (6836) ライブカタログ",
  creditsLibrariesTitle: '使用ライブラリ・技術',
  creditsLibPlzma: 'iOS 向けネイティブ .7z (LZMA / LZMA2) 解凍ライブラリ',
  creditsLibUnrar: 'iOS 向けネイティブ .rar (RAR4 / RAR5) 解凍（展開専用）',
  creditsLibAppleFrameworks: 'ネイティブ iOS UI、バックグラウンド URLSession、Dynamic Island',
  creditsLibBuildTools: 'オリジナルBGM（Google Flow Music）・Google AI Studio 共同開発・クラウド IPA ビルド',
  creditsFooter: 'hiperema が ❤️ を込めて制作',
  diagnosticLogsBtn: '診断ログ',
  diagnosticLogsSubtitle: 'Dynamic Island・バックグラウンド・キュー (.log)',
  shareLogBtn: '.log を書き出す',
  copyLogBtn: 'コピー',
  copiedLogBtn: 'コピー済み',
  refreshLogBtn: '更新',
  emptyLogPlaceholder: 'まだログイベントはありません。',
};

const ZH: WebTranslations = {
  ...EN,
  gameSelectHeader: '选择游戏',
  edgyMenuHeader: 'EDGYIOS 菜单',
  chooseGame: '选择游戏',
  gamesBack: '游戏',
  installedModsMenu: '已安装 MOD',
  modCatalogMenu: 'MOD 目录',
  installedModsLabel: '已安装 MOD',
  modCatalogLabel: 'MOD 目录',
  activeModsOf: (e, t) => `已启用 ${e} / ${t} 个 MOD`,
  selectHint: '选择',
  backHint: '返回',
  save: '保存',
  saveDirty: '保存*',
  close: '关闭',
  done: '完成',
  searchBtn: '搜索',
  refreshBtn: '刷新',
  downloadBtn: '下载',
  reinstallBtn: '重新安装',
  detailsBtn: '详情',
  downloadAndInstallBtn: '下载并安装',
  codesHeader: (n) => `作弊码 (${n} 已启用)`,
  cancelDownloadBtn: '取消',
  phaseQueued: '排队中',
  phasePaused: '已暂停',
  pauseBtn: '暂停',
  resumeBtn: '继续',
  startNowBtn: '立即开始',
  downloadQueueHeader: (n) => `下载队列 (${n})`,
  clearFinishedBtn: '清除',
  averageProgressLabel: '平均',
  languageTitle: '语言',
  languageAuto: '自动（跟随系统）',
  creditsBtn: '项目致谢',
  creditsTitle: '致谢',
  creditsHowBuiltTitle: '开发方式',
  creditsHowBuiltBody:
    'ChaosLoaderiOS 是使用 SwiftUI 和 Swift 5.9 开发的原生 iOS 应用，通过 XcodeGen 与 GitHub Actions 为 Feather 和 LiveContainer 构建。支持后台下载 (URLSession)、灵动岛实时活动 (ActivityKit/WidgetKit)、GameBanana 一键安装 (shthrmm:) 及原生 configschema.xml 配置。',
  creditsReposTitle: '参考仓库与项目',
  creditsRepoEdgyiOS: '由 hiperema 打造的 Shadow The Hedgehog 原生 iOS 移植版（ChaosLoaderiOS 配套应用）',
  creditsRepoKronosiOS: '由 hiperema 打造的 Sonic the Hedgehog (2006) 原生 iOS 移植版（ChaosLoaderiOS 配套应用）',
  creditsRepoShadowRecomp: 'EdgyiOS 引擎与 ShadowRecomp 配置文件格式 (profiles.json、Default.json、ModsConfig.toml)',
  creditsRepoMarathonRecomp: "KronosiOS 引擎 (Sonic '06) 与 MarathonRecomp 原生 MOD/代码兼容",
  creditsRepoSAModManager: 'mod.ini、configschema.xml、config.ini 标准与一键协议 (shthrmm: / sonic06mm: / hedgemm:)',
  creditsRepoITorrent: '后台下载保活与灵动岛实时进度更新架构灵感来源',
  creditsRepoGameBanana: "ShadowRecomp (26416)、MarathonRecomp (23176) 与 Sonic '06 (6836) 实时目录",
  creditsLibrariesTitle: '使用的开源库与技术',
  creditsLibPlzma: 'iOS 原生 .7z (LZMA / LZMA2) 压缩包解压',
  creditsLibUnrar: 'iOS 原生 .rar (RAR4 / RAR5) 压缩包解压（仅限解压）',
  creditsLibAppleFrameworks: '原生 iOS 界面、后台 URLSession 与灵动岛实时活动',
  creditsLibBuildTools: '原创菜单配乐（Google Flow Music）、Google AI Studio 协作开发与云端 IPA 构建',
  creditsFooter: '由 hiperema 用 ❤️ 打造',
  diagnosticLogsBtn: '诊断日志',
  diagnosticLogsSubtitle: '灵动岛、后台与下载队列 (.log)',
  shareLogBtn: '导出 / 下载 .log',
  copyLogBtn: '复制',
  copiedLogBtn: '已复制!',
  refreshLogBtn: '刷新',
  emptyLogPlaceholder: '暂无日志记录。',
};

const KO: WebTranslations = {
  ...EN,
  gameSelectHeader: '게임 선택',
  edgyMenuHeader: 'EDGYIOS 메뉴',
  chooseGame: '게임 선택',
  gamesBack: '게임',
  installedModsMenu: '설치된 모드',
  modCatalogMenu: '모드 카탈로그',
  installedModsLabel: '설치된 모드',
  modCatalogLabel: '모드 카탈로그',
  activeModsOf: (e, t) => `${t}개 중 ${e}개 활성`,
  selectHint: '선택',
  backHint: '뒤로',
  save: '저장',
  saveDirty: '저장*',
  close: '닫기',
  done: '완료',
  searchBtn: '검색',
  refreshBtn: '새로고침',
  downloadBtn: '다운로드',
  reinstallBtn: '재설치',
  detailsBtn: '상세',
  downloadAndInstallBtn: '다운로드 및 설치',
  codesHeader: (n) => `치트 (${n} 활성)`,
  cancelDownloadBtn: '취소',
  phaseQueued: '대기 중',
  phasePaused: '일시정지',
  pauseBtn: '일시정지',
  resumeBtn: '재개',
  startNowBtn: '시작',
  downloadQueueHeader: (n) => `다운로드 대기열 (${n})`,
  clearFinishedBtn: '정리',
  averageProgressLabel: '평균',
  languageTitle: '언어',
  languageAuto: '자동 (기기 설정)',
  creditsBtn: '프로젝트 크레딧',
  creditsTitle: '크레딧',
  creditsHowBuiltTitle: '개발 방식',
  creditsHowBuiltBody:
    'ChaosLoaderiOS는 SwiftUI와 Swift 5.9로 제작된 네이티브 iOS 앱으로, XcodeGen과 GitHub Actions를 통해 Feather 및 LiveContainer용으로 빌드됩니다. 백그라운드 다운로드(URLSession), Dynamic Island(ActivityKit/WidgetKit), GameBanana 1-Click(shthrmm:), 네이티브 configschema.xml 설정을 지원합니다.',
  creditsReposTitle: '저장소 및 참조 프로젝트',
  creditsRepoEdgyiOS: 'hiperema가 제작한 Shadow The Hedgehog 네이티브 iOS 포트 (ChaosLoaderiOS 연동 앱)',
  creditsRepoKronosiOS: 'hiperema가 제작한 Sonic the Hedgehog (2006) 네이티브 iOS 포트 (ChaosLoaderiOS 연동 앱)',
  creditsRepoShadowRecomp: 'EdgyiOS 엔진 및 ShadowRecomp 프로필 형식 (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "KronosiOS 엔진 (Sonic '06) 및 MarathonRecomp 모드·치트 호환성",
  creditsRepoSAModManager: 'mod.ini, configschema.xml, config.ini 표준 및 1-Click 프로토콜 (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: '백그라운드 다운로드 유지 및 실시간 Dynamic Island 업데이트 아키텍처 영감',
  creditsRepoGameBanana: "ShadowRecomp (26416), MarathonRecomp (23176), Sonic '06 (6836) 실시간 카탈로그",
  creditsLibrariesTitle: '사용된 라이브러리 및 기술',
  creditsLibPlzma: 'iOS 네이티브 .7z (LZMA / LZMA2) 압축 해제',
  creditsLibUnrar: 'iOS 네이티브 .rar (RAR4 / RAR5) 압축 해제 (압축 해제 전용)',
  creditsLibAppleFrameworks: '네이티브 iOS UI, 백그라운드 URLSession 및 Dynamic Island',
  creditsLibBuildTools: '오리지널 메뉴 BGM (Google Flow Music), Google AI Studio 협업 개발 및 클라우드 IPA 빌드',
  creditsFooter: 'hiperema가 ❤️를 담아 제작',
  diagnosticLogsBtn: '진단 로그',
  diagnosticLogsSubtitle: 'Dynamic Island, 백그라운드 및 대기열 (.log)',
  shareLogBtn: '.log 내보내기',
  copyLogBtn: '복사',
  copiedLogBtn: '복사됨!',
  refreshLogBtn: '새로고침',
  emptyLogPlaceholder: '아직 기록된 이벤트가 없습니다.',
};

const RU: WebTranslations = {
  ...EN,
  gameSelectHeader: 'ВЫБОР ИГРЫ',
  edgyMenuHeader: 'МЕНЮ EDGYIOS',
  chooseGame: 'ВЫБЕРИТЕ ИГРУ',
  gamesBack: 'ИГРЫ',
  installedModsMenu: 'УСТАНОВЛЕННЫЕ МОДЫ',
  modCatalogMenu: 'КАТАЛОГ МОДОВ',
  installedModsLabel: 'Установленные моды',
  modCatalogLabel: 'Каталог модов',
  activeModsOf: (e, t) => `Активно ${e} из ${t} модов`,
  selectHint: 'Выбрать',
  backHint: 'Назад',
  save: 'СОХРАНИТЬ',
  saveDirty: 'СОХРАНИТЬ*',
  close: 'Закрыть',
  done: 'ГОТОВО',
  searchBtn: 'ПОИСК',
  refreshBtn: 'Обновить',
  downloadBtn: 'Скачать',
  reinstallBtn: 'Переустановить',
  detailsBtn: 'Детали',
  downloadAndInstallBtn: 'Скачать и установить',
  codesHeader: (n) => `ЧИТЫ (${n} АКТИВ.)`,
  cancelDownloadBtn: 'Отмена',
  phaseQueued: 'В очереди',
  phasePaused: 'На паузе',
  pauseBtn: 'Пауза',
  resumeBtn: 'Продолжить',
  startNowBtn: 'Запустить',
  downloadQueueHeader: (n) => `Очередь загрузок (${n})`,
  clearFinishedBtn: 'Очистить',
  averageProgressLabel: 'Средн.',
  languageTitle: 'Язык',
  languageAuto: 'Авто (Устройство)',
  creditsBtn: 'О проекте и авторах',
  creditsTitle: 'Авторы',
  creditsHowBuiltTitle: 'Как создавалось',
  creditsHowBuiltBody:
    'ChaosLoaderiOS — нативное iOS-приложение на SwiftUI и Swift 5.9, сгенерированное с помощью XcodeGen и собранное через GitHub Actions для Feather и LiveContainer. Поддерживает фоновую загрузку (URLSession), Dynamic Island (ActivityKit/WidgetKit), 1-Click GameBanana (shthrmm:) и редактор configschema.xml.',
  creditsReposTitle: 'Репозитории и базовые проекты',
  creditsRepoEdgyiOS: 'Нативный iOS-порт Shadow The Hedgehog от hiperema (основное приложение для ChaosLoaderiOS)',
  creditsRepoKronosiOS: 'Нативный iOS-порт Sonic the Hedgehog (2006) от hiperema (приложение-компаньон для ChaosLoaderiOS)',
  creditsRepoShadowRecomp: 'Движок EdgyiOS и формат профилей ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)',
  creditsRepoMarathonRecomp: "Движок KronosiOS (Sonic '06) и совместимость модов и читов MarathonRecomp",
  creditsRepoSAModManager: 'Стандарты mod.ini, configschema.xml, config.ini и протоколы 1-Click (shthrmm:, sonic06mm:, hedgemm:)',
  creditsRepoITorrent: 'Архитектурная идея фонового keep-alive и обновлений Dynamic Island в реальном времени',
  creditsRepoGameBanana: "Онлайн-каталоги ShadowRecomp (26416), MarathonRecomp (23176) и Sonic '06 (6836)",
  creditsLibrariesTitle: 'Использованные библиотеки и технологии',
  creditsLibPlzma: 'Нативная распаковка архивов .7z (LZMA / LZMA2) на iOS',
  creditsLibUnrar: 'Нативная распаковка .rar (RAR4 / RAR5) на iOS (только распаковка)',
  creditsLibAppleFrameworks: 'Нативный интерфейс iOS, фоновый URLSession и Dynamic Island',
  creditsLibBuildTools: 'Оригинальная музыка меню (Google Flow Music), разработка с Google AI Studio и облачная сборка IPA',
  creditsFooter: 'Создано с ❤️ от hiperema',
  diagnosticLogsBtn: 'Журнал диагностики',
  diagnosticLogsSubtitle: 'Dynamic Island, фон и очередь загрузок (.log)',
  shareLogBtn: 'Экспорт / Скачать .log',
  copyLogBtn: 'Копировать',
  copiedLogBtn: 'Скопировано!',
  refreshLogBtn: 'Обновить',
  emptyLogPlaceholder: 'Событий пока нет.',
};

const DICTIONARIES: Record<SupportedLang, WebTranslations> = {
  it: IT,
  en: EN,
  es: ES,
  fr: FR,
  de: DE,
  pt: PT,
  ja: JA,
  zh: ZH,
  ko: KO,
  ru: RU,
};

export function getTranslations(lang: SupportedLang = getAppLanguage()): WebTranslations {
  return DICTIONARIES[lang] ?? EN;
}
