import Foundation
#if canImport(ActivityKit)
import ActivityKit

struct ModDownloadActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var phase: String
        var progress: Double
        var downloadedBytes: Int64
        var totalBytes: Int64
        var bytesPerSecond: Double
        var isFinished: Bool
        var hasError: Bool
    }

    var modName: String
    var filename: String
}
#endif
