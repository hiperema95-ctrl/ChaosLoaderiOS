import AVFoundation
import Foundation
import UIKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Runs a zero-amplitude, mix-with-others silent audio loop ONLY while a download is actively transferring.
/// This prevents iOS from suspending the app process after ~30 seconds in background, allowing
/// `URLSessionDownloadDelegate.didWriteData` to keep updating the Dynamic Island Live Activity smoothly
/// from 0% to 100% without interrupting Spotify, Apple Music, or calls.
@MainActor
final class BackgroundDownloadKeepAlive {
    static let shared = BackgroundDownloadKeepAlive()

    private var silentPlayer: AVAudioPlayer?
    private(set) var isActive: Bool = false

    var isSilentPlayerPlaying: Bool {
        silentPlayer?.isPlaying == true
    }

    private init() {}

    func activate() {
        let session = AVAudioSession.sharedInstance()
        if isActive {
            if silentPlayer?.isPlaying == false {
                var catErr = "ok"
                do {
                    try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
                    try session.setActive(true)
                } catch {
                    catErr = error.localizedDescription
                }
                let played = silentPlayer?.play() ?? false
                AppDiagnosticLogger.shared.log(
                    "KEEPALIVE",
                    "reactivate silentPlayer played=\(played) isPlaying=\(isSilentPlayerPlaying) sessionErr=\(catErr) cat=\(session.category.rawValue)"
                )
            }
            return
        }

        var sessionStatus = "ok"
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            sessionStatus = "err(\(error.localizedDescription))"
        }

