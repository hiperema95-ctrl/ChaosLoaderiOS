import assert from 'node:assert/strict';
import test from 'node:test';
import {
  buildShadowRecompFiles,
  createBaseBackupSnapshot,
  createDemoEdgyWorkspace,
  detectEdgyIOSFiles,
  detectSentinelFile,
  inspectArchiveEntries,
  parseModIni,
  parseOneClickModUrl,
  reorderMod,
  resolveEdgyRootSubpath,
  restoreToBaseVersion,
  serializeModIni,
  stageInstallMod,
  toggleCode,
  toggleMod,
} from './modManagerEngine';

test('parseModIni handles SA Mod Manager sectioned/flat formats and preserves ModID=shthr.reloaded', () => {
  const sample = `
[Desc]
Name="Shadow The Hedgehog Reloaded"
Author="dreamsyntax"
Version="1.2.1"
Description="Overhaul completo per ShadowRecomp"
Category="Overhauls/Extensions"

[Main]
ModID=shthr.reloaded
IncludeDir0=.

[Update]
ItemID=741459
`;
  const parsed = parseModIni(sample, 'ShadowReloaded');
  assert.equal(parsed.name, 'Shadow The Hedgehog Reloaded');
  assert.equal(parsed.author, 'dreamsyntax');
  assert.equal(parsed.version, '1.2.1');
  assert.equal(parsed.modId, 'shthr.reloaded');
  assert.equal(parsed.gameBananaItemId, 741459);

  const serialized = serializeModIni(parsed);
  const reparsed = parseModIni(serialized);
  assert.equal(reparsed.name, 'Shadow The Hedgehog Reloaded');
  assert.equal(reparsed.modId, 'shthr.reloaded');
  assert.equal(reparsed.gameBananaItemId, 741459);
});

test('inspectArchiveEntries locates nested mod.ini root, detects game/ assets, and flags Windows DLLs', () => {
  const reloadedArchive = inspectArchiveEntries(
    ['mods/ShadowReloaded/mod.ini', 'mods/ShadowReloaded/replace.ini', 'mods/ShadowReloaded/game/files/ONE/shadow.one'],
    'Name=Shadow The Hedgehog Reloaded\nModID=shthr.reloaded\nAuthor=dreamsyntax',
    'shadow-reloaded_b552e.7z',
  );
  assert.equal(reloadedArchive.suggestedFolderName, 'ShadowReloaded');
  assert.equal(reloadedArchive.modRootPrefix, 'mods/ShadowReloaded/');
  assert.equal(reloadedArchive.parsedIni.modId, 'shthr.reloaded');
  assert.equal(reloadedArchive.hasPlayableAssets, true);
  assert.equal(reloadedArchive.hasDll, false);

  const withDll = inspectArchiveEntries(
    ['MyMod/mod.ini', 'MyMod/plugin.dll', 'MyMod/game/files/ONE/shadow.one'],
    'Name=DLL Test Mod\nAuthor=Dev\nDLLFile=plugin.dll',
    'MyMod.zip',
  );
  assert.equal(withDll.hasDll, true);
  assert.equal(withDll.iosCompatibility, 'partial-no-dll');
  assert.equal(withDll.suggestedFolderName, 'MyMod');
});

test('resolveEdgyRootSubpath & detectEdgyIOSFiles work identically for Feather, LiveContainer, and direct ShadowRecomp folders', () => {
  // Feather standalone: user selects "EdgyiOS" folder containing ShadowRecomp/
  const featherSub = resolveEdgyRootSubpath('EdgyiOS', [
    'EdgyiOS/ShadowRecomp/config.toml',
    'EdgyiOS/ShadowRecomp/mods/ShadowReloaded/mod.ini',
  ]);
  assert.equal(featherSub, 'ShadowRecomp');

  const featherDetected = detectEdgyIOSFiles('EdgyiOS', [
    'EdgyiOS/ShadowRecomp/config.toml',
    'EdgyiOS/ShadowRecomp/default.xbe',
    'EdgyiOS/ShadowRecomp/mods/.modloader/profiles/Default.json',
    'EdgyiOS/ShadowRecomp/mods/ShadowReloaded/mod.ini',
  ]);
  assert.equal(featherDetected.connected, true);
  assert.equal(featherDetected.resolvedSubpath, 'ShadowRecomp');
  assert.equal(featherDetected.confidence, 'high');
  assert.deepEqual(featherDetected.detectedModFolders, ['ShadowReloaded']);

  // LiveContainer: user selects <UUID> folder containing Documents/ShadowRecomp/
  const lcSub = resolveEdgyRootSubpath('433A1F15', [
    '433A1F15/Documents/ShadowRecomp/config.toml',
  ]);
  assert.equal(lcSub, 'Documents/ShadowRecomp');

  // Direct ShadowRecomp folder
  const directSub = resolveEdgyRootSubpath('ShadowRecomp', [
    'ShadowRecomp/config.toml',
    'ShadowRecomp/mods/2A_Shadow/mod.ini',
  ]);
  assert.equal(directSub, '');
});

test('detectSentinelFile accepts EdgyiOS marker files and rejects random files', () => {
  const ok = detectSentinelFile('config.toml');
  assert.equal(ok.valid, true);
  assert.equal(ok.detection?.mode, 'sentinel-file');

  const bad = detectSentinelFile('notes.txt');
  assert.equal(bad.valid, false);
});

test('buildShadowRecompFiles emits valid SA Mod Manager JSON & real ShadowRecomp config_def.h codes', () => {
  const demo = createDemoEdgyWorkspace();
  const codes = toggleCode(demo.codes, 'QuickBoot');
  const files = buildShadowRecompFiles(demo.mods, codes);

  const profiles = JSON.parse(files.profilesJson) as {ProfileIndex: number; ProfilesList: Array<{Filename: string}>};
  assert.equal(profiles.ProfileIndex, 0);
  assert.equal(profiles.ProfilesList[0].Filename, 'Default.json');

  const def = JSON.parse(files.defaultProfileJson) as {EnabledMods: string[]; EnabledCodes: string[]};
  assert.deepEqual(def.EnabledMods, ['Shadow_Reloaded', '2A_Shadow_Improved']);
  assert.deepEqual(def.EnabledCodes, ['QuickBoot']);
  assert.ok(files.modsConfigToml.includes('"Shadow_Reloaded"'));
});

test('single base backup restore cleanly resets mods and cheats back to vanilla base state', () => {
  const demo = createDemoEdgyWorkspace();
  assert.ok(demo.baseBackup);
  assert.equal(demo.baseBackup?.isOriginal, true);

  let mods = toggleMod(demo.mods, 'mod_demo_2a_shadow');
  mods = reorderMod(mods, 'mod_demo_2a_shadow', 'up');
  const codes = toggleCode(demo.codes, 'InfiniteLives');
  assert.equal(codes.find((c) => c.id === 'InfiniteLives')?.enabled, true);

  const singleBase = createBaseBackupSnapshot(demo.originalConfigToml);
  const restored = restoreToBaseVersion(codes, singleBase);
  assert.deepEqual(restored.mods, []);
  assert.equal(restored.codes.some((c) => c.enabled), false);
  assert.equal(restored.configToml, demo.originalConfigToml);
});

