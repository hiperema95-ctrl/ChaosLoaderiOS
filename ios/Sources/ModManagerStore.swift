import Foundation
import SwiftUI

@MainActor
final class ModManagerStore: ObservableObject {
    static let edgyLogoURL = URL(string: "https://raw.githubusercontent.com/hiperema95-ctrl/edgyios/main/ios/AppIcon.jpg")

    static let supportedGames: [GamePortInfo] = [
        GamePortInfo(
            id: "edgyios",
            title: "EdgyiOS",
            subtitle: "Shadow The Hedgehog Recompiled (iOS)",
            engine: "FoxWorkshop/ShadowRecomp · SA Mod Manager",
            isActive: true,
            gameBananaId: 26416,
            liveContainerPathHint: "LiveContainer / Data / Application / <UUID-EdgyiOS> / Documents / ShadowRecomp"
        )
    ]

    @Published var inWorkspace: Bool = false
    @Published var activeTab: Int = 0
    @Published var gameFolderURL: URL?
    @Published var detectedSentinels: [String] = []
    @Published var mods: [InstalledModRecord] = []
    @Published var codes: [ShadowCodeRecord] = [
        ShadowCodeRecord(id: "Widescreen16_9_Fix", name: "Correzione Widescreen & HUD 19.5:9", category: "Grafica", descriptionText: "Adatta proporzioni e FOV agli schermi iPhone/iPad.", enabled: true),
        ShadowCodeRecord(id: "Unlock120FPSCap", name: "Frame Rate Sbloccato (ProMotion 120Hz)", category: "Grafica", descriptionText: "Consente il rendering fluido fino a 120 FPS su Metal 3.", enabled: true),
        ShadowCodeRecord(id: "DisableMotionBlur", name: "Disattiva Motion Blur Xbox", category: "Grafica", descriptionText: "Rimuove la scia blur originale per nitidezza massima.", enabled: false),
        ShadowCodeRecord(id: "InstantHomingAttack", name: "Homing Attack Reattivo", category: "Gameplay", descriptionText: "Aggancio bersaglio più rapido sui controlli touch.", enabled: false),
        ShadowCodeRecord(id: "KeepWeaponsAcrossStages", name: "Mantieni Armi tra gli Stage", category: "Gameplay", descriptionText: "Conserva l'arma equipaggiata al cambio livello.", enabled: false),
        ShadowCodeRecord(id: "NoMissionHints", name: "Disattiva Suggerimenti Ripetitivi", category: "Qualità della vita", descriptionText: "Silenzia i dialoghi ripetitivi durante le missioni.", enabled: false),
        ShadowCodeRecord(id: "RestoreBetaAudioMix", name: "Bilanciamento Audio Musica/Voci", category: "Audio", descriptionText: "Equilibra colonna sonora e dialoghi in cuffia.", enabled: false)
    ]
    @Published var backups: [BackupSnapshotRecord] = []
    @Published var catalogMods: [GBModSummary] = []
    @Published var catalogGameId: Int = 26416
    @Published var catalogSort: String = "Generic_MostDownloaded"
    @Published var catalogPage: Int = 1
    @Published var catalogTotalCount: Int = 0
    @Published var catalogIsComplete: Bool = true
    @Published var isLoadingCatalog: Bool = false
    @Published var isInstallingModId: Int?
    @Published var hasUnsavedChanges: Bool = false
    @Published var statusBanner: String = "Collega la cartella ShadowRecomp di EdgyiOS dentro LiveContainer."
    @Published var showSaveConfirmation: Bool = false
    @Published var lastSavedBackupId: String?

    private let bookmarkKey = "sonicmodios_edgyios_bookmark_v1"
    private let backupsStorageKey = "sonicmodios_backups_v1"

    init() {
        loadSavedBackups()
        restoreSavedBookmark()
    }

    var isConnected: Bool { gameFolderURL != nil }

