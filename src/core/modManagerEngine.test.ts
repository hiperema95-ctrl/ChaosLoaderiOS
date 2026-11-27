import assert from 'node:assert/strict';
import test from 'node:test';
import {generateLiveContainerIOSProject} from './iosProjectGenerator';
import {
  buildShadowRecompFiles,
  computeBackupDiff,
  createBackupSnapshot,
  createDemoEdgyWorkspace,
  detectEdgyIOSFiles,
  detectSentinelFile,
  inspectArchiveEntries,
  parseModIni,
  reorderMod,
  restoreBackupSnapshot,
  serializeModIni,
  stageInstallMod,
  toggleCode,
  toggleMod,
} from './modManagerEngine';

test('parseModIni handles SA Mod Manager sectioned and flat formats', () => {
  const sample = `
[Desc]
Title="2A Shadow Improved"
Author="SonicModder"
Version="1.4"
Description="Migliora modello e texture"
Category="Models/Skins"

[Main]
DLLFile=ShadowEnhancements.dll
IncludeDir0=.

[Update]
ItemID=744120
`;
  const parsed = parseModIni(sample, 'Fallback');
  assert.equal(parsed.name, '2A Shadow Improved');
  assert.equal(parsed.author, 'SonicModder');
  assert.equal(parsed.version, '1.4');
  assert.equal(parsed.dllFile, 'ShadowEnhancements.dll');
  assert.equal(parsed.gameBananaItemId, 744120);

  const serialized = serializeModIni(parsed);
  const reparsed = parseModIni(serialized);
  assert.equal(reparsed.name, '2A Shadow Improved');
  assert.equal(reparsed.gameBananaItemId, 744120);
});

test('inspectArchiveEntries flags Windows DLLs as partial-no-dll on iOS arm64', () => {
  const withDll = inspectArchiveEntries(
    ['MyMod/mod.ini', 'MyMod/plugin.dll', 'MyMod/files/ONE/shadow.one'],
    'Name=DLL Test Mod\nAuthor=Dev\nDLLFile=plugin.dll',
    'MyMod.zip',
  );
  assert.equal(withDll.hasDll, true);
  assert.equal(withDll.iosCompatibility, 'partial-no-dll');
  assert.equal(withDll.suggestedFolderName, 'MyMod');
  assert.equal(withDll.fileCount, 3);

  const assetOnly = inspectArchiveEntries(
    ['TexturePack/mod.ini', 'TexturePack/files/ONE/shadow.one'],
    'Name=HD Textures\nAuthor=Artist',
    'TexturePack.zip',
  );
  assert.equal(assetOnly.hasDll, false);
  assert.equal(assetOnly.iosCompatibility, 'full');
});

test('detectEdgyIOSFiles recognizes ShadowRecomp sentinel files and installed mod folders', () => {
  const detected = detectEdgyIOSFiles('ShadowRecomp', [
    'config.toml',
    'default.xbe',
    'files/ONE/shadow.one',
    'files/ADX/s_bgm.afs',
    'mods/.modloader/profiles/Default.json',
    'mods/2A_Shadow_Improved/mod.ini',
    'mods/Radio_Filter/mod.ini',
  ]);
  assert.equal(detected.connected, true);
  assert.equal(detected.confidence, 'high');
  assert.equal(detected.missingCoreAssets.length, 0);
  assert.equal(detected.hasExistingProfiles, true);
  assert.deepEqual(detected.detectedModFolders, ['2A_Shadow_Improved', 'Radio_Filter']);
});

test('detectSentinelFile accepts EdgyiOS marker files and rejects random files', () => {
  const ok = detectSentinelFile('config.toml');
  assert.equal(ok.valid, true);
  assert.equal(ok.detection?.mode, 'sentinel-file');

  const bad = detectSentinelFile('notes.txt');
  assert.equal(bad.valid, false);
});