test('stageInstallMod prevents duplicate folders when reinstalling same GameBanana mod', () => {
  const demo = createDemoEdgyWorkspace();
  const updated = stageInstallMod(demo.mods, {
    ...demo.mods[0],
    id: 'new_id',
    version: '1.2.2',
  });
  assert.equal(updated.length, demo.mods.length);
  assert.equal(updated[0].version, '1.2.2');
});

test('region-based localization resolves IT, EN, ES, FR, DE, PT, JA and multi-lingual CH/CA cleanly', async () => {
  const {resolveLanguageFromLocale, getTranslations} = await import('./i18n');
  assert.equal(resolveLanguageFromLocale('it-IT'), 'it');
  assert.equal(resolveLanguageFromLocale('en-IT'), 'it');
  assert.equal(resolveLanguageFromLocale('en-US'), 'en');
  assert.equal(resolveLanguageFromLocale('en-GB'), 'en');
  assert.equal(resolveLanguageFromLocale('es-ES'), 'es');
  assert.equal(resolveLanguageFromLocale('es-MX'), 'es');
  assert.equal(resolveLanguageFromLocale('fr-FR'), 'fr');
  assert.equal(resolveLanguageFromLocale('de-DE'), 'de');
  assert.equal(resolveLanguageFromLocale('pt-BR'), 'pt');
  assert.equal(resolveLanguageFromLocale('ja-JP'), 'ja');
  assert.equal(resolveLanguageFromLocale('it-CH'), 'it');
  assert.equal(resolveLanguageFromLocale('fr-CA'), 'fr');
  assert.equal(getTranslations('en').downloadBtn, 'Download');
  assert.equal(getTranslations('it').downloadBtn, 'Scarica');
});

test('KronosiOS / MarathonRecomp has no built-in cheats while keeping xenon/disk archive detection and fallback catalog', async () => {
  const fs = await import('node:fs');
  const {DEFAULT_SHADOW_RECOMP_CODES, getDefaultCodesForGame} = await import('./games');
  const {FALLBACK_KRONOS_GAMEBANANA_MODS, getFallbackCatalogForGame, createInitialDisconnectedState} = await import('./modManagerEngine');

  assert.equal(getDefaultCodesForGame('kronosios').length, 0, 'KronosiOS must not have built-in cheats');
  assert.equal(getDefaultCodesForGame('edgyios').length, DEFAULT_SHADOW_RECOMP_CODES.length, 'EdgyiOS must retain all built-in ShadowRecomp cheats');

  const kronosState = createInitialDisconnectedState('kronosios');
  assert.equal(kronosState.codes.length, 0);

  const l10nSwift = fs.readFileSync('ios/Sources/Localization.swift', 'utf8');
  assert.equal(l10nSwift.includes('defaultMarathonCodes'), false, 'iOS Localization must not define MarathonRecomp cheats');
  assert.ok(l10nSwift.includes('case .kronosios: return []'), 'iOS defaultCodes(for: .kronosios) must return empty array');

  const viewsSwift = fs.readFileSync('ios/Sources/SA1Views.swift', 'utf8');
  assert.ok(viewsSwift.includes('if !store.codes.isEmpty {'), 'iOS InstalledModsScreen must hide codesSection when empty');

  const installedTsx = fs.readFileSync('src/components/InstalledModsView.tsx', 'utf8');
  assert.ok(installedTsx.includes('{codes.length > 0 && ('), 'Web InstalledModsView must hide cheats section when empty');

  const marathonArchive = inspectArchiveEntries(
    ['P06_Moveset/mod.ini', 'P06_Moveset/xenon/archives/player.arc', 'P06_Moveset/disk/config.ini'],
    '[Desc]\nTitle="P-06 Moveset Port"\nAuthor="Community"\nVersion="2.0"',
    'p06_moveset.7z',
  );
  assert.equal(marathonArchive.suggestedFolderName, 'P06_Moveset');
  assert.equal(marathonArchive.hasPlayableAssets, true);
  assert.equal(marathonArchive.hasDll, false);
  assert.equal(marathonArchive.parsedIni.name, 'P-06 Moveset Port');

  assert.ok(FALLBACK_KRONOS_GAMEBANANA_MODS.length >= 2);
  assert.deepEqual(getFallbackCatalogForGame('kronosios'), FALLBACK_KRONOS_GAMEBANANA_MODS);
});

