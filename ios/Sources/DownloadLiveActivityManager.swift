import AVFoundation
import Foundation
import UIKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Short-lived `UIBackgroundTask` wrapper (matching `XITRIX/iTorrent`'s `LiveActivityBackgroundTask`)
/// that protects asynchronous `Activity.end(...)` calls from being cut off when the app finishes
/// or cancels a download while in the background.
private final class LiveActivityBackgroundTask: @unchecked Sendable {
    private let lock = NSLock()
    private var identifier: UIBackgroundTaskIdentifier = .invalid
    private var hasEnded = false

    @MainActor
    init(name: String = "LiveActivityUpdate") {
        let taskId = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            self?.end()
        }
        lock.lock()
        if hasEnded {
            lock.unlock()
            if taskId != .invalid {
                UIApplication.shared.endBackgroundTask(taskId)
            }
        } else {
            identifier = taskId
            lock.unlock()
        }
    }

    func end() {
        lock.lock()
        hasEnded = true
        let taskId = identifier
        identifier = .invalid
        lock.unlock()
        guard taskId != .invalid else { return }
        DispatchQueue.main.async {
            UIApplication.shared.endBackgroundTask(taskId)
        }
    }
}

/// Implements the proven `XITRIX/iTorrent` `AudioBackgroundService` pulse architecture:
///
/// On iOS, playing continuous background audio causes `liveactivitiesd` / `runningboardd` to
/// suppress background `Activity.update(...)` UI refreshes once the initial `UIBackgroundTask`
/// expires. Instead of holding `AVAudioPlayer.play()` continuously, this service pulses a silent
/// `.playback` + `.mixWithOthers` audio player for ~1 ms every 10 seconds solely to acquire a
/// brand-new 30-second `UIApplication.beginBackgroundTask` assertion, then IMMEDIATELY stops audio.
///
/// Between pulses, audio is stopped (`isSilentPlayerPlaying == false`) while a fresh high-priority
/// `UIBackgroundTask` remains active — allowing `URLSession` downloads and real-time Dynamic Island
/// `activity.update(...)` calls to render continuously in the background without ever interrupting
/// Spotify, Apple Music, or phone calls.
@MainActor
final class BackgroundDownloadKeepAlive {
    static let shared = BackgroundDownloadKeepAlive()

    private static let pulseIntervalSeconds: UInt64 = 10

    private var silentPlayer: AVAudioPlayer?
    private var renewedBackgroundTaskId: UIBackgroundTaskIdentifier = .invalid
    private var renewalLoopTask: Task<Void, Never>?
    private var interruptionObserver: NSObjectProtocol?
    private(set) var isActive: Bool = false
    private(set) var pulseCount: Int = 0

    var isSilentPlayerPlaying: Bool {
        silentPlayer?.isPlaying == true
    }

    var activeBackgroundTaskRawValue: Int {
        renewedBackgroundTaskId == .invalid ? -1 : renewedBackgroundTaskId.rawValue
    }

    private init() {}

