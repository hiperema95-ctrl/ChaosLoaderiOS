import AVFoundation
import Foundation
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

    private init() {}

    func activate() {
        if isActive {
            if silentPlayer?.isPlaying == false {
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try? AVAudioSession.sharedInstance().setActive(true)
                silentPlayer?.play()
            }
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Continue gracefully even if audio session cannot switch category
        }

        if silentPlayer == nil {
            let wavData = Self.makeSilentWavData(durationSeconds: 2.0, sampleRate: 8000)
            if let player = try? AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue) {
                player.numberOfLoops = -1
                player.volume = 0.0
                player.prepareToPlay()
                silentPlayer = player
            }
        }

        silentPlayer?.play()
        isActive = true
    }

    func deactivate() {
        guard isActive else { return }
        silentPlayer?.stop()
        isActive = false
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
    #endif

    private init() {}

    func sync(queue: [DownloadQueueItem], force: Bool = false) {
        guard let summary = DownloadQueueAggregator.summarize(queue) else {
            BackgroundDownloadKeepAlive.shared.deactivate()
            cancel()
            return
        }

        let hasActiveTransfer = queue.contains { $0.status == .downloading || $0.status == .extracting }
        if hasActiveTransfer {
            BackgroundDownloadKeepAlive.shared.activate()
        } else {
            BackgroundDownloadKeepAlive.shared.deactivate()
        }

        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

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
            currentActivity = nil
            let policy: ActivityUIDismissalPolicy = summary.hasError
                ? .after(Date().addingTimeInterval(4))
                : .after(Date().addingTimeInterval(6))
            Task {
                await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: policy)
            }
            return
        }

        if currentActivity == nil {
            // Re-attach to any active session if one exists, otherwise request a new Live Activity
            if let existing = Activity<ModDownloadActivityAttributes>.activities.first {
                currentActivity = existing
            } else {
                let attributes = ModDownloadActivityAttributes(sessionId: UUID().uuidString)
                do {
                    currentActivity = try Activity<ModDownloadActivityAttributes>.request(
                        attributes: attributes,
                        content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600)),
                        pushType: nil
                    )
                    recordSnapshot(summary: summary)
                    return
                } catch {
                    currentActivity = nil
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
        let shouldUpdate = force
            || metadataChanged
            || (pct != lastReportedPercent && (now - lastUpdateTime >= 0.8 || abs(pct - lastReportedPercent) >= 2))
            || (now - lastUpdateTime >= 2.0 && summary.totalBytesPerSecond > 0)

        guard shouldUpdate else { return }
        recordSnapshot(summary: summary)

        Task {
            await activity.update(
                ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
            )
        }
        #endif
    }

    func cancel() {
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
        }
        #endif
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