test('repository contains native iOS PLzmaSDK .7z + Unrar .rar extractors, region L10n, BGM MP3, silent save, and EdgyiOS + KronosiOS', async () => {
  const fs = await import('node:fs');
  const required = [
    '.github/workflows/build-ios-ipa.yml',
    'ios/project.yml',
    'ios/Info.plist',
    'ios/Entitlements.plist',
    'ios/AppIcon.jpg',
    'ios/Resources/bgm_menu.mp3',
    'ios/Shared/ModDownloadActivityAttributes.swift',
    'ios/WidgetExtension/ChaosLoaderLiveActivity.swift',
    'ios/WidgetExtension/Info.plist',
    'ios/Sources/DownloadLiveActivityManager.swift',
    'ios/Sources/SonicModManagerApp.swift',
    'ios/Sources/Localization.swift',
    'ios/Sources/SA1Theme.swift',
    'ios/Sources/Models.swift',
    'ios/Sources/ModConfigSchema.swift',
    'ios/Sources/ZipHelper.swift',
    'ios/Sources/DocumentPicker.swift',
    'ios/Sources/ModManagerStore.swift',
    'ios/Sources/SA1Views.swift',
  ];
  for (const rel of required) {
    assert.equal(fs.existsSync(rel), true, `Missing required iOS build file: ${rel}`);
  }

  const yml = fs.readFileSync('.github/workflows/build-ios-ipa.yml', 'utf8');
  assert.ok(yml.includes('APP_NAME: "ChaosLoaderiOS"'), 'Workflow must build ChaosLoaderiOS');
  assert.ok(yml.includes('BUNDLE_ID: "com.hiperema.chaosloader.ios"'), 'Workflow must use com.hiperema.chaosloader.ios');
  assert.ok(yml.includes('APP_VERSION: "1.1.0"'), 'Workflow must be updated to version 1.1.0');
  assert.ok(yml.includes('PLzmaSDK'), 'Workflow must fetch PLzmaSDK for native .7z extraction');
  assert.ok(yml.includes('Unrar.swift'), 'Workflow must fetch Unrar.swift for native .rar extraction');
  assert.ok(yml.includes('bgm_menu.mp3'), 'Workflow must ensure bgm_menu.mp3 is bundled');
  assert.equal(fs.existsSync('ios/Resources/bgm_lofi.mp3'), false, 'Old bgm_lofi.mp3 must be removed');
  assert.ok(yml.includes('xcodegen generate'));
  assert.ok(yml.includes('plutil -replace CFBundleExecutable'));

  const projectYml = fs.readFileSync('ios/project.yml', 'utf8');
  assert.ok(projectYml.includes('PRODUCT_NAME: ChaosLoaderiOS'));
  assert.ok(projectYml.includes('PRODUCT_BUNDLE_IDENTIFIER: com.hiperema.chaosloader.ios'));
  assert.ok(projectYml.includes('MARKETING_VERSION: "1.1.0"'));
  assert.ok(fs.readFileSync('ios/Info.plist', 'utf8').includes('<string>1.1.0</string>'));
  assert.ok(fs.readFileSync('ios/WidgetExtension/Info.plist', 'utf8').includes('<string>1.1.0</string>'));
  assert.ok(projectYml.includes('ChaosLoaderiOSWidgets'), 'project.yml must include Dynamic Island widget extension');
  assert.ok(projectYml.includes('PLzmaSDK'));
  assert.ok(projectYml.includes('Unrar'));
  assert.ok(projectYml.includes('Resources'));
  assert.equal(/\n\s+info:\s*\n/.test(projectYml), false);

  const zipHelperSwift = fs.readFileSync('ios/Sources/ZipHelper.swift', 'utf8');
  assert.ok(zipHelperSwift.includes('PLzmaSDK.Decoder'), 'ZipHelper must decode .7z archives via PLzmaSDK');
  assert.ok(zipHelperSwift.includes('Unrar.Archive'), 'ZipHelper must decode .rar archives via Unrar.swift');
  assert.ok(zipHelperSwift.includes('0x52, bytes[1] == 0x61, bytes[2] == 0x72'), 'ZipHelper must detect RAR4/RAR5 magic bytes');
  assert.ok(zipHelperSwift.includes('sanitizedPathComponents'), 'ZipHelper must validate archive paths component-by-component without symlink mismatch');
  assert.equal(zipHelperSwift.includes('outURL.path.hasPrefix(canonicalDest)'), false, 'Must not use fragile canonicalDest prefix check that fails on iOS/LiveContainer');
  assert.equal(zipHelperSwift.includes('outURL.path.hasPrefix(canonicalStaging)'), false, 'Must not use fragile canonicalStaging prefix check that fails on iOS/LiveContainer');
  assert.ok(zipHelperSwift.includes('breadthFirstFindModIni'), 'ZipHelper must normalize nested mod.ini root');
  assert.ok(zipHelperSwift.includes('NSFileCoordinator'), 'ZipHelper must use NSFileCoordinator for safe writes');

  const modelsSwift = fs.readFileSync('ios/Sources/Models.swift', 'utf8');
  assert.ok(modelsSwift.includes('struct GBModDetail: Identifiable'), 'GBModDetail must conform directly to Identifiable');
  assert.ok(modelsSwift.includes('var id: Int { summary.id }'), 'GBModDetail must use stable summary.id');
  assert.ok(modelsSwift.includes('let screenshots: [String]'), 'GBModDetail must carry preview screenshots');
  assert.ok(modelsSwift.includes('let isRar: Bool'), 'GBModFile must track .rar archives');
  assert.ok(modelsSwift.includes('let bytesPerSecond: Double'), 'DownloadProgressInfo must track download speed');
  assert.ok(modelsSwift.includes('static func formatSpeed'), 'ModIniParser must format download speed');
  assert.equal(modelsSwift.includes('case folderSelect'), false, 'Step 2 folderSelect must be eliminated');
  assert.equal(modelsSwift.includes('case hub'), false, 'Intermediate hub step must be eliminated');

  const appSwift = fs.readFileSync('ios/Sources/SonicModManagerApp.swift', 'utf8');
  assert.ok(appSwift.includes('handleEventsForBackgroundURLSession'), 'AppDelegate must handle background URLSession completion events');
  assert.ok(appSwift.includes('.onOpenURL'), 'SonicModManagerApp must handle incoming shthrmm: URLs via .onOpenURL');

  const infoPlist = fs.readFileSync('ios/Info.plist', 'utf8');
  assert.ok(infoPlist.includes('CFBundleURLTypes'), 'Info.plist must declare CFBundleURLTypes');
  assert.ok(infoPlist.includes('<string>shthrmm</string>'), 'Info.plist must register shthrmm URL scheme');
  assert.ok(infoPlist.includes('<string>sonic06mm</string>'), 'Info.plist must register sonic06mm URL scheme for KronosiOS');
  assert.ok(infoPlist.includes('<string>hedgemm</string>'), 'Info.plist must register hedgemm URL scheme for KronosiOS');
  assert.ok(infoPlist.includes('NSSupportsLiveActivities'), 'Info.plist must enable Dynamic Island Live Activities');

  const storeSwift = fs.readFileSync('ios/Sources/ModManagerStore.swift', 'utf8');
  assert.equal(storeSwift.includes('UIApplication.shared.open'), false);
  assert.equal(storeSwift.includes('Sonic Adventure DX'), false);
  assert.equal(storeSwift.includes('UnleashedRecomp'), false);
  assert.equal(storeSwift.includes('Mozilla/5.0'), false, 'Must not impersonate Mozilla/5.0 UA (triggers Cloudflare HTTP 403 on GameBanana)');
  assert.ok(storeSwift.includes('ChaosLoaderiOS/1.0 (+EdgyiOS)'), 'Downloader must use clean native ChaosLoaderiOS User-Agent');
  assert.ok(storeSwift.includes('URLSessionConfiguration.background'), 'iOS downloader must use background URLSession so downloads survive screen lock/backgrounding');
  assert.ok(storeSwift.includes('isDiscretionary = false'), 'Background URLSession must be non-discretionary for full speed');
  assert.ok(storeSwift.includes('beginBackgroundTask'), 'iOS installer must request UIBackgroundTask execution time');
  assert.ok(storeSwift.includes('NSURLSessionDownloadTaskResumeData'), 'iOS downloader must auto-resume interrupted downloads');
  assert.ok(storeSwift.includes('URLSessionDownloadDelegate'), 'iOS downloader must stream with real progress %');
  assert.ok(storeSwift.includes('connectLocalExportWorkspace'), 'iOS store must auto-activate persistent workspace');
  assert.ok(storeSwift.includes('selectGame(_ game: ManagedGameID)'), 'iOS store must support switching between EdgyiOS and KronosiOS');
  assert.ok(storeSwift.includes('enterEdgyiOSHub'), 'iOS store must navigate straight from Game Select to Hub');
  assert.ok(storeSwift.includes('extractPreviewImages'), 'iOS store must parse GameBanana preview screenshots');
  assert.ok(storeSwift.includes('apiv11/Mod/Index'));
  assert.ok(modelsSwift.includes('case .edgyios: return [26416]'), 'EdgyiOS catalog must map to GameBanana 26416');
  assert.ok(modelsSwift.includes('case .kronosios: return [23176, 6836]'), 'KronosiOS catalog must merge GameBanana 23176 + 6836');
  assert.ok(modelsSwift.includes('KronosiOS_Workspace/MarathonRecomp'), 'KronosiOS must use its isolated MarathonRecomp workspace');
  assert.ok(storeSwift.includes('pendingDeletedFolders'), 'iOS store must defer folder deletion until SALVA');
  assert.ok(storeSwift.includes('discardUnsavedChanges'), 'iOS store must allow undoing unsaved deletions/edits');
  assert.ok(storeSwift.includes('handleIncomingOneClickURL'), 'iOS store must handle incoming shthrmm/sonic06mm/hedgemm 1-Click links');
  assert.ok(storeSwift.includes('ModConfigSchemaIO.saveConfigValues'), 'iOS store must commit mod configschema values on SALVA');
  const installedInitMatch = storeSwift.match(/InstalledModRecord\(([\s\S]*?\n\s*\))/);
  assert.ok(installedInitMatch, 'ModManagerStore must construct InstalledModRecord');
  const initArgs = installedInitMatch[1];
  assert.ok(
    initArgs.indexOf('hasConfigSchema:') !== -1 &&
      initArgs.indexOf('gameBananaId:') !== -1 &&
      initArgs.indexOf('hasConfigSchema:') < initArgs.indexOf('gameBananaId:'),
    'InstalledModRecord initializer must pass hasConfigSchema before gameBananaId to match Models.swift property order',
  );

  const configSchemaSwift = fs.readFileSync('ios/Sources/ModConfigSchema.swift', 'utf8');
  assert.ok(configSchemaSwift.includes('configschema.xml'), 'ModConfigSchema must locate configschema.xml');
  assert.ok(configSchemaSwift.includes('config.ini'), 'ModConfigSchema must read and write config.ini');
  assert.ok(configSchemaSwift.includes('applyIncludeDirUpdates'), 'ModConfigSchema must sync IncludeDir* keys in mod.ini');

  const docPickerSwift = fs.readFileSync('ios/Sources/DocumentPicker.swift', 'utf8');
  assert.ok(docPickerSwift.includes('NativeDocumentPickerPresenter'), 'DocumentPicker must present directly via UIKit root VC');
  assert.ok(docPickerSwift.includes('forExporting:'), 'DocumentPicker must provide native forExporting support');

  const themeSwift = fs.readFileSync('ios/Sources/SA1Theme.swift', 'utf8');
  assert.ok(themeSwift.includes('AVAudioPlayer'), 'SA1Theme must play bundled BGM via AVAudioPlayer');
  assert.ok(themeSwift.includes('bgm_menu'), 'SA1Theme must load bgm_menu.mp3');
  assert.equal(themeSwift.includes('bgm_lofi'), false, 'Old bgm_lofi reference must be removed');
  assert.equal(themeSwift.includes('AudioServicesPlaySystemSound(1025)'), false, 'Save system chime (1025) must be removed');
  assert.equal(themeSwift.includes('.tracking(0.6)'), false, 'SA1GoldButtonStyle must not apply .tracking() which clips button text on iOS');

  const viewsSwift = fs.readFileSync('ios/Sources/SA1Views.swift', 'utf8');
  assert.ok(viewsSwift.includes('Sonic06GameSelectScreen'));
  assert.equal(viewsSwift.includes('Sonic06HubScreen'), false, 'Intermediate Hub menu screen must be removed');
  assert.ok(viewsSwift.includes('Sonic06BottomTabBar'), 'iOS views must navigate via clean bottom tab bar');
  assert.ok(viewsSwift.includes('ModIniParser.formatSpeed'), 'Download banner must display live download speed');
  assert.ok(viewsSwift.includes('L10n.cancelDownloadBtn'), 'Download banner must offer Cancel download button');
  assert.ok(viewsSwift.includes('DragGesture'), 'EdgyiOS workspace must support left-to-right swipe back to Game Select');
  assert.ok(viewsSwift.includes('LanguageAndCreditsSheet'), 'iOS views must include Language & Credits modal');
  assert.ok(viewsSwift.includes('ProjectCreditsView'), 'iOS views must include Project Credits view');
  assert.equal(viewsSwift.includes('L10n.menuBack'), false, 'Top-bar MENU button must be removed');
  assert.equal(viewsSwift.includes('L10n.catalogShort'), false, 'Top-bar CATALOGO button must be removed');
  assert.equal(viewsSwift.includes('L10n.exportModsFolderBtn'), false, 'Hub Export mods/ button must be removed');
  assert.equal(viewsSwift.includes('L10n.exportModsFolderFullBtn'), false, 'InstalledMods Export mods/ button must be removed');
  assert.ok(viewsSwift.includes('ModScreenshotsCarousel'), 'ModDetailSheet must display preview screenshots');
  assert.ok(viewsSwift.includes('.sheet(item: $selectedDetail)'), 'Must bind sheet directly to stable GBModDetail');
  assert.equal(viewsSwift.includes('DetailWrapper'), false, 'DetailWrapper with random UUID() must not exist');
  assert.equal(viewsSwift.includes('Sonic06FolderSelectScreen'), false, 'Step 2 folder select screen must be removed');
  assert.equal(viewsSwift.includes('Ripristina Versione Base'), false, 'Backup restore UI must be removed');
  assert.equal(viewsSwift.includes('Scrittura su disco verificata'), false, 'Disk verification banner must be removed');
  assert.equal(viewsSwift.includes('Sonic06BottomDescriptionBar'), false, 'Home bottom description bar must be removed');
  assert.equal(viewsSwift.includes('Picker("Hub GameBanana"'), false, 'Classic Hub / ShadowRecomp switcher must be removed from iOS catalog');
  assert.ok(viewsSwift.includes('ModConfigSheet'), 'iOS views must provide native ModConfigSheet for configurable mods');
  assert.ok(viewsSwift.includes('L10n.configureBtn'), 'InstalledModRowCard must show Configura button when mod has configschema.xml');
  assert.ok(viewsSwift.includes('L10n.undoChangesBtn'), 'InstalledModsScreen must show Undo button for unsaved edits');

  const gbBrowserTsx = fs.readFileSync('src/components/GameBananaBrowser.tsx', 'utf8');
  assert.equal(gbBrowserTsx.includes('6218'), false, 'Classic Hub (6218) must be removed from Web GameBananaBrowser');

  // Verify every SA1Palette.<member> used in ios/Sources exists in SA1Theme.swift
  const definedColors = new Set(Array.from(themeSwift.matchAll(/static let (\w+)/g), (m) => m[1]));
  for (const file of ['ios/Sources/SA1Theme.swift', 'ios/Sources/SA1Views.swift']) {
    const content = fs.readFileSync(file, 'utf8');
    for (const match of content.matchAll(/SA1Palette\.(\w+)/g)) {
      assert.ok(definedColors.has(match[1]), `Undefined SA1Palette member "${match[1]}" in ${file}`);
    }
  }

  // Verify every L10n.<member> used across ios/Sources exists in Localization.swift
  const l10nSwift = fs.readFileSync('ios/Sources/Localization.swift', 'utf8');
  assert.equal(l10nSwift.includes('Cheat & Codici ShadowRecomp'), false, 'Cheat menu title must be shortened to Cheat only');
  assert.ok(l10nSwift.includes('it: "Cheat (\\(activeCount) attivi)"'), 'Cheat menu title must read Cheat');
  assert.ok(l10nSwift.includes('Creato con ❤️ da hiperema'), 'Credits footer must end with Creato con ❤️ da hiperema');
  assert.ok(storeSwift.includes('cancelActiveDownload'), 'ModManagerStore must support cancelling active downloads');
  assert.ok(storeSwift.includes('DownloadLiveActivityManager.shared'), 'ModManagerStore must update Dynamic Island Live Activity');
  const definedL10n = new Set(Array.from(l10nSwift.matchAll(/static (?:var|func) (\w+)/g), (m) => m[1]));
  for (const file of ['ios/Sources/ZipHelper.swift', 'ios/Sources/ModManagerStore.swift', 'ios/Sources/SA1Views.swift', 'ios/Sources/ModConfigSchema.swift']) {
    const content = fs.readFileSync(file, 'utf8');
    for (const match of content.matchAll(/L10n\.(\w+)/g)) {
      assert.ok(definedL10n.has(match[1]), `Undefined L10n member "${match[1]}" in ${file}`);
    }
  }

  const sa1AudioTs = fs.readFileSync('src/core/sa1Audio.ts', 'utf8');
  assert.ok(sa1AudioTs.includes('/assets/bgm_menu.mp3'), 'Web BGM must use the bundled /assets/bgm_menu.mp3 track');

  const {SUPPORTED_GAMES} = await import('./games');
  assert.equal(SUPPORTED_GAMES.length, 2);
  assert.equal(SUPPORTED_GAMES[0].id, 'edgyios');
  assert.equal(SUPPORTED_GAMES[1].id, 'kronosios');
  assert.deepEqual(SUPPORTED_GAMES[1].gameBananaCatalogIds, [23176, 6836]);

  const {FALLBACK_GAMEBANANA_MODS} = await import('./modManagerEngine');
  assert.ok(FALLBACK_GAMEBANANA_MODS.some((m) => m.id === 741459));
});