test('buildShadowRecompFiles emits valid SA Mod Manager JSON & ModsConfig.toml in priority order', () => {
  const demo = createDemoEdgyWorkspace();
  const files = buildShadowRecompFiles(demo.mods, demo.codes);

  const profiles = JSON.parse(files.profilesJson) as {ProfileIndex: number; ProfilesList: Array<{Filename: string}>};
  assert.equal(profiles.ProfileIndex, 0);
  assert.equal(profiles.ProfilesList[0].Filename, 'Default.json');

  const def = JSON.parse(files.defaultProfileJson) as {EnabledMods: string[]; EnabledCodes: string[]};
  assert.deepEqual(def.EnabledMods, ['EdgyiOS_HD_HUD_Pack', '2A_Shadow_Improved']);
  assert.ok(def.EnabledCodes.includes('Widescreen16_9_Fix'));
  assert.ok(files.modsConfigToml.includes('"EdgyiOS_HD_HUD_Pack"'));
});

test('backup, diff, reorder, toggle, and restore preserve exact original state', () => {
  const demo = createDemoEdgyWorkspace();
  const originalBackup = demo.backups[0];
  assert.equal(originalBackup.isOriginal, true);

  let mods = toggleMod(demo.mods, 'mod_demo_radio_audio');
  mods = reorderMod(mods, 'mod_demo_2a_shadow', 'up');
  const codes = toggleCode(demo.codes, 'DisableMotionBlur');

  const diff = computeBackupDiff(mods, codes, originalBackup);
  assert.equal(diff.orderChanged, true);
  assert.equal(diff.enabledChanged.length, 1);
  assert.equal(diff.enabledChanged[0].folderName, 'Radio_Filter_Restoration');
  assert.deepEqual(diff.codesAdded, ['DisableMotionBlur']);

  const preSaveBackup = createBackupSnapshot(mods, codes, {
    label: 'Pre-save',
    isOriginal: false,
    reason: 'pre-save',
  });
  assert.equal(preSaveBackup.enabledModFolders.length, 3);

  const restored = restoreBackupSnapshot(mods, codes, originalBackup);
  assert.deepEqual(
    restored.mods.map((m) => m.folderName),
    demo.mods.map((m) => m.folderName),
  );
  assert.deepEqual(
    restored.mods.filter((m) => m.enabled).map((m) => m.folderName),
    ['EdgyiOS_HD_HUD_Pack', '2A_Shadow_Improved'],
  );
  assert.equal(
    restored.codes.find((c) => c.id === 'DisableMotionBlur')?.enabled,
    false,
  );
});

test('stageInstallMod prevents duplicate folders when reinstalling same GameBanana mod', () => {
  const demo = createDemoEdgyWorkspace();
  const updated = stageInstallMod(demo.mods, {
    ...demo.mods[1],
    id: 'new_id',
    version: '1.5',
  });
  assert.equal(updated.length, demo.mods.length);
  assert.equal(updated[1].version, '1.5');
});

test('generateLiveContainerIOSProject produces SwiftUI + GitHub Actions IPA bundle without launching EdgyiOS', () => {
  const files = generateLiveContainerIOSProject();
  const paths = files.map((f) => f.path);
  assert.ok(paths.includes('.github/workflows/build-ios-ipa.yml'));
  assert.ok(paths.includes('ios/project.yml'));
  assert.ok(paths.includes('ios/Sources/SonicModManagerApp.swift'));
  assert.ok(paths.includes('ios/Sources/ModManagerStore.swift'));
  assert.ok(paths.includes('ios/Info.plist'));
  assert.ok(paths.includes('ios/Entitlements.plist'));

  const storeFile = files.find((f) => f.path === 'ios/Sources/ModManagerStore.swift')!;
  assert.ok(storeFile.content.includes('Default.json'));
  assert.ok(storeFile.content.includes('LiveContainer'));
  assert.equal(storeFile.content.includes('UIApplication.shared.open'), false);
});