    func activate() {
        guard !isActive else { return }
        isActive = true
        pulseCount = 0

        if interruptionObserver == nil {
            interruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: AVAudioSession.sharedInstance(),
                queue: .main
            ) { [weak self] notification in
                guard let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                    return
                }
                Task { @MainActor [weak self] in
                    self?.handleAudioInterruption(type)
                }
            }
        }

        AppDiagnosticLogger.shared.log("KEEPALIVE", "activate (iTorrent 10s pulse -> beginBackgroundTask -> stopAudio mode)")
        restartRenewalLoop()
    }

    func deactivate() {
        guard isActive || renewedBackgroundTaskId != .invalid || renewalLoopTask != nil else { return }
        isActive = false
        if let obs = interruptionObserver {
            NotificationCenter.default.removeObserver(obs)
            interruptionObserver = nil
        }
        renewalLoopTask?.cancel()
        renewalLoopTask = nil
        stopPulseAudio()
        endRenewedBackgroundTask()
        AppDiagnosticLogger.shared.log("KEEPALIVE", "deactivate pulses=\(pulseCount)")
    }

    private func handleAudioInterruption(_ type: AVAudioSession.InterruptionType) {
        guard isActive else { return }
        switch type {
        case .began:
            break
        case .ended:
            do {
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try AVAudioSession.sharedInstance().setActive(true)
            } catch {
                AppDiagnosticLogger.shared.log("KEEPALIVE", "interruption reactivate failed: \(error.localizedDescription)")
            }
            restartRenewalLoop()
        @unknown default:
            break
        }
    }

    private func restartRenewalLoop() {
        guard isActive else { return }
        renewalLoopTask?.cancel()
        renewalLoopTask = Task { @MainActor [weak self] in
            await self?.runRenewalLoop()
        }
    }

    private func runRenewalLoop() async {
        while !Task.isCancelled && isActive {
            // Exact XITRIX/iTorrent AudioBackgroundService sequence:
            // 1. Briefly start silent audio (.playback + .mixWithOthers, volume 0.01 on zero PCM)
            // 2. End the old UIBackgroundTask while audio holds background execution
            // 3. Begin a brand-new 30-second UIBackgroundTask
            // 4. Immediately stop audio so liveactivitiesd renders Activity.update() without audio-mode throttling
            let played = playPulseAudio()
            endRenewedBackgroundTask()

            let newTaskId = UIApplication.shared.beginBackgroundTask(withName: "ChaosLoaderKeepAlive") { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.isActive else { return }
                    AppDiagnosticLogger.shared.log("KEEPALIVE", "backgroundTask timeout -> immediate pulse renew")
                    self.restartRenewalLoop()
                }
            }
            renewedBackgroundTaskId = newTaskId
            stopPulseAudio()

            guard !Task.isCancelled && isActive else {
                endRenewedBackgroundTask()
                return
            }

            if newTaskId == .invalid {
                AppDiagnosticLogger.shared.log("KEEPALIVE", "pulse beginBackgroundTask returned .invalid (played=\(played)) -> retry 250ms")
                try? await Task.sleep(nanoseconds: 250_000_000)
                continue
            }

            pulseCount += 1
            if pulseCount <= 3 || pulseCount % 6 == 0 {
                let bgRem = AppDiagnosticLogger.formatBackgroundTimeRemaining(UIApplication.shared.backgroundTimeRemaining)
                AppDiagnosticLogger.shared.log(
                    "KEEPALIVE",
                    "pulse#\(pulseCount) ok bgTaskId=\(newTaskId.rawValue) played=\(played) audioStopped=\(!isSilentPlayerPlaying) bgRem=\(bgRem)"
                )
            }

            do {
                try await Task.sleep(nanoseconds: Self.pulseIntervalSeconds * 1_000_000_000)
            } catch {
                return
            }
        }
    }

    @discardableResult
    private func playPulseAudio() -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            AppDiagnosticLogger.shared.log("KEEPALIVE", "AVAudioSession error: \(error.localizedDescription)")
        }

        if silentPlayer == nil {
            let wavData = Self.makeSilentWavData(durationSeconds: 1.0, sampleRate: 8000)
            do {
                let player = try AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue)
                player.numberOfLoops = -1
                // Non-zero volume (0.01) on all-zero PCM samples: 100% silent to human ears,
                // while ensuring iOS mediaserverd recognizes an active playback pulse.
                player.volume = 0.01
                player.prepareToPlay()
                silentPlayer = player
            } catch {
                AppDiagnosticLogger.shared.log("KEEPALIVE", "AVAudioPlayer init failed: \(error.localizedDescription)")
                return false
            }
        }

        return silentPlayer?.play() ?? false
    }

    private func stopPulseAudio() {
        silentPlayer?.stop()
    }

    private func endRenewedBackgroundTask() {
        if renewedBackgroundTaskId != .invalid {
            let oldId = renewedBackgroundTaskId
            renewedBackgroundTaskId = .invalid
            UIApplication.shared.endBackgroundTask(oldId)
        }
    }

    /// Generates an in-memory 16-bit mono PCM WAV buffer filled with zeros (completely silent).
    private static func makeSilentWavData(durationSeconds: Double, sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let sampleCount = max(1, Int(Double(sampleRate) * durationSeconds))
        let dataSize = UInt32(sampleCount * Int(numChannels) * Int(bitsPerSample / 8))
        let chunkSize = UInt32(36) + dataSize
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)

        var data = Data(capacity: Int(44 + dataSize))
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        var leChunk = chunkSize.littleEndian
        data.append(Data(bytes: &leChunk, count: 4))
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        var leSubchunk1: UInt32 = UInt32(16).littleEndian
        data.append(Data(bytes: &leSubchunk1, count: 4))
        var leAudioFormat: UInt16 = UInt16(1).littleEndian // PCM
        data.append(Data(bytes: &leAudioFormat, count: 2))
        var leChannels = numChannels.littleEndian
        data.append(Data(bytes: &leChannels, count: 2))
        var leSampleRate = UInt32(sampleRate).littleEndian
        data.append(Data(bytes: &leSampleRate, count: 4))
        var leByteRate = byteRate.littleEndian
        data.append(Data(bytes: &leByteRate, count: 4))
        var leBlockAlign = blockAlign.littleEndian
        data.append(Data(bytes: &leBlockAlign, count: 2))
        var leBits = bitsPerSample.littleEndian
        data.append(Data(bytes: &leBits, count: 2))
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        var leDataSize = dataSize.littleEndian
        data.append(Data(bytes: &leDataSize, count: 4))
        data.append(Data(count: Int(dataSize))) // All zeros = pure silence
        return data
    }
}