test('parseOneClickModUrl parses shthrmm:, sonic06mm:, and hedgemm: 1-Click Install links and rejects non-GameBanana hosts', () => {
  const exact = parseOneClickModUrl('shthrmm:https://gamebanana.com/mmdl/1900841,gb_itemtype:Mod,gb_itemid:741459');
  assert.deepEqual(exact, {
    downloadUrl: 'https://gamebanana.com/mmdl/1900841',
    fileId: 1900841,
    itemType: 'Mod',
    itemId: 741459,
    targetGameId: 'edgyios',
  });

  const doubleSlash = parseOneClickModUrl('shthrmm://https://gamebanana.com/mmdl/1900841,Mod,741459');
  assert.deepEqual(doubleSlash, {
    downloadUrl: 'https://gamebanana.com/mmdl/1900841',
    fileId: 1900841,
    itemType: 'Mod',
    itemId: 741459,
    targetGameId: 'edgyios',
  });

  const encoded = parseOneClickModUrl(
    'shthrmm:https%3A%2F%2Fgamebanana.com%2Fmmdl%2F1900841%2Cgb_itemtype%3AMod%2Cgb_itemid%3A741459',
  );
  assert.deepEqual(encoded, {
    downloadUrl: 'https://gamebanana.com/mmdl/1900841',
    fileId: 1900841,
    itemType: 'Mod',
    itemId: 741459,
    targetGameId: 'edgyios',
  });

  const sonic06 = parseOneClickModUrl('sonic06mm://https://gamebanana.com/mmdl/1870843,Mod,616041');
  assert.deepEqual(sonic06, {
    downloadUrl: 'https://gamebanana.com/mmdl/1870843',
    fileId: 1870843,
    itemType: 'Mod',
    itemId: 616041,
    targetGameId: 'kronosios',
  });

  const hedge = parseOneClickModUrl('hedgemm:https://gamebanana.com/mmdl/1870843,gb_itemtype:Mod,gb_itemid:616041');
  assert.deepEqual(hedge, {
    downloadUrl: 'https://gamebanana.com/mmdl/1870843',
    fileId: 1870843,
    itemType: 'Mod',
    itemId: 616041,
    targetGameId: 'kronosios',
  });

  assert.equal(parseOneClickModUrl('shthrmm:https://evil.example.com/mmdl/123,gb_itemtype:Mod,gb_itemid:1'), null);
  assert.equal(parseOneClickModUrl('https://gamebanana.com/mods/741459'), null);
});

