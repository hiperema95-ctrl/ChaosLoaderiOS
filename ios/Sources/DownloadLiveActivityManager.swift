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
/// Computes aggregate average progress across active downloads and keeps updating in background while transferring.
@MainActor
final class DownloadLiveActivityManager {
    static let shared = DownloadLiveActivityManager()

    #if canImport(ActivityKit)
    private var currentActivity: Activity<ModDownloadActivityAttributes>?
    private var lastUpdateTime: CFAbsoluteTime = 0
    private var lastReportedPercent: Int = -1
    private var lastReportedPhase: String = ""
    private var lastReportedModName: String = ""
    private var lastReportedCount: Int = 0
    private var lastReportedPaused: Bool = false
    private var lastSkipLogTime: CFAbsoluteTime = 0
    private var updateSeq: Int = 0
    #endif

    private var heartbeatTimer: Timer?
    private var lastSyncCallTime: CFAbsoluteTime = 0

    private init() {}

    func sync(queue: [DownloadQueueItem], force: Bool = false) {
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
            guard let activity = currentActivity else { return }
            let actId = activity.id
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
            if let existing = Activity<ModDownloadActivityAttributes>.activities.first(where: { $0.activityState == .active || $0.activityState == .stale }) {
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
        let pct = summary.averagePercent
        let metadataChanged =
            summary.primaryPhase != lastReportedPhase
            || summary.primaryModName != lastReportedModName
            || summary.activeCount != lastReportedCount
            || summary.isAllPaused != lastReportedPaused
        let pctTrigger = pct != lastReportedPercent && (now - lastUpdateTime >= 0.8 || abs(pct - lastReportedPercent) >= 2)
        let speedTrigger = now - lastUpdateTime >= 2.0 && summary.totalBytesPerSecond > 0
        let shouldUpdate = force || metadataChanged || pctTrigger || speedTrigger

        guard shouldUpdate else {
            if pct != lastReportedPercent && (now - lastSkipLogTime >= 5.0) {
                lastSkipLogTime = now
                AppDiagnosticLogger.shared.log(
                    "ACTIVITY",
                    "throttled skip pct=\(pct)% lastPct=\(lastReportedPercent)% dt=\(String(format: "%.2fs", now - lastUpdateTime))"
                )
            }
            return
        }

        let reason = force ? "force" : (metadataChanged ? "meta" : (pctTrigger ? "pct" : "speed"))
        updateSeq += 1
        let seq = updateSeq
        let actId = activity.id
        let preState = AppDiagnosticLogger.activityStateLabel(activity.activityState)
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
        }
        #endif
    }

    func cancel() {
        stopHeartbeat()
        BackgroundDownloadKeepAlive.shared.deactivate()
        #if canImport(ActivityKit)
        let activitiesToEnd: [Activity<ModDownloadActivityAttributes>]
        if let current = currentActivity {
            activitiesToEnd = [current]
        } else {
            activitiesToEnd = Activity<ModDownloadActivityAttributes>.activities
        }
        currentActivity = nil
        guard !activitiesToEnd.isEmpty else { return }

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