/// Real-time Dynamic Island & Lock Screen Live Activity manager modeled after `XITRIX/iTorrent`'s
/// production `LiveActivityService`:
/// - Updates every 4 seconds in real time whenever progress changes (matching iTorrent's 5s throttle)
///   and immediately on discrete transitions (pause, resume, extraction, mod switch, finish, cancel).
/// - Always iterates `Activity<ModDownloadActivityAttributes>.activities` and supplies short `staleDate`
///   (+20s) + explicit `relevanceScore` + distinct `updatedAt` timestamp on every `ActivityContent`.
/// - Pairs with `BackgroundDownloadKeepAlive`'s 10s `playAudio -> beginBackgroundTask -> stopAudio`
///   pulse so iOS keeps delivering real-time background Dynamic Island updates from 0% to 100%.
@MainActor
final class DownloadLiveActivityManager {
    static let shared = DownloadLiveActivityManager()

    #if canImport(ActivityKit)
    private static let throttleDuration: CFTimeInterval = 4.0
    private static let minSceneTransitionInterval: CFTimeInterval = 0.8
    private static let staleWindowSeconds: TimeInterval = 20.0
    private static let requestRetryCooldown: CFTimeInterval = 30.0

    private var lastUpdateTime: CFAbsoluteTime = 0
    private var lastReportedPercent: Int = -1
    private var lastReportedPhase: String = ""
    private var lastReportedModName: String = ""
    private var lastReportedCount: Int = 0
    private var lastReportedPaused: Bool = false
    private var updateSeq: Int = 0
    private var updateInFlight: Bool = false
    private var pendingForcedQueue: [DownloadQueueItem]?
    private var endingActivityIds: Set<String> = []
    /// Latched true for the rest of the session if Activity.request fails with `unsupportedTarget`
    /// (e.g. inside LiveContainer where the host container omits `NSSupportsLiveActivities`).
    /// Prevents repeated synchronous XPC rate-limit stalls (3s main-thread freezes) and watchdog crashes.
    private(set) var isLiveActivityUnsupportedForSession: Bool = false
    private var lastRequestFailureTime: CFAbsoluteTime = 0
    #endif

    var isLiveActivitySupported: Bool {
        #if canImport(ActivityKit)
        return !isLiveActivityUnsupportedForSession
        #else
        return false
        #endif
    }

    private var heartbeatTimer: Timer?
    private var lastSyncCallTime: CFAbsoluteTime = 0

    private init() {}

