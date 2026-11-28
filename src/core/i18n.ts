export type SupportedLang = 'it' | 'en' | 'es' | 'fr' | 'de' | 'pt' | 'ja';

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
  US: 'en',
  GB: 'en',
  AU: 'en',
  NZ: 'en',
  IE: 'en',
};

const LANG_CODES: ReadonlySet<string> = new Set(['it', 'en', 'es', 'fr', 'de', 'pt', 'ja']);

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

export function getAppLanguage(): SupportedLang {
  if (typeof window !== 'undefined') {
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
  unsavedChangesPending: string;
  undoChangesBtn: string;
  // Save modal
  savedTitle: string;
  savedStats: (mods: number, codes: number) => string;
  profileUpdated: string;
  manualLaunchTitle: string;
  manualLaunchBody: string;
  exportZipBtn: string;
  preparingZipBtn: string;
  offlineBanner: string;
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
  codesHeader: (n) => `CHEAT & CODICI SHADOWRECOMP (${n} ATTIVI)`,
  codesSubtitle: 'Codici ufficiali nativi integrati in EdgyiOS (scritti in Default.json → EnabledCodes)',
  unsavedChangesPending: 'Modifiche non salvate: premi SALVA per confermare ed esportare.',
  undoChangesBtn: 'Annulla',
  savedTitle: 'MODIFICHE SALVATE SU EDGYIOS',
  savedStats: (m, c) => `${m} mod attive · ${c} codici attivi`,
  profileUpdated: 'Profilo ShadowRecomp aggiornato',
  manualLaunchTitle: 'Avvio manuale:',
  manualLaunchBody: 'apri EdgyiOS direttamente dalla Home (Feather) oppure da LiveContainer per giocare con le mod salvate.',
  exportZipBtn: 'Esporta ZIP per File iOS',
  preparingZipBtn: 'Preparazione ZIP...',
  offlineBanner: 'Modalità offline — Dati locali e catalogo in cache attivi.',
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
  codesHeader: (n) => `SHADOWRECOMP CHEATS & CODES (${n} ACTIVE)`,
  codesSubtitle: 'Official native codes built into EdgyiOS (written to Default.json → EnabledCodes)',
  unsavedChangesPending: 'Unsaved changes: tap SAVE to apply and export.',
  undoChangesBtn: 'Undo',
  savedTitle: 'CHANGES SAVED FOR EDGYIOS',
  savedStats: (m, c) => `${m} active mods · ${c} active codes`,
  profileUpdated: 'ShadowRecomp profile updated',
  manualLaunchTitle: 'Manual launch:',
  manualLaunchBody: 'open EdgyiOS directly from Home Screen (Feather) or via LiveContainer to play with your saved mods.',
  exportZipBtn: 'Export ZIP for iOS Files',
  preparingZipBtn: 'Preparing ZIP...',
  offlineBanner: 'Offline mode — Local data and cached catalog active.',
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
};

const DICTIONARIES: Record<SupportedLang, WebTranslations> = {
  it: IT,
  en: EN,
  es: ES,
  fr: FR,
  de: DE,
  pt: PT,
  ja: JA,
};

export function getTranslations(lang: SupportedLang = getAppLanguage()): WebTranslations {
  return DICTIONARIES[lang] ?? EN;
}