test('multi-download queue supports queueing multiple mods, aggregate Dynamic Island average, pause, prioritize/switch, and remove', async () => {
  const {
    enqueueDownloadItem,
    selectNextQueuedId,
    markItemPaused,
    prioritizeAndResumeItem,
    removeDownloadItem,
    clearFinishedDownloadItems,
    computeAggregateDownloadMetrics,
  } = await import('./downloadQueue');

  // 1. Enqueue 2 mods simultaneously
  let q = enqueueDownloadItem([], {
    id: 'dl-1',
    modId: 741459,
    modName: 'Shadow Reloaded',
    filename: 'reloaded.7z',
    filesize: 100_000_000,
    phase: 'In coda',
    totalBytes: 100_000_000,
  }).queue;

  // Deduplication prevents queueing the exact same active mod+filename twice
  const dupAttempt = enqueueDownloadItem(q, {
    id: 'dl-1-dup',
    modId: 741459,
    modName: 'Shadow Reloaded',
    filename: 'reloaded.7z',
    filesize: 100_000_000,
    phase: 'In coda',
    totalBytes: 100_000_000,
  });
  assert.equal(dupAttempt.added, false);
  assert.equal(dupAttempt.queue.length, 1);

  q = enqueueDownloadItem(q, {
    id: 'dl-2',
    modId: 583201,
    modName: 'HD Textures Pack',
    filename: 'textures.zip',
    filesize: 200_000_000,
    phase: 'In coda',
    totalBytes: 200_000_000,
  }).queue;
  assert.equal(q.length, 2);

  // 2. First queued item starts downloading, second stays queued
  assert.equal(selectNextQueuedId(q), 'dl-1');
  q = q.map((item) =>
    item.id === 'dl-1'
      ? {...item, status: 'downloading' as const, progress: 0.6, loadedBytes: 60_000_000, bytesPerSecond: 5_000_000}
      : item,
  );
  // While dl-1 is downloading, selectNextQueuedId returns null
  assert.equal(selectNextQueuedId(q), null);

  // 3. Aggregate average across 2 active/queued downloads (60% and 0% -> 30% average!)
  const agg1 = computeAggregateDownloadMetrics(q);
  assert.ok(agg1);
  assert.equal(agg1.averagePercent, 30);
  assert.equal(agg1.activeCount, 2);
  assert.equal(agg1.totalBatchCount, 2);
  assert.equal(agg1.primaryModName, 'Shadow Reloaded');
  assert.equal(agg1.isAllPaused, false);

  // 4. Pause active download (dl-1) -> dl-2 becomes the next queued item to start automatically
  q = markItemPaused(q, 'dl-1', 'In pausa');
  assert.equal(q.find((i) => i.id === 'dl-1')?.status, 'paused');
  assert.equal(selectNextQueuedId(q), 'dl-2');

  // Start dl-2 and advance it to 40% (dl-1 still paused at 60% -> average (60 + 40) / 2 = 50%!)
  q = q.map((item) =>
    item.id === 'dl-2'
      ? {...item, status: 'downloading' as const, progress: 0.4, loadedBytes: 80_000_000, bytesPerSecond: 4_000_000}
      : item,
  );
  const agg2 = computeAggregateDownloadMetrics(q);
  assert.ok(agg2);
  assert.equal(agg2.averagePercent, 50);
  assert.equal(agg2.primaryModName, 'HD Textures Pack');

  // 5. Prioritize/resume dl-1 while dl-2 is downloading -> pauses dl-2 and moves dl-1 to front as queued
  const switched = prioritizeAndResumeItem(q, 'dl-1', 'In pausa', 'In coda');
  assert.equal(switched.pausedPreviousId, 'dl-2');
  assert.equal(switched.queue[0].id, 'dl-1');
  assert.equal(switched.queue[0].status, 'queued');
  assert.equal(switched.queue.find((i) => i.id === 'dl-2')?.status, 'paused');
  assert.equal(selectNextQueuedId(switched.queue), 'dl-1');

  // 6. Removing dl-2 leaves only dl-1 at 60% -> aggregate average jumps to 60%
  const afterRemove = removeDownloadItem(switched.queue, 'dl-2');
  assert.equal(afterRemove.length, 1);
  assert.equal(computeAggregateDownloadMetrics(afterRemove)?.averagePercent, 60);

  // 7. Marking dl-1 completed and clearing finished leaves empty queue
  const doneQueue = afterRemove.map((i) => ({...i, status: 'completed' as const, progress: 1}));
  assert.equal(computeAggregateDownloadMetrics(doneQueue)?.isAllFinished, true);
  assert.equal(clearFinishedDownloadItems(doneQueue).length, 0);
});

