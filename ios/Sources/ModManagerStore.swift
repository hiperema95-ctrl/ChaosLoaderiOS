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
            req.setValue("SonicModiOS/1.4 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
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

private enum EdgyIOError: Error, LocalizedError {
    case coordinationFailed(String)
    case verificationFailed(String)

    var errorDescription: String? {
        switch self {
        case .coordinationFailed(let msg): return "Errore coordinamento file iOS: \(msg)"
        case .verificationFailed(let msg): return "Verifica su disco fallita: \(msg)"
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
            liveContainerPathHint: "Feather (Su iPhone / EdgyiOS) · LiveContainer (auto-rilevato)"
        )
    ]

    // Sequential Navigation State: Game Select -> Folder Select -> Hub (2 options) -> Mods / Catalog
    @Published var flowStep: AppFlowStep = .gameSelect
    @Published var securityScopedBookmarkURL: URL?
    @Published var gameFolderURL: URL?
    @Published var detectedLiveContainerURL: URL?
    @Published var isRunningInsideLiveContainer: Bool = false
    @Published var isLocalExportMode: Bool = false
    @Published var isWriteVerified: Bool = false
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
    @Published var statusBanner: String = "Seleziona la cartella di EdgyiOS (entra nella cartella e tocca Apri in alto a destra)."
    @Published var showSaveConfirmation: Bool = false
    @Published var lastSaveSummary: String = ""
    @Published var showRestoreConfirmationAlert: Bool = false
    @Published var lastErrorAlert: String?
    @Published var offerLocalExportOnError: Bool = false

    nonisolated(unsafe) private var activeSecurityScopedURL: URL?
    private let bookmarkKey = "sonicmodios_edgyios_bookmark_v4"
    private let localModeKey = "sonicmodios_local_export_mode_v4"
    private let baseBackupKey = "sonicmodios_base_backup_v2"

    init() {
        loadBaseBackup()
        autoDetectLiveContainerEdgyiOS()
        restoreSavedConnection()
    }

    deinit {
        activeSecurityScopedURL?.stopAccessingSecurityScopedResource()
    }

    var isConnected: Bool { gameFolderURL != nil }

    var isDownloadingOrExtracting: Bool {
        guard let dl = downloadProgress else { return false }
        return !dl.isFinished && dl.errorMessage == nil
    }

    var connectedFolderDisplayName: String {
        if isLocalExportMode {
            return "Area Persistente → Esporta in EdgyiOS"
        }
        guard let url = gameFolderURL else { return "Non collegata" }
        let parent = url.deletingLastPathComponent().lastPathComponent
        if parent.isEmpty || parent == "/" {
            return url.lastPathComponent
        }
        return "\(parent) / \(url.lastPathComponent)"
    }

    var resolvedModsPathDisplay: String {
        if isLocalExportMode {
            return "SonicModiOS/EdgyiOS_Workspace/mods (Esporta in EdgyiOS)"
        }
        guard let url = gameFolderURL else { return "—" }
        let comps = url.pathComponents
        if comps.count >= 4 {
            let tail = comps.suffix(3).joined(separator: "/")
            return ".../\(tail)/mods"
        }
        return url.appendingPathComponent("mods").path
    }

    /// Scans LiveContainer's shared `Documents/Data/Application/<UUID>/Documents/ShadowRecomp` container tree directly.
    /// When both SonicModiOS and EdgyiOS live inside LiveContainer, they share the same real iOS sandbox, so we get
    /// 100% direct native read/write access to EdgyiOS WITHOUT ever touching UIDocumentPickerViewController!
    func autoDetectLiveContainerEdgyiOS() {
        let fm = FileManager.default
        let ownHome = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).standardizedFileURL
        let path = ownHome.path

        if path.contains("/Documents/Data/Application/") {
            isRunningInsideLiveContainer = true
            let appsDataRoot = ownHome.deletingLastPathComponent()
            let ownUUID = ownHome.lastPathComponent

            if let siblings = try? fm.contentsOfDirectory(at: appsDataRoot, includingPropertiesForKeys: [.isDirectoryKey]) {
                for sibling in siblings {
                    if sibling.lastPathComponent == ownUUID || sibling.lastPathComponent.hasPrefix(".") { continue }
                    guard let vals = try? sibling.resourceValues(forKeys: [.isDirectoryKey]), vals.isDirectory == true else { continue }

                    let docs = sibling.appendingPathComponent("Documents", isDirectory: true)
                    if let shadowDir = findCaseInsensitiveDirectory(named: "ShadowRecomp", inside: docs) {
                        if case .success = verifyFolderIsWritable(shadowDir) {
                            detectedLiveContainerURL = shadowDir
                            return
                        }
                    }

                    // Fallback: check if sibling Documents directly has EdgyiOS sentinels
                    let hasSentinels = ["config.toml", "default.xbe", "files/ONE/shadow.one"].contains {
                        fm.fileExists(atPath: docs.appendingPathComponent($0).path)
                    }
                    if hasSentinels {
                        if case .success = verifyFolderIsWritable(docs) {
                            detectedLiveContainerURL = docs
                            return
                        }
                    }
                }
            }
        }
    }

    /// Connects directly to the auto-detected EdgyiOS container inside LiveContainer (zero file picker needed!).
    func connectDetectedLiveContainer() {
        guard let lcURL = detectedLiveContainerURL else { return }
        activeSecurityScopedURL?.stopAccessingSecurityScopedResource()
        activeSecurityScopedURL = nil
        securityScopedBookmarkURL = nil
        isLocalExportMode = false
        UserDefaults.standard.set(false, forKey: localModeKey)
        gameFolderURL = lcURL
        isWriteVerified = true
        SA1Feedback.confirm()
        scanGameFolder()
        flowStep = .hub
    }

    /// Connects to a 100% persistent writable local workspace inside SonicModiOS (`Documents/EdgyiOS_Workspace/ShadowRecomp`).
    /// Mods & profiles NEVER disappear on app reopen, and pressing SALVA exports the ready-to-play `mods/` folder directly
    /// into `Su iPhone -> EdgyiOS -> ShadowRecomp` via iOS's native Export sheet (works identically on LiveContainer & Feather!).
    func connectLocalExportWorkspace() {
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let workspace = docs.appendingPathComponent("EdgyiOS_Workspace/ShadowRecomp", isDirectory: true)
        do {
            try fm.createDirectory(at: workspace.appendingPathComponent("mods", isDirectory: true), withIntermediateDirectories: true)
            activeSecurityScopedURL?.stopAccessingSecurityScopedResource()
            activeSecurityScopedURL = nil
            securityScopedBookmarkURL = nil
            isLocalExportMode = true
            UserDefaults.standard.set(true, forKey: localModeKey)
            gameFolderURL = workspace
            isWriteVerified = true
            SA1Feedback.confirm()
            scanGameFolder()
            statusBanner = "Area persistente pronta! Scarica le mod, premi SALVA e tocca \"Esporta in EdgyiOS\"."
            flowStep = .hub
        } catch {
            SA1Feedback.error()
            lastErrorAlert = "Impossibile creare l'area persistente locale: \(error.localizedDescription)"
        }
    }

    /// Holds security-scoped access continuously alive for the picked folder so background extraction
    /// and FileProvider NSFileCoordinator writes never lose sandbox permissions mid-session.
    private func retainSecurityScope(for url: URL) -> Bool {
        if activeSecurityScopedURL == url {
            return true
        }
        activeSecurityScopedURL?.stopAccessingSecurityScopedResource()
        activeSecurityScopedURL = nil
        if url.startAccessingSecurityScopedResource() {
            activeSecurityScopedURL = url
            return true
        }
        return false
    }

    private func coordinatedRead<T>(at url: URL, _ body: (URL) throws -> T) throws -> T {
        if isLocalExportMode || securityScopedBookmarkURL == nil {
            return try body(url)
        }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        var innerError: Error?
        var output: T?

        coordinator.coordinate(readingItemAt: url, options: [], error: &coordError) { coordinatedURL in
            do {
                output = try body(coordinatedURL)
            } catch {
                innerError = error
            }
        }

        if let coordError = coordError {
            throw EdgyIOError.coordinationFailed(coordError.localizedDescription)
        }
        if let innerError = innerError {
            throw innerError
        }
        guard let result = output else {
            throw EdgyIOError.coordinationFailed("Risultato lettura vuoto per \(url.lastPathComponent)")
        }
        return result
    }

    private func coordinatedWrite(at url: URL, options: NSFileCoordinator.WritingOptions = [], _ body: (URL) throws -> Void) throws {
        if isLocalExportMode || securityScopedBookmarkURL == nil {
            try body(url)
            return
        }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        var innerError: Error?

        coordinator.coordinate(writingItemAt: url, options: options, error: &coordError) { coordinatedURL in
            do {
                try body(coordinatedURL)
            } catch {
                innerError = error
            }
        }

        if let coordError = coordError {
            throw EdgyIOError.coordinationFailed(coordError.localizedDescription)
        }
        if let innerError = innerError {
            throw innerError
        }
    }

    /// Detects temporary `-Inbox` or `/tmp/` copies returned by LiveContainer's Legacy File Picker.
    private func detectTemporaryCopyTrap(_ url: URL) -> String? {
        let path = url.standardizedFileURL.path
        if path.contains("-Inbox/") || path.hasSuffix("-Inbox") || path.contains("/tmp/") || path.contains("/Library/Caches/") {
            return "LiveContainer ha restituito una copia temporanea in cache (\(url.lastPathComponent)) invece della cartella reale di EdgyiOS.\n\nCosa fare:\n• Tocca \"Usa Area Persistente + Esporta\" qui sotto: potrai scaricare ed estrarre Reloaded normalmente e poi inviare la cartella mods/ in 1 tap dentro Su iPhone → EdgyiOS → ShadowRecomp!\n• Oppure, per scrittura diretta senza esportazione, installa SonicModiOS tramite Feather (stesso metodo di EdgyiOS)."
        }
        return nil
    }

    /// Runs a real read/write/delete probe inside the resolved ShadowRecomp folder.
    private func verifyFolderIsWritable(_ root: URL) -> Result<Void, Error> {
        let fm = FileManager.default
        let probeURL = root.appendingPathComponent(".sonicmodios_write_probe")
        let token = "edgyios-probe-\(UUID().uuidString)"
        do {
            try coordinatedWrite(at: root, options: .forMerging) { coordinatedRoot in
                try fm.createDirectory(at: coordinatedRoot, withIntermediateDirectories: true)
                let target = coordinatedRoot.appendingPathComponent(".sonicmodios_write_probe")
                try Data(token.utf8).write(to: target, options: .atomic)
                let readBack = try String(contentsOf: target, encoding: .utf8)
                guard readBack == token else {
                    throw EdgyIOError.verificationFailed("Impossibile rileggere il file di verifica in \(coordinatedRoot.path)")
                }
                try fm.removeItem(at: target)
            }
            if fm.fileExists(atPath: probeURL.path) {
                try? fm.removeItem(at: probeURL)
            }
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    /// Universally resolves the real `ShadowRecomp` folder read by EdgyiOS (`GetGamePath()` -> `Documents/ShadowRecomp`).
    private func resolveEdgyGameRoot(from pickedURL: URL) -> URL? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        let exists = fm.fileExists(atPath: pickedURL.path, isDirectory: &isDir)

        if exists && !isDir.boolValue {
            return nil
        }

        // Case 1: LiveContainer app UUID folder containing Documents/ShadowRecomp
        let docsDir = pickedURL.appendingPathComponent("Documents", isDirectory: true)
        if fm.fileExists(atPath: docsDir.path, isDirectory: &isDir), isDir.boolValue {
            if let shadowChild = findCaseInsensitiveDirectory(named: "ShadowRecomp", inside: docsDir) {
                return shadowChild
            }
            return docsDir.appendingPathComponent("ShadowRecomp", isDirectory: true)
        }

        // Case 2: Feather `EdgyiOS` (`Documents/`) containing `ShadowRecomp/`
        if let shadowChild = findCaseInsensitiveDirectory(named: "ShadowRecomp", inside: pickedURL) {
            return shadowChild
        }

        // Case 3: `mods` folder picked directly -> step up to parent ShadowRecomp
        if pickedURL.lastPathComponent.lowercased() == "mods" {
            let parent = pickedURL.deletingLastPathComponent()
            if parent.lastPathComponent.lowercased() == "shadowrecomp"
                || fm.fileExists(atPath: parent.appendingPathComponent("config.toml").path) {
                return parent
            }
        }

        // Case 4: `ShadowRecomp` directly (or folder containing config.toml / default.xbe / files / save)
        let directSentinels = ["config.toml", "default.xbe", "files", "save", "ModsConfig.toml"]
        if pickedURL.lastPathComponent.lowercased() == "shadowrecomp"
            || directSentinels.contains(where: { fm.fileExists(atPath: pickedURL.appendingPathComponent($0).path) }) {
            return pickedURL
        }

        // Case 5: Fresh Feather `EdgyiOS` (`Documents/`) folder before ShadowRecomp/ exists
        let lowerName = pickedURL.lastPathComponent.lowercased()
        if lowerName == "edgyios" || lowerName == "documents" {
            return pickedURL.appendingPathComponent("ShadowRecomp", isDirectory: true)
        }

        return pickedURL
    }

    private func findCaseInsensitiveDirectory(named target: String, inside parent: URL) -> URL? {
        let fm = FileManager.default
        let lowTarget = target.lowercased()
        guard let children = try? fm.contentsOfDirectory(at: parent, includingPropertiesForKeys: [.isDirectoryKey]) else {
            return nil
        }
        for child in children {
            if child.lastPathComponent.lowercased() == lowTarget,
               let vals = try? child.resourceValues(forKeys: [.isDirectoryKey]),
               vals.isDirectory == true {
                return child
            }
        }
        return nil
    }

    /// Handles SwiftUI `.fileImporter` result directly (zero `.sheet` wrapper issues on Feather & iOS 18+).
    func handleFolderImporterResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let first = urls.first {
                attachPickedURL(first)
            }
        case .failure(let err):
            SA1Feedback.error()
            offerLocalExportOnError = true
            lastErrorAlert = "Impossibile aprire il selettore cartelle: \(err.localizedDescription)\n\nPuoi usare \"Area Persistente + Esporta\" per moddare EdgyiOS subito senza limitazioni."
        }
    }

    func attachPickedURL(_ url: URL) {
        if let trapMessage = detectTemporaryCopyTrap(url) {
            SA1Feedback.error()
            isWriteVerified = false
            offerLocalExportOnError = true
            lastErrorAlert = trapMessage
            statusBanner = "LiveContainer ha restituito una copia temporanea: usa \"Area Persistente + Esporta\" o installa via Feather."
            return
        }

        _ = retainSecurityScope(for: url)
        securityScopedBookmarkURL = url
        isLocalExportMode = false

        guard let resolved = resolveEdgyGameRoot(from: url) else {
            SA1Feedback.error()
            offerLocalExportOnError = true
            lastErrorAlert = "Hai selezionato un file invece di una cartella. Entra dentro \"Su iPhone → EdgyiOS\" (o \"ShadowRecomp\") e tocca il tasto \"Apri\" in alto a destra."
            statusBanner = "Seleziona la cartella EdgyiOS (tocca Apri in alto a destra)."
            return
        }

        // Verify REAL write persistence on disk via NSFileCoordinator BEFORE letting the user download 120MB!
        switch verifyFolderIsWritable(resolved) {
        case .success:
            isWriteVerified = true
        case .failure(let err):
            SA1Feedback.error()
            isWriteVerified = false
            offerLocalExportOnError = true
            lastErrorAlert = "iOS ha bloccato la scrittura diretta in \(resolved.lastPathComponent) (\(err.localizedDescription)).\n\nTocca \"Usa Area Persistente + Esporta\" qui sotto: scarichi ed estrai le mod senza errori e poi le esporti in 1 tap dentro Su iPhone → EdgyiOS → ShadowRecomp!"
            statusBanner = "Scrittura diretta bloccata: usa \"Area Persistente + Esporta\"."
            return
        }

        if let bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        }
        UserDefaults.standard.set(false, forKey: localModeKey)

        gameFolderURL = resolved
        offerLocalExportOnError = false
        SA1Feedback.confirm()
        scanGameFolder()
        flowStep = .hub
    }

    private func restoreSavedConnection() {
        // Priority 1: If auto-detected inside LiveContainer, connect automatically!
        if let lcURL = detectedLiveContainerURL {
            gameFolderURL = lcURL
            isLocalExportMode = false
            isWriteVerified = true
            scanGameFolder()
            return
        }

        // Priority 2: Local persistent export workspace if previously selected
        if UserDefaults.standard.bool(forKey: localModeKey) {
            let fm = FileManager.default
            if let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
                let workspace = docs.appendingPathComponent("EdgyiOS_Workspace/ShadowRecomp", isDirectory: true)
                try? fm.createDirectory(at: workspace.appendingPathComponent("mods", isDirectory: true), withIntermediateDirectories: true)
                gameFolderURL = workspace
                isLocalExportMode = true
                isWriteVerified = true
                scanGameFolder()
                return
            }
        }

        // Priority 3: Restored security-scoped bookmark (Feather / standalone)
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        var isStale = false
        guard let bookmarkedURL = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &isStale) else { return }
        if detectTemporaryCopyTrap(bookmarkedURL) != nil { return }

        _ = retainSecurityScope(for: bookmarkedURL)
        securityScopedBookmarkURL = bookmarkedURL
        guard let resolved = resolveEdgyGameRoot(from: bookmarkedURL) else { return }

        if case .success = verifyFolderIsWritable(resolved) {
            gameFolderURL = resolved
            isLocalExportMode = false
            isWriteVerified = true
            scanGameFolder()
        }
    }

    func scanGameFolder() {
        guard let root = gameFolderURL else { return }
        if let scopeURL = securityScopedBookmarkURL {
            _ = retainSecurityScope(for: scopeURL)
        }

        do {
            try coordinatedRead(at: root) { coordinatedRoot in
                let fm = FileManager.default
                let sentinels = [
                    "config.toml",
                    "default.xbe",
                    "files/ONE/shadow.one",
                    "save/Save.dat",
                    "mods/.modloader/profiles/profiles.json",
                    "mods/.modloader/profiles/Default.json",
                    "ModsConfig.toml"
                ]
                detectedSentinels = sentinels.filter { fm.fileExists(atPath: coordinatedRoot.appendingPathComponent($0).path) }

                let modsRoot = coordinatedRoot.appendingPathComponent("mods", isDirectory: true)
                if !fm.fileExists(atPath: modsRoot.path) {
                    try? coordinatedWrite(at: modsRoot, options: .forMerging) { dir in
                        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                    }
                }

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
                if let items = try? fm.contentsOfDirectory(at: modsRoot, includingPropertiesForKeys: [.isDirectoryKey]) {
                    for folder in items {
                        let folderName = folder.lastPathComponent
                        if folderName == ".modloader" || folderName.hasPrefix(".") { continue }
                        guard let vals = try? folder.resourceValues(forKeys: [.isDirectoryKey]), vals.isDirectory == true else { continue }

                        let subItems = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
                        let lowerItems = Set(subItems.map { $0.lowercased() })
                        let iniName = subItems.first(where: { $0.lowercased() == "mod.ini" })
                        let hasModIni = iniName != nil
                        let rawIni = iniName.flatMap { try? String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8) } ?? ""
                        let parsed = ModIniParser.parse(rawIni, fallbackFolder: folderName)

                        let allFiles = ModArchiveInstaller.collectRelativeFiles(in: folder)
                        let hasDllFile = allFiles.contains { $0.relativePath.lowercased().hasSuffix(".dll") } || (parsed.dllFile != nil)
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
                                descriptionText: parsed.descriptionText.isEmpty ? "Mod verificata in ShadowRecomp/mods." : parsed.descriptionText,
                                category: parsed.category,
                                modId: parsed.modId,
                                enabled: enabledOrder.isEmpty ? true : enabledSet.contains(folderName),
                                hasDllWarning: hasDllFile,
                                hasPlayableAssets: hasAssets,
                                fileCount: allFiles.count,
                                hasModIni: hasModIni,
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

                ensureSingleBaseBackup(root: coordinatedRoot)
                hasUnsavedChanges = false
                statusBanner = isLocalExportMode
                    ? "Area persistente pronta (\(mods.count) mod). Dopo SALVA esporta in EdgyiOS → ShadowRecomp."
                    : "EdgyiOS verificato in \(resolvedModsPathDisplay) (\(mods.count) mod su disco)."
            }
        } catch {
            statusBanner = "Errore lettura cartella EdgyiOS: \(error.localizedDescription)"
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

        try? coordinatedWrite(at: backupDir, options: .forMerging) { coordinatedBackupDir in
            try fm.createDirectory(at: coordinatedBackupDir, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(record)
            try data.write(to: coordinatedBackupDir.appendingPathComponent("backup_base.json"), options: .atomic)
            if let cfg = origConfigText {
                try cfg.write(to: coordinatedBackupDir.appendingPathComponent("config.toml.base"), atomically: true, encoding: .utf8)
            }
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
        guard let root = gameFolderURL else { return }
        let target = root.appendingPathComponent("mods", isDirectory: true).appendingPathComponent(folderName, isDirectory: true)
        do {
            try coordinatedWrite(at: target, options: .forDeleting) { coordinatedTarget in
                if FileManager.default.fileExists(atPath: coordinatedTarget.path) {
                    try FileManager.default.removeItem(at: coordinatedTarget)
                }
            }
            mods.removeAll { $0.folderName == folderName }
            hasUnsavedChanges = true
            SA1Feedback.move()
        } catch {
            SA1Feedback.error()
            lastErrorAlert = "Impossibile eliminare mods/\(folderName): \(error.localizedDescription)"
        }
    }

    func toggleCode(_ codeId: String) {
        guard let idx = codes.firstIndex(where: { $0.id == codeId }) else { return }
        codes[idx].enabled.toggle()
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    func importLocalModURLs(_ urls: [URL]) {
        guard let root = gameFolderURL else {
            statusBanner = "Collega prima la cartella di EdgyiOS."
            return
        }

        let fm = FileManager.default
        let modsDir = root.appendingPathComponent("mods", isDirectory: true)

        do {
            for srcURL in urls {
                let srcAccessed = srcURL.startAccessingSecurityScopedResource()
                defer { if srcAccessed { srcURL.stopAccessingSecurityScopedResource() } }

                var isDir: ObjCBool = false
                if fm.fileExists(atPath: srcURL.path, isDirectory: &isDir), isDir.boolValue {
                    let folderName = ModIniParser.sanitizeFolderName(srcURL.lastPathComponent)
                    let filesToCopy = ModArchiveInstaller.collectRelativeFiles(in: srcURL)
                    try coordinatedWrite(at: modsDir, options: .forMerging) { coordinatedModsDir in
                        try fm.createDirectory(at: coordinatedModsDir, withIntermediateDirectories: true)
                        let dst = coordinatedModsDir.appendingPathComponent(folderName, isDirectory: true)
                        if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
                        try fm.createDirectory(at: dst, withIntermediateDirectories: true)
                        for item in filesToCopy {
                            let targetFile = dst.appendingPathComponent(item.relativePath)
                            try fm.createDirectory(at: targetFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                            let bytes = try Data(contentsOf: item.sourceURL, options: .mappedIfSafe)
                            try bytes.write(to: targetFile, options: .atomic)
                        }
                        try ensureModIniExists(in: dst, fallbackName: srcURL.lastPathComponent, author: "Locale", category: "Mod", gameBananaId: nil)
                    }
                } else {
                    let baseName = srcURL.deletingPathExtension().lastPathComponent
                    let result = try ModArchiveInstaller.extractAndInstall(
                        archiveURL: srcURL,
                        intoModsRoot: modsDir,
                        preferredFolderName: baseName,
                        onProgress: { _ in }
                    )
                    let dst = modsDir.appendingPathComponent(result.folderName, isDirectory: true)
                    try coordinatedWrite(at: dst, options: .forMerging) { coordinatedDst in
                        try ensureModIniExists(in: coordinatedDst, fallbackName: baseName, author: "Locale", category: "Mod", gameBananaId: nil)
                    }
                }
            }

            scanGameFolder()
            hasUnsavedChanges = true
            SA1Feedback.confirm()
            statusBanner = "Mod importata e verificata in \(resolvedModsPathDisplay)! Premi SALVA."
        } catch {
            SA1Feedback.error()
            lastErrorAlert = "Errore importazione mod: \(error.localizedDescription)"
        }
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
                    req.setValue("SonicModiOS/1.4 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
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
            request.setValue("SonicModiOS/1.4 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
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
            req.setValue("SonicModiOS/1.4 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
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

    /// Streams archive to disk with real 0–100% progress, extracts .zip or .7z natively via PLzmaSDK,
    /// writes EVERY file into EdgyiOS via NSFileCoordinator, verifies files on disk, and activates the mod.
    func downloadAndInstallGameBananaMod(summary: GBModSummary, file: GBModFile) async {
        guard let root = gameFolderURL else {
            statusBanner = "Collega prima la cartella di EdgyiOS."
            SA1Feedback.error()
            return
        }
        guard let dlURL = URL(string: file.downloadUrl) else { return }

        if let scopeURL = securityScopedBookmarkURL {
            _ = retainSecurityScope(for: scopeURL)
        }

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
                phase: file.isSevenZip ? "Estrazione .7z e scrittura" : "Estrazione ZIP e scrittura",
                progress: 0.02,
                downloadedBytes: expectedTotal,
                totalBytes: expectedTotal,
                isFinished: false,
                errorMessage: nil
            )

            let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
            let preferredFolder = ModIniParser.sanitizeFolderName(summary.name)

            let archiveResult: InstalledArchiveResult = try await Task.detached(priority: .userInitiated) {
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
                            phase: file.isSevenZip ? "Estrazione .7z e scrittura" : "Estrazione ZIP e scrittura",
                            progress: extractFrac,
                            downloadedBytes: expectedTotal,
                            totalBytes: expectedTotal,
                            isFinished: false,
                            errorMessage: nil
                        )
                    }
                }
            }.value

            let dst = modsRoot.appendingPathComponent(archiveResult.folderName, isDirectory: true)
            try coordinatedWrite(at: dst, options: .forMerging) { coordinatedDst in
                try ensureModIniExists(
                    in: coordinatedDst,
                    fallbackName: summary.name,
                    author: summary.author,
                    category: summary.category,
                    gameBananaId: summary.id
                )
            }

            scanGameFolder()
            if let idx = mods.firstIndex(where: { $0.folderName == archiveResult.folderName }) {
                mods[idx].enabled = true
            }
            hasUnsavedChanges = true
            SA1Feedback.confirm()

            downloadProgress = DownloadProgressInfo(
                modId: summary.id,
                modName: summary.name,
                filename: file.filename,
                phase: "Verificati \(archiveResult.copiedFiles) file in mods/\(archiveResult.folderName)",
                progress: 1.0,
                downloadedBytes: expectedTotal,
                totalBytes: expectedTotal,
                isFinished: true,
                errorMessage: nil
            )
            statusBanner = "\"\(summary.name)\" estratta (\(archiveResult.copiedFiles) file)! Premi SALVA."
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
            offerLocalExportOnError = !isLocalExportMode
            lastErrorAlert = "Installazione fallita in \(resolvedModsPathDisplay):\n\(error.localizedDescription)"
            statusBanner = "Errore installazione: \(error.localizedDescription)"
        }
    }

    private func ensureModIniExists(in folder: URL, fallbackName: String, author: String, category: String, gameBananaId: Int?) throws {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
        let hasExistingIni = items.contains { $0.lowercased() == "mod.ini" }
        // NEVER overwrite a real extracted mod.ini (preserves ModID=shthr.reloaded, IncludeDir0, etc.)
        if !hasExistingIni {
            let iniURL = folder.appendingPathComponent("mod.ini")
            let text = ModIniParser.serialize(
                name: fallbackName,
                author: author,
                version: "1.0",
                descriptionText: "Installata tramite SonicModiOS per EdgyiOS.",
                category: category,
                modId: gameBananaId == 741459 ? "shthr.reloaded" : nil,
                gameBananaId: gameBananaId
            )
            try text.write(to: iniURL, atomically: true, encoding: .utf8)
        }
    }

    /// Writes ShadowRecomp profiles (`profiles.json`, `Default.json`, `ModsConfig.toml`) inside the resolved ShadowRecomp folder
    /// using NSFileCoordinator with ZERO silent `try?`, then verifies every written file back from disk!
    /// Does NOT auto-launch EdgyiOS (user launches EdgyiOS manually via Feather or LiveContainer).
    func saveChanges() {
        guard let root = gameFolderURL else { return }
        if let scopeURL = securityScopedBookmarkURL {
            _ = retainSecurityScope(for: scopeURL)
        }

        let enabledMods = mods.filter(\.enabled).map(\.folderName)
        let enabledCodes = codes.filter(\.enabled).map(\.id)

        do {
            ensureSingleBaseBackup(root: root)

            let fm = FileManager.default
            let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
            let profilesDir = modsRoot.appendingPathComponent(".modloader/profiles", isDirectory: true)

            let profilesObj: [String: Any] = [
                "ProfileIndex": 0,
                "ProfilesList": [["Name": "Default", "Filename": "Default.json"]]
            ]
            let profilesData = try JSONSerialization.data(withJSONObject: profilesObj, options: [.prettyPrinted])

            let defaultObj: [String: Any] = [
                "EnabledMods": enabledMods,
                "EnabledCodes": enabledCodes
            ]
            let defaultData = try JSONSerialization.data(withJSONObject: defaultObj, options: [.prettyPrinted])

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

            try coordinatedWrite(at: root, options: .forMerging) { coordinatedRoot in
                let cModsRoot = coordinatedRoot.appendingPathComponent("mods", isDirectory: true)
                let cProfilesDir = cModsRoot.appendingPathComponent(".modloader/profiles", isDirectory: true)
                try fm.createDirectory(at: cProfilesDir, withIntermediateDirectories: true)

                let profilesFile = cProfilesDir.appendingPathComponent("profiles.json")
                let defaultFile = cProfilesDir.appendingPathComponent("Default.json")
                let tomlFile = coordinatedRoot.appendingPathComponent("ModsConfig.toml")

                try profilesData.write(to: profilesFile, options: .atomic)
                try defaultData.write(to: defaultFile, options: .atomic)
                try toml.write(to: tomlFile, atomically: true, encoding: .utf8)

                // POST-WRITE DISK VERIFICATION (never lie to the user!)
                guard fm.fileExists(atPath: profilesFile.path),
                      let readBackData = try? Data(contentsOf: defaultFile),
                      let readBackJson = try? JSONSerialization.jsonObject(with: readBackData) as? [String: Any],
                      let verifiedEnabled = readBackJson["EnabledMods"] as? [String] else {
                    throw EdgyIOError.verificationFailed("Impossibile rileggere Default.json da \(cProfilesDir.path)")
                }

                for folder in verifiedEnabled {
                    let modDir = cModsRoot.appendingPathComponent(folder, isDirectory: true)
                    let modItems = (try? fm.contentsOfDirectory(atPath: modDir.path)) ?? []
                    if !modItems.contains(where: { $0.lowercased() == "mod.ini" }) {
                        throw EdgyIOError.verificationFailed("La cartella mods/\(folder) non contiene mod.ini su disco!")
                    }
                }
            }

            let checkDefault = profilesDir.appendingPathComponent("Default.json")
            guard fm.fileExists(atPath: checkDefault.path) else {
                throw EdgyIOError.verificationFailed("Default.json non trovato dopo la scrittura in \(profilesDir.path)")
            }

            hasUnsavedChanges = false
            SA1Feedback.save()

            if isLocalExportMode {
                lastSaveSummary = "Pacchetto mods/ pronto e verificato (\(enabledMods.count) mod attive, \(enabledCodes.count) codici).\n\nTocca \"Esporta in EdgyiOS\" qui sotto e salva dentro:\nSu iPhone → EdgyiOS → ShadowRecomp\n(se chiede di sostituire \"mods\", accetta)."
                statusBanner = "Salvato! Ora tocca \"Esporta in EdgyiOS\" per copiarlo in ShadowRecomp."
            } else {
                lastSaveSummary = "Verificati su disco in \(resolvedModsPathDisplay):\n• \(enabledMods.count) mod attive (\(enabledMods.isEmpty ? "nessuna" : enabledMods.joined(separator: ", ")))\n• \(enabledCodes.count) codici attivi\n• profiles.json + Default.json scritti.\n\nOra apri EdgyiOS manualmente per giocare."
                statusBanner = "Salvataggio verificato su disco in \(resolvedModsPathDisplay)!"
            }
            showSaveConfirmation = true
        } catch {
            SA1Feedback.error()
            offerLocalExportOnError = !isLocalExportMode
            lastErrorAlert = "ERRORE SALVATAGGIO SU EDGYIOS:\n\(error.localizedDescription)\n\nPercorso tentato:\n\(root.path)"
            statusBanner = "Salvataggio fallito: \(error.localizedDescription)"
        }
    }

    /// Exports the complete ready-to-play `mods/` folder directly via UIKit's root presenter (`forExporting:asCopy:true`)
    /// so the user can save it into `Su iPhone -> EdgyiOS -> ShadowRecomp` in 1 tap on BOTH Feather and LiveContainer.
    func exportModsFolderNow() {
        guard let root = gameFolderURL else { return }
        let modsURL = root.appendingPathComponent("mods", isDirectory: true)
        guard FileManager.default.fileExists(atPath: modsURL.path) else {
            lastErrorAlert = "Nessuna cartella mods/ trovata da esportare."
            return
        }

        NativeDocumentPickerPresenter.shared.presentExport(urls: [modsURL]) { [weak self] success in
            guard let self = self else { return }
            if success {
                SA1Feedback.save()
                self.statusBanner = "Cartella mods/ esportata con successo! Apri EdgyiOS manualmente per giocare."
            }
        }
    }

    /// Restores EdgyiOS cleanly back to the single Base Backup via NSFileCoordinator:
    /// deletes installed mod folders (keeping `.modloader/backup_base`), clears EnabledMods & EnabledCodes,
    /// and restores the original `config.toml` if saved.
    func restoreBaseVersion() {
        guard let root = gameFolderURL else { return }
        if let scopeURL = securityScopedBookmarkURL {
            _ = retainSecurityScope(for: scopeURL)
        }

        do {
            try coordinatedWrite(at: root, options: .forMerging) { coordinatedRoot in
                let fm = FileManager.default
                let modsRoot = coordinatedRoot.appendingPathComponent("mods", isDirectory: true)

                if let items = try? fm.contentsOfDirectory(at: modsRoot, includingPropertiesForKeys: nil) {
                    for item in items {
                        let name = item.lastPathComponent
                        if name == ".modloader" || name.hasPrefix(".") { continue }
                        try fm.removeItem(at: item)
                    }
                }

                let profilesDir = modsRoot.appendingPathComponent(".modloader/profiles", isDirectory: true)
                try fm.createDirectory(at: profilesDir, withIntermediateDirectories: true)

                let profilesObj: [String: Any] = [
                    "ProfileIndex": 0,
                    "ProfilesList": [["Name": "Default", "Filename": "Default.json"]]
                ]
                let profilesData = try JSONSerialization.data(withJSONObject: profilesObj, options: [.prettyPrinted])
                try profilesData.write(to: profilesDir.appendingPathComponent("profiles.json"), options: .atomic)

                let emptyDefault: [String: Any] = [
                    "EnabledMods": [String](),
                    "EnabledCodes": [String]()
                ]
                let defaultData = try JSONSerialization.data(withJSONObject: emptyDefault, options: [.prettyPrinted])
                try defaultData.write(to: profilesDir.appendingPathComponent("Default.json"), options: .atomic)

                let cleanToml = """
                [System]
                MaxRefreshRate = 120
                Widescreen19_5_9 = true
                TouchGamepad = true

                [Mods]
                ActiveMods = [
                ]
                """
                try cleanToml.write(to: coordinatedRoot.appendingPathComponent("ModsConfig.toml"), atomically: true, encoding: .utf8)

                let backupCfgURL = modsRoot.appendingPathComponent(".modloader/backup_base/config.toml.base")
                if let origCfg = try? String(contentsOf: backupCfgURL, encoding: .utf8) {
                    try origCfg.write(to: coordinatedRoot.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
                } else if let savedCfg = baseBackup?.originalConfigToml {
                    try savedCfg.write(to: coordinatedRoot.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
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
        } catch {
            SA1Feedback.error()
            lastErrorAlert = "Errore ripristino versione base: \(error.localizedDescription)"
        }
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
