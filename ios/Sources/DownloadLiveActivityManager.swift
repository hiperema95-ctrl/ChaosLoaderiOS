import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Safely drives iOS Dynamic Island & Lock Screen Live Activities during mod downloads and extraction.
/// Gracefully no-ops on devices without Live Activities or when disabled in iOS Settings.
@MainActor
final class DownloadLiveActivityManager {
    static let shared = DownloadLiveActivityManager()

    #if canImport(ActivityKit)
    private var currentActivity: Activity<ModDownloadActivityAttributes>?
    private var lastUpdateTime: CFAbsoluteTime = 0
    private var lastReportedPercent: Int = -1
    private var lastReportedPhase: String = ""
    #endif

    private init() {}

    func start(modName: String, filename: String, phase: String, totalBytes: Int64) {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        // End any lingering prior activity before starting a new one
        if let existing = currentActivity {
            let endedState = ModDownloadActivityAttributes.ContentState(
                phase: phase,
                progress: 0.0,
                downloadedBytes: 0,
                totalBytes: totalBytes,
                bytesPerSecond: 0,
                isFinished: true,
                hasError: false
            )
            Task {
                await existing.end(ActivityContent(state: endedState, staleDate: nil), dismissalPolicy: .immediate)
            }
            currentActivity = nil
        }

        let attributes = ModDownloadActivityAttributes(modName: modName, filename: filename)
        let state = ModDownloadActivityAttributes.ContentState(
            phase: phase,
            progress: 0.0,
            downloadedBytes: 0,
            totalBytes: totalBytes,
            bytesPerSecond: 0,
            isFinished: false,
            hasError: false
        )
        do {
            currentActivity = try Activity<ModDownloadActivityAttributes>.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(600)),
                pushType: nil
            )
            lastUpdateTime = CFAbsoluteTimeGetCurrent()
            lastReportedPercent = 0
            lastReportedPhase = phase
        } catch {
            // Silently ignore if Live Activity entitlement/extension is unavailable under certain sideload profiles
            currentActivity = nil
        }
        #endif
    }

    func update(progress info: DownloadProgressInfo) {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        let now = CFAbsoluteTimeGetCurrent()
        let pct = info.percent
        let phaseChanged = info.phase != lastReportedPhase
        let shouldUpdate = phaseChanged
            || info.isFinished
            || info.errorMessage != nil
            || (now - lastUpdateTime >= 0.45 && abs(pct - lastReportedPercent) >= 1)
            || abs(pct - lastReportedPercent) >= 3

        guard shouldUpdate else { return }
        lastUpdateTime = now
        lastReportedPercent = pct
        lastReportedPhase = info.phase

        let state = ModDownloadActivityAttributes.ContentState(
            phase: info.phase,
            progress: info.progress,
            downloadedBytes: info.downloadedBytes,
            totalBytes: info.totalBytes,
            bytesPerSecond: info.bytesPerSecond,
            isFinished: info.isFinished,
            hasError: info.errorMessage != nil
        )
        Task {
            await activity.update(ActivityContent(state: state, staleDate: Date().addingTimeInterval(600)))
        }
        #endif
    }

    func finish(progress info: DownloadProgressInfo) {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        currentActivity = nil
        let state = ModDownloadActivityAttributes.ContentState(
            phase: info.phase,
            progress: info.errorMessage == nil ? 1.0 : info.progress,
            downloadedBytes: info.downloadedBytes,
            totalBytes: info.totalBytes,
            bytesPerSecond: 0,
            isFinished: true,
            hasError: info.errorMessage != nil
        )
        let policy: ActivityUIDismissalPolicy = info.errorMessage == nil
            ? .after(Date().addingTimeInterval(6))
            : .after(Date().addingTimeInterval(4))
        Task {
            await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: policy)
        }
        #endif
    }

    func cancel() {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        currentActivity = nil
        let state = ModDownloadActivityAttributes.ContentState(
            phase: "",
            progress: 0,
            downloadedBytes: 0,
            totalBytes: 0,
            bytesPerSecond: 0,
            isFinished: true,
            hasError: false
        )
        Task {
            await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate)
        }
        #endif
    }
}