test('iOS Dynamic Island background keep-alive and multi-download queue plumbing are configured correctly', async () => {
  const fs = await import('node:fs');

  const infoPlist = fs.readFileSync('ios/Info.plist', 'utf8');
  assert.ok(
    infoPlist.includes('NSSupportsLiveActivitiesFrequentUpdates'),
    'Info.plist must enable NSSupportsLiveActivitiesFrequentUpdates so Dynamic Island keeps updating frequently',
  );
  assert.ok(
    infoPlist.includes('UIBackgroundModes') && infoPlist.includes('<string>audio</string>'),
    'Info.plist must include audio background mode for silent mixWithOthers download keep-alive',
  );

  const liveManager = fs.readFileSync('ios/Sources/DownloadLiveActivityManager.swift', 'utf8');
  assert.ok(liveManager.includes('BackgroundDownloadKeepAlive'), 'Must include BackgroundDownloadKeepAlive to prevent iOS suspension during background downloads');
  assert.ok(liveManager.includes('.mixWithOthers'), 'Silent keep-alive audio session must use .mixWithOthers');
  assert.ok(liveManager.includes('player.volume = 0.01'), 'Pulse keep-alive audio must use 0.01 volume on all-zero PCM (XITRIX/iTorrent pattern)');
  assert.ok(liveManager.includes('stopPulseAudio()'), 'Must immediately stop audio after renewing UIBackgroundTask so liveactivitiesd does not suppress background Activity.update()');
  assert.ok(liveManager.includes('DownloadQueueAggregator.summarize'), 'Dynamic Island manager must compute aggregate average across queued/active downloads');

  const widgetSwift = fs.readFileSync('ios/WidgetExtension/ChaosLoaderLiveActivity.swift', 'utf8');
  assert.ok(widgetSwift.includes('return DynamicIsland {'), 'Widget must keep explicit return DynamicIsland for Swift 5.9 / Xcode 16.4');
  assert.ok(widgetSwift.includes('state.activeCount') && widgetSwift.includes('state.totalCount'), 'Widget must show multi-download counts');

  const storeSwift = fs.readFileSync('ios/Sources/ModManagerStore.swift', 'utf8');
  assert.ok(storeSwift.includes('pauseActiveDownload'), 'BackgroundModDownloader must support pausing via cancel(byProducingResumeData:)');
  assert.ok(storeSwift.includes('enqueueGameBananaMod'), 'ModManagerStore must enqueue multiple downloads');
  assert.ok(storeSwift.includes('pauseDownload'), 'ModManagerStore must support pausing an active download');
  assert.ok(storeSwift.includes('resumeOrStartDownload'), 'ModManagerStore must support resuming or starting a queued download');
  assert.ok(storeSwift.includes('removeDownload'), 'ModManagerStore must support removing an individual download');
  assert.ok(storeSwift.includes('handleScenePhase'), 'ModManagerStore must sync Dynamic Island on scenePhase transitions');

  const appSwift = fs.readFileSync('ios/Sources/SonicModManagerApp.swift', 'utf8');
  assert.ok(appSwift.includes('store.handleScenePhase(newPhase)'), 'App must forward scenePhase to ModManagerStore');

  const viewsSwift = fs.readFileSync('ios/Sources/SA1Views.swift', 'utf8');
  assert.ok(viewsSwift.includes('GameBananaDownloadQueueBanner'), 'SA1Views must render GameBananaDownloadQueueBanner');
  assert.ok(viewsSwift.includes('L10n.pauseBtn') && viewsSwift.includes('L10n.resumeBtn') && viewsSwift.includes('L10n.startNowBtn'), 'Queue banner must expose Pause, Resume, and Start buttons');
});

