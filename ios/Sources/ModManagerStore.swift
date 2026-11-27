import Foundation
import SwiftUI

/// Streaming URLSession downloader that writes directly to disk (zero RAM spike on 120MB+ mods like Reloaded)
/// and reports real-time download progress (0.0 ... 1.0, bytes downloaded / total bytes).
private final class StreamingFileDownloader: NSObject, URLSessionDownloadDelegate {
    private var continuation: CheckedContinuation<URL, Error>?
    private let onProgress: (Int64, Int64) -> Void
    private var session: URLSession?
    private let lock = NSLock()

    init(onProgress: @escaping (Int64, Int64) -> Void) {
        self.onProgress = onProgress
    }

    func download(from url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { cont in
            self.lock.lock()
            self.continuation = cont
            self.lock.unlock()

            let config = URLSessionConfiguration.default
            config.waitsForConnectivity = true
            let s = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            self.session = s

            var req = URLRequest(url: url)
            req.setValue("SonicModiOS/1.2 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
            let task = s.downloadTask(with: req)
            task.resume()
        }
    }

    private func finish(with result: Result<URL, Error>) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()

        session?.finishTasksAndInvalidate()
        session = nil

        guard let cont = cont else { return }
        switch result {
        case .success(let url): cont.resume(returning: url)
        case .failure(let err): cont.resume(throwing: err)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        onProgress(totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let fm = FileManager.default
        let ext = downloadTask.response?.suggestedFilename.flatMap { URL(fileURLWithPath: $0).pathExtension } ?? ""
        let fileName = "SonicModDL_\(UUID().uuidString)\(ext.isEmpty ? "" : ".\(ext)")"
        let stableTemp = fm.temporaryDirectory.appendingPathComponent(fileName)
        do {
            if fm.fileExists(atPath: stableTemp.path) {
                try fm.removeItem(at: stableTemp)
            }
            try fm.moveItem(at: location, to: stableTemp)
            finish(with: .success(stableTemp))
        } catch {
            finish(with: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            finish(with: .failure(error))
        }
    }
}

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
            liveContainerPathHint: "Feather (Su iPhone / EdgyiOS) · LiveContainer (Documents / ShadowRecomp)"
        )
    ]

    // Sequential Navigation State: Game Select -> Folder Select -> Hub (2 options) -> Mods / Catalog
    @Published var flowStep: AppFlowStep = .gameSelect
    @Published var securityScopedBookmarkURL: URL?
    @Published var gameFolderURL: URL?
    @Published var detectedSentinels: [String] = []
    @Published var mods: [InstalledModRecord] = []

    // Real hidden ShadowRecomp codes from FoxWorkshop/ShadowRecomp/ShadowRecomp/user/config_def.h
    @Published var codes: [ShadowCodeRecord] = [
        ShadowCodeRecord(id: "QuickBoot", name: "Avvio Rapido (Quick Boot)", category: "Qualità della vita", descriptionText: "Salta i loghi iniziali e carica subito il menu principale.", enabled: false),
        ShadowCodeRecord(id: "InfiniteLives", name: "Vite Infinite", category: "Gameplay", descriptionText: "Mantiene costanti le vite di Shadow durante tutta la partita.", enabled: false),
        ShadowCodeRecord(id: "InfiniteAmmo", name: "Munizioni Infinite", category: "Gameplay", descriptionText: "Le armi equipaggiate non consumano mai colpi.", enabled: false),
        ShadowCodeRecord(id: "AllStagesUnlocked", name: "Tutti gli Stage Sbloccati", category: "Gameplay", descriptionText: "Rende subito selezionabili tutti gli stage in Select Mode.", enabled: false),
        ShadowCodeRecord(id: "EasyLastStoryUnlock", name: "Sblocco Rapido Last Story", category: "Qualità della vita", descriptionText: "Sblocca la Last Story senza completare tutti i 10 finali.", enabled: false),
        ShadowCodeRecord(id: "FillChaosControlGaugeOnInput", name: "Ricarica Chaos Control", category: "Gameplay", descriptionText: "Permette di riempire la barra Hero (Chaos Control).", enabled: false),
        ShadowCodeRecord(id: "FillChaosBlastGaugeOnInput", name: "Ricarica Chaos Blast", category: "Gameplay", descriptionText: "Permette di riempire la barra Dark (Chaos Blast).", enabled: false),
        ShadowCodeRecord(id: "AllPartnersCanHomingAttack", name: "Homing Attack per Tutti i Partner", category: "Gameplay", descriptionText: "Consente a tutti i partner di eseguire l'Homing Attack.", enabled: false)
    ]

