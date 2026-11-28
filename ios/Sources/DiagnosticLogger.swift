import AVFoundation
import Foundation
import UIKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Persistent, thread-safe on-disk diagnostic logger for ChaosLoaderiOS.
/// Writes to `Documents/ChaosLoaderiOS_debug.log` (exposed directly in the iOS Files app via
/// `UIFileSharingEnabled` and exportable in 1 tap from the in-app Diagnostic Logs screen).
/// Focuses on Dynamic Island / ActivityKit, background keep-alive, URLSession delegate delivery,
/// audio session interruptions, and multi-download queue transitions.
final class AppDiagnosticLogger: @unchecked Sendable {
    static let shared = AppDiagnosticLogger()

    static let fileName = "ChaosLoaderiOS_debug.log"
    private static let maxFileBytes = 450_000
    private static let keepTailBytes = 280_000

    let logFileURL: URL

    private let ioQueue = DispatchQueue(label: "com.hiperema.chaosloader.diagnosticlog", qos: .utility)
    private let stateLock = NSLock()
    private var cachedAppState: String = "FG"
    private var observers: [NSObjectProtocol] = []
    private var hasLoggedSessionHeader = false

    private lazy var timestampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return df
    }()

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.logFileURL = docs.appendingPathComponent(Self.fileName)

        ensureLogFileExists()
        installSystemObservers()
    }

    private func ensureLogFileExists() {
        ioQueue.async { [url = logFileURL] in
            let fm = FileManager.default
            if !fm.fileExists(atPath: url.path) {
                try? Data().write(to: url, options: .atomic)
            }
        }
    }

    private func updateCachedAppState(_ label: String) {
        stateLock.lock()
        cachedAppState = label
        stateLock.unlock()
    }

    var currentAppStateLabel: String {
        stateLock.lock()
        let value = cachedAppState
        stateLock.unlock()
        return value
    }

    private func installSystemObservers() {
        let nc = NotificationCenter.default

        observers.append(
            nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                self?.updateCachedAppState("FG")
                self?.log("LIFECYCLE", "UIApplication.didBecomeActive")
            }
        )
        observers.append(
            nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                self?.updateCachedAppState("INACT")
                self?.log("LIFECYCLE", "UIApplication.willResignActive")
            }
        )
        observers.append(
            nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                self?.updateCachedAppState("BG")
                let remaining = Self.formatBackgroundTimeRemaining(UIApplication.shared.backgroundTimeRemaining)
                self?.log("LIFECYCLE", "UIApplication.didEnterBackground bgTimeRemaining=\(remaining)")
            }
        )
        observers.append(
            nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
                self?.updateCachedAppState("FG")
                self?.log("LIFECYCLE", "UIApplication.willEnterForeground")
            }
        )
        observers.append(
            nc.addObserver(forName: UIApplication.backgroundRefreshStatusDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                let status = Self.backgroundRefreshLabel(UIApplication.shared.backgroundRefreshStatus)
                self?.log("SYSTEM", "backgroundRefreshStatusChanged -> \(status)")
            }
        )
        observers.append(
            nc.addObserver(forName: Notification.Name.NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
                self?.log("SYSTEM", "lowPowerMode=\(ProcessInfo.processInfo.isLowPowerModeEnabled)")
            }
        )
        observers.append(
            nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let info = note.userInfo ?? [:]
                let rawType = (info[AVAudioSessionInterruptionTypeKey] as? UInt) ?? 99
                let typeLabel = rawType == AVAudioSession.InterruptionType.began.rawValue ? "BEGAN"
                    : (rawType == AVAudioSession.InterruptionType.ended.rawValue ? "ENDED" : "UNKNOWN(\(rawType))")
                let rawOpts = (info[AVAudioSessionInterruptionOptionKey] as? UInt) ?? 0
                let shouldResume = AVAudioSession.InterruptionOptions(rawValue: rawOpts).contains(.shouldResume)
                self?.log("AUDIO", "AVAudioSession interruption type=\(typeLabel) shouldResume=\(shouldResume)")
            }
        )
        observers.append(
            nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let info = note.userInfo ?? [:]
                let rawReason = (info[AVAudioSessionRouteChangeReasonKey] as? UInt) ?? 0
                let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType.rawValue).joined(separator: ",")
                self?.log("AUDIO", "AVAudioSession routeChange reason=\(rawReason) outputs=[\(outputs)]")
            }
        )

        DispatchQueue.main.async { [weak self] in
            let appState = UIApplication.shared.applicationState
            let label: String
            switch appState {
            case .active: label = "FG"
            case .inactive: label = "INACT"
            case .background: label = "BG"
            @unknown default: label = "UNK"
            }
            self?.updateCachedAppState(label)
        }
    }

    @MainActor
    func logLaunchHeader() {
        guard !hasLoggedSessionHeader else { return }
        hasLoggedSessionHeader = true

        let info = Bundle.main.infoDictionary ?? [:]
        let bundleId = Bundle.main.bundleIdentifier ?? "unknown"
        let version = (info["CFBundleShortVersionString"] as? String) ?? "?"
        let build = (info["CFBundleVersion"] as? String) ?? "?"
        let device = UIDevice.current
        let bgRefresh = Self.backgroundRefreshLabel(UIApplication.shared.backgroundRefreshStatus)
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let audioSession = AVAudioSession.sharedInstance()

        var activitySummary = "ActivityKit=unavailable"
        #if canImport(ActivityKit)
        let auth = ActivityAuthorizationInfo()
        let existing = Activity<ModDownloadActivityAttributes>.activities
        let existingDesc = existing.map { "\($0.id):\(Self.activityStateLabel($0.activityState))" }.joined(separator: ",")
        activitySummary = "areActivitiesEnabled=\(auth.areActivitiesEnabled) frequentPushesEnabled=\(auth.frequentPushesEnabled) existing=[\(existingDesc)]"
        #endif

        log("SESSION", "========== SESSION START ==========")
        log("SESSION", "App=\(bundleId) v\(version) (\(build)) iOS=\(device.systemVersion) model=\(device.model)")
        log("SESSION", "bgRefresh=\(bgRefresh) lowPower=\(lowPower) audioCat=\(audioSession.category.rawValue) otherAudio=\(audioSession.isOtherAudioPlaying)")
        log("SESSION", "LiveActivity: \(activitySummary)")
    }

    func log(_ category: String, _ message: String) {
        let appState = currentAppStateLabel
        let now = Date()
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            let ts = self.timestampFormatter.string(from: now)
            let cleanMsg = message.replacingOccurrences(of: "\n", with: " | ")
            let line = "[\(ts)] [\(appState)] [\(category)] \(cleanMsg)\n"
            self.appendLine(line)
        }
    }

    func readLogText(maxBytes: Int = 180_000) -> String {
        ioQueue.sync {
            guard let data = try? Data(contentsOf: logFileURL), !data.isEmpty else {
                return ""
            }
            let slice: Data
            if data.count > maxBytes {
                slice = data.suffix(maxBytes)
            } else {
                slice = data
            }
            return String(decoding: slice, as: UTF8.self)
        }
    }

    func fileSizeDescription() -> String {
        ioQueue.sync {
            let attrs = try? FileManager.default.attributesOfItem(atPath: logFileURL.path)
            let size = (attrs?[.size] as? Int64) ?? 0
            return ModIniParser.formatBytes(size)
        }
    }

    func clearLog() {
        ioQueue.sync {
            try? Data().write(to: logFileURL, options: .atomic)
        }
        hasLoggedSessionHeader = false
        log("LOG", "Log cleared by user")
        Task { @MainActor in
            self.logLaunchHeader()
        }
    }

    private func appendLine(_ line: String) {
        guard let bytes = line.data(using: .utf8) else { return }
        let fm = FileManager.default
        if !fm.fileExists(atPath: logFileURL.path) {
            try? bytes.write(to: logFileURL, options: .atomic)
            return
        }

        if let handle = try? FileHandle(forWritingTo: logFileURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: bytes)
        } else {
            try? bytes.write(to: logFileURL, options: .atomic)
        }

        if let attrs = try? fm.attributesOfItem(atPath: logFileURL.path),
           let size = attrs[.size] as? Int,
           size > Self.maxFileBytes,
           let full = try? Data(contentsOf: logFileURL) {
            let tail = full.suffix(Self.keepTailBytes)
            // Trim to first newline so the top line is not cut mid-sentence
            let trimmed: Data
            if let nlIdx = tail.firstIndex(of: 0x0A), nlIdx < tail.endIndex {
                trimmed = tail[tail.index(after: nlIdx)...]
            } else {
                trimmed = tail
            }
            let banner = Data("[... older log lines trimmed ...]\n".utf8)
            var out = Data(capacity: banner.count + trimmed.count)
            out.append(banner)
            out.append(trimmed)
            try? out.write(to: logFileURL, options: .atomic)
        }
    }

    static func formatBackgroundTimeRemaining(_ seconds: TimeInterval) -> String {
        if seconds > 100_000 || seconds.isInfinite {
            return "unlimited"
        }
        return String(format: "%.1fs", max(0, seconds))
    }

    static func backgroundRefreshLabel(_ status: UIBackgroundRefreshStatus) -> String {
        switch status {
        case .available: return "available"
        case .denied: return "denied"
        case .restricted: return "restricted"
        @unknown default: return "unknown"
        }
    }

    #if canImport(ActivityKit)
    static func activityStateLabel(_ state: ActivityState) -> String {
        switch state {
        case .active: return "active"
        case .ended: return "ended"
        case .dismissed: return "dismissed"
        case .stale: return "stale"
        @unknown default: return "unknown"
        }
    }
    #endif
}