test('iOS diagnostic logger and web diagnostic log utilities capture Dynamic Island, heartbeat, keep-alive, and URLSession telemetry', async () => {
  const fs = await import('node:fs');
  const {formatDiagnosticLine, trimDiagnosticLines} = await import('./diagnosticLog');

  // Verify pure Web formatter & trimmer
  const sampleDate = new Date(2026, 10, 28, 14, 5, 9, 42);
  const formatted = formatDiagnosticLine('ACTIVITY', 'update pct=55%\nnext', sampleDate);
  assert.equal(formatted, '[2026-11-28 14:05:09.042] [WEB] [ACTIVITY] update pct=55% | next');

  const trimmed = trimDiagnosticLines(['a', 'b', 'c', 'd', 'e'], 3);
  assert.deepEqual(trimmed, ['[... older log lines trimmed ...]', 'd', 'e']);

  // Verify iOS DiagnosticLogger.swift writes ChaosLoaderiOS_debug.log safely
  const loggerSwift = fs.readFileSync('ios/Sources/DiagnosticLogger.swift', 'utf8');
  assert.ok(loggerSwift.includes('ChaosLoaderiOS_debug.log'), 'Logger must persist to Documents/ChaosLoaderiOS_debug.log');
  assert.ok(loggerSwift.includes('AVAudioSession.interruptionNotification'), 'Logger must observe audio session interruptions');
  assert.ok(loggerSwift.includes('frequentPushesEnabled'), 'Logger must record ActivityKit frequentPushesEnabled capability');
  assert.ok(loggerSwift.includes('activityStateLabel'), 'Logger must log Live Activity state transitions');

  // Verify DownloadLiveActivityManager heartbeat, ActivityKit update tracing, and budget-safe throttling
  const liveManager = fs.readFileSync('ios/Sources/DownloadLiveActivityManager.swift', 'utf8');
  assert.ok(liveManager.includes('"HEARTBEAT"'), 'DownloadLiveActivityManager must emit 5s HEARTBEAT logs while active');
  assert.ok(liveManager.includes('"ACTIVITY"'), 'DownloadLiveActivityManager must trace ActivityKit request/update/end');
  assert.ok(liveManager.includes('"KEEPALIVE"'), 'BackgroundDownloadKeepAlive must log activate/deactivate and silent player state');
  assert.ok(liveManager.includes('activeTaskDiagnosticSnapshot'), 'Heartbeat must include URLSession active task snapshot');
  assert.ok(liveManager.includes('runRenewalLoop'), 'Must run XITRIX/iTorrent 10s pulse -> beginBackgroundTask -> stopAudio renewal loop');
  assert.ok(liveManager.includes('LiveActivityBackgroundTask'), 'Must protect Live Activity finish/cancel dismissal with LiveActivityBackgroundTask');
  assert.ok(liveManager.includes('throttleDuration: CFTimeInterval = 4.0'), 'Must push real-time Dynamic Island updates every 4s (matching iTorrent 5s throttle)');
  assert.ok(liveManager.includes('relevanceScore: relevanceScore'), 'Must provide explicit relevanceScore on ActivityContent');
  assert.ok(liveManager.includes('endingActivityIds'), 'Must deduplicate activity.end calls during cancel');
  assert.ok(liveManager.includes('isLiveActivityUnsupportedForSession'), 'LiveActivity manager must latch unsupportedTarget (e.g. LiveContainer) to prevent 3s XPC freezes');
  assert.ok(liveManager.includes('requestRetryCooldown'), 'LiveActivity manager must enforce cooldown backoff on failed Activity.request calls');
  assert.ok(liveManager.includes('guard appState == .active else { return }'), 'Activity.request must only run in foreground-active state');
  assert.ok(liveManager.includes('isBackground && isLiveActivitySupported'), 'Silent-pulse keep-alive must only activate in background when Live Activities are supported');

  const zipHelperSwift = fs.readFileSync('ios/Sources/ZipHelper.swift', 'utf8');
  assert.ok(zipHelperSwift.includes('lastEmitProgress'), 'SevenZipProgressBridge must throttle extraction progress callbacks');
  assert.ok(zipHelperSwift.includes('try fm.moveItem(at: item.sourceURL, to: dstFile)'), 'ModArchiveInstaller must use zero-RAM moveItem instead of loading large mod files into Data');

  const attrsSwift = fs.readFileSync('ios/Shared/ModDownloadActivityAttributes.swift', 'utf8');
  assert.ok(attrsSwift.includes('var updatedAt: Date'), 'ContentState must include updatedAt timestamp for distinct ActivityKit updates');

  const widgetSwift = fs.readFileSync('ios/WidgetExtension/ChaosLoaderLiveActivity.swift', 'utf8');
  assert.ok(widgetSwift.includes('ProgressView(value: min(max(state.progress, 0.0), 1.0))'), 'Live Activity widget must display exact real-time progress value');

  // Verify ModManagerStore & SonicModManagerApp instrumentation
  const storeSwift = fs.readFileSync('ios/Sources/ModManagerStore.swift', 'utf8');
  assert.ok(storeSwift.includes('func activeTaskDiagnosticSnapshot()'), 'BackgroundModDownloader must expose activeTaskDiagnosticSnapshot()');
  assert.ok(storeSwift.includes('"URLSESSION"'), 'BackgroundModDownloader must log URLSession lifecycle & progress');
  assert.ok(storeSwift.includes('UIBackgroundTask EXPIRED'), 'ModManagerStore must log UIBackgroundTask expiration');

  const appSwift = fs.readFileSync('ios/Sources/SonicModManagerApp.swift', 'utf8');
  assert.ok(appSwift.includes('AppDiagnosticLogger.shared.logLaunchHeader()'), 'App must log session header on launch');

  // Verify in-app DiagnosticLogsView & 1-tap ShareLink export without cluttering subtitles
  const viewsSwift = fs.readFileSync('ios/Sources/SA1Views.swift', 'utf8');
  assert.ok(viewsSwift.includes('import UIKit'), 'SA1Views must import UIKit for UIPasteboard');
  assert.ok(viewsSwift.includes('DiagnosticLogsView'), 'SA1Views must provide in-app DiagnosticLogsView');
  assert.ok(viewsSwift.includes('ShareLink(item: AppDiagnosticLogger.shared.logFileURL)'), 'DiagnosticLogsView must offer 1-tap ShareLink export of ChaosLoaderiOS_debug.log');
  assert.equal(viewsSwift.includes('L10n.diagnosticLogsSubtitle'), false, 'Diagnostic Logs button/header must not display distracting subtitle text');
  assert.equal(viewsSwift.includes('ChaosLoaderiOS v1.1.0 · hiperema'), false, 'Project Credits button must not display redundant subtitle text');
  assert.ok(viewsSwift.includes('v1.1.0 · com.hiperema.chaosloader.ios'), 'iOS Project Credits must display v1.1.0');

  const webModal = fs.readFileSync('src/components/LanguageCreditsModal.tsx', 'utf8');
  assert.equal(webModal.includes('t.diagnosticLogsSubtitle'), false, 'Web Diagnostic Logs button/header must not display distracting subtitle text');
  assert.equal(webModal.includes('ChaosLoaderiOS v1.1.0 · hiperema'), false, 'Web Project Credits button must not display redundant subtitle text');
  assert.ok(webModal.includes('v1.1.0 · com.hiperema.chaosloader.ios'), 'Web Project Credits must display v1.1.0');
});