    // Single Base Restore Backup (no multi-backup list!)
    @Published var baseBackup: BaseBackupRecord?

    // GameBanana Catalog & Real-Time Download/Extraction Progress
    @Published var catalogMods: [GBModSummary] = []
    @Published var catalogGameId: Int = 26416
    @Published var catalogSort: String = "Generic_MostDownloaded"
    @Published var catalogPage: Int = 1
    @Published var catalogTotalCount: Int = 0
    @Published var catalogIsComplete: Bool = true
    @Published var isLoadingCatalog: Bool = false
    @Published var downloadProgress: DownloadProgressInfo?

    @Published var hasUnsavedChanges: Bool = false
    @Published var statusBanner: String = "Seleziona la cartella di EdgyiOS (Feather, LiveContainer o App File)."
    @Published var showSaveConfirmation: Bool = false
    @Published var showRestoreConfirmationAlert: Bool = false

    private let bookmarkKey = "sonicmodios_edgyios_bookmark_v2"
    private let baseBackupKey = "sonicmodios_base_backup_v2"

    init() {
        loadBaseBackup()
        restoreSavedBookmark()
    }

    var isConnected: Bool { gameFolderURL != nil }

    var isDownloadingOrExtracting: Bool {
        guard let dl = downloadProgress else { return false }
        return !dl.isFinished && dl.errorMessage == nil
    }

    var connectedFolderDisplayName: String {
        guard let url = gameFolderURL else { return "Non collegata" }
        let parent = url.deletingLastPathComponent().lastPathComponent
        if parent.isEmpty || parent == "/" {
            return url.lastPathComponent
        }
        return "\(parent) / \(url.lastPathComponent)"
    }

    /// Executes a file operation while holding security-scoped access on the exact URL the user picked
    /// (critical when user picks `EdgyiOS` on Feather and we write inside `EdgyiOS/ShadowRecomp`).
    private func withScopedAccess<T>(_ body: (URL) throws -> T) rethrows -> T? {
        guard let root = gameFolderURL else { return nil }
        let scopeURL = securityScopedBookmarkURL ?? root
        let accessed = scopeURL.startAccessingSecurityScopedResource()
        defer { if accessed { scopeURL.stopAccessingSecurityScopedResource() } }
        return try body(root)
    }

    /// Universally resolves the real `ShadowRecomp` folder read by EdgyiOS (`GetGamePath()` -> `Documents/ShadowRecomp`),
    /// regardless of whether the user installed via Feather, LiveContainer, TrollStore, AltStore, or picked a parent/child folder.
    private func resolveEdgyGameRoot(from pickedURL: URL) -> URL? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        let exists = fm.fileExists(atPath: pickedURL.path, isDirectory: &isDir)

        if exists && !isDir.boolValue {
            let fileName = pickedURL.lastPathComponent.lowercased()
            let accepted = ["config.toml", "default.xbe", "profiles.json", "default.json", "modsconfig.toml", "shadow.one"]
            guard accepted.contains(fileName) else { return nil }
            var parent = pickedURL.deletingLastPathComponent()
            if parent.lastPathComponent.lowercased() == "profiles" {
                parent = parent.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            } else if parent.lastPathComponent.lowercased() == "gamedata" {
                parent = parent.deletingLastPathComponent()
            } else if parent.lastPathComponent.lowercased() == "one" {
                parent = parent.deletingLastPathComponent().deletingLastPathComponent()
            }
            return parent
        }

        // Case 1: User picked LiveContainer app UUID folder containing Documents/ShadowRecomp
        let docsShadow = pickedURL.appendingPathComponent("Documents/ShadowRecomp", isDirectory: true)
        if fm.fileExists(atPath: docsShadow.path, isDirectory: &isDir), isDir.boolValue {
            return docsShadow
        }

