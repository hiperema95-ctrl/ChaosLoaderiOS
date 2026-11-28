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

test('repository contains native iOS PLzmaSDK .7z + Unrar .rar extractors, region L10n, BGM MP3, silent save, and ONLY EdgyiOS', async () => {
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
  assert.ok(yml.includes('APP_VERSION: "1.0.0"'), 'Workflow must be reset to version 1.0.0');
  assert.ok(yml.includes('PLzmaSDK'), 'Workflow must fetch PLzmaSDK for native .7z extraction');
  assert.ok(yml.includes('Unrar.swift'), 'Workflow must fetch Unrar.swift for native .rar extraction');
  assert.ok(yml.includes('bgm_menu.mp3'), 'Workflow must ensure bgm_menu.mp3 is bundled');
  assert.equal(fs.existsSync('ios/Resources/bgm_lofi.mp3'), false, 'Old bgm_lofi.mp3 must be removed');
  assert.ok(yml.includes('xcodegen generate'));
  assert.ok(yml.includes('plutil -replace CFBundleExecutable'));

  const projectYml = fs.readFileSync('ios/project.yml', 'utf8');
  assert.ok(projectYml.includes('PRODUCT_NAME: ChaosLoaderiOS'));
  assert.ok(projectYml.includes('PRODUCT_BUNDLE_IDENTIFIER: com.hiperema.chaosloader.ios'));
  assert.ok(projectYml.includes('MARKETING_VERSION: "1.0.0"'));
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
  assert.ok(storeSwift.includes('enterEdgyiOSHub'), 'iOS store must navigate straight from Game Select to Hub');
  assert.ok(storeSwift.includes('extractPreviewImages'), 'iOS store must parse GameBanana preview screenshots');
  assert.ok(storeSwift.includes('apiv11/Mod/Index'));
  assert.ok(storeSwift.includes('let catalogGameId: Int = 26416'), 'iOS catalog must be locked to ShadowRecomp (26416)');
  assert.ok(storeSwift.includes('pendingDeletedFolders'), 'iOS store must defer folder deletion until SALVA');
  assert.ok(storeSwift.includes('discardUnsavedChanges'), 'iOS store must allow undoing unsaved deletions/edits');
  assert.ok(storeSwift.includes('handleIncomingOneClickURL'), 'iOS store must handle incoming shthrmm: 1-Click links');
  assert.ok(storeSwift.includes('ModConfigSchemaIO.saveConfigValues'), 'iOS store must commit mod configschema values on SALVA');
  const installedInitMatch = storeSwift.match(/InstalledModRecord\(([\s\S]*?)\)/);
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
  assert.ok(sa1AudioTs.includes('Cyber_Menu_Ambient_Beat_91bb735b.mp3'), 'Web BGM must use the new Cyber Menu Ambient Beat track');

  const {SUPPORTED_GAMES} = await import('./games');
  assert.equal(SUPPORTED_GAMES.length, 1);
  assert.equal(SUPPORTED_GAMES[0].id, 'edgyios');

  const {FALLBACK_GAMEBANANA_MODS} = await import('./modManagerEngine');
  assert.ok(FALLBACK_GAMEBANANA_MODS.some((m) => m.id === 741459));
});

test('parseOneClickModUrl parses GameBanana shthrmm: 1-Click Install links and rejects non-GameBanana hosts', () => {
  const exact = parseOneClickModUrl('shthrmm:https://gamebanana.com/mmdl/1900841,gb_itemtype:Mod,gb_itemid:741459');
  assert.deepEqual(exact, {
    downloadUrl: 'https://gamebanana.com/mmdl/1900841',
    fileId: 1900841,
    itemType: 'Mod',
    itemId: 741459,
  });

  const doubleSlash = parseOneClickModUrl('shthrmm://https://gamebanana.com/mmdl/1900841,Mod,741459');
  assert.deepEqual(doubleSlash, {
    downloadUrl: 'https://gamebanana.com/mmdl/1900841',
    fileId: 1900841,
    itemType: 'Mod',
    itemId: 741459,
  });

  const encoded = parseOneClickModUrl(
    'shthrmm:https%3A%2F%2Fgamebanana.com%2Fmmdl%2F1900841%2Cgb_itemtype%3AMod%2Cgb_itemid%3A741459',
  );
  assert.deepEqual(encoded, {
    downloadUrl: 'https://gamebanana.com/mmdl/1900841',
    fileId: 1900841,
    itemType: 'Mod',
    itemId: 741459,
  });

  assert.equal(parseOneClickModUrl('shthrmm:https://evil.example.com/mmdl/123,gb_itemtype:Mod,gb_itemid:1'), null);
  assert.equal(parseOneClickModUrl('https://gamebanana.com/mods/741459'), null);
});