    func sync(queue: [DownloadQueueItem], force: Bool = false, isSceneTransition: Bool = false) {
        lastSyncCallTime = CFAbsoluteTimeGetCurrent()

        guard let summary = DownloadQueueAggregator.summarize(queue) else {
            stopHeartbeat()
            BackgroundDownloadKeepAlive.shared.deactivate()
            cancel()
            return
        }

        let hasActiveTransfer = queue.contains { $0.status == .downloading || $0.status == .extracting }
        let appState = UIApplication.shared.applicationState
        let isBackground = appState == .background
        if hasActiveTransfer {
            if isBackground && isLiveActivitySupported {
                BackgroundDownloadKeepAlive.shared.activate()
            }
            startHeartbeatIfNeeded()
        } else {
            stopHeartbeat()
            BackgroundDownloadKeepAlive.shared.deactivate()
        }

        #if canImport(ActivityKit)
        // Circuit-breaker: once the host target reports unsupportedTarget/denied (e.g. LiveContainer),
        // never hit ActivityKit XPC again during this session so the MainActor stays 100% responsive.
        guard !isLiveActivityUnsupportedForSession else {
            return
        }

        let authInfo = ActivityAuthorizationInfo()
        guard authInfo.areActivitiesEnabled else {
            if force {
                AppDiagnosticLogger.shared.log(
                    "ACTIVITY",
                    "blocked: areActivitiesEnabled=false frequentPushes=\(authInfo.frequentPushesEnabled)"
                )
            }
            return
        }

        let isExtracting = queue.contains { $0.status == .extracting }
        let relevanceScore: Double = {
            if summary.isAllFinished || summary.hasError { return 0.0 }
            if summary.isAllPaused { return 1.0 }
            if isExtracting { return 3.0 }
            return 5.0
        }()

        let state = ModDownloadActivityAttributes.ContentState(
            activeModName: summary.primaryModName,
            filename: summary.primaryFilename,
            phase: summary.primaryPhase,
            progress: summary.averageProgress,
            downloadedBytes: summary.downloadedBytes,
            totalBytes: summary.totalBytes,
            bytesPerSecond: summary.totalBytesPerSecond,
            activeCount: summary.activeCount,
            totalCount: summary.totalBatchCount,
            isPaused: summary.isAllPaused,
            isFinished: summary.isAllFinished,
            hasError: summary.hasError,
            updatedAt: Date()
        )

        let activeActivities = Activity<ModDownloadActivityAttributes>.activities.filter {
            ($0.activityState == .active || $0.activityState == .stale) && !endingActivityIds.contains($0.id)
        }

        if summary.isAllFinished {
            pendingForcedQueue = nil
            guard !activeActivities.isEmpty else { return }
            let ids = activeActivities.map(\.id)
            for id in ids { endingActivityIds.insert(id) }
            let policy: ActivityUIDismissalPolicy = summary.hasError
                ? .after(Date().addingTimeInterval(4))
                : .after(Date().addingTimeInterval(6))
            let bgTask = LiveActivityBackgroundTask(name: "LiveActivityFinish")
            AppDiagnosticLogger.shared.log(
                "ACTIVITY",
                "end(finished) ids=[\(ids.joined(separator: ","))] hasError=\(summary.hasError) pct=\(summary.averagePercent)%"
            )
            Task {
                defer { bgTask.end() }
                for activity in activeActivities {
                    await activity.end(
                        ActivityContent(state: state, staleDate: nil, relevanceScore: 0.0),
                        dismissalPolicy: policy
                    )
                }
                await MainActor.run {
                    for id in ids { self.endingActivityIds.remove(id) }
                }
                AppDiagnosticLogger.shared.log("ACTIVITY", "end(finished) completed ids=[\(ids.joined(separator: ","))]")
            }
            return
        }

        if activeActivities.isEmpty {
            // Activity.request() is only permitted while the app is foreground-active; calling it in
            // .inactive/.background always fails with .visibility and wastes synchronous XPC budget.
            guard appState == .active else { return }
            let now = CFAbsoluteTimeGetCurrent()
            guard lastRequestFailureTime == 0 || (now - lastRequestFailureTime) >= Self.requestRetryCooldown else {
                return
            }

            let attributes = ModDownloadActivityAttributes(sessionId: UUID().uuidString)
            do {
                let created = try Activity<ModDownloadActivityAttributes>.request(
                    attributes: attributes,
                    content: ActivityContent(
                        state: state,
                        staleDate: Date().addingTimeInterval(Self.staleWindowSeconds),
                        relevanceScore: relevanceScore
                    ),
                    pushType: nil
                )
                lastRequestFailureTime = 0
                recordSnapshot(summary: summary)
                AppDiagnosticLogger.shared.log(
                    "ACTIVITY",
                    "request OK id=\(created.id) state=\(AppDiagnosticLogger.activityStateLabel(created.activityState)) frequentPushes=\(authInfo.frequentPushesEnabled) pct=\(summary.averagePercent)% active=\(summary.activeCount)/\(summary.totalBatchCount) mod=\(summary.primaryModName)"
                )
                return
            } catch {
                let detail = String(describing: error)
                let localized = error.localizedDescription
                lastRequestFailureTime = now
                if detail.contains("unsupportedTarget")
                    || localized.contains("NSSupportsLiveActivities")
                    || detail.contains("denied")
                    || detail.contains("unsupported") {
                    isLiveActivityUnsupportedForSession = true
                    BackgroundDownloadKeepAlive.shared.deactivate()
                    AppDiagnosticLogger.shared.log(
                        "ACTIVITY",
                        "request DISABLED for session (host does not support Live Activities, e.g. LiveContainer) detail=\(detail)"
                    )
                } else {
                    AppDiagnosticLogger.shared.log(
                        "ACTIVITY",
                        "request FAILED (cooldown \(Int(Self.requestRetryCooldown))s) err=\(localized) detail=\(detail)"
                    )
                }
                return
            }
        }

        let now = CFAbsoluteTimeGetCurrent()
        let dt = now - lastUpdateTime
        let pct = summary.averagePercent

        let metadataChanged =
            summary.primaryPhase != lastReportedPhase
            || summary.primaryModName != lastReportedModName
            || summary.activeCount != lastReportedCount
            || summary.isAllPaused != lastReportedPaused
        let pctChanged = pct != lastReportedPercent

        let discreteStateChange = metadataChanged || (pct >= 100 && pctChanged)
        let sceneSnapshotTrigger = isSceneTransition && (pctChanged || metadataChanged) && dt >= Self.minSceneTransitionInterval
        let periodicProgressTrigger = pctChanged && dt >= Self.throttleDuration
        let explicitForceTrigger = force && (pctChanged || metadataChanged)

        if updateInFlight {
            if discreteStateChange || explicitForceTrigger || sceneSnapshotTrigger {
                pendingForcedQueue = queue
            }
            return
        }

        let shouldUpdate = discreteStateChange || explicitForceTrigger || sceneSnapshotTrigger || periodicProgressTrigger
        guard shouldUpdate else { return }

        let reason: String
        if discreteStateChange {
            reason = "state"
        } else if sceneSnapshotTrigger {
            reason = "scene"
        } else if explicitForceTrigger {
            reason = "force"
        } else {
            reason = "pct"
        }

        updateSeq += 1
        let seq = updateSeq
        updateInFlight = true
        recordSnapshot(summary: summary)

        let ids = activeActivities.map(\.id).joined(separator: ",")
        let preState = activeActivities.first.map { AppDiagnosticLogger.activityStateLabel($0.activityState) } ?? "nil"
        AppDiagnosticLogger.shared.log(
            "ACTIVITY",
            "update#\(seq) dispatch reason=\(reason) ids=[\(ids)] preState=\(preState) pct=\(pct)% phase=\(summary.primaryPhase) active=\(summary.activeCount)/\(summary.totalBatchCount) paused=\(summary.isAllPaused) speed=\(ModIniParser.formatSpeed(summary.totalBytesPerSecond)) audioPlaying=\(BackgroundDownloadKeepAlive.shared.isSilentPlayerPlaying) bgTask=\(BackgroundDownloadKeepAlive.shared.activeBackgroundTaskRawValue)"
        )

        let staleDate = Date().addingTimeInterval(Self.staleWindowSeconds)
        Task {
            let t0 = CFAbsoluteTimeGetCurrent()
            for activity in activeActivities {
                await activity.update(
                    ActivityContent(
                        state: state,
                        staleDate: staleDate,
                        relevanceScore: relevanceScore
                    )
                )
            }
            let elapsedMs = Int(((CFAbsoluteTimeGetCurrent() - t0) * 1000.0).rounded())
            let postState = activeActivities.first.map { AppDiagnosticLogger.activityStateLabel($0.activityState) } ?? "nil"
            AppDiagnosticLogger.shared.log(
                "ACTIVITY",
                "update#\(seq) done ms=\(elapsedMs) postState=\(postState) pct=\(pct)%"
            )
            await MainActor.run {
                self.updateInFlight = false
                if let pending = self.pendingForcedQueue {
                    self.pendingForcedQueue = nil
                    self.sync(queue: pending, force: true)
                }
            }
        }
        #endif
    }

