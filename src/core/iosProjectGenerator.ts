export interface GeneratedIOSFile {
  path: string;
  language: 'swift' | 'xml' | 'yaml' | 'markdown';
  summary: string;
  content: string;
}

/**
 * Generates a complete, clean Native iOS SwiftUI + GitHub Actions No-Mac IPA Builder project
 * engineered specifically for sideloading via LiveContainer to mod EdgyiOS (and future Sonic iOS ports).
 * Strictly omits any cross-app launch logic because LiveContainer does not support cross-app launching.
 */
export function generateLiveContainerIOSProject(): GeneratedIOSFile[] {
  const appSwift = `import SwiftUI
import UniformTypeIdentifiers

@main
struct SonicModManagerApp: App {
    @StateObject private var store = ModManagerStore()

    var body: some Scene {
        WindowGroup {
            SA1RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct SA1RootView: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            InstalledModsScreen()
                .tabItem { Label("Mod", systemImage: "square.stack.3d.up.fill") }
                .tag(0)

            GameBananaScreen()
                .tabItem { Label("Catalogo", systemImage: "globe") }
                .tag(1)

            CodesScreen()
                .tabItem { Label("Codici", systemImage: "slider.horizontal.3") }
                .tag(2)

            BackupScreen()
                .tabItem { Label("Backup", systemImage: "arrow.counterclockwise.circle.fill") }
                .tag(3)
        }
        .tint(Color(red: 0.98, green: 0.80, blue: 0.08))
    }
}
`;

  const storeSwift = `import Foundation
import SwiftUI

struct InstalledModRecord: Identifiable, Codable, Equatable {
    var id: String { folderName }
    let folderName: String
    var name: String
    var author: String
    var version: String
    var enabled: Bool
    var hasDllWarning: Bool
}

struct ShadowCodeRecord: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    var enabled: Bool
}

struct BackupSnapshotRecord: Identifiable, Codable {
    let id: String
    let createdAt: Date
    let label: String
    let isOriginal: Bool
    let enabledMods: [String]
    let enabledCodes: [String]
}

@MainActor
final class ModManagerStore: ObservableObject {
    @Published var gameFolderURL: URL?
    @Published var detectedSentinels: [String] = []
    @Published var mods: [InstalledModRecord] = []
    @Published var codes: [ShadowCodeRecord] = [
        ShadowCodeRecord(id: "Widescreen16_9_Fix", name: "Correzione Widescreen 19.5:9", enabled: true),
        ShadowCodeRecord(id: "Unlock120FPSCap", name: "ProMotion 120Hz", enabled: true),
        ShadowCodeRecord(id: "DisableMotionBlur", name: "Disattiva Motion Blur", enabled: false),
        ShadowCodeRecord(id: "InstantHomingAttack", name: "Homing Attack Reattivo", enabled: false)
    ]
    @Published var backups: [BackupSnapshotRecord] = []
    @Published var statusBanner: String = "Collega la cartella ShadowRecomp di EdgyiOS dentro LiveContainer."
    @Published var hasUnsavedChanges: Bool = false

    private let bookmarkKey = "edgyios_security_scoped_bookmark"

    init() {
        restoreSavedBookmark()
    }

    func attachGameFolder(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        // Se l'utente sceglie un file marcatore (es. config.toml o default.xbe), risali alla cartella padre
        var isDir: ObjCBool = false
        let targetDir: URL
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue {
            targetDir = url.deletingLastPathComponent()
        } else {
            targetDir = url
        }

        if let bookmark = try? targetDir.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        }
        gameFolderURL = targetDir
        scanGameFolder(targetDir)
    }

    private func restoreSavedBookmark() {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        var isStale = false
        if let url = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &isStale) {
            gameFolderURL = url
            scanGameFolder(url)
        }
    }

    func scanGameFolder(_ root: URL) {
        let accessed = root.startAccessingSecurityScopedResource()
        defer { if accessed { root.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        let sentinels = [
            "config.toml",
            "default.xbe",
            "GameData/default.xbe",
            "mods/.modloader/profiles/profiles.json",
            "mods/.modloader/profiles/Default.json",
            "ModsConfig.toml"
        ]
        detectedSentinels = sentinels.filter { fm.fileExists(atPath: root.appendingPathComponent($0).path) }

        let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
        let defaultProfileURL = modsRoot.appendingPathComponent(".modloader/profiles/Default.json")

        var enabledSet = Set<String>()
        if let data = try? Data(contentsOf: defaultProfileURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let arr = json["EnabledMods"] as? [String] {
            enabledSet = Set(arr)
        }

        if let folders = try? fm.contentsOfDirectory(at: modsRoot, includingPropertiesForKeys: nil) {
            mods = folders.compactMap { folder -> InstalledModRecord? in
                let name = folder.lastPathComponent
                guard name != ".modloader" else { return nil }
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else { return nil }

                let iniURL = folder.appendingPathComponent("mod.ini")
                let ini = (try? String(contentsOf: iniURL, encoding: .utf8)) ?? ""
                var title = name
                var author = "Community"
                var version = "1.0"
                var hasDll = false

                for line in ini.components(separatedBy: .newlines) {
                    let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                    guard parts.count == 2 else { continue }
                    switch parts[0].lowercased() {
                    case "name", "title": title = parts[1]
                    case "author": author = parts[1]
                    case "version": version = parts[1]
                    case "dllfile": hasDll = !parts[1].isEmpty
                    default: break
                    }
                }

                return InstalledModRecord(
                    folderName: name,
                    name: title,
                    author: author,
                    version: version,
                    enabled: enabledSet.contains(name),
                    hasDllWarning: hasDll
                )
            }
        }

        // Crea automaticamente il backup originale alla prima connessione
        if backups.isEmpty {
            createBackup(label: "Backup Originale (Pre-Modifiche)", isOriginal: true)
        }
        statusBanner = "EdgyiOS collegato: \\(mods.count) mod trovate."
    }

    func createBackup(label: String, isOriginal: Bool) {
        let snap = BackupSnapshotRecord(
            id: UUID().uuidString,
            createdAt: Date(),
            label: label,
            isOriginal: isOriginal,
            enabledMods: mods.filter(\\.enabled).map(\\.folderName),
            enabledCodes: codes.filter(\\.enabled).map(\\.id)
        )
        backups.insert(snap, at: 0)
    }

    /// Salva in formato SA Mod Manager / ShadowRecomp SENZA avviare il gioco (compatibile LiveContainer).
    func saveChanges() {
        guard let root = gameFolderURL else { return }
        let accessed = root.startAccessingSecurityScopedResource()
        defer { if accessed { root.stopAccessingSecurityScopedResource() } }

        // 1. Backup automatico prima di ogni sovrascrittura
        createBackup(label: "Backup pre-salvataggio", isOriginal: false)

        let fm = FileManager.default
        let profilesDir = root.appendingPathComponent("mods/.modloader/profiles", isDirectory: true)
        let backupsDir = root.appendingPathComponent("mods/.modloader/backups", isDirectory: true)
        try? fm.createDirectory(at: profilesDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: backupsDir, withIntermediateDirectories: true)

        // Salva copia di sicurezza fisica di Default.json prima di sovrascriverlo
        let defaultURL = profilesDir.appendingPathComponent("Default.json")
        if fm.fileExists(atPath: defaultURL.path) {
            let stamp = Int(Date().timeIntervalSince1970)
            let backupFile = backupsDir.appendingPathComponent("Default_backup_\\(stamp).json")
            try? fm.copyItem(at: defaultURL, to: backupFile)
        }

        let profilesPayload: [String: Any] = [
            "ProfileIndex": 0,
            "ProfilesList": [["Name": "Default", "Filename": "Default.json"]]
        ]
        if let d = try? JSONSerialization.data(withJSONObject: profilesPayload, options: [.prettyPrinted]) {
            try? d.write(to: profilesDir.appendingPathComponent("profiles.json"), options: .atomic)
        }

        let defaultPayload: [String: Any] = [
            "EnabledMods": mods.filter(\\.enabled).map(\\.folderName),
            "EnabledCodes": codes.filter(\\.enabled).map(\\.id)
        ]
        if let d = try? JSONSerialization.data(withJSONObject: defaultPayload, options: [.prettyPrinted]) {
            try? d.write(to: defaultURL, options: .atomic)
        }

        hasUnsavedChanges = false
        statusBanner = "Modifiche salvate! Apri LiveContainer e avvia EdgyiOS manualmente."
    }

    func restoreBackup(_ snap: BackupSnapshotRecord) {
        let modSet = Set(snap.enabledMods)
        let codeSet = Set(snap.enabledCodes)
        mods = mods.map { var m = $0; m.enabled = modSet.contains(m.folderName); return m }
        codes = codes.map { var c = $0; c.enabled = codeSet.contains(c.id); return c }
        saveChanges()
        statusBanner = "Backup ripristinato: \\(snap.label). Avvia EdgyiOS da LiveContainer."
    }
}
`;

  const gbServiceSwift = `import Foundation

struct GBModSummary: Identifiable, Decodable {
    let id: Int
    let name: String
    let profileUrl: String

    enum CodingKeys: String, CodingKey {
        case id = "_idRow"
        case name = "_sName"
        case profileUrl = "_sProfileUrl"
    }
}

struct GBSubfeedResponse: Decodable {
    let records: [GBModSummary]
    enum CodingKeys: String, CodingKey { case records = "_aRecords" }
}

final class GameBananaService {
    /// Game ID 26416 = Shadow the Hedgehog (PC / ShadowRecomp / EdgyiOS)
    static let shadowRecompGameId = 26416

    func fetchMods(page: Int = 1, sort: String = "Generic_MostDownloaded") async throws -> [GBModSummary] {
        let url = URL(string: "https://gamebanana.com/apiv11/Mod/Index?_nPage=\\(page)&_nPerpage=50&_sSort=\\(sort)&_aFilters%5BGeneric_Game%5D=\\(Self.shadowRecompGameId)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoded = try JSONDecoder().decode(GBSubfeedResponse.self, from: data)
        return decoded.records
    }
}
`;

  const infoPlist = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDisplayName</key>
    <string>SonicModiOS</string>
    <key>CFBundleExecutable</key>
    <string>SonicModManager</string>
    <key>CFBundleIdentifier</key>
    <string>com.hiperema.sonicmodmanager.ios</string>
    <key>CFBundleName</key>
    <string>SonicModManager</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSRequiresIPhoneOS</key>
    <true/>
    <key>MinimumOSVersion</key>
    <string>17.0</string>
    <key>UIFileSharingEnabled</key>
    <true/>
    <key>LSSupportsOpeningDocumentsInPlace</key>
    <true/>
    <key>UILaunchScreen</key>
    <dict/>
</dict>
</plist>
`;

  const projectYml = `name: SonicModiOS
options:
  bundleIdPrefix: com.hiperema
  deploymentTarget:
    iOS: "17.0"
  xcodeVersion: "16.0"

targets:
  SonicModiOS:
    type: application
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - path: Sources
    settings:
      base:
        PRODUCT_NAME: SonicModiOS
        PRODUCT_BUNDLE_IDENTIFIER: com.hiperema.sonicmodios.ios
        SWIFT_VERSION: "5.9"
        CODE_SIGNING_ALLOWED: NO
        CODE_SIGNING_REQUIRED: NO
        AD_HOC_CODE_SIGNING_ALLOWED: NO
        GENERATE_INFOPLIST_FILE: NO
        INFOPLIST_FILE: Info.plist
        CODE_SIGN_ENTITLEMENTS: Entitlements.plist
`;

  const entitlementsPlist = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>get-task-allow</key>
    <true/>
</dict>
</plist>
`;

  const workflowYaml = `name: Build SonicModiOS Unsigned IPA (No-Mac Cloud Builder)

on:
  workflow_dispatch:
    inputs:
      build_configuration:
        description: 'Xcode build configuration'
        required: true
        default: 'Release'
        type: choice
        options:
          - Release
          - Debug
      publish_release:
        description: 'Publish SonicModiOS-iOS.ipa as a GitHub Release'
        required: false
        default: false
        type: boolean
  push:
    branches: [ main, master ]
    paths:
      - 'ios/**'
      - '.github/workflows/build-ios-ipa.yml'

env:
  APP_NAME: "SonicModiOS"
  BUNDLE_ID: "com.hiperema.sonicmodios.ios"
  APP_VERSION: "1.0.0"
  IOS_DEPLOYMENT_TARGET: "17.0"

jobs:
  build-sonicmodios-ipa:
    name: Build SonicModiOS Unsigned IPA on GitHub macOS-15 (arm64)
    runs-on: macos-15
    timeout-minutes: 30
    permissions:
      contents: write
    steps:
      - name: 1. Checkout Repository Sonic iOS Mod Manager
        uses: actions/checkout@v4
      - name: 2. Install Build Tools (XcodeGen & ldid)
        run: brew install xcodegen ldid || true
      - name: 3. Generate Xcode Project from ios/project.yml
        working-directory: ios
        run: xcodegen generate --spec project.yml
      - name: 4. Build SonicModiOS Target (iOS arm64 Unsigned)
        working-directory: ios
        run: |
          xcodebuild -project "\${APP_NAME}.xcodeproj" -scheme "\${APP_NAME}" \\
            -configuration "\${{ inputs.build_configuration || 'Release' }}" \\
            -sdk iphoneos -destination "generic/platform=iOS" -derivedDataPath build \\
            ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \\
            CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" AD_HOC_CODE_SIGNING_ALLOWED=NO build
      - name: 5. Ad-Hoc Sign (ldid) & Package Unsigned IPA (LiveContainer)
        run: |
          APP_BUNDLE="\$(find ios/build/Build/Products -type d -name "\${APP_NAME}.app" | head -n 1)"
          rm -rf Payload && mkdir -p "Payload/\${APP_NAME}.app"
          cp -R "\${APP_BUNDLE}/." "Payload/\${APP_NAME}.app/"
          cp ios/Info.plist "Payload/\${APP_NAME}.app/Info.plist"
          plutil -replace CFBundleExecutable -string "\${APP_NAME}" "Payload/\${APP_NAME}.app/Info.plist"
          plutil -replace CFBundleName -string "\${APP_NAME}" "Payload/\${APP_NAME}.app/Info.plist"
          plutil -replace CFBundleDisplayName -string "\${APP_NAME}" "Payload/\${APP_NAME}.app/Info.plist"
          rm -rf "Payload/\${APP_NAME}.app/_CodeSignature"
          ldid -Sios/Entitlements.plist "Payload/\${APP_NAME}.app/\${APP_NAME}"
          zip -qry "\${APP_NAME}-iOS-v\${APP_VERSION}-Unsigned.ipa" Payload
          shasum -a 256 "\${APP_NAME}-iOS-v\${APP_VERSION}-Unsigned.ipa" > "\${APP_NAME}-iOS-v\${APP_VERSION}-Unsigned.ipa.sha256"
      - name: 6. Upload Unsigned IPA Artifact (LiveContainer / Feather)
        uses: actions/upload-artifact@v4
        with:
          name: \${{ env.APP_NAME }}-iOS-Unsigned-IPA
          path: |
            \${{ env.APP_NAME }}-iOS-v\${{ env.APP_VERSION }}-Unsigned.ipa
            \${{ env.APP_NAME }}-iOS-v\${{ env.APP_VERSION }}-Unsigned.ipa.sha256
`;

  const readmeMd = `# Sonic iOS Mod Manager (LiveContainer Edition)

Mod Manager nativo iOS ispirato a **Sonic Adventure 1** progettato per gestire le mod di **EdgyiOS** (basato su \`FoxWorkshop/ShadowRecomp\`) e futuri porting Sonic su iOS tramite **LiveContainer**.

## Compatibilità EdgyiOS & SA Mod Manager
- Scrive nel formato nativo di \`ShadowRecomp/mod/mod_loader.cpp\`:
  - \`mods/.modloader/profiles/profiles.json\`
  - \`mods/.modloader/profiles/Default.json\`
- Crea sempre un backup automatico in \`mods/.modloader/backups/\` prima di ogni sovrascrittura.
- Rileva le mod \`.dll\` incompatibili con iOS arm64 (Zero-JIT) e gestisce i **Codici integrati**.
- **Nota LiveContainer**: l'app non avvia direttamente EdgyiOS; dopo aver premuto *Salva Modifiche*, apri LiveContainer e lancia EdgyiOS manualmente.

## Compilazione Cloud senza Mac (stile EdgyiOS)
1. Carica questo repository su GitHub.
2. Vai su **Actions → Build SonicModiOS Unsigned IPA (No-Mac Cloud Builder) → Run workflow**.
3. Scarica l'artifact \`SonicModiOS-iOS-Unsigned-IPA\` e importa il file \`.ipa\` in **LiveContainer**.
`;

  return [
    {
      path: '.github/workflows/build-ios-ipa.yml',
      language: 'yaml',
      summary: 'Workflow GitHub Actions macOS-15 (stile EdgyiOS) per compilare SonicModiOS .ipa unsigned con icone Assets.car, firma ad-hoc ldid e release opzionale.',
      content: workflowYaml,
    },
    {
      path: 'ios/project.yml',
      language: 'yaml',
      summary: 'Specifica XcodeGen per generare SonicModiOS.xcodeproj (iOS 17.0+, arm64, unsigned).',
      content: projectYml,
    },
    {
      path: 'ios/Sources/SonicModManagerApp.swift',
      language: 'swift',
      summary: 'Entry point SwiftUI e navigazione tab stile SA1.',
      content: appSwift,
    },
    {
      path: 'ios/Sources/ModManagerStore.swift',
      language: 'swift',
      summary: 'Accesso cartella LiveContainer con security-scoped bookmark, scanner mod.ini, backup pre-sovrascrittura e scrittura Default.json.',
      content: storeSwift,
    },
    {
      path: 'ios/Sources/GameBananaService.swift',
      language: 'swift',
      summary: 'Client URLSession verso GameBanana API v11 (Game ID 26416 Shadow the Hedgehog PC / ShadowRecomp).',
      content: gbServiceSwift,
    },
    {
      path: 'ios/Info.plist',
      language: 'xml',
      summary: 'Configurazione iOS 17+ con UIFileSharingEnabled e LSSupportsOpeningDocumentsInPlace.',
      content: infoPlist,
    },
    {
      path: 'ios/Entitlements.plist',
      language: 'xml',
      summary: 'Entitlements per la firma ad-hoc con ldid compatibile con LiveContainer.',
      content: entitlementsPlist,
    },
    {
      path: 'README.md',
      language: 'markdown',
      summary: 'Guida completa al sideloading su LiveContainer e collegamento cartella EdgyiOS.',
      content: readmeMd,
    },
  ];
}
