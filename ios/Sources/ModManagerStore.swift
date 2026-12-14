import Foundation
import SwiftUI
import UIKit

struct DownloadPausedError: Error {
    let resumeData: Data?
}

/// Persistent iOS background URLSession downloader (`nsurlsessiond`) that keeps downloading
/// even when the iPhone screen locks or the user switches apps, supports pausing with `resumeData`
/// for multi-download queue switching, automatically resumes on transient connection drops,
/// runs at maximum non-discretionary priority, and reports smooth real-time speed (bytes/sec).
final class BackgroundModDownloader: NSObject, URLSessionDownloadDelegate {
    static let shared = BackgroundModDownloader()

    private let lock = NSLock()
    private var activeTaskId: Int?
    private var activeTask: URLSessionDownloadTask?
    private var wasCancelledByUser: Bool = false
    private var wasPausedByUser: Bool = false
    private var continuation: CheckedContinuation<URL, Error>?
    private var onProgress: ((Int64, Int64, Double) -> Void)?
    private var backgroundCompletionHandler: (() -> Void)?
    private var currentSourceURL: URL?
    private var retryCount: Int = 0

    private var lastReportedTime: CFAbsoluteTime = 0
    private var lastReportedPercent: Int = -1
    private var lastSpeedSampleTime: CFAbsoluteTime = 0
    private var lastSpeedSampleBytes: Int64 = -1
    private var smoothedSpeed: Double = 0
    private var lastLoggedProgressTime: CFAbsoluteTime = 0
    private var lastLoggedProgressPercent: Int = -1