        if silentPlayer == nil {
            let wavData = Self.makeSilentWavData(durationSeconds: 2.0, sampleRate: 8000)
            do {
                let player = try AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue)
                player.numberOfLoops = -1
                player.volume = 0.0
                player.prepareToPlay()
                silentPlayer = player
            } catch {
                AppDiagnosticLogger.shared.log("KEEPALIVE", "AVAudioPlayer init failed: \(error.localizedDescription)")
            }
        }

        let played = silentPlayer?.play() ?? false
        isActive = true
        AppDiagnosticLogger.shared.log(
            "KEEPALIVE",
            "activate played=\(played) isPlaying=\(isSilentPlayerPlaying) session=\(sessionStatus) cat=\(session.category.rawValue) otherAudio=\(session.isOtherAudioPlaying)"
        )
    }

    func deactivate() {
        guard isActive else { return }
        let wasPlaying = isSilentPlayerPlaying
        silentPlayer?.stop()
        isActive = false
        AppDiagnosticLogger.shared.log("KEEPALIVE", "deactivate wasPlaying=\(wasPlaying)")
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

/// Safely drives iOS Dynamic Island & Lock Screen Live Activities for single or multi-download queues.
/// Computes aggregate average progress across active downloads and respects iOS `liveactivitiesd`
/// background update budgets so Dynamic Island keeps updating smoothly from 0% to 100% without throttling.
@MainActor
final class DownloadLiveActivityManager {
    static let shared = DownloadLiveActivityManager()

    #if canImport(ActivityKit)
    private static let minBackgroundInterval: CFTimeInterval = 7.0
    private static let minForegroundInterval: CFTimeInterval = 5.0
    private static let minSceneTransitionInterval: CFTimeInterval = 1.5

    private var currentActivity: Activity<ModDownloadActivityAttributes>?
    private var lastUpdateTime: CFAbsoluteTime = 0
    private var lastReportedPercent: Int = -1
    private var lastReportedPhase: String = ""
    private var lastReportedModName: String = ""
    private var lastReportedCount: Int = 0
    private var lastReportedPaused: Bool = false
    private var lastSkipLogTime: CFAbsoluteTime = 0
    private var updateSeq: Int = 0
    private var updateInFlight: Bool = false
    private var pendingForcedQueue: [DownloadQueueItem]?
    private var endingActivityIds: Set<String> = []
    #endif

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
        if hasActiveTransfer {
            BackgroundDownloadKeepAlive.shared.activate()
            startHeartbeatIfNeeded()
        } else {
            stopHeartbeat()
            BackgroundDownloadKeepAlive.shared.deactivate()
        }

        #if canImport(ActivityKit)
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
            hasError: summary.hasError
        )

        if summary.isAllFinished {
            pendingForcedQueue = nil
            guard let activity = currentActivity else { return }
            let actId = activity.id
            guard !endingActivityIds.contains(actId) else { return }
            endingActivityIds.insert(actId)
            let preState = AppDiagnosticLogger.activityStateLabel(activity.activityState)
            currentActivity = nil
            let policy: ActivityUIDismissalPolicy = summary.hasError
                ? .after(Date().addingTimeInterval(4))
                : .after(Date().addingTimeInterval(6))
            AppDiagnosticLogger.shared.log(
                "ACTIVITY",
                "end(finished) id=\(actId) preState=\(preState) hasError=\(summary.hasError) pct=\(summary.averagePercent)%"
            )
            Task {
                await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: policy)
                await MainActor.run {
                    self.endingActivityIds.remove(actId)
                }
                AppDiagnosticLogger.shared.log("ACTIVITY", "end(finished) completed id=\(actId)")
            }
            return
        }

        if let existingCurrent = currentActivity,
           existingCurrent.activityState == .ended || existingCurrent.activityState == .dismissed {
            AppDiagnosticLogger.shared.log(
                "ACTIVITY",
                "currentActivity id=\(existingCurrent.id) became \(AppDiagnosticLogger.activityStateLabel(existingCurrent.activityState)) — clearing handle"
            )
            currentActivity = nil
        }

        if currentActivity == nil {
            // Re-attach to any active session if one exists, otherwise request a new Live Activity
            if let existing = Activity<ModDownloadActivityAttributes>.activities.first(where: {
                ($0.activityState == .active || $0.activityState == .stale) && !endingActivityIds.contains($0.id)
            }) {
                currentActivity = existing
                AppDiagnosticLogger.shared.log(
                    "ACTIVITY",
                    "reattached id=\(existing.id) state=\(AppDiagnosticLogger.activityStateLabel(existing.activityState)) frequentPushes=\(authInfo.frequentPushesEnabled)"
                )
            } else {
                let attributes = ModDownloadActivityAttributes(sessionId: UUID().uuidString)
                do {
                    let created = try Activity<ModDownloadActivityAttributes>.request(
                        attributes: attributes,
                        content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600)),
                        pushType: nil
                    )
                    currentActivity = created
                    recordSnapshot(summary: summary)
                    AppDiagnosticLogger.shared.log(
                        "ACTIVITY",
                        "request OK id=\(created.id) state=\(AppDiagnosticLogger.activityStateLabel(created.activityState)) frequentPushes=\(authInfo.frequentPushesEnabled) pct=\(summary.averagePercent)% active=\(summary.activeCount)/\(summary.totalBatchCount) mod=\(summary.primaryModName)"
                    )
                    return
                } catch {
                    currentActivity = nil
                    AppDiagnosticLogger.shared.log(
                        "ACTIVITY",
                        "request FAILED err=\(error.localizedDescription) detail=\(String(describing: error))"
                    )
                    return
                }
            }
        }

        guard let activity = currentActivity else { return }
        let now = CFAbsoluteTimeGetCurrent()
        let dt = now - lastUpdateTime
        let pct = summary.averagePercent
        let isBackground = UIApplication.shared.applicationState == .background

        let metadataChanged =
            summary.primaryPhase != lastReportedPhase
            || summary.primaryModName != lastReportedModName
            || summary.activeCount != lastReportedCount
            || summary.isAllPaused != lastReportedPaused
        let pctChanged = pct != lastReportedPercent

        // Budget-safe update cadence:
        // - Never burn Live Activity budget on speed-only jitter when % hasn't changed.
        // - Never fire duplicate updates back-to-back on scene transitions or when an update is already in flight.
        // - In background, space progress updates >= 7.0s (~8 updates/min) so iOS `liveactivitiesd`
        //   never trips its silent rendering throttle even on long multi-minute downloads.
        // - In foreground, space progress updates >= 5.0s so foreground doesn't exhaust the shared budget
        //   before the user leaves the app.
        let minInterval = isBackground ? Self.minBackgroundInterval : Self.minForegroundInterval
        let discreteStateChange = metadataChanged || (pct >= 100 && pctChanged)
        let sceneSnapshotTrigger = isSceneTransition && (pctChanged || metadataChanged) && dt >= Self.minSceneTransitionInterval
        let budgetSafePctTrigger = pctChanged && dt >= minInterval
        let explicitForceTrigger = force && (pctChanged || metadataChanged)

        if updateInFlight {
            if discreteStateChange || explicitForceTrigger {
                pendingForcedQueue = queue
            }
            return
        }

        let shouldUpdate = discreteStateChange || explicitForceTrigger || sceneSnapshotTrigger || budgetSafePctTrigger

        guard shouldUpdate else {
            if pctChanged && (now - lastSkipLogTime >= 10.0) {
                lastSkipLogTime = now
                AppDiagnosticLogger.shared.log(
                    "ACTIVITY",
                    "budget hold pct=\(pct)% lastPct=\(lastReportedPercent)% dt=\(String(format: "%.1fs", dt)) min=\(String(format: "%.0fs", minInterval))"
                )
            }
            return
        }

        let reason = discreteStateChange
            ? "state"
            : (explicitForceTrigger ? "force" : (sceneSnapshotTrigger ? "scene" : "pct"))
        updateSeq += 1
        let seq = updateSeq
        let actId = activity.id
        let preState = AppDiagnosticLogger.activityStateLabel(activity.activityState)
        updateInFlight = true
        recordSnapshot(summary: summary)

        AppDiagnosticLogger.shared.log(
            "ACTIVITY",
            "update#\(seq) dispatch reason=\(reason) id=\(actId) preState=\(preState) pct=\(pct)% phase=\(summary.primaryPhase) active=\(summary.activeCount)/\(summary.totalBatchCount) paused=\(summary.isAllPaused) speed=\(ModIniParser.formatSpeed(summary.totalBytesPerSecond))"
        )

        Task {
            let t0 = CFAbsoluteTimeGetCurrent()
            await activity.update(
                ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
            )
            let elapsedMs = Int(((CFAbsoluteTimeGetCurrent() - t0) * 1000.0).rounded())
            let postState = AppDiagnosticLogger.activityStateLabel(activity.activityState)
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
        let candidateActivities: [Activity<ModDownloadActivityAttributes>]
        if let current = currentActivity {
            candidateActivities = [current]
        } else {
            candidateActivities = Activity<ModDownloadActivityAttributes>.activities
        }
        currentActivity = nil
        let activitiesToEnd = candidateActivities.filter { !endingActivityIds.contains($0.id) }
        guard !activitiesToEnd.isEmpty else { return }

        for act in activitiesToEnd {
            endingActivityIds.insert(act.id)
        }
        let ids = activitiesToEnd.map(\.id).joined(separator: ",")
        AppDiagnosticLogger.shared.log("ACTIVITY", "cancel ending \(activitiesToEnd.count) activity(s) ids=[\(ids)]")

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
            hasError: false
        )
        Task {
            for activity in activitiesToEnd {
                await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate)
            }
            await MainActor.run {
                for activity in activitiesToEnd {
                    self.endingActivityIds.remove(activity.id)
                }
            }
            AppDiagnosticLogger.shared.log("ACTIVITY", "cancel completed ids=[\(ids)]")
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
        let audioCat = AVAudioSession.sharedInstance().category.rawValue
        let dlSnap = BackgroundModDownloader.shared.activeTaskDiagnosticSnapshot()
        let syncAge = lastSyncCallTime > 0 ? String(format: "%.1fs", now - lastSyncCallTime) : "never"

        var actDesc = "unavailable"
        #if canImport(ActivityKit)
        let actId = currentActivity?.id ?? "none"
        let actState = currentActivity.map { AppDiagnosticLogger.activityStateLabel($0.activityState) } ?? "nil"
        let totalActs = Activity<ModDownloadActivityAttributes>.activities.count
        let updAge = lastUpdateTime > 0 ? String(format: "%.1fs", now - lastUpdateTime) : "never"
        actDesc = "id=\(actId) state=\(actState) count=\(totalActs) lastPct=\(lastReportedPercent)% updAge=\(updAge)"
        #endif

        AppDiagnosticLogger.shared.log(
            "HEARTBEAT",
            "bgRem=\(bgRem) keepAlive=\(keepAlive) silentPlaying=\(silentPlaying) audioCat=\(audioCat) syncAge=\(syncAge) | DL(\(dlSnap)) | ACT(\(actDesc))"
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