    func cancel() {
        stopHeartbeat()
        BackgroundDownloadKeepAlive.shared.deactivate()
        #if canImport(ActivityKit)
        pendingForcedQueue = nil
        updateInFlight = false
        let activitiesToEnd = Activity<ModDownloadActivityAttributes>.activities.filter {
            !endingActivityIds.contains($0.id)
        }
        guard !activitiesToEnd.isEmpty else { return }

        let ids = activitiesToEnd.map(\.id)
        for id in ids { endingActivityIds.insert(id) }
        let bgTask = LiveActivityBackgroundTask(name: "LiveActivityCancel")
        AppDiagnosticLogger.shared.log("ACTIVITY", "cancel ending \(activitiesToEnd.count) activity(s) ids=[\(ids.joined(separator: ","))]")

        let state = ModDownloadActivityAttributes.ContentState(
            activeModName: "",
            filename: "",
            phase: "",
            progress: 0,
            downloadedBytes: 0,
            totalBytes: 0,
            bytesPerSecond: 0,
            activeCount: 0,
            totalCount: 0,
            isPaused: false,
            isFinished: true,
            hasError: false,
            updatedAt: Date()
        )
        Task {
            defer { bgTask.end() }
            for activity in activitiesToEnd {
                await activity.end(
                    ActivityContent(state: state, staleDate: nil, relevanceScore: 0.0),
                    dismissalPolicy: .immediate
                )
            }
            await MainActor.run {
                for id in ids { self.endingActivityIds.remove(id) }
            }
            AppDiagnosticLogger.shared.log("ACTIVITY", "cancel completed ids=[\(ids.joined(separator: ","))]")
        }
        #endif
    }