test('GitHub README.md, LEGAL.md, .gitignore, asset hygiene, and complete credits pass legal & attribution checks', async () => {
  const fs = await import('node:fs');
  const crypto = await import('node:crypto');

  assert.ok(fs.existsSync('README.md'), 'README.md must exist at repo root');
  assert.ok(fs.existsSync('LEGAL.md'), 'LEGAL.md must exist at repo root');

  const readme = fs.readFileSync('README.md', 'utf8');
  assert.ok(readme.includes('ios/AppIcon.jpg'), 'README must feature the ChaosLoaderiOS icon');
  assert.ok(readme.includes('hiperema95-ctrl/edgyios'), 'README must link and credit hiperema/EdgyiOS');
  assert.ok(readme.includes('hiperema95-ctrl/KronosiOS'), 'README must link and credit hiperema/KronosiOS');
  assert.ok(readme.includes('sonicnext-dev/MarathonRecomp'), 'README must link and credit sonicnext-dev/MarathonRecomp');
  assert.ok(readme.includes('XITRIX/iTorrent'), 'README must credit XITRIX/iTorrent');
  assert.ok(readme.includes('Google Flow Music'), 'README must disclose Google Flow Music BGM');
  assert.ok(readme.includes('Google AI Studio'), 'README must disclose Google AI Studio co-development');
  assert.ok(readme.includes('LEGAL.md'), 'README must link to LEGAL.md');
  assert.ok(readme.includes('build-ios-ipa.yml'), 'README Cloud Build must reference actual GitHub Actions workflow');

  const legal = fs.readFileSync('LEGAL.md', 'utf8');
  assert.ok(legal.includes('Zero Copyrighted Assets'), 'LEGAL.md must include Zero Copyrighted Assets policy');
  assert.ok(legal.includes('Google Flow Music'), 'LEGAL.md must document Google Flow Music audio provenance');
  assert.ok(legal.includes('MIT License'), 'LEGAL.md must license original code under MIT for UnRAR compatibility');
  assert.ok(legal.includes('RARLAB Freeware UnRAR License'), 'LEGAL.md must include mandatory RARLAB UnRAR decompression-only notice');
  assert.ok(legal.includes('must NOT be used to re-create the RAR compression algorithm'), 'LEGAL.md must state RARLAB non-compression clause');
  assert.ok(legal.includes('hiperema95-ctrl/edgyios'), 'LEGAL.md must credit hiperema/EdgyiOS');
  assert.ok(legal.includes('hiperema95-ctrl/KronosiOS'), 'LEGAL.md must credit hiperema/KronosiOS');
  assert.ok(legal.includes('sonicnext-dev/MarathonRecomp'), 'LEGAL.md must document MarathonRecomp interoperability');
  assert.ok(legal.includes('XITRIX/iTorrent'), 'LEGAL.md must credit XITRIX/iTorrent clean-room inspiration');
  assert.ok(legal.includes('acts solely as an independent client'), 'LEGAL.md must clarify ChaosLoaderiOS acts as a direct client for GameBanana downloads');

  // Verify ios/Resources/bgm_menu.mp3 matches public/assets/bgm_menu.mp3 & KronosiOS logo asset exists
  assert.equal(fs.existsSync('public/assets/bgm_menu.mp3'), true, 'Web Google Flow Music BGM must exist at public/assets/bgm_menu.mp3');
  assert.equal(fs.existsSync('public/assets/kronosios-logo.jpg'), true, 'KronosiOS logo asset must exist at public/assets/kronosios-logo.jpg');
  const iosBgmHash = crypto.createHash('sha256').update(fs.readFileSync('ios/Resources/bgm_menu.mp3')).digest('hex');
  const webBgmHash = crypto.createHash('sha256').update(fs.readFileSync('public/assets/bgm_menu.mp3')).digest('hex');
  assert.equal(iosBgmHash, webBgmHash, 'iOS bgm_menu.mp3 must match Web public/assets/bgm_menu.mp3 Google Flow Music track');

  // Verify .gitignore blocks copyrighted game/mod extensions, vendored packages, and temporary chat uploads
  const gitignore = fs.readFileSync('.gitignore', 'utf8');
  for (const rule of ['*.xbe', '*.xex', '*.iso', '*.xiso', '*.arc', '*.xma', '*.wmv', '*.7z', '*.rar', '*.zip', 'ios/Vendor/', '*.ipa', 'public/assets/aistudio/*']) {
    assert.ok(gitignore.includes(rule), `.gitignore must block/allow ${rule}`);
  }

  // Verify in-app credits on both iOS and Web credit hiperema/EdgyiOS, hiperema/KronosiOS, MarathonRecomp, XITRIX/iTorrent, and Google Flow Music
  const viewsSwift = fs.readFileSync('ios/Sources/SA1Views.swift', 'utf8');
  assert.ok(viewsSwift.includes('hiperema / EdgyiOS'), 'iOS credits must include hiperema / EdgyiOS');
  assert.ok(viewsSwift.includes('hiperema / KronosiOS'), 'iOS credits must include hiperema / KronosiOS');
  assert.ok(viewsSwift.includes('sonicnext-dev / MarathonRecomp'), 'iOS credits must include sonicnext-dev / MarathonRecomp');
  assert.ok(viewsSwift.includes('XITRIX / iTorrent'), 'iOS credits must include XITRIX / iTorrent');
  assert.ok(viewsSwift.includes('Google Flow Music'), 'iOS credits must include Google Flow Music');

  const webModal = fs.readFileSync('src/components/LanguageCreditsModal.tsx', 'utf8');
  assert.ok(webModal.includes('hiperema / EdgyiOS'), 'Web credits must include hiperema / EdgyiOS');
  assert.ok(webModal.includes('hiperema / KronosiOS'), 'Web credits must include hiperema / KronosiOS');
  assert.ok(webModal.includes('sonicnext-dev / MarathonRecomp'), 'Web credits must include sonicnext-dev / MarathonRecomp');
  assert.ok(webModal.includes('XITRIX / iTorrent'), 'Web credits must include XITRIX / iTorrent');
  assert.ok(webModal.includes('Google Flow Music'), 'Web credits must include Google Flow Music');
});