    func attachPickedURL(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        var isDir: ObjCBool = false
        let fm = FileManager.default
        var targetDir = url

        if fm.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue {
            let fileName = url.lastPathComponent.lowercased()
            let accepted = ["config.toml", "default.xbe", "profiles.json", "default.json", "modsconfig.toml", "shadow.one"]
            guard accepted.contains(fileName) else {
                SA1Feedback.error()
                statusBanner = "File \"\(url.lastPathComponent)\" non riconosciuto. Scegli config.toml, default.xbe, Default.json o la cartella ShadowRecomp."
                return
            }
            var parent = url.deletingLastPathComponent()
            if parent.lastPathComponent.lowercased() == "profiles" {
                parent = parent.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            } else if parent.lastPathComponent.lowercased() == "gamedata" {
                parent = parent.deletingLastPathComponent()
            }
            targetDir = parent
        }

        if let bookmark = try? targetDir.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        }
        gameFolderURL = targetDir
        SA1Feedback.confirm()
        scanGameFolder(targetDir)
    }

    func disconnectFolder() {
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
        gameFolderURL = nil
        detectedSentinels = []
        mods = []
        hasUnsavedChanges = false
        statusBanner = "Cartella scollegata. Seleziona ShadowRecomp per ricominciare."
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
            "files/ONE/shadow.one",
            "mods/.modloader/profiles/profiles.json",
            "mods/.modloader/profiles/Default.json",
            "ModsConfig.toml"
        ]
        detectedSentinels = sentinels.filter { fm.fileExists(atPath: root.appendingPathComponent($0).path) }

        let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
        try? fm.createDirectory(at: modsRoot, withIntermediateDirectories: true)

        let defaultProfileURL = modsRoot.appendingPathComponent(".modloader/profiles/Default.json")
        var enabledOrder: [String] = []
        var enabledCodeSet = Set<String>()

        if let data = try? Data(contentsOf: defaultProfileURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let arr = json["EnabledMods"] as? [String] {
                enabledOrder = arr
            }
            if let codeArr = json["EnabledCodes"] as? [String] {
                enabledCodeSet = Set(codeArr)
            }
        }

        let enabledSet = Set(enabledOrder)
        if !enabledCodeSet.isEmpty {
            codes = codes.map { c in
                var copy = c
                copy.enabled = enabledCodeSet.contains(c.id)
                return copy
            }
        }

        var scanned: [InstalledModRecord] = []
        if let items = try? fm.contentsOfDirectory(at: modsRoot, includingPropertiesForKeys: nil) {
            for folder in items {
                let folderName = folder.lastPathComponent
                if folderName == ".modloader" || folderName.hasPrefix(".") { continue }
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else { continue }

                let iniURL = folder.appendingPathComponent("mod.ini")
                let rawIni = (try? String(contentsOf: iniURL, encoding: .utf8)) ?? ""
                let parsed = ModIniParser.parse(rawIni, fallbackFolder: folderName)

                let subItems = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
                let hasDllFile = subItems.contains { $0.lowercased().hasSuffix(".dll") } || (parsed.dllFile != nil)

                scanned.append(
                    InstalledModRecord(
                        folderName: folderName,
                        name: parsed.name,
                        author: parsed.author,
                        version: parsed.version,
                        descriptionText: parsed.descriptionText.isEmpty ? "Mod rilevata in ShadowRecomp/mods." : parsed.descriptionText,
                        category: parsed.category,
                        enabled: enabledOrder.isEmpty ? true : enabledSet.contains(folderName),
                        hasDllWarning: hasDllFile,
                        gameBananaId: parsed.gameBananaId
                    )
                )
            }
        }

        let priorityMap = Dictionary(uniqueKeysWithValues: enabledOrder.enumerated().map { ($1, $0) })
        mods = scanned.sorted { a, b in
            let ia = priorityMap[a.folderName] ?? Int.max
            let ib = priorityMap[b.folderName] ?? Int.max
            if ia != ib { return ia < ib }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }

        if !backups.contains(where: { $0.isOriginal }) {
            let orig = createBackupSnapshot(label: "Backup Originale (Pre-Modifiche)", isOriginal: true)
            backups.insert(orig, at: 0)
            persistBackups()
            writePhysicalBackup(orig, root: root)
        }
        hasUnsavedChanges = false
        statusBanner = "EdgyiOS collegato (\(mods.count) mod trovate)."
    }

    func toggleMod(_ folderName: String) {
        guard let idx = mods.firstIndex(where: { $0.folderName == folderName }) else { return }
        mods[idx].enabled.toggle()
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    func moveMod(_ folderName: String, up: Bool) {
        guard let idx = mods.firstIndex(where: { $0.folderName == folderName }) else { return }
        let target = up ? idx - 1 : idx + 1
        guard target >= 0, target < mods.count else { return }
        mods.swapAt(idx, target)
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    func removeMod(_ folderName: String) {
        if let root = gameFolderURL {
            let accessed = root.startAccessingSecurityScopedResource()
            defer { if accessed { root.stopAccessingSecurityScopedResource() } }
            let target = root.appendingPathComponent("mods").appendingPathComponent(folderName)
            try? FileManager.default.removeItem(at: target)
        }
        mods.removeAll { $0.folderName == folderName }
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    func toggleCode(_ codeId: String) {
        guard let idx = codes.firstIndex(where: { $0.id == codeId }) else { return }
        codes[idx].enabled.toggle()
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    func importLocalModURLs(_ urls: [URL]) {
        guard let root = gameFolderURL else {
            statusBanner = "Collega prima la cartella ShadowRecomp."
            return
        }
        let rootAccessed = root.startAccessingSecurityScopedResource()
        defer { if rootAccessed { root.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        let modsDir = root.appendingPathComponent("mods", isDirectory: true)
        try? fm.createDirectory(at: modsDir, withIntermediateDirectories: true)

        for srcURL in urls {
            let srcAccessed = srcURL.startAccessingSecurityScopedResource()
            defer { if srcAccessed { srcURL.stopAccessingSecurityScopedResource() } }

            var isDir: ObjCBool = false
            if fm.fileExists(atPath: srcURL.path, isDirectory: &isDir), isDir.boolValue {
                let folderName = ModIniParser.sanitizeFolderName(srcURL.lastPathComponent)
                let dst = modsDir.appendingPathComponent(folderName, isDirectory: true)
                try? fm.removeItem(at: dst)
                try? fm.copyItem(at: srcURL, to: dst)
            } else if srcURL.pathExtension.lowercased() == "zip" {
                if let zipData = try? Data(contentsOf: srcURL) {
                    let baseName = srcURL.deletingPathExtension().lastPathComponent
                    let folderName = ModIniParser.sanitizeFolderName(baseName)
                    let dst = modsDir.appendingPathComponent(folderName, isDirectory: true)
                    try? fm.removeItem(at: dst)
                    _ = try? PureSwiftZipExtractor.extractZip(data: zipData, to: dst)
                    ensureModIniExists(in: dst, fallbackName: baseName, author: "Locale", category: "Mod", gameBananaId: nil)
                }
            }
        }

        scanGameFolder(root)
        hasUnsavedChanges = true
        SA1Feedback.confirm()
        statusBanner = "Pacchetto mod importato. Premi Salva per applicarlo a EdgyiOS."
    }

    func fetchGameBananaCatalog(search: String = "", page: Int = 1, append: Bool = false) async {
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }

        let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines)

        // Direct ID or GameBanana URL lookup (e.g. "741459" or "https://gamebanana.com/mods/741459")
        if let directId = extractDirectGameBananaId(from: trimmed) {
            let directURLStr = "https://gamebanana.com/apiv11/Mod/\(directId)/ProfilePage"
            if let directURL = URL(string: directURLStr) {
                do {
                    var req = URLRequest(url: directURL)
                    req.setValue("SonicModiOS/1.1 (+LiveContainer)", forHTTPHeaderField: "User-Agent")
                    let (data, _) = try await URLSession.shared.data(for: req)
                    if let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let name = raw["_sName"] as? String {
                        let submitter = (raw["_aSubmitter"] as? [String: Any])?["_sName"] as? String ?? "Community"
                        let category = (raw["_aCategory"] as? [String: Any])?["_sName"] as? String ?? "Mod"
                        let likes = (raw["_nLikeCount"] as? Int) ?? 0
                        let profileUrl = (raw["_sProfileUrl"] as? String) ?? "https://gamebanana.com/mods/\(directId)"
                        var thumb: String?
                        if let media = raw["_aPreviewMedia"] as? [String: Any],
                           let images = media["_aImages"] as? [[String: Any]],
                           let first = images.first,
                           let base = first["_sBaseUrl"] as? String,
                           let file = (first["_sFile530"] as? String) ?? (first["_sFile220"] as? String) ?? (first["_sFile"] as? String) {
                            thumb = "\(base)/\(file)"
                        }
                        catalogMods = [
                            GBModSummary(
                                id: directId,
                                modelName: "Mod",
                                name: name,
                                author: submitter,
                                category: category,
                                likes: likes,
                                thumbnailUrl: thumb,
                                profileUrl: profileUrl
                            )
                        ]
                        catalogPage = 1
                        catalogTotalCount = 1
                        catalogIsComplete = true
                        return
                    }
                } catch {
                    // Fall through to standard search
                }
            }
        }

        let urlString: String
        if trimmed.count >= 2, let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            urlString = "https://gamebanana.com/apiv11/Util/Search/Results?_sSearchString=\(encoded)&_idGameRow=\(catalogGameId)&_nPage=\(page)&_nPerpage=50&_sModelName=Mod"
        } else {
            urlString = "https://gamebanana.com/apiv11/Mod/Index?_nPage=\(page)&_nPerpage=50&_sSort=\(catalogSort)&_aFilters%5BGeneric_Game%5D=\(catalogGameId)"
        }

        guard let url = URL(string: urlString) else { return }
        do {
            var request = URLRequest(url: url)
            request.setValue("SonicModiOS/1.1 (+LiveContainer)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let records = json["_aRecords"] as? [[String: Any]] else {
                return
            }

            let parsed: [GBModSummary] = records.compactMap { rec -> GBModSummary? in
                let model = (rec["_sModelName"] as? String) ?? "Mod"
                guard model == "Mod" || model == "Sound" else { return nil }
                guard let id = rec["_idRow"] as? Int, let name = rec["_sName"] as? String else { return nil }
                let submitter = (rec["_aSubmitter"] as? [String: Any])?["_sName"] as? String ?? "Community"
                let category = (rec["_aRootCategory"] as? [String: Any])?["_sName"] as? String ?? "Mod"
                let likes = (rec["_nLikeCount"] as? Int) ?? 0
                let profileUrl = (rec["_sProfileUrl"] as? String) ?? "https://gamebanana.com/mods/\(id)"

                var thumb: String?
                if let media = rec["_aPreviewMedia"] as? [String: Any],
                   let images = media["_aImages"] as? [[String: Any]],
                   let first = images.first,
                   let base = first["_sBaseUrl"] as? String,
                   let file = (first["_sFile530"] as? String) ?? (first["_sFile220"] as? String) ?? (first["_sFile"] as? String) {
                    thumb = "\(base)/\(file)"
                }

                return GBModSummary(
                    id: id,
                    modelName: model,
                    name: name,
                    author: submitter,
                    category: category,
                    likes: likes,
                    thumbnailUrl: thumb,
                    profileUrl: profileUrl
                )
            }

            if append {
                let existingIds = Set(catalogMods.map(\.id))
                catalogMods.append(contentsOf: parsed.filter { !existingIds.contains($0.id) })
            } else {
                catalogMods = parsed
            }
            catalogPage = page
            if let meta = json["_aMetadata"] as? [String: Any] {
                catalogTotalCount = (meta["_nRecordCount"] as? Int) ?? catalogMods.count
                catalogIsComplete = (meta["_bIsComplete"] as? Bool) ?? true
            } else {
                catalogTotalCount = catalogMods.count
                catalogIsComplete = true
            }
        } catch {
            statusBanner = "Errore connessione GameBanana: \(error.localizedDescription)"
        }
    }

    private func extractDirectGameBananaId(from input: String) -> Int? {
        if let direct = Int(input), direct > 0 { return direct }
        if let range = input.range(of: #"gamebanana\.com/mods/(\d+)"#, options: .regularExpression) {
            let sub = String(input[range])
            if let last = sub.split(separator: "/").last, let num = Int(last), num > 0 {
                return num
            }
        }
        return nil
    }

    func fetchGameBananaDetail(for summary: GBModSummary) async -> GBModDetail {
        let endpoint = "https://gamebanana.com/apiv11/\(summary.modelName)/\(summary.id)/ProfilePage"
        guard let url = URL(string: endpoint) else {
            return GBModDetail(summary: summary, descriptionText: "Dettagli non disponibili.", files: [])
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return GBModDetail(summary: summary, descriptionText: "Dettagli non disponibili.", files: [])
            }
            let rawText = (raw["_sText"] as? String) ?? (raw["_sDescription"] as? String) ?? ""
            let cleanDesc = rawText.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            let rawFiles = (raw["_aFiles"] as? [[String: Any]]) ?? []
            let files: [GBModFile] = rawFiles.compactMap { f in
                guard let id = f["_idRow"] as? Int,
                      let filename = f["_sFile"] as? String,
                      let dl = f["_sDownloadUrl"] as? String else { return nil }
                return GBModFile(
                    id: id,
                    filename: filename,
                    filesize: (f["_nFilesize"] as? Int) ?? 0,
                    descriptionText: (f["_sDescription"] as? String) ?? "",
                    downloadUrl: dl,
                    isZip: filename.lowercased().hasSuffix(".zip"),
                    mayContainDll: filename.lowercased().contains("dll")
                )
            }
            return GBModDetail(summary: summary, descriptionText: cleanDesc.isEmpty ? "Mod compatibile con ShadowRecomp / EdgyiOS." : cleanDesc, files: files)
        } catch {
            return GBModDetail(summary: summary, descriptionText: "Impossibile recuperare i file da GameBanana.", files: [])
        }
    }

    func downloadAndInstallGameBananaMod(summary: GBModSummary, file: GBModFile) async {
        guard let root = gameFolderURL else {
            statusBanner = "Collega prima la cartella ShadowRecomp nella scheda Mod."
            SA1Feedback.error()
            return
        }
        guard let dlURL = URL(string: file.downloadUrl) else { return }

        isInstallingModId = summary.id
        defer { isInstallingModId = nil }

        do {
            let (data, _) = try await URLSession.shared.data(from: dlURL)
            let accessed = root.startAccessingSecurityScopedResource()
            defer { if accessed { root.stopAccessingSecurityScopedResource() } }

            let folderName = ModIniParser.sanitizeFolderName(summary.name)
            let dst = root.appendingPathComponent("mods", isDirectory: true).appendingPathComponent(folderName, isDirectory: true)
            let fm = FileManager.default
            try? fm.removeItem(at: dst)
            try fm.createDirectory(at: dst, withIntermediateDirectories: true)

            if file.isZip {
                _ = try PureSwiftZipExtractor.extractZip(data: data, to: dst)
            } else {
                try data.write(to: dst.appendingPathComponent(file.filename), options: .atomic)
            }

            ensureModIniExists(
                in: dst,
                fallbackName: summary.name,
                author: summary.author,
                category: summary.category,
                gameBananaId: summary.id
            )

            scanGameFolder(root)
            if let idx = mods.firstIndex(where: { $0.folderName == folderName }) {
                mods[idx].enabled = true
            }
            hasUnsavedChanges = true
            SA1Feedback.confirm()
            statusBanner = "\"\(summary.name)\" installata! Premi Salva per scrivere i profili di EdgyiOS."
        } catch {
            SA1Feedback.error()
            statusBanner = "Download o estrazione falliti: \(error.localizedDescription)"
        }
    }

    private func ensureModIniExists(in folder: URL, fallbackName: String, author: String, category: String, gameBananaId: Int?) {
        let iniURL = folder.appendingPathComponent("mod.ini")
        if !FileManager.default.fileExists(atPath: iniURL.path) {
            let text = ModIniParser.serialize(
                name: fallbackName,
                author: author,
                version: "1.0",
                descriptionText: "Installata tramite SonicModiOS per EdgyiOS.",
                category: category,
                gameBananaId: gameBananaId
            )
            try? text.write(to: iniURL, atomically: true, encoding: .utf8)
        }
    }

    func createManualBackup() {
        guard let root = gameFolderURL else { return }
        let snap = createBackupSnapshot(label: "Backup Manuale (\(mods.filter(\.enabled).count) mod attive)", isOriginal: false)
        backups.insert(snap, at: 0)
        persistBackups()
        writePhysicalBackup(snap, root: root)
        SA1Feedback.confirm()
        statusBanner = "Backup manuale salvato (\(snap.id))."
    }

    /// Salva i file SA Mod Manager / ShadowRecomp dopo un backup automatico.
    /// NON avvia il gioco: LiveContainer richiede l'avvio manuale di EdgyiOS.
    func saveChanges() {
        guard let root = gameFolderURL else { return }
        let accessed = root.startAccessingSecurityScopedResource()
        defer { if accessed { root.stopAccessingSecurityScopedResource() } }

        // 1. Backup pre-sovrascrittura obbligatorio
        let preSaveSnap = createBackupSnapshot(
            label: "Backup pre-salvataggio (\(mods.filter(\.enabled).count) mod attive)",
            isOriginal: false
        )
        backups.insert(preSaveSnap, at: 0)
        persistBackups()
        writePhysicalBackup(preSaveSnap, root: root)

        let fm = FileManager.default
        let profilesDir = root.appendingPathComponent("mods/.modloader/profiles", isDirectory: true)
        try? fm.createDirectory(at: profilesDir, withIntermediateDirectories: true)

        let profilesObj: [String: Any] = [
            "ProfileIndex": 0,
            "ProfilesList": [["Name": "Default", "Filename": "Default.json"]]
        ]
        if let d = try? JSONSerialization.data(withJSONObject: profilesObj, options: [.prettyPrinted]) {
            try? d.write(to: profilesDir.appendingPathComponent("profiles.json"), options: .atomic)
        }

        let enabledMods = mods.filter(\.enabled).map(\.folderName)
        let enabledCodes = codes.filter(\.enabled).map(\.id)
        let defaultObj: [String: Any] = [
            "EnabledMods": enabledMods,
            "EnabledCodes": enabledCodes
        ]
        if let d = try? JSONSerialization.data(withJSONObject: defaultObj, options: [.prettyPrinted]) {
            try? d.write(to: profilesDir.appendingPathComponent("Default.json"), options: .atomic)
        }

        let tomlList = enabledMods.map { "  \"\($0)\"" }.joined(separator: ",\n")
        let toml = """
        [System]
        MaxRefreshRate = 120
        Widescreen19_5_9 = true
        TouchGamepad = true

        [Mods]
        ActiveMods = [
        \(tomlList)
        ]
        """
        try? toml.write(to: root.appendingPathComponent("ModsConfig.toml"), atomically: true, encoding: .utf8)

        hasUnsavedChanges = false
        lastSavedBackupId = preSaveSnap.id
        SA1Feedback.save()
        statusBanner = "Modifiche salvate! Apri LiveContainer e avvia EdgyiOS manualmente."
        showSaveConfirmation = true
    }

    func restoreBackup(_ snap: BackupSnapshotRecord) {
        let enabledSet = Set(snap.enabledMods)
        let codeSet = Set(snap.enabledCodes)
        let orderMap = Dictionary(uniqueKeysWithValues: snap.modOrder.enumerated().map { ($1, $0) })

        mods = mods
            .sorted { (orderMap[$0.folderName] ?? Int.max) < (orderMap[$1.folderName] ?? Int.max) }
            .map { m in
                var copy = m
                copy.enabled = enabledSet.contains(m.folderName)
                return copy
            }

        codes = codes.map { c in
            var copy = c
            copy.enabled = codeSet.contains(c.id)
            return copy
        }

        saveChanges()
        statusBanner = "Ripristinato \"\(snap.label)\". Avvia EdgyiOS manualmente da LiveContainer."
    }

    private func createBackupSnapshot(label: String, isOriginal: Bool) -> BackupSnapshotRecord {
        let stamp = Int(Date().timeIntervalSince1970)
        return BackupSnapshotRecord(
            id: "bkp_\(stamp)",
            createdAt: Date(),
            label: label,
            isOriginal: isOriginal,
            enabledMods: mods.filter(\.enabled).map(\.folderName),
            enabledCodes: codes.filter(\.enabled).map(\.id),
            modOrder: mods.map(\.folderName)
        )
    }

    private func writePhysicalBackup(_ snap: BackupSnapshotRecord, root: URL) {
        let accessed = root.startAccessingSecurityScopedResource()
        defer { if accessed { root.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        let backupsDir = root.appendingPathComponent("mods/.modloader/backups", isDirectory: true)
        try? fm.createDirectory(at: backupsDir, withIntermediateDirectories: true)

        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: backupsDir.appendingPathComponent("\(snap.id).json"), options: .atomic)
        }
        let defaultJSON = root.appendingPathComponent("mods/.modloader/profiles/Default.json")
        if fm.fileExists(atPath: defaultJSON.path) {
            try? fm.copyItem(at: defaultJSON, to: backupsDir.appendingPathComponent("\(snap.id)_Default.json"))
        }
    }

    private func persistBackups() {
        if let data = try? JSONEncoder().encode(backups) {
            UserDefaults.standard.set(data, forKey: backupsStorageKey)
        }
    }

    private func loadSavedBackups() {
        if let data = UserDefaults.standard.data(forKey: backupsStorageKey),
           let decoded = try? JSONDecoder().decode([BackupSnapshotRecord].self, from: data) {
            backups = decoded
        }
    }
}