test('repository contains complete EdgyiOS-style GitHub Actions IPA workflow and native iOS sources', async () => {
  const fs = await import('node:fs');
  const required = [
    '.github/workflows/build-ios-ipa.yml',
    'ios/project.yml',
    'ios/Info.plist',
    'ios/Entitlements.plist',
    'ios/AppIcon.jpg',
    'ios/RELEASE_NOTES.md',
    'ios/Sources/SonicModManagerApp.swift',
    'ios/Sources/SA1Theme.swift',
    'ios/Sources/Models.swift',
    'ios/Sources/ZipHelper.swift',
    'ios/Sources/DocumentPicker.swift',
    'ios/Sources/ModManagerStore.swift',
    'ios/Sources/SA1Views.swift',
  ];
  for (const rel of required) {
    assert.equal(fs.existsSync(rel), true, `Missing required iOS build file: ${rel}`);
  }
  const yml = fs.readFileSync('.github/workflows/build-ios-ipa.yml', 'utf8');
  assert.ok(yml.includes('macos-15'));
  assert.ok(yml.includes('workflow_dispatch'));
  assert.ok(yml.includes('xcodegen generate'));
  assert.ok(yml.includes('CODE_SIGNING_ALLOWED=NO'));
  assert.ok(yml.includes('plutil -replace CFBundleExecutable'));
  assert.ok(yml.includes('ldid -Sios/Entitlements.plist'));
  assert.ok(yml.includes('actions/upload-artifact@v4'));
  assert.ok(yml.includes('gh release create'));

  const projectYml = fs.readFileSync('ios/project.yml', 'utf8');
  assert.equal(/\n\s+info:\s*\n/.test(projectYml), false, 'ios/project.yml must not declare an info: block that overwrites Info.plist');

  const infoPlist = fs.readFileSync('ios/Info.plist', 'utf8');
  assert.equal(infoPlist.includes('$('), false, 'ios/Info.plist must not contain unexpanded Xcode variables');
  assert.ok(infoPlist.includes('<string>SonicModiOS</string>'));

  const storeSwift = fs.readFileSync('ios/Sources/ModManagerStore.swift', 'utf8');
  assert.equal(storeSwift.includes('UIApplication.shared.open'), false);
  assert.equal(storeSwift.includes('Sonic Adventure DX'), false, 'Must not include unrequested SADX game');
  assert.equal(storeSwift.includes('UnleashedRecomp'), false, 'Must not include unrequested UnleashedRecomp game');
  assert.ok(storeSwift.includes('apiv11/Mod/Index'), 'iOS catalog must query GameBanana Mod/Index');
  assert.ok(storeSwift.includes('Generic_MostDownloaded'));

  const gamesTs = fs.readFileSync('src/core/games.ts', 'utf8');
  assert.equal(gamesTs.includes('Sonic Adventure DX'), false, 'games.ts must not include SADX');
  assert.equal(gamesTs.includes('UnleashedRecomp'), false, 'games.ts must not include UnleashedRecomp');
  assert.equal(fs.existsSync('public/assets/edgyios-logo.jpg'), true, 'Official EdgyiOS GitHub logo must be present');

  const serverTs = fs.readFileSync('server.ts', 'utf8');
  assert.ok(serverTs.includes('apiv11/Mod/Index'), 'server.ts must query GameBanana Mod/Index');
  assert.ok(serverTs.includes('Generic_MostDownloaded'));

  const {SUPPORTED_GAMES} = await import('./games');
  assert.equal(SUPPORTED_GAMES.length, 1);
  assert.equal(SUPPORTED_GAMES[0].id, 'edgyios');

  const {FALLBACK_GAMEBANANA_MODS} = await import('./modManagerEngine');
  assert.ok(FALLBACK_GAMEBANANA_MODS.some((m) => m.id === 741459), 'Fallback catalog must include Shadow The Hedgehog Reloaded (741459)');
});
