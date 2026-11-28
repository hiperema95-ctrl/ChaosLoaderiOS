import Foundation
#if canImport(ActivityKit)
import ActivityKit

struct ModDownloadActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var activeModName: String
        var filename: String
        var phase: String
        var progress: Double // Aggregate average across active/batch downloads (0.0 ... 1.0)
        var downloadedBytes: Int64
        var totalBytes: Int64
        var bytesPerSecond: Double
        var activeCount: Int
        var totalCount: Int
        var isPaused: Bool
        var isFinished: Bool
        var hasError: Bool
        var estimatedStartDate: Date? = nil
        var estimatedEndDate: Date? = nil
    }

    var sessionId: String
}
#endif