    private func startHeartbeatIfNeeded() {
        guard heartbeatTimer == nil else { return }
        let timer = Timer(timeInterval: 5.0, repeats: true) { _ in
            Task { @MainActor in
                DownloadLiveActivityManager.shared.emitHeartbeat()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        heartbeatTimer = timer
        AppDiagnosticLogger.shared.log("HEARTBEAT", "started 5s diagnostic heartbeat")
    }

    private func stopHeartbeat() {
        guard let timer = heartbeatTimer else { return }
        timer.invalidate()
        heartbeatTimer = nil
        AppDiagnosticLogger.shared.log("HEARTBEAT", "stopped diagnostic heartbeat")
    }

    private func emitHeartbeat() {
        let now = CFAbsoluteTimeGetCurrent()
        let bgRem = AppDiagnosticLogger.formatBackgroundTimeRemaining(UIApplication.shared.backgroundTimeRemaining)
        let keepAlive = BackgroundDownloadKeepAlive.shared.isActive
        let silentPlaying = BackgroundDownloadKeepAlive.shared.isSilentPlayerPlaying
        let pulses = BackgroundDownloadKeepAlive.shared.pulseCount
        let bgTaskId = BackgroundDownloadKeepAlive.shared.activeBackgroundTaskRawValue
        let audioCat = AVAudioSession.sharedInstance().category.rawValue
        let dlSnap = BackgroundModDownloader.shared.activeTaskDiagnosticSnapshot()
        let syncAge = lastSyncCallTime > 0 ? String(format: "%.1fs", now - lastSyncCallTime) : "never"

        var actDesc = "unavailable"
        #if canImport(ActivityKit)
        if isLiveActivityUnsupportedForSession {
            actDesc = "unsupportedTarget(disabled)"
        } else {
            let acts = Activity<ModDownloadActivityAttributes>.activities
            let actId = acts.first?.id ?? "none"
            let actState = acts.first.map { AppDiagnosticLogger.activityStateLabel($0.activityState) } ?? "nil"
            let updAge = lastUpdateTime > 0 ? String(format: "%.1fs", now - lastUpdateTime) : "never"
            actDesc = "id=\(actId) state=\(actState) count=\(acts.count) lastPct=\(lastReportedPercent)% updAge=\(updAge)"
        }
        #endif

        AppDiagnosticLogger.shared.log(
            "HEARTBEAT",
            "bgRem=\(bgRem) keepAlive=\(keepAlive) pulses=\(pulses) bgTask=\(bgTaskId) silentPlaying=\(silentPlaying) audioCat=\(audioCat) syncAge=\(syncAge) | DL(\(dlSnap)) | ACT(\(actDesc))"
        )
    }

    #if canImport(ActivityKit)
    private func recordSnapshot(summary: DownloadAggregateSummary) {
        lastUpdateTime = CFAbsoluteTimeGetCurrent()
        lastReportedPercent = summary.averagePercent
        lastReportedPhase = summary.primaryPhase
        lastReportedModName = summary.primaryModName
        lastReportedCount = summary.activeCount
        lastReportedPaused = summary.isAllPaused
    }
    #endif
}