        // Case 2: User picked Feather's `EdgyiOS` folder or `Documents` containing `ShadowRecomp`
        let directShadow = pickedURL.appendingPathComponent("ShadowRecomp", isDirectory: true)
        if fm.fileExists(atPath: directShadow.path, isDirectory: &isDir), isDir.boolValue {
            return directShadow
        }

        // Case 3: User picked `mods` folder directly -> step up to parent ShadowRecomp root
        if pickedURL.lastPathComponent.lowercased() == "mods" {
            let parent = pickedURL.deletingLastPathComponent()
            if fm.fileExists(atPath: parent.appendingPathComponent("config.toml").path)
                || parent.lastPathComponent.lowercased() == "shadowrecomp" {
                return parent
            }
        }

        // Case 4: User picked `ShadowRecomp` directly (or a folder that already has config.toml / default.xbe / files / mods)
        let directSentinels = ["config.toml", "default.xbe", "GameData", "files", "mods", "ModsConfig.toml"]
        if pickedURL.lastPathComponent.lowercased() == "shadowrecomp"
            || directSentinels.contains(where: { fm.fileExists(atPath: pickedURL.appendingPathComponent($0).path) }) {
            return pickedURL
        }

        // Case 5: User picked a fresh Feather `EdgyiOS` or `Documents` folder before ShadowRecomp/ was created
        let lowerName = pickedURL.lastPathComponent.lowercased()
        if lowerName == "edgyios" || lowerName == "documents" {
            try? fm.createDirectory(at: directShadow, withIntermediateDirectories: true)
            return directShadow
        }