    private lazy var backgroundSession: URLSession = {
        let bundleId = Bundle.main.bundleIdentifier ?? "com.hiperema.chaosloader.ios"
        let config = URLSessionConfiguration.background(withIdentifier: "\(bundleId).bgdownload.v1")
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.shouldUseExtendedBackgroundIdleMode = true
        config.waitsForConnectivity = true
        config.allowsCellularAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        config.networkServiceType = .responsiveData
        config.timeoutIntervalForRequest = 120
        config.timeoutIntervalForResource = 60 * 60
        config.httpMaximumConnectionsPerHost = 6
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private override init() {
        super.init()
    }

    func activeTaskDiagnosticSnapshot() -> String {
        lock.lock()
        let task = activeTask
        let taskId = activeTaskId
        let speed = smoothedSpeed
        let lastCbAge = lastReportedTime > 0 ? String(format: "%.1fs", CFAbsoluteTimeGetCurrent() - lastReportedTime) : "never"
        lock.unlock()

        guard let task = task else {
            return "task=none"
        }
        let stateLabel: String
        switch task.state {
        case .running: stateLabel = "running"
        case .suspended: stateLabel = "suspended"
        case .canceling: stateLabel = "canceling"
        case .completed: stateLabel = "completed"
        @unknown default: stateLabel = "unknown"
        }
        return "id=\(taskId ?? task.taskIdentifier) state=\(stateLabel) rx=\(task.countOfBytesReceived)/\(task.countOfBytesExpectedToReceive) cbAge=\(lastCbAge) spd=\(ModIniParser.formatSpeed(speed))"
    }

    func registerBackgroundCompletionHandler(_ handler: @escaping () -> Void) {
        lock.lock()
        backgroundCompletionHandler = handler
        lock.unlock()
        AppDiagnosticLogger.shared.log("URLSESSION", "registerBackgroundCompletionHandler stored")
        // Touch lazy backgroundSession so iOS reconnects delegate events immediately
        _ = backgroundSession
    }

    func download(
        from url: URL,
        resumeData: Data? = nil,
        onProgress: @escaping (Int64, Int64, Double) -> Void
    ) async throws -> URL {
        try await withCheckedThrowingContinuation { cont in
            let now = CFAbsoluteTimeGetCurrent()
            let task: URLSessionDownloadTask
            if let resumeData = resumeData, !resumeData.isEmpty {
                task = backgroundSession.downloadTask(withResumeData: resumeData)
            } else {
                var req = URLRequest(url: url)
                req.cachePolicy = .reloadIgnoringLocalCacheData
                req.timeoutInterval = 120
                req.setValue("ChaosLoaderiOS/1.0 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
                task = backgroundSession.downloadTask(with: req)
            }
            task.priority = URLSessionTask.highPriority

            lock.lock()
            self.continuation = cont
            self.onProgress = onProgress
            self.currentSourceURL = url
            self.retryCount = 0
            self.wasCancelledByUser = false
            self.wasPausedByUser = false
            self.activeTask = task
            self.activeTaskId = task.taskIdentifier
            self.lastReportedTime = 0
            self.lastReportedPercent = -1
            self.lastSpeedSampleTime = now
            self.lastSpeedSampleBytes = -1
            self.smoothedSpeed = 0
            self.lastLoggedProgressTime = 0
            self.lastLoggedProgressPercent = -1
            lock.unlock()

            AppDiagnosticLogger.shared.log(
                "URLSESSION",
                "start taskId=\(task.taskIdentifier) resumeData=\(resumeData?.count ?? 0)B host=\(url.host ?? "?") file=\(url.lastPathComponent)"
            )
            task.resume()
        }
    }

    func pauseActiveDownload() async -> Data? {
        lock.lock()
        wasPausedByUser = true
        let taskToPause = activeTask
        let oldTaskId = activeTaskId
        let cont = continuation
        activeTask = nil
        activeTaskId = nil
        continuation = nil
        onProgress = nil
        currentSourceURL = nil
        retryCount = 0
        lock.unlock()

        guard let taskToPause = taskToPause else {
            AppDiagnosticLogger.shared.log("URLSESSION", "pauseActiveDownload no active task")
            cont?.resume(throwing: DownloadPausedError(resumeData: nil))
            return nil
        }

        AppDiagnosticLogger.shared.log("URLSESSION", "pauseActiveDownload requesting resumeData taskId=\(oldTaskId ?? -1)")
        return await withCheckedContinuation { pauseCont in
            taskToPause.cancel { data in
                AppDiagnosticLogger.shared.log("URLSESSION", "pauseActiveDownload done taskId=\(oldTaskId ?? -1) resumeData=\(data?.count ?? 0)B")
                cont?.resume(throwing: DownloadPausedError(resumeData: data))
                pauseCont.resume(returning: data)
            }
        }
    }

    func cancelActiveDownload() {
        lock.lock()
        wasCancelledByUser = true
        wasPausedByUser = false
        let taskToCancel = activeTask
        let oldTaskId = activeTaskId
        let cont = continuation
        activeTask = nil
        activeTaskId = nil
        continuation = nil
        onProgress = nil
        currentSourceURL = nil
        retryCount = 0
        lock.unlock()

        AppDiagnosticLogger.shared.log("URLSESSION", "cancelActiveDownload taskId=\(oldTaskId ?? -1)")
        taskToCancel?.cancel()
        cont?.resume(throwing: CancellationError())
    }

    private func finish(taskId: Int, with result: Result<URL, Error>) {
        lock.lock()
        guard activeTaskId == taskId || activeTaskId == nil else {
            lock.unlock()
            return
        }
        let cont = continuation
        continuation = nil
        onProgress = nil
        activeTask = nil
        activeTaskId = nil
        currentSourceURL = nil
        retryCount = 0
        lock.unlock()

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
        let now = CFAbsoluteTimeGetCurrent()
        let pct = totalBytesExpectedToWrite > 0
            ? Int((Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) * 100.0).rounded())
            : -1

        var callback: ((Int64, Int64, Double) -> Void)?
        var speedToEmit: Double = 0
        var shouldEmit = false
        var shouldLogProgress = false

        lock.lock()
        if activeTaskId == downloadTask.taskIdentifier {
            if lastSpeedSampleBytes < 0 {
                lastSpeedSampleBytes = totalBytesWritten
                lastSpeedSampleTime = now
            } else {
                let dt = now - lastSpeedSampleTime
                if dt >= 0.25 {
                    let delta = max(0, totalBytesWritten - lastSpeedSampleBytes)
                    let instant = Double(delta) / dt
                    smoothedSpeed = smoothedSpeed <= 0 ? instant : (smoothedSpeed * 0.6 + instant * 0.4)
                    lastSpeedSampleTime = now
                    lastSpeedSampleBytes = totalBytesWritten
                }
            }

            if (pct != lastReportedPercent) || (now - lastReportedTime >= 0.2) || (totalBytesExpectedToWrite > 0 && totalBytesWritten >= totalBytesExpectedToWrite) {
                lastReportedTime = now
                lastReportedPercent = pct
                shouldEmit = true
                callback = onProgress
                speedToEmit = smoothedSpeed
            }

            let pctDelta = lastLoggedProgressPercent < 0 ? 100 : abs(pct - lastLoggedProgressPercent)
            if lastLoggedProgressTime == 0
                || (now - lastLoggedProgressTime >= 2.5)
                || pctDelta >= 5
                || (totalBytesExpectedToWrite > 0 && totalBytesWritten >= totalBytesExpectedToWrite) {
                lastLoggedProgressTime = now
                lastLoggedProgressPercent = pct
                shouldLogProgress = true
                speedToEmit = smoothedSpeed
            }
        }
        lock.unlock()

        if shouldLogProgress {
            AppDiagnosticLogger.shared.log(
                "URLSESSION",
                "didWriteData taskId=\(downloadTask.taskIdentifier) pct=\(pct)% rx=\(ModIniParser.formatBytes(totalBytesWritten))/\(ModIniParser.formatBytes(totalBytesExpectedToWrite)) spd=\(ModIniParser.formatSpeed(speedToEmit))"
            )
        }

        if shouldEmit, let cb = callback {
            cb(totalBytesWritten, totalBytesExpectedToWrite, speedToEmit)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let httpStatus = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? -1
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            AppDiagnosticLogger.shared.log("URLSESSION", "didFinishDownloadingTo HTTP error status=\(http.statusCode) taskId=\(downloadTask.taskIdentifier)")
            let err = NSError(
                domain: NSURLErrorDomain,
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"]
            )
            finish(taskId: downloadTask.taskIdentifier, with: .failure(err))
            return
        }

        let fm = FileManager.default
        let ext = downloadTask.response?.suggestedFilename.flatMap { URL(fileURLWithPath: $0).pathExtension } ?? ""
        let fileName = "SonicModDL_\(UUID().uuidString)\(ext.isEmpty ? "" : ".\(ext)")"
        let stableTemp = fm.temporaryDirectory.appendingPathComponent(fileName)
        do {
            if fm.fileExists(atPath: stableTemp.path) {
                try fm.removeItem(at: stableTemp)
            }
            try fm.moveItem(at: location, to: stableTemp)
            let size = (try? fm.attributesOfItem(atPath: stableTemp.path)[.size] as? Int64) ?? 0
            AppDiagnosticLogger.shared.log("URLSESSION", "didFinishDownloadingTo OK taskId=\(downloadTask.taskIdentifier) http=\(httpStatus) size=\(ModIniParser.formatBytes(size))")
            finish(taskId: downloadTask.taskIdentifier, with: .success(stableTemp))
        } catch {
            AppDiagnosticLogger.shared.log("URLSESSION", "didFinishDownloadingTo move failed: \(error.localizedDescription)")
            finish(taskId: downloadTask.taskIdentifier, with: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        let nsErr = error as NSError
        let hasResumeData = (nsErr.userInfo[NSURLSessionDownloadTaskResumeData] as? Data) != nil

        lock.lock()
        let pausedFlag = wasPausedByUser
        let cancelledFlag = wasCancelledByUser
        if wasPausedByUser {
            lock.unlock()
            AppDiagnosticLogger.shared.log("URLSESSION", "didCompleteWithError ignored (paused) taskId=\(task.taskIdentifier) code=\(nsErr.code)")
            return
        }
        if wasCancelledByUser || nsErr.code == NSURLErrorCancelled {
            lock.unlock()
            AppDiagnosticLogger.shared.log("URLSESSION", "didCompleteWithError cancelled taskId=\(task.taskIdentifier) code=\(nsErr.code) userCancelled=\(cancelledFlag)")
            finish(taskId: task.taskIdentifier, with: .failure(CancellationError()))
            return
        }
        // Attempt seamless resume from partial data if the connection dropped or app transitioned to background
        let isCurrent = (activeTaskId == task.taskIdentifier)
        let canRetry = isCurrent && retryCount < 3
        let srcURL = currentSourceURL
        if canRetry {
            if let resumeData = nsErr.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
                retryCount += 1
                let attempt = retryCount
                let resumed = session.downloadTask(withResumeData: resumeData)
                resumed.priority = URLSessionTask.highPriority
                activeTask = resumed
                activeTaskId = resumed.taskIdentifier
                lastSpeedSampleBytes = -1
                lastSpeedSampleTime = CFAbsoluteTimeGetCurrent()
                lock.unlock()
                AppDiagnosticLogger.shared.log("URLSESSION", "auto-retry #\(attempt) withResumeData=\(resumeData.count)B oldTask=\(task.taskIdentifier) newTask=\(resumed.taskIdentifier) err=\(nsErr.domain):\(nsErr.code)")
                resumed.resume()
                return
            } else if nsErr.code == NSURLErrorNetworkConnectionLost, let url = srcURL {
                retryCount += 1
                let attempt = retryCount
                var req = URLRequest(url: url)
                req.cachePolicy = .reloadIgnoringLocalCacheData
                req.timeoutInterval = 120
                req.setValue("ChaosLoaderiOS/1.0 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
                let restarted = session.downloadTask(with: req)
                restarted.priority = URLSessionTask.highPriority
                activeTask = restarted
                activeTaskId = restarted.taskIdentifier
                lastSpeedSampleBytes = 0
                lastSpeedSampleTime = CFAbsoluteTimeGetCurrent()
                smoothedSpeed = 0
                lock.unlock()
                AppDiagnosticLogger.shared.log("URLSESSION", "auto-retry #\(attempt) fresh restart oldTask=\(task.taskIdentifier) newTask=\(restarted.taskIdentifier) err=\(nsErr.domain):\(nsErr.code)")
                restarted.resume()
                return
            }
        }
        let currentRetryCount = retryCount
        lock.unlock()

        AppDiagnosticLogger.shared.log(
            "URLSESSION",
            "didCompleteWithError FAILED taskId=\(task.taskIdentifier) domain=\(nsErr.domain) code=\(nsErr.code) hasResume=\(hasResumeData) retries=\(currentRetryCount) paused=\(pausedFlag) msg=\(nsErr.localizedDescription)"
        )
        finish(taskId: task.taskIdentifier, with: .failure(error))
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        lock.lock()
        let handler = backgroundCompletionHandler
        backgroundCompletionHandler = nil
        lock.unlock()

        AppDiagnosticLogger.shared.log("URLSESSION", "urlSessionDidFinishEvents hasCompletionHandler=\(handler != nil)")
        if let handler = handler {
            DispatchQueue.main.async {
                handler()
            }
        }
    }
}

private enum EdgyIOError: Error, LocalizedError {
    case verificationFailed(String)

    var errorDescription: String? {
        switch self {
        case .verificationFailed(let msg): return "Verifica su disco fallita: \(msg)"
        }
    }
}

@MainActor
final class ModManagerStore: ObservableObject {
    static let edgyLogoURL = ManagedGameID.edgyios.logoURL
    static let kronosLogoURL = ManagedGameID.kronosios.logoURL

    static let supportedGames: [GamePortInfo] = [
        GamePortInfo(
            id: "edgyios",
            gameId: .edgyios,
            title: "EdgyiOS",
            subtitle: "Shadow The Hedgehog Recompiled · iOS",
            engine: "FoxWorkshop/ShadowRecomp · SA Mod Manager",
            isActive: true,
            gameBananaId: 26416,
            liveContainerPathHint: "EdgyiOS → ShadowRecomp (Feather & LiveContainer)"
        ),
        GamePortInfo(
            id: "kronosios",
            gameId: .kronosios,
            title: "KronosiOS",
            subtitle: "Sonic '06 Recompiled (MarathonRecomp) · iOS",
            engine: "sonicnext-dev/MarathonRecomp · Mod Loader",
            isActive: true,
            gameBananaId: 23176,
            liveContainerPathHint: "KronosiOS → MarathonRecomp (Feather & LiveContainer)"
        )
    ]

    // Direct 2-step flow: Game Select (EdgyiOS / KronosiOS) -> Mod Manager / GameBanana Catalog
    @Published var activeGame: ManagedGameID = .edgyios
    @Published var flowStep: AppFlowStep = .gameSelect
    @Published var gameFolderURL: URL?
    @Published var mods: [InstalledModRecord] = []

    // Real engine codes from ShadowRecomp / MarathonRecomp config_def.h (localized by iPhone region)
    @Published var codes: [ShadowCodeRecord] = L10n.defaultCodes(for: .edgyios)

    // GameBanana Catalog & Real-Time Download/Extraction Progress (per active game)
    @Published var catalogMods: [GBModSummary] = []
    var catalogGameIds: [Int] { activeGame.catalogGameIds }
    var catalogGameId: Int { activeGame.primaryGameBananaId }
    @Published var catalogSort: String = "Generic_MostDownloaded"
    @Published var catalogPage: Int = 1
    @Published var catalogTotalCount: Int = 0
    @Published var catalogIsComplete: Bool = true
    @Published var isLoadingCatalog: Bool = false
    @Published var downloadQueue: [DownloadQueueItem] = []

    @Published var pendingDeletedFolders: Set<String> = []
    private var pendingConfigChanges: [String: [String: [String: String]]] = [:]

    @Published var hasUnsavedChanges: Bool = false
    @Published var showSaveConfirmation: Bool = false
    @Published var lastSaveSummary: String = ""
    @Published var lastErrorAlert: String?

    private var activeBackgroundTaskId: UIBackgroundTaskIdentifier = .invalid
    private var activeDownloadItemId: UUID?
    private var resumeDataById: [UUID: Data] = [:]
    private var pausedItemIds: Set<UUID> = []
    private var cancelledItemIds: Set<UUID> = []

    init() {
        connectLocalExportWorkspace(for: .edgyios, navigateToHub: false)
    }

    func refreshLocalizedCodes() {
        let enabledMap = Dictionary(uniqueKeysWithValues: codes.map { ($0.id, $0.enabled) })
        codes = L10n.defaultCodes(for: activeGame).map { item in
            var copy = item
            copy.enabled = enabledMap[item.id] ?? false
            return copy
        }
    }

    var aggregateDownloadSummary: DownloadAggregateSummary? {
        DownloadQueueAggregator.summarize(downloadQueue)
    }

    var isDownloadingOrExtracting: Bool {
        downloadQueue.contains { $0.isActiveTransfer }
    }

    func queueItem(forModId modId: Int) -> DownloadQueueItem? {
        downloadQueue.first(where: { $0.targetGame == activeGame && $0.summary.id == modId && !$0.isFinished })
            ?? downloadQueue.first(where: { $0.targetGame == activeGame && $0.summary.id == modId })
    }

    func handleScenePhase(_ phase: ScenePhase) {
        let label = phase == .active ? "active" : (phase == .background ? "background" : "inactive")
        AppDiagnosticLogger.shared.log(
            "LIFECYCLE",
            "scenePhase -> \(label) isDownloading=\(isDownloadingOrExtracting) queueCount=\(downloadQueue.count)"
        )
        switch phase {
        case .active:
            BackgroundDownloadKeepAlive.shared.deactivate()
            syncLiveActivity(force: false)
        case .background:
            if isDownloadingOrExtracting && DownloadLiveActivityManager.shared.isLiveActivitySupported {
                BackgroundDownloadKeepAlive.shared.activate()
            }
            DownloadLiveActivityManager.shared.sync(queue: downloadQueue, force: false, isSceneTransition: true)
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    private func syncLiveActivity(force: Bool = false) {
        DownloadLiveActivityManager.shared.sync(queue: downloadQueue, force: force)
    }

    func enqueueGameBananaMod(summary: GBModSummary, file: GBModFile, targetGame: ManagedGameID? = nil) {
        let destinationGame = targetGame ?? activeGame
        if let existing = downloadQueue.first(where: { $0.targetGame == destinationGame && $0.summary.id == summary.id && $0.file.id == file.id && !$0.isFinished }) {
            AppDiagnosticLogger.shared.log("QUEUE", "enqueue duplicate game=\(destinationGame.rawValue) mod=\(summary.name) status=\(existing.status.rawValue)")
            if existing.status == .paused {
                resumeOrStartDownload(id: existing.id)
            }
            return
        }

        // Remove any previous finished/failed entry for the exact same game+mod+file before re-queueing
        downloadQueue.removeAll { $0.targetGame == destinationGame && $0.summary.id == summary.id && $0.file.id == file.id && $0.isFinished }

        let newItem = DownloadQueueItem(
            id: UUID(),
            targetGame: destinationGame,
            summary: summary,
            file: file,
            status: .queued,
            phase: L10n.phaseQueued,
            progress: 0.0,
            downloadedBytes: 0,
            totalBytes: Int64(file.filesize),
            bytesPerSecond: 0,
            errorMessage: nil
        )
        downloadQueue.append(newItem)
        AppDiagnosticLogger.shared.log("QUEUE", "enqueue game=\(destinationGame.rawValue) mod=\(summary.name) file=\(file.filename) size=\(ModIniParser.formatBytes(Int64(file.filesize))) queueCount=\(downloadQueue.count)")
        SA1Feedback.move()
        let wasIdle = activeDownloadItemId == nil
        pumpDownloadQueue()
        if !wasIdle {
            // Only sync when queueing behind an already-running download (if idle, pumpDownloadQueue already requested the Live Activity directly in .downloading state)
            syncLiveActivity(force: true)
        }
    }

    func pauseDownload(id: UUID) {
        guard let idx = downloadQueue.firstIndex(where: { $0.id == id }) else { return }
        let currentStatus = downloadQueue[idx].status
        AppDiagnosticLogger.shared.log("QUEUE", "pauseDownload mod=\(downloadQueue[idx].summary.name) status=\(currentStatus.rawValue) isActive=\(activeDownloadItemId == id)")

        if activeDownloadItemId == id && currentStatus == .downloading {
            pausedItemIds.insert(id)
            downloadQueue[idx].status = .paused
            downloadQueue[idx].phase = L10n.phasePaused
            downloadQueue[idx].bytesPerSecond = 0
            SA1Feedback.move()
            syncLiveActivity(force: true)

            Task { [weak self] in
                let data = await BackgroundModDownloader.shared.pauseActiveDownload()
                guard let self = self else { return }
                if let data = data, !data.isEmpty {
                    self.resumeDataById[id] = data
                }
                if self.activeDownloadItemId == id {
                    self.activeDownloadItemId = nil
                }
                self.syncLiveActivity(force: true)
                self.pumpDownloadQueue()
            }
        } else if currentStatus == .queued {
            pausedItemIds.insert(id)
            downloadQueue[idx].status = .paused
            downloadQueue[idx].phase = L10n.phasePaused
            downloadQueue[idx].bytesPerSecond = 0
            SA1Feedback.move()
            syncLiveActivity(force: true)
        }
    }

    func resumeOrStartDownload(id: UUID) {
        guard let idx = downloadQueue.firstIndex(where: { $0.id == id }) else { return }
        let status = downloadQueue[idx].status
        guard status == .paused || status == .queued || status == .failed else { return }
        AppDiagnosticLogger.shared.log("QUEUE", "resumeOrStartDownload mod=\(downloadQueue[idx].summary.name) prevStatus=\(status.rawValue)")

        pausedItemIds.remove(id)
        var targetItem = downloadQueue.remove(at: idx)
        targetItem.status = .queued
        targetItem.phase = L10n.phaseQueued
        targetItem.errorMessage = nil
        if status == .failed {
            targetItem.progress = 0.0
            targetItem.downloadedBytes = 0
            resumeDataById.removeValue(forKey: id)
        }
        downloadQueue.insert(targetItem, at: 0)
        SA1Feedback.confirm()

        if let currentActiveId = activeDownloadItemId, currentActiveId != id,
           let activeIdx = downloadQueue.firstIndex(where: { $0.id == currentActiveId }),
           downloadQueue[activeIdx].status == .downloading {
            pausedItemIds.insert(currentActiveId)
            downloadQueue[activeIdx].status = .paused
            downloadQueue[activeIdx].phase = L10n.phasePaused
            downloadQueue[activeIdx].bytesPerSecond = 0
            syncLiveActivity(force: true)

            Task { [weak self] in
                let data = await BackgroundModDownloader.shared.pauseActiveDownload()
                guard let self = self else { return }
                if let data = data, !data.isEmpty {
                    self.resumeDataById[currentActiveId] = data
                }
                if self.activeDownloadItemId == currentActiveId {
                    self.activeDownloadItemId = nil
                }
                self.syncLiveActivity(force: true)
                self.pumpDownloadQueue()
            }
        } else {
            syncLiveActivity(force: true)
            pumpDownloadQueue()
        }
    }

    func removeDownload(id: UUID) {
        let modName = downloadQueue.first(where: { $0.id == id })?.summary.name ?? "unknown"
        AppDiagnosticLogger.shared.log("QUEUE", "removeDownload mod=\(modName) isActive=\(activeDownloadItemId == id)")
        cancelledItemIds.insert(id)
        pausedItemIds.remove(id)
        resumeDataById.removeValue(forKey: id)
        downloadQueue.removeAll { $0.id == id }
        SA1Feedback.move()

        if activeDownloadItemId == id {
            activeDownloadItemId = nil
            BackgroundModDownloader.shared.cancelActiveDownload()
            pumpDownloadQueue()
        }
        syncLiveActivity(force: true)
    }

    func clearFinishedDownloads() {
        downloadQueue.removeAll { $0.isFinished }
        SA1Feedback.move()
        syncLiveActivity(force: true)
    }

    func cancelActiveDownload() {
        if let activeId = activeDownloadItemId {
            removeDownload(id: activeId)
            return
        }
        cancelAllDownloads()
    }

    func cancelAllDownloads() {
        AppDiagnosticLogger.shared.log("QUEUE", "cancelAllDownloads count=\(downloadQueue.count)")
        for item in downloadQueue {
            cancelledItemIds.insert(item.id)
        }
        pausedItemIds.removeAll()
        resumeDataById.removeAll()
        activeDownloadItemId = nil
        downloadQueue.removeAll()
        BackgroundModDownloader.shared.cancelActiveDownload()
        DownloadLiveActivityManager.shared.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
        endInstallBackgroundTask()
        SA1Feedback.move()
    }

    private func beginInstallBackgroundTask() {
        endInstallBackgroundTask()
        activeBackgroundTaskId = UIApplication.shared.beginBackgroundTask(withName: "SonicModInstall") { [weak self] in
            Task { @MainActor [weak self] in
                AppDiagnosticLogger.shared.log(
                    "LIFECYCLE",
                    "UIBackgroundTask EXPIRED (SonicModInstall) keepAlive=\(BackgroundDownloadKeepAlive.shared.isActive) silentPlaying=\(BackgroundDownloadKeepAlive.shared.isSilentPlayerPlaying)"
                )
                self?.endInstallBackgroundTask()
            }
        }
        AppDiagnosticLogger.shared.log("LIFECYCLE", "beginBackgroundTask id=\(activeBackgroundTaskId.rawValue)")
    }

    private func endInstallBackgroundTask() {
        if activeBackgroundTaskId != .invalid {
            let oldId = activeBackgroundTaskId.rawValue
            UIApplication.shared.endBackgroundTask(activeBackgroundTaskId)
            activeBackgroundTaskId = .invalid
            AppDiagnosticLogger.shared.log("LIFECYCLE", "endBackgroundTask id=\(oldId)")
        }
    }

    private func pumpDownloadQueue() {
        guard activeDownloadItemId == nil else { return }
        guard let nextItem = downloadQueue.first(where: { $0.status == .queued }) else {
            AppDiagnosticLogger.shared.log("QUEUE", "pumpDownloadQueue idle (no queued items)")
            UIApplication.shared.isIdleTimerDisabled = false
            endInstallBackgroundTask()
            syncLiveActivity(force: true)
            return
        }

        AppDiagnosticLogger.shared.log("QUEUE", "pumpDownloadQueue starting mod=\(nextItem.summary.name)")
        activeDownloadItemId = nextItem.id
        Task { [weak self] in
            await self?.runDownloadItem(id: nextItem.id)
        }
    }

    func workspaceURL(for game: ManagedGameID) -> URL? {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        return docs.appendingPathComponent(game.workspaceSubpath, isDirectory: true)
    }

    /// Automatically activates the persistent local workspace inside ChaosLoaderiOS
    /// (`Documents/EdgyiOS_Workspace/ShadowRecomp` or `Documents/KronosiOS_Workspace/MarathonRecomp`)
    /// which works reliably on both Feather and LiveContainer without folder-picker issues.
    func connectLocalExportWorkspace(for game: ManagedGameID? = nil, navigateToHub: Bool = true) {
        let targetGame = game ?? activeGame
        let fm = FileManager.default
        guard let workspace = workspaceURL(for: targetGame) else { return }
        do {
            try fm.createDirectory(at: workspace.appendingPathComponent("mods", isDirectory: true), withIntermediateDirectories: true)
            activeGame = targetGame
            gameFolderURL = workspace
            scanGameFolder()
            if navigateToHub {
                SA1Feedback.confirm()
                flowStep = .installedMods
            }
        } catch {
            if navigateToHub {
                SA1Feedback.error()
                lastErrorAlert = "Impossibile preparare l'area persistente locale: \(error.localizedDescription)"
            }
        }
    }

    func selectGame(_ game: ManagedGameID) {
        let didSwitch = (activeGame != game)
        if didSwitch {
            activeGame = game
            catalogMods = []
            catalogPage = 1
            catalogTotalCount = 0
            catalogIsComplete = true
            mods = []
            codes = L10n.defaultCodes(for: game)
            pendingDeletedFolders.removeAll()
            pendingConfigChanges.removeAll()
            hasUnsavedChanges = false
            connectLocalExportWorkspace(for: game, navigateToHub: true)
        } else if gameFolderURL == nil {
            connectLocalExportWorkspace(for: game, navigateToHub: true)
        } else {
            SA1Feedback.confirm()
            flowStep = .installedMods
        }
    }

    func enterEdgyiOSHub() {
        selectGame(.edgyios)
    }

    func scanGameFolder(preserveUnsavedEdits: Bool = false) {
        guard let root = gameFolderURL else { return }
        let fm = FileManager.default
        let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
        if !fm.fileExists(atPath: modsRoot.path) {
            try? fm.createDirectory(at: modsRoot, withIntermediateDirectories: true)
        }

        let previousEnabledByFolder = Dictionary(uniqueKeysWithValues: mods.map { ($0.folderName, $0.enabled) })
        let previousOrderByFolder = Dictionary(uniqueKeysWithValues: mods.enumerated().map { ($1.folderName, $0) })

        if !preserveUnsavedEdits {
            pendingDeletedFolders.removeAll()
            pendingConfigChanges.removeAll()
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
        if !preserveUnsavedEdits {
            codes = codes.map { c in
                var copy = c
                copy.enabled = enabledCodeSet.contains(c.id)
                return copy
            }
        }

        var scanned: [InstalledModRecord] = []
        if let items = try? fm.contentsOfDirectory(at: modsRoot, includingPropertiesForKeys: [.isDirectoryKey]) {
            for folder in items {
                let folderName = folder.lastPathComponent
                if folderName == ".modloader" || folderName.hasPrefix(".") { continue }
                if preserveUnsavedEdits && pendingDeletedFolders.contains(folderName) { continue }
                guard let vals = try? folder.resourceValues(forKeys: [.isDirectoryKey]), vals.isDirectory == true else { continue }

                let subItems = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
                let lowerItems = Set(subItems.map { $0.lowercased() })
                let iniName = subItems.first(where: { $0.lowercased() == "mod.ini" })
                let hasModIni = iniName != nil
                let rawIni = iniName.flatMap { try? String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8) } ?? ""
                let parsed = ModIniParser.parse(rawIni, fallbackFolder: folderName)

                let allFiles = ModArchiveInstaller.collectRelativeFiles(in: folder)
                let hasDllFile = allFiles.contains { $0.relativePath.lowercased().hasSuffix(".dll") } || (parsed.dllFile != nil)
                let hasMarathonAssets = allFiles.contains { file in
                    let rel = file.relativePath.lowercased()
                    return rel.hasPrefix("xenon/") || rel.hasPrefix("disk/") || rel.hasPrefix("work/")
                        || rel.hasSuffix(".arc") || rel.hasSuffix(".xma") || rel.hasSuffix(".wmv")
                }
                let hasAssets =
                    (parsed.modId != nil)
                    || lowerItems.contains("game")
                    || lowerItems.contains("xenon")
                    || lowerItems.contains("disk")
                    || lowerItems.contains("work")
                    || lowerItems.contains("replace.ini")
                    || lowerItems.contains("colors.ini")
                    || lowerItems.contains("config.ini")
                    || hasMarathonAssets
                    || rawIni.lowercased().contains("includedir")
                let hasSchema = ModConfigSchemaIO.hasConfigSchema(in: folder)

                let defaultEnabled = enabledOrder.isEmpty ? true : enabledSet.contains(folderName)
                let resolvedEnabled = preserveUnsavedEdits
                    ? (previousEnabledByFolder[folderName] ?? true)
                    : defaultEnabled

                scanned.append(
                    InstalledModRecord(
                        folderName: folderName,
                        name: parsed.name,
                        author: parsed.author,
                        version: parsed.version,
                        descriptionText: parsed.descriptionText.isEmpty ? L10n.modReadyDefaultDesc(for: activeGame) : parsed.descriptionText,
                        category: parsed.category,
                        modId: parsed.modId,
                        enabled: resolvedEnabled,
                        hasDllWarning: hasDllFile,
                        hasPlayableAssets: hasAssets,
                        fileCount: allFiles.count,
                        hasModIni: hasModIni,
                        hasConfigSchema: hasSchema,
                        gameBananaId: parsed.gameBananaId
                    )
                )
            }
        }

        let priorityMap = preserveUnsavedEdits
            ? previousOrderByFolder
            : Dictionary(uniqueKeysWithValues: enabledOrder.enumerated().map { ($1, $0) })
        mods = scanned.sorted { a, b in
            let ia = priorityMap[a.folderName] ?? Int.max
            let ib = priorityMap[b.folderName] ?? Int.max
            if ia != ib { return ia < ib }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }

        if !preserveUnsavedEdits {
            hasUnsavedChanges = false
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

    /// Stages mod removal in memory only — files on disk are NOT deleted until the user taps SALVA.
    func removeMod(_ folderName: String) {
        pendingDeletedFolders.insert(folderName)
        pendingConfigChanges.removeValue(forKey: folderName)
        mods.removeAll { $0.folderName == folderName }
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    /// Discards all unsaved edits (including staged deletions and staged mod configurations) by reloading from disk.
    func discardUnsavedChanges() {
        pendingDeletedFolders.removeAll()
        pendingConfigChanges.removeAll()
        scanGameFolder(preserveUnsavedEdits: false)
        SA1Feedback.move()
    }

    func loadModConfigSchema(for folderName: String) -> ModConfigSchema? {
        guard let root = gameFolderURL else { return nil }
        let folder = root.appendingPathComponent("mods", isDirectory: true).appendingPathComponent(folderName, isDirectory: true)
        guard let schemaURL = ModConfigSchemaIO.schemaFileURL(in: folder) else { return nil }
        return ModConfigSchemaIO.parseSchema(at: schemaURL)
    }

    func loadModConfigValues(for folderName: String, schema: ModConfigSchema) -> [String: [String: String]] {
        guard let root = gameFolderURL else { return schema.defaultValuesMap() }
        let folder = root.appendingPathComponent("mods", isDirectory: true).appendingPathComponent(folderName, isDirectory: true)
        return ModConfigSchemaIO.loadCurrentValues(
            modFolder: folder,
            schema: schema,
            pendingOverrides: pendingConfigChanges[folderName]
        )
    }

    /// Stages mod config changes in memory — committed to config.ini & mod.ini when the user taps SALVA.
    func stageModConfig(folderName: String, values: [String: [String: String]]) {
        pendingConfigChanges[folderName] = values
        hasUnsavedChanges = true
        SA1Feedback.confirm()
    }

    func toggleCode(_ codeId: String) {
        guard let idx = codes.firstIndex(where: { $0.id == codeId }) else { return }
        codes[idx].enabled.toggle()
        hasUnsavedChanges = true
        SA1Feedback.move()
    }

    func importLocalModURLs(_ urls: [URL]) {
        if gameFolderURL == nil {
            connectLocalExportWorkspace(navigateToHub: false)
        }
        guard let root = gameFolderURL else { return }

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
                    try fm.createDirectory(at: modsDir, withIntermediateDirectories: true)
                    let dst = modsDir.appendingPathComponent(folderName, isDirectory: true)
                    if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
                    try fm.createDirectory(at: dst, withIntermediateDirectories: true)
                    for item in filesToCopy {
                        let targetFile = dst.appendingPathComponent(item.relativePath)
                        try fm.createDirectory(at: targetFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                        let bytes = try Data(contentsOf: item.sourceURL, options: .mappedIfSafe)
                        try bytes.write(to: targetFile, options: .atomic)
                    }
                    try ensureModIniExists(in: dst, fallbackName: srcURL.lastPathComponent, author: "Locale", category: "Mod", gameBananaId: nil, targetGame: activeGame)
                    pendingDeletedFolders.remove(folderName)
                } else {
                    let baseName = srcURL.deletingPathExtension().lastPathComponent
                    let result = try ModArchiveInstaller.extractAndInstall(
                        archiveURL: srcURL,
                        intoModsRoot: modsDir,
                        preferredFolderName: baseName,
                        onProgress: { _ in }
                    )
                    let dst = modsDir.appendingPathComponent(result.folderName, isDirectory: true)
                    try ensureModIniExists(in: dst, fallbackName: baseName, author: "Locale", category: "Mod", gameBananaId: nil, targetGame: activeGame)
                    pendingDeletedFolders.remove(result.folderName)
                }
            }

            scanGameFolder(preserveUnsavedEdits: true)
            hasUnsavedChanges = true
            SA1Feedback.confirm()
        } catch {
            SA1Feedback.error()
            lastErrorAlert = "Errore importazione mod: \(error.localizedDescription)"
        }
    }

    func fetchGameBananaCatalog(search: String = "", page: Int = 1, append: Bool = false) async {
        let requestedGame = activeGame
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }

        let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines)

        if let directId = extractDirectGameBananaId(from: trimmed) {
            let directURLStr = "https://gamebanana.com/apiv11/Mod/\(directId)/ProfilePage"
            if let directURL = URL(string: directURLStr) {
                do {
                    var req = URLRequest(url: directURL)
                    req.setValue("ChaosLoaderiOS/1.0 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
                    let (data, _) = try await URLSession.shared.data(for: req)
                    guard requestedGame == activeGame else { return }
                    if let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let name = raw["_sName"] as? String {
                        let submitter = (raw["_aSubmitter"] as? [String: Any])?["_sName"] as? String ?? "Community"
                        let category = (raw["_aCategory"] as? [String: Any])?["_sName"] as? String ?? "Mod"
                        let likes = (raw["_nLikeCount"] as? Int) ?? 0
                        let profileUrl = (raw["_sProfileUrl"] as? String) ?? "https://gamebanana.com/mods/\(directId)"
                        let thumb = Self.extractPreviewImages(from: raw).first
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

        // Page 1 or search queries all catalog IDs for the active game (e.g. [23176, 6836] for KronosiOS);
        // subsequent pages paginate the deepest catalog seamlessly.
        let targetIds: [Int] = (append && page > 1 && requestedGame.catalogGameIds.count > 1)
            ? [requestedGame.catalogGameIds.last!]
            : requestedGame.catalogGameIds

        var mergedParsed: [GBModSummary] = []
        var seenIds = Set<Int>()
        var combinedTotal = 0
        var allComplete = true
        var firstError: Error?

        for gameId in targetIds {
            let urlString: String
            if trimmed.count >= 2, let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                urlString = "https://gamebanana.com/apiv11/Util/Search/Results?_sSearchString=\(encoded)&_idGameRow=\(gameId)&_nPage=\(page)&_nPerpage=50&_sModelName=Mod"
            } else {
                urlString = "https://gamebanana.com/apiv11/Mod/Index?_nPage=\(page)&_nPerpage=50&_sSort=\(catalogSort)&_aFilters%5BGeneric_Game%5D=\(gameId)"
            }

            guard let url = URL(string: urlString) else { continue }
            do {
                var request = URLRequest(url: url)
                request.setValue("ChaosLoaderiOS/1.0 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
                let (data, _) = try await URLSession.shared.data(for: request)
                guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let records = json["_aRecords"] as? [[String: Any]] else {
                    continue
                }

                for rec in records {
                    let model = (rec["_sModelName"] as? String) ?? "Mod"
                    guard model == "Mod" || model == "Sound" else { continue }
                    guard let id = rec["_idRow"] as? Int, let name = rec["_sName"] as? String else { continue }
                    guard !seenIds.contains(id) else { continue }
                    seenIds.insert(id)

                    let submitter = (rec["_aSubmitter"] as? [String: Any])?["_sName"] as? String ?? "Community"
                    let category = (rec["_aRootCategory"] as? [String: Any])?["_sName"] as? String ?? "Mod"
                    let likes = (rec["_nLikeCount"] as? Int) ?? 0
                    let profileUrl = (rec["_sProfileUrl"] as? String) ?? "https://gamebanana.com/mods/\(id)"
                    let thumb = Self.extractPreviewImages(from: rec).first

                    mergedParsed.append(
                        GBModSummary(
                            id: id,
                            modelName: model,
                            name: name,
                            author: submitter,
                            category: category,
                            likes: likes,
                            thumbnailUrl: thumb,
                            profileUrl: profileUrl
                        )
                    )
                }

                if let meta = json["_aMetadata"] as? [String: Any] {
                    combinedTotal += (meta["_nRecordCount"] as? Int) ?? records.count
                    if ((meta["_bIsComplete"] as? Bool) ?? true) == false {
                        allComplete = false
                    }
                } else {
                    combinedTotal += records.count
                }
            } catch {
                if firstError == nil { firstError = error }
            }
        }

        guard requestedGame == activeGame else { return }

        if mergedParsed.isEmpty, let err = firstError, !append {
            lastErrorAlert = "Errore connessione GameBanana: \(err.localizedDescription)"
            return
        }

        if append {
            let existingIds = Set(catalogMods.map(\.id))
            catalogMods.append(contentsOf: mergedParsed.filter { !existingIds.contains($0.id) })
        } else {
            catalogMods = mergedParsed
        }
        catalogPage = page
        catalogTotalCount = max(combinedTotal, catalogMods.count)
        catalogIsComplete = allComplete
    }

    private static func extractPreviewImages(from raw: [String: Any]) -> [String] {
        guard let media = raw["_aPreviewMedia"] as? [String: Any],
              let images = media["_aImages"] as? [[String: Any]] else {
            return []
        }
        var urls: [String] = []
        var seen = Set<String>()
        for img in images {
            guard let base = img["_sBaseUrl"] as? String, !base.isEmpty else { continue }
            guard let file = (img["_sFile530"] as? String)
                    ?? (img["_sFile"] as? String)
                    ?? (img["_sFile220"] as? String),
                  !file.isEmpty else { continue }
            let full = "\(base)/\(file)"
            if !seen.contains(full) {
                seen.insert(full)
                urls.append(full)
            }
        }
        return urls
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
        let fallbackImages = summary.thumbnailUrl.map { [$0] } ?? []
        let endpoint = "https://gamebanana.com/apiv11/\(summary.modelName)/\(summary.id)/ProfilePage"
        guard let url = URL(string: endpoint) else {
            return GBModDetail(summary: summary, descriptionText: L10n.detailsUnavailable, screenshots: fallbackImages, files: [])
        }
        do {
            var req = URLRequest(url: url)
            req.setValue("ChaosLoaderiOS/1.0 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return GBModDetail(summary: summary, descriptionText: L10n.detailsUnavailable, screenshots: fallbackImages, files: [])
            }
            let rawText = (raw["_sText"] as? String) ?? (raw["_sDescription"] as? String) ?? ""
            let cleanDesc = rawText
                .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
                .replacingOccurrences(of: "</p>", with: "\n\n", options: .caseInsensitive)
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#039;", with: "'")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let parsedScreenshots = Self.extractPreviewImages(from: raw)
            let screenshots = parsedScreenshots.isEmpty ? fallbackImages : parsedScreenshots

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
                    isRar: low.hasSuffix(".rar"),
                    mayContainDll: low.contains("dll")
                )
            }
            return GBModDetail(
                summary: summary,
                descriptionText: cleanDesc.isEmpty ? L10n.modReadyDefaultDesc(for: activeGame) : cleanDesc,
                screenshots: screenshots,
                files: files
            )
        } catch {
            return GBModDetail(
                summary: summary,
                descriptionText: L10n.gameBananaFetchError,
                screenshots: fallbackImages,
                files: []
            )
        }
    }

    /// Enqueues a GameBanana mod archive into the multi-download queue (starts immediately if idle,
    /// or waits in queue with pause/resume/switch/remove controls and aggregate Dynamic Island progress).
    func downloadAndInstallGameBananaMod(summary: GBModSummary, file: GBModFile) async {
        enqueueGameBananaMod(summary: summary, file: file)
    }

    private func runDownloadItem(id: UUID) async {
        guard let startIdx = downloadQueue.firstIndex(where: { $0.id == id }) else {
            if activeDownloadItemId == id { activeDownloadItemId = nil }
            pumpDownloadQueue()
            return
        }

        let targetGame = downloadQueue[startIdx].targetGame
        let summary = downloadQueue[startIdx].summary
        let file = downloadQueue[startIdx].file

        guard let root = workspaceURL(for: targetGame) else {
            if activeDownloadItemId == id { activeDownloadItemId = nil }
            pumpDownloadQueue()
            return
        }
        try? FileManager.default.createDirectory(at: root.appendingPathComponent("mods", isDirectory: true), withIntermediateDirectories: true)

        guard let dlURL = URL(string: file.downloadUrl) else {
            downloadQueue[startIdx].status = .failed
            downloadQueue[startIdx].phase = L10n.errorTitle
            downloadQueue[startIdx].errorMessage = L10n.oneClickInvalidLink
            if activeDownloadItemId == id { activeDownloadItemId = nil }
            syncLiveActivity(force: true)
            pumpDownloadQueue()
            return
        }

        let expectedTotal = Int64(file.filesize)
        let extractPhaseLabel = file.isRar
            ? L10n.phaseExtractingRar
            : (file.isSevenZip ? L10n.phaseExtracting7z : L10n.phaseExtractingZip)

        cancelledItemIds.remove(id)
        pausedItemIds.remove(id)
        UIApplication.shared.isIdleTimerDisabled = true
        beginInstallBackgroundTask()

        downloadQueue[startIdx].status = .downloading
        downloadQueue[startIdx].phase = L10n.phaseDownloading
        downloadQueue[startIdx].errorMessage = nil
        syncLiveActivity(force: true)

        let existingResumeData = resumeDataById.removeValue(forKey: id)

        do {
            let downloadedFileURL = try await BackgroundModDownloader.shared.download(
                from: dlURL,
                resumeData: existingResumeData
            ) { [weak self] written, expected, speed in
                let total = expected > 0 ? expected : expectedTotal
                // Map network transfer to 0%..92% so extraction (92%..99%) never jumps backward
                let frac = total > 0 ? min(0.92, (Double(written) / Double(total)) * 0.92) : 0.15
                Task { @MainActor [weak self] in
                    guard let self = self,
                          !self.cancelledItemIds.contains(id),
                          !self.pausedItemIds.contains(id),
                          let idx = self.downloadQueue.firstIndex(where: { $0.id == id }) else { return }
                    self.downloadQueue[idx].status = .downloading
                    self.downloadQueue[idx].phase = L10n.phaseDownloading
                    self.downloadQueue[idx].progress = max(self.downloadQueue[idx].progress, frac)
                    self.downloadQueue[idx].downloadedBytes = written
                    self.downloadQueue[idx].totalBytes = max(total, written)
                    self.downloadQueue[idx].bytesPerSecond = speed
                    self.syncLiveActivity(force: false)
                }
            }
            defer { try? FileManager.default.removeItem(at: downloadedFileURL) }

            if cancelledItemIds.contains(id) || Task.isCancelled {
                throw CancellationError()
            }
            if pausedItemIds.contains(id) {
                throw DownloadPausedError(resumeData: nil)
            }

            if let idx = downloadQueue.firstIndex(where: { $0.id == id }) {
                downloadQueue[idx].status = .extracting
                downloadQueue[idx].phase = extractPhaseLabel
                downloadQueue[idx].progress = max(downloadQueue[idx].progress, 0.92)
                downloadQueue[idx].bytesPerSecond = 0
                syncLiveActivity(force: true)
            }
            AppDiagnosticLogger.shared.log("QUEUE", "extracting start mod=\(summary.name) file=\(file.filename)")

            let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
            let preferredFolder = ModIniParser.sanitizeFolderName(summary.name)

            let archiveResult: InstalledArchiveResult = try await Task.detached(priority: .userInitiated) {
                return try ModArchiveInstaller.extractAndInstall(
                    archiveURL: downloadedFileURL,
                    intoModsRoot: modsRoot,
                    preferredFolderName: preferredFolder
                ) { extractFrac in
                    Task { @MainActor [weak self] in
                        guard let self = self,
                              !self.cancelledItemIds.contains(id),
                              let idx = self.downloadQueue.firstIndex(where: { $0.id == id }) else { return }
                        // Map extraction to 92%..99% monotonically so Dynamic Island never moves backward
                        let mapped = 0.92 + (0.07 * max(0.0, min(1.0, extractFrac)))
                        let current = self.downloadQueue[idx].progress
                        guard mapped - current >= 0.005 || extractFrac >= 1.0 else { return }
                        self.downloadQueue[idx].status = .extracting
                        self.downloadQueue[idx].phase = extractPhaseLabel
                        self.downloadQueue[idx].progress = max(current, mapped)
                        self.downloadQueue[idx].bytesPerSecond = 0
                        self.syncLiveActivity(force: false)
                    }
                }
            }.value

            if cancelledItemIds.contains(id) || Task.isCancelled {
                let dst = modsRoot.appendingPathComponent(archiveResult.folderName, isDirectory: true)
                try? FileManager.default.removeItem(at: dst)
                throw CancellationError()
            }

            let dst = modsRoot.appendingPathComponent(archiveResult.folderName, isDirectory: true)
            try ensureModIniExists(
                in: dst,
                fallbackName: summary.name,
                author: summary.author,
                category: summary.category,
                gameBananaId: summary.id,
                targetGame: targetGame
            )

            if activeGame == targetGame {
                pendingDeletedFolders.remove(archiveResult.folderName)
                scanGameFolder(preserveUnsavedEdits: true)
                if let idx = mods.firstIndex(where: { $0.folderName == archiveResult.folderName }) {
                    mods[idx].enabled = true
                }
                hasUnsavedChanges = true
            }
            SA1Feedback.confirm()
            AppDiagnosticLogger.shared.log("QUEUE", "completed game=\(targetGame.rawValue) mod=\(summary.name) folder=\(archiveResult.folderName) files=\(archiveResult.copiedFiles)")

            if let idx = downloadQueue.firstIndex(where: { $0.id == id }) {
                downloadQueue[idx].status = .completed
                downloadQueue[idx].phase = L10n.phaseCompleted(archiveResult.copiedFiles)
                downloadQueue[idx].progress = 1.0
                downloadQueue[idx].downloadedBytes = max(downloadQueue[idx].totalBytes, expectedTotal)
                downloadQueue[idx].bytesPerSecond = 0
            }
        } catch let paused as DownloadPausedError {
            AppDiagnosticLogger.shared.log("QUEUE", "paused mod=\(summary.name) resumeData=\(paused.resumeData?.count ?? 0)B")
            if let data = paused.resumeData, !data.isEmpty {
                resumeDataById[id] = data
            }
            if let idx = downloadQueue.firstIndex(where: { $0.id == id }) {
                downloadQueue[idx].status = .paused
                downloadQueue[idx].phase = L10n.phasePaused
                downloadQueue[idx].bytesPerSecond = 0
            }
        } catch is CancellationError {
            AppDiagnosticLogger.shared.log("QUEUE", "cancelled mod=\(summary.name)")
            downloadQueue.removeAll { $0.id == id }
        } catch {
            if pausedItemIds.contains(id) {
                AppDiagnosticLogger.shared.log("QUEUE", "paused(via catch) mod=\(summary.name)")
                if let idx = downloadQueue.firstIndex(where: { $0.id == id }) {
                    downloadQueue[idx].status = .paused
                    downloadQueue[idx].phase = L10n.phasePaused
                    downloadQueue[idx].bytesPerSecond = 0
                }
            } else if cancelledItemIds.contains(id) {
                AppDiagnosticLogger.shared.log("QUEUE", "cancelled(via catch) mod=\(summary.name)")
                downloadQueue.removeAll { $0.id == id }
            } else {
                AppDiagnosticLogger.shared.log("QUEUE", "FAILED mod=\(summary.name) err=\(error.localizedDescription)")
                SA1Feedback.error()
                if let idx = downloadQueue.firstIndex(where: { $0.id == id }) {
                    downloadQueue[idx].status = .failed
                    downloadQueue[idx].phase = L10n.errorTitle
                    downloadQueue[idx].bytesPerSecond = 0
                    downloadQueue[idx].errorMessage = error.localizedDescription
                }
                lastErrorAlert = "\(L10n.installFailedPrefix)\n\(error.localizedDescription)"
            }
        }

        if activeDownloadItemId == id {
            activeDownloadItemId = nil
        }
        syncLiveActivity(force: true)
        pumpDownloadQueue()
    }

    /// Handles `shthrmm:` (EdgyiOS), `sonic06mm:` and `hedgemm:` (KronosiOS) 1-Click Install URLs launched from Safari on GameBanana.
    /// Switches to the target game workspace and enqueues into the multi-download queue even if another download is already running.
    func handleIncomingOneClickURL(_ url: URL) {
        let supportedSchemes = ["shthrmm", "sonic06mm", "hedgemm"]
        guard let scheme = url.scheme?.lowercased(), supportedSchemes.contains(scheme) else { return }

        guard let parsed = OneClickInstallParser.parse(url.absoluteString) else {
            AppDiagnosticLogger.shared.log("ONECLICK", "invalid URL rejected")
            SA1Feedback.error()
            lastErrorAlert = L10n.oneClickInvalidLink
            return
        }
        AppDiagnosticLogger.shared.log("ONECLICK", "received game=\(parsed.targetGame.rawValue) itemType=\(parsed.itemType) itemId=\(parsed.itemId ?? -1) fileId=\(parsed.fileId ?? -1)")

        selectGame(parsed.targetGame)

        Task {
            await processOneClickInstall(parsed)
        }
    }

    private func processOneClickInstall(_ link: OneClickModLink) async {
        let modId = link.itemId ?? link.fileId ?? 0
        let fallbackName = link.itemId.map { "GameBanana Mod #\($0)" } ?? "GameBanana Mod"
        let fallbackFilename = link.fileId.map { "gb_file_\($0).archive" } ?? "gamebanana_mod.archive"

        var resolvedSummary = GBModSummary(
            id: modId,
            modelName: link.itemType,
            name: fallbackName,
            author: "GameBanana",
            category: link.itemType,
            likes: 0,
            thumbnailUrl: nil,
            profileUrl: link.itemId.map { "https://gamebanana.com/mods/\($0)" } ?? "https://gamebanana.com"
        )

        var resolvedFile = GBModFile(
            id: link.fileId ?? modId,
            filename: fallbackFilename,
            filesize: 0,
            descriptionText: "",
            downloadUrl: link.downloadUrl,
            isZip: false,
            isSevenZip: false,
            isRar: false,
            mayContainDll: false
        )

        if let itemId = link.itemId,
           let profileURL = URL(string: "https://gamebanana.com/apiv11/\(link.itemType)/\(itemId)/ProfilePage") {
            do {
                var req = URLRequest(url: profileURL)
                req.setValue("ChaosLoaderiOS/1.0 (+EdgyiOS)", forHTTPHeaderField: "User-Agent")
                let (data, _) = try await URLSession.shared.data(for: req)
                if let raw = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let modName = (raw["_sName"] as? String) ?? fallbackName
                    let author = (raw["_aSubmitter"] as? [String: Any])?["_sName"] as? String ?? "GameBanana"
                    let category = (raw["_aRootCategory"] as? [String: Any])?["_sName"] as? String ?? link.itemType
                    let likes = (raw["_nLikeCount"] as? Int) ?? 0
                    let profileStr = (raw["_sProfileUrl"] as? String) ?? "https://gamebanana.com/mods/\(itemId)"
                    let thumb = Self.extractPreviewImages(from: raw).first

                    resolvedSummary = GBModSummary(
                        id: itemId,
                        modelName: link.itemType,
                        name: modName,
                        author: author,
                        category: category,
                        likes: likes,
                        thumbnailUrl: thumb,
                        profileUrl: profileStr
                    )

                    let rawFiles = (raw["_aFiles"] as? [[String: Any]]) ?? []
                    let parsedFiles: [GBModFile] = rawFiles.compactMap { f in
                        guard let fid = f["_idRow"] as? Int,
                              let fname = f["_sFile"] as? String,
                              let dl = f["_sDownloadUrl"] as? String else { return nil }
                        let low = fname.lowercased()
                        return GBModFile(
                            id: fid,
                            filename: fname,
                            filesize: (f["_nFilesize"] as? Int) ?? 0,
                            descriptionText: (f["_sDescription"] as? String) ?? "",
                            downloadUrl: dl,
                            isZip: low.hasSuffix(".zip"),
                            isSevenZip: low.hasSuffix(".7z"),
                            isRar: low.hasSuffix(".rar"),
                            mayContainDll: low.contains("dll")
                        )
                    }

                    if let targetId = link.fileId, let exact = parsedFiles.first(where: { $0.id == targetId }) {
                        resolvedFile = exact
                    } else if let firstFile = parsedFiles.first, link.fileId == nil {
                        resolvedFile = firstFile
                    }
                }
            } catch {
                // Proceed with direct mmdl download URL fallback even if ProfilePage metadata lookup fails
            }
        }

        enqueueGameBananaMod(summary: resolvedSummary, file: resolvedFile, targetGame: link.targetGame)
    }

    private func ensureModIniExists(in folder: URL, fallbackName: String, author: String, category: String, gameBananaId: Int?, targetGame: ManagedGameID = .edgyios) throws {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
        let hasExistingIni = items.contains { $0.lowercased() == "mod.ini" }
        // NEVER overwrite a real extracted mod.ini (preserves ModID=shthr.reloaded, IncludeDir0, [Desc] Title=, etc.)
        if !hasExistingIni {
            let iniURL = folder.appendingPathComponent("mod.ini")
            let text = ModIniParser.serialize(
                name: fallbackName,
                author: author,
                version: "1.0",
                descriptionText: "Installata tramite ChaosLoaderiOS per \(targetGame.title).",
                category: category,
                modId: (targetGame == .edgyios && gameBananaId == 741459) ? "shthr.reloaded" : nil,
                gameBananaId: gameBananaId
            )
            try text.write(to: iniURL, atomically: true, encoding: .utf8)
        }
    }

    /// Commits staged deletions & mod config changes (`config.ini` + `mod.ini` IncludeDir sync),
    /// writes ShadowRecomp / MarathonRecomp profiles (`profiles.json`, `Default.json`, `ModsConfig.toml`) inside the active workspace,
    /// verifies files on disk, and prompts the user to export `mods/` into EdgyiOS or KronosiOS.
    func saveChanges() {
        if gameFolderURL == nil {
            connectLocalExportWorkspace(navigateToHub: false)
        }
        guard let root = gameFolderURL else { return }

        let enabledMods = mods.filter(\.enabled).map(\.folderName)
        let enabledCodes = codes.filter(\.enabled).map(\.id)

        do {
            let fm = FileManager.default
            let modsRoot = root.appendingPathComponent("mods", isDirectory: true)
            let profilesDir = modsRoot.appendingPathComponent(".modloader/profiles", isDirectory: true)
            try fm.createDirectory(at: profilesDir, withIntermediateDirectories: true)

            // 1. Permanently delete only mods staged for deletion now that the user pressed SALVA
            for folderName in pendingDeletedFolders {
                let target = modsRoot.appendingPathComponent(folderName, isDirectory: true)
                if fm.fileExists(atPath: target.path) {
                    try fm.removeItem(at: target)
                }
            }

            // 2. Commit staged mod configurations (`config.ini` + synced `IncludeDir*` in `mod.ini`)
            for (folderName, values) in pendingConfigChanges {
                if pendingDeletedFolders.contains(folderName) { continue }
                let modFolder = modsRoot.appendingPathComponent(folderName, isDirectory: true)
                guard fm.fileExists(atPath: modFolder.path),
                      let schemaURL = ModConfigSchemaIO.schemaFileURL(in: modFolder),
                      let schema = ModConfigSchemaIO.parseSchema(at: schemaURL) else {
                    continue
                }
                try ModConfigSchemaIO.saveConfigValues(values, modFolder: modFolder, schema: schema)
            }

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

            let profilesFile = profilesDir.appendingPathComponent("profiles.json")
            let defaultFile = profilesDir.appendingPathComponent("Default.json")
            let tomlFile = root.appendingPathComponent("ModsConfig.toml")

            try profilesData.write(to: profilesFile, options: .atomic)
            try defaultData.write(to: defaultFile, options: .atomic)
            try toml.write(to: tomlFile, atomically: true, encoding: .utf8)

            guard fm.fileExists(atPath: defaultFile.path) else {
                throw EdgyIOError.verificationFailed("Impossibile verificare Default.json su disco.")
            }

            pendingDeletedFolders.removeAll()
            pendingConfigChanges.removeAll()
            hasUnsavedChanges = false
            SA1Feedback.save()

            lastSaveSummary = L10n.saveSummary(mods: enabledMods.count, codes: enabledCodes.count, game: activeGame)
            showSaveConfirmation = true
        } catch {
            SA1Feedback.error()
            lastErrorAlert = "\(L10n.saveErrorPrefix)\n\(error.localizedDescription)"
        }
    }

    /// Exports the complete ready-to-play `mods/` folder directly via UIKit's root presenter (`forExporting:asCopy:true`)
    /// so the user can save it into `Su iPhone -> EdgyiOS -> ShadowRecomp` or `KronosiOS -> MarathonRecomp` in 1 tap.
    func exportModsFolderNow() {
        if gameFolderURL == nil {
            connectLocalExportWorkspace(navigateToHub: false)
        }
        guard let root = gameFolderURL else { return }
        let modsURL = root.appendingPathComponent("mods", isDirectory: true)
        guard FileManager.default.fileExists(atPath: modsURL.path) else {
            lastErrorAlert = L10n.noModsFolderToExport
            return
        }

        NativeDocumentPickerPresenter.shared.presentExport(urls: [modsURL]) { success in
            if success {
                SA1Feedback.save()
            }
        }
    }
}