        return pickedURL
    }

    func attachPickedURL(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        guard let resolved = resolveEdgyGameRoot(from: url) else {
            SA1Feedback.error()
            statusBanner = "File \"\(url.lastPathComponent)\" non riconosciuto. Scegli la cartella di EdgyiOS o config.toml."
            return
        }

        // Bookmark the EXACT security-scoped URL chosen by the user (so child ShadowRecomp stays writable!)
        if let bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        }

        securityScopedBookmarkURL = url
        gameFolderURL = resolved
        SA1Feedback.confirm()
        scanGameFolder()
        flowStep = .hub
    }

    private func restoreSavedBookmark() {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        var isStale = false
        if let bookmarkedURL = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &isStale) {
            let accessed = bookmarkedURL.startAccessingSecurityScopedResource()
            defer { if accessed { bookmarkedURL.stopAccessingSecurityScopedResource() } }
            if let resolved = resolveEdgyGameRoot(from: bookmarkedURL) {
                securityScopedBookmarkURL = bookmarkedURL
                gameFolderURL = resolved
                scanGameFolder()
            }
        }
    }

    func scanGameFolder() {
        _ = withScopedAccess { root in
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
            codes = codes.map { c in
                var copy = c
                copy.enabled = enabledCodeSet.contains(c.id)
                return copy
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
                    let lowerItems = Set(subItems.map { $0.lowercased() })
                    let hasDllFile = subItems.contains { $0.lowercased().hasSuffix(".dll") } || (parsed.dllFile != nil)
                    let hasAssets =
                        (parsed.modId != nil)
                        || lowerItems.contains("game")
                        || lowerItems.contains("replace.ini")
                        || lowerItems.contains("colors.ini")
                        || lowerItems.contains("config.ini")
                        || rawIni.lowercased().contains("includedir")

                    scanned.append(
                        InstalledModRecord(
                            folderName: folderName,
                            name: parsed.name,
                            author: parsed.author,
                            version: parsed.version,
                            descriptionText: parsed.descriptionText.isEmpty ? "Mod pronta in ShadowRecomp/mods." : parsed.descriptionText,
                            category: parsed.category,
                            modId: parsed.modId,
                            enabled: enabledOrder.isEmpty ? true : enabledSet.contains(folderName),
                            hasDllWarning: hasDllFile,
                            hasPlayableAssets: hasAssets,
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

            // Create the SINGLE Base Restore Backup ONCE on first link
            ensureSingleBaseBackup(root: root)

            hasUnsavedChanges = false
            statusBanner = "EdgyiOS rilevato in \(connectedFolderDisplayName) (\(mods.count) mod)."
        }
    }

    private func ensureSingleBaseBackup(root: URL) {
        let fm = FileManager.default
        let backupDir = root.appendingPathComponent("mods/.modloader/backup_base", isDirectory: true)
        let backupJsonURL = backupDir.appendingPathComponent("backup_base.json")

        if baseBackup != nil && fm.fileExists(atPath: backupJsonURL.path) {
            return
        }

        let origConfigURL = root.appendingPathComponent("config.toml")
        let origConfigText = try? String(contentsOf: origConfigURL, encoding: .utf8)

        let record = BaseBackupRecord(createdAt: Date(), originalConfigToml: origConfigText)
        baseBackup = record
        persistBaseBackup(record)

        try? fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(record) {
            try? data.write(to: backupJsonURL, options: .atomic)
        }
        if let cfg = origConfigText {
            try? cfg.write(to: backupDir.appendingPathComponent("config.toml.base"), atomically: true, encoding: .utf8)
        }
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
        _ = withScopedAccess { root in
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
        guard gameFolderURL != nil else {
            statusBanner = "Collega prima la cartella di EdgyiOS."
            return
        }

        _ = withScopedAccess { root in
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
                    ensureModIniExists(in: dst, fallbackName: srcURL.lastPathComponent, author: "Locale", category: "Mod", gameBananaId: nil)
                } else {
                    let baseName = srcURL.deletingPathExtension().lastPathComponent
                    if let installedFolder = try? ModArchiveInstaller.extractAndInstall(
                        archiveURL: srcURL,
                        intoModsRoot: modsDir,
                        preferredFolderName: baseName,
                        onProgress: { _ in }
                    ) {
                        let dst = modsDir.appendingPathComponent(installedFolder, isDirectory: true)
                        ensureModIniExists(in: dst, fallbackName: baseName, author: "Locale", category: "Mod", gameBananaId: nil)
                    }
                }
            }
        }

        scanGameFolder()
        hasUnsavedChanges = true
        SA1Feedback.confirm()
        statusBanner = "Mod importata! Premi SALVA per applicarla a EdgyiOS."
    }

    func fetchGameBananaCatalog(search: String = "", page: Int = 1, append: Bool = false) async {
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }

        let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines)

        if let directId = extractDirectGameBananaId(from: trimmed) {
            let directURLStr = "https://gamebanana.com/apiv11/Mod/\(directId)/ProfilePage"
            if let directURL = URL(string: directURLStr) {
                do {
                    var req = URLRequest(url: directURL)
                    req.setValue("SonicModiOS/1.2 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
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
            request.setValue("SonicModiOS/1.2 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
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
            var req = URLRequest(url: url)
            req.setValue("SonicModiOS/1.2 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: req)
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
                let low = filename.lowercased()
                return GBModFile(
                    id: id,
                    filename: filename,
                    filesize: (f["_nFilesize"] as? Int) ?? 0,
                    descriptionText: (f["_sDescription"] as? String) ?? "",
                    downloadUrl: dl,
                    isZip: low.hasSuffix(".zip"),
                    isSevenZip: low.hasSuffix(".7z"),
                    mayContainDll: low.contains("dll")
                )
            }
            return GBModDetail(summary: summary, descriptionText: cleanDesc.isEmpty ? "Mod compatibile con ShadowRecomp / EdgyiOS." : cleanDesc, files: files)
        } catch {
            return GBModDetail(summary: summary, descriptionText: "Impossibile recuperare i file da GameBanana.", files: [])
        }
    }

    /// Streams archive to disk with real 0–100% progress, then extracts .zip or .7z natively via PLzmaSDK,
    /// preserves the real `mod.ini` (including `ModID=shthr.reloaded`) and `game/` assets, and activates the mod.
    func downloadAndInstallGameBananaMod(summary: GBModSummary, file: GBModFile) async {
        guard let root = gameFolderURL else {
            statusBanner = "Collega prima la cartella di EdgyiOS."
            SA1Feedback.error()
            return
        }
        guard let dlURL = URL(string: file.downloadUrl) else { return }

        let expectedTotal = Int64(file.filesize)
        downloadProgress = DownloadProgressInfo(
            modId: summary.id,
            modName: summary.name,
            filename: file.filename,
            phase: "Scaricamento",
            progress: 0.0,
            downloadedBytes: 0,
            totalBytes: expectedTotal,
            isFinished: false,
            errorMessage: nil
        )

        do {
            let downloader = StreamingFileDownloader { [weak self] written, expected in
                let total = expected > 0 ? expected : expectedTotal
                let frac = total > 0 ? min(0.99, Double(written) / Double(total)) : 0.25
                Task { @MainActor [weak self] in
                    self?.downloadProgress = DownloadProgressInfo(
                        modId: summary.id,
                        modName: summary.name,
                        filename: file.filename,
                        phase: "Scaricamento",
                        progress: frac,
                        downloadedBytes: written,
                        totalBytes: max(total, written),
                        isFinished: false,
                        errorMessage: nil
                    )
                }
            }

            let downloadedFileURL = try await downloader.download(from: dlURL)
            defer { try? FileManager.default.removeItem(at: downloadedFileURL) }

            downloadProgress = DownloadProgressInfo(
                modId: summary.id,
                modName: summary.name,
                filename: file.filename,
                phase: file.isSevenZip ? "Estrazione .7z" : "Estrazione ZIP",
                progress: 0.02,
                downloadedBytes: expectedTotal,
                totalBytes: expectedTotal,
                isFinished: false,
                errorMessage: nil
            )

            let scopeURL = securityScopedBookmarkURL ?? root
            let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
            let preferredFolder = ModIniParser.sanitizeFolderName(summary.name)

            let installedFolderName: String = try await Task.detached(priority: .userInitiated) {
                let accessed = scopeURL.startAccessingSecurityScopedResource()
                defer { if accessed { scopeURL.stopAccessingSecurityScopedResource() } }

                return try ModArchiveInstaller.extractAndInstall(
                    archiveURL: downloadedFileURL,
                    intoModsRoot: modsRoot,
                    preferredFolderName: preferredFolder
                ) { extractFrac in
                    Task { @MainActor [weak self] in
                        self?.downloadProgress = DownloadProgressInfo(
                            modId: summary.id,
                            modName: summary.name,
                            filename: file.filename,
                            phase: file.isSevenZip ? "Estrazione .7z" : "Estrazione ZIP",
                            progress: extractFrac,
                            downloadedBytes: expectedTotal,
                            totalBytes: expectedTotal,
                            isFinished: false,
                            errorMessage: nil
                        )
                    }
                }
            }.value

            _ = withScopedAccess { r in
                let dst = r.appendingPathComponent("mods", isDirectory: true).appendingPathComponent(installedFolderName, isDirectory: true)
                ensureModIniExists(
                    in: dst,
                    fallbackName: summary.name,
                    author: summary.author,
                    category: summary.category,
                    gameBananaId: summary.id
                )
            }

            scanGameFolder()
            if let idx = mods.firstIndex(where: { $0.folderName == installedFolderName }) {
                mods[idx].enabled = true
            }
            hasUnsavedChanges = true
            SA1Feedback.confirm()

            downloadProgress = DownloadProgressInfo(
                modId: summary.id,
                modName: summary.name,
                filename: file.filename,
                phase: "Completato",
                progress: 1.0,
                downloadedBytes: expectedTotal,
                totalBytes: expectedTotal,
                isFinished: true,
                errorMessage: nil
            )
            statusBanner = "\"\(summary.name)\" estratta in mods/\(installedFolderName)! Premi SALVA."
        } catch {
            SA1Feedback.error()
            downloadProgress = DownloadProgressInfo(
                modId: summary.id,
                modName: summary.name,
                filename: file.filename,
                phase: "Errore",
                progress: 0.0,
                downloadedBytes: 0,
                totalBytes: expectedTotal,
                isFinished: true,
                errorMessage: error.localizedDescription
            )
            statusBanner = "Errore installazione: \(error.localizedDescription)"
        }
    }

    private func ensureModIniExists(in folder: URL, fallbackName: String, author: String, category: String, gameBananaId: Int?) {
        let iniURL = folder.appendingPathComponent("mod.ini")
        // NEVER overwrite a real extracted mod.ini (preserves ModID=shthr.reloaded, IncludeDir0, etc.)
        if !FileManager.default.fileExists(atPath: iniURL.path) {
            let text = ModIniParser.serialize(
                name: fallbackName,
                author: author,
                version: "1.0",
                descriptionText: "Installata tramite SonicModiOS per EdgyiOS.",
                category: category,
                modId: gameBananaId == 741459 ? "shthr.reloaded" : nil,
                gameBananaId: gameBananaId
            )
            try? text.write(to: iniURL, atomically: true, encoding: .utf8)
        }
    }

    /// Writes ShadowRecomp profiles (`profiles.json`, `Default.json`, `ModsConfig.toml`) inside the resolved ShadowRecomp folder.
    /// Does NOT create cluttering backup snapshots on every save — keeps only the single original Base Restore Backup.
    /// Does NOT auto-launch EdgyiOS (user launches EdgyiOS manually via Feather or LiveContainer).
    func saveChanges() {
        guard isConnected else { return }

        _ = withScopedAccess { root in
            ensureSingleBaseBackup(root: root)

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
        }

        hasUnsavedChanges = false
        SA1Feedback.save()
        statusBanner = "Modifiche salvate in \(connectedFolderDisplayName)! Avvia EdgyiOS manualmente."
        showSaveConfirmation = true
    }

    /// Restores EdgyiOS cleanly back to the single Base Backup:
    /// deletes installed mod folders (keeping `.modloader/backup_base`), clears EnabledMods & EnabledCodes,
    /// and restores the original `config.toml` if saved.
    func restoreBaseVersion() {
        guard isConnected else { return }

        _ = withScopedAccess { root in
            let fm = FileManager.default
            let modsRoot = root.appendingPathComponent("mods", isDirectory: true)

            if let items = try? fm.contentsOfDirectory(at: modsRoot, includingPropertiesForKeys: nil) {
                for item in items {
                    let name = item.lastPathComponent
                    if name == ".modloader" || name.hasPrefix(".") { continue }
                    try? fm.removeItem(at: item)
                }
            }

            let profilesDir = modsRoot.appendingPathComponent(".modloader/profiles", isDirectory: true)
            try? fm.createDirectory(at: profilesDir, withIntermediateDirectories: true)

            let profilesObj: [String: Any] = [
                "ProfileIndex": 0,
                "ProfilesList": [["Name": "Default", "Filename": "Default.json"]]
            ]
            if let d = try? JSONSerialization.data(withJSONObject: profilesObj, options: [.prettyPrinted]) {
                try? d.write(to: profilesDir.appendingPathComponent("profiles.json"), options: .atomic)
            }

            let emptyDefault: [String: Any] = [
                "EnabledMods": [String](),
                "EnabledCodes": [String]()
            ]
            if let d = try? JSONSerialization.data(withJSONObject: emptyDefault, options: [.prettyPrinted]) {
                try? d.write(to: profilesDir.appendingPathComponent("Default.json"), options: .atomic)
            }

            let cleanToml = """
            [System]
            MaxRefreshRate = 120
            Widescreen19_5_9 = true
            TouchGamepad = true

            [Mods]
            ActiveMods = [
            ]
            """
            try? cleanToml.write(to: root.appendingPathComponent("ModsConfig.toml"), atomically: true, encoding: .utf8)

            // Restore original config.toml from single base backup if present
            let backupCfgURL = modsRoot.appendingPathComponent(".modloader/backup_base/config.toml.base")
            if let origCfg = try? String(contentsOf: backupCfgURL, encoding: .utf8) {
                try? origCfg.write(to: root.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
            } else if let savedCfg = baseBackup?.originalConfigToml {
                try? savedCfg.write(to: root.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
            }
        }

        mods = []
        codes = codes.map { c in
            var copy = c
            copy.enabled = false
            return copy
        }
        hasUnsavedChanges = false
        SA1Feedback.save()
        statusBanner = "EdgyiOS ripristinato alla versione base pulita!"
        showRestoreConfirmationAlert = true
    }

    private func persistBaseBackup(_ record: BaseBackupRecord) {
        if let data = try? JSONEncoder().encode(record) {
            UserDefaults.standard.set(data, forKey: baseBackupKey)
        }
    }

    private func loadBaseBackup() {
        if let data = UserDefaults.standard.data(forKey: baseBackupKey),
           let decoded = try? JSONDecoder().decode(BaseBackupRecord.self, from: data) {
            baseBackup = decoded
        }
    }
}
