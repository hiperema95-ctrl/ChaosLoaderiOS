import Foundation

enum AppFlowStep: Equatable {
    case gameSelect
    case installedMods
    case catalog
}

enum ManagedGameID: String, CaseIterable, Identifiable, Codable {
    case edgyios
    case kronosios

    var id: String { rawValue }

    var title: String {
        switch self {
        case .edgyios: return "EdgyiOS"
        case .kronosios: return "KronosiOS"
        }
    }

    var uppercaseTitle: String {
        title.uppercased()
    }

    var subtitle: String {
        switch self {
        case .edgyios: return "Shadow The Hedgehog Recompiled · iOS"
        case .kronosios: return "Sonic '06 Recompiled (MarathonRecomp) · iOS"
        }
    }

    var engine: String {
        switch self {
        case .edgyios: return "FoxWorkshop/ShadowRecomp · SA Mod Manager"
        case .kronosios: return "sonicnext-dev/MarathonRecomp · Mod Loader"
        }
    }

    /// Persistent workspace folder inside Documents/. EdgyiOS keeps its legacy path for backwards compatibility.
    var workspaceSubpath: String {
        switch self {
        case .edgyios: return "EdgyiOS_Workspace/ShadowRecomp"
        case .kronosios: return "KronosiOS_Workspace/MarathonRecomp"
        }
    }

    var exportFolderPath: String {
        switch self {
        case .edgyios: return "EdgyiOS → ShadowRecomp"
        case .kronosios: return "KronosiOS → MarathonRecomp"
        }
    }

    /// GameBanana catalog IDs fetched for this game (KronosiOS merges MarathonRecomp 23176 + Sonic '06 6836).
    var catalogGameIds: [Int] {
        switch self {
        case .edgyios: return [26416]
        case .kronosios: return [23176, 6836]
        }
    }

    var primaryGameBananaId: Int {
        catalogGameIds.first ?? 26416
    }

    var logoURL: URL? {
        switch self {
        case .edgyios:
            return URL(string: "https://raw.githubusercontent.com/hiperema95-ctrl/edgyios/main/ios/AppIcon.jpg")
        case .kronosios:
            return URL(string: "https://raw.githubusercontent.com/hiperema95-ctrl/KronosiOS/main/ios/AppIcon.jpg")
        }
    }

    var fallbackSystemIcon: String {
        switch self {
        case .edgyios: return "bolt.shield.fill"
        case .kronosios: return "clock.arrow.circlepath"
        }
    }
}

struct GamePortInfo: Identifiable, Equatable {
    let id: String
    let gameId: ManagedGameID
    let title: String
    let subtitle: String
    let engine: String
    let isActive: Bool
    let gameBananaId: Int
    let liveContainerPathHint: String
}

struct InstalledModRecord: Identifiable, Codable, Equatable {
    var id: String { folderName }
    let folderName: String
    var name: String
    var author: String
    var version: String
    var descriptionText: String
    var category: String
    var modId: String?
    var enabled: Bool
    var hasDllWarning: Bool
    var hasPlayableAssets: Bool
    var fileCount: Int = 0
    var hasModIni: Bool = true
    var hasConfigSchema: Bool = false
    var gameBananaId: Int?
}

struct InstalledArchiveResult: Equatable, Sendable {
    let folderName: String
    let copiedFiles: Int
    let hasModIni: Bool
    let hasPlayableAssets: Bool
    let destinationPath: String
}

struct ShadowCodeRecord: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let category: String
    let descriptionText: String
    var enabled: Bool
}

struct DownloadProgressInfo: Equatable {
    let modId: Int
    let modName: String
    let filename: String
    let phase: String
    let progress: Double // 0.0 ... 1.0
    let downloadedBytes: Int64
    let totalBytes: Int64
    let bytesPerSecond: Double
    let isFinished: Bool
    let errorMessage: String?

    var percent: Int {
        max(0, min(100, Int((progress * 100.0).rounded())))
    }
}

enum DownloadTaskStatus: String, Equatable {
    case downloading
    case extracting
    case queued
    case paused
    case completed
    case failed
}

struct DownloadQueueItem: Identifiable, Equatable {
    let id: UUID
    let targetGame: ManagedGameID
    let summary: GBModSummary
    let file: GBModFile
    var status: DownloadTaskStatus
    var phase: String
    var progress: Double // 0.0 ... 1.0
    var downloadedBytes: Int64
    var totalBytes: Int64
    var bytesPerSecond: Double
    var errorMessage: String?

    var percent: Int {
        max(0, min(100, Int((progress * 100.0).rounded())))
    }

    var isActiveTransfer: Bool {
        status == .downloading || status == .extracting
    }

    var isFinished: Bool {
        status == .completed || status == .failed
    }
}

struct DownloadAggregateSummary: Equatable {
    let averageProgress: Double
    let averagePercent: Int
    let activeCount: Int
    let totalBatchCount: Int
    let completedCount: Int
    let downloadingCount: Int
    let queuedCount: Int
    let pausedCount: Int
    let totalBytesPerSecond: Double
    let downloadedBytes: Int64
    let totalBytes: Int64
    let primaryModName: String
    let primaryFilename: String
    let primaryPhase: String
    let isAllPaused: Bool
    let isAllFinished: Bool
    let hasError: Bool
}

enum DownloadQueueAggregator {
    /// Computes aggregate progress across all active/queued/paused/completed downloads in the current batch
    /// so Dynamic Island and the queue header display the true average percentage across multiple downloads.
    static func summarize(_ queue: [DownloadQueueItem]) -> DownloadAggregateSummary? {
        guard !queue.isEmpty else { return nil }

        let tracked = queue.filter { $0.status != .failed }
        let downloadingCount = queue.filter { $0.status == .downloading || $0.status == .extracting }.count
        let queuedCount = queue.filter { $0.status == .queued }.count
        let pausedCount = queue.filter { $0.status == .paused }.count
        let completedCount = queue.filter { $0.status == .completed }.count
        let activeCount = downloadingCount + queuedCount + pausedCount
        let totalBatchCount = tracked.isEmpty ? queue.count : tracked.count

        let progressSum = tracked.reduce(0.0) { acc, item in
            let p: Double = item.status == .completed ? 1.0 : max(0.0, min(1.0, item.progress))
            return acc + p
        }
        let averageProgress = tracked.isEmpty ? 0.0 : max(0.0, min(1.0, progressSum / Double(tracked.count)))
        let averagePercent = max(0, min(100, Int((averageProgress * 100.0).rounded())))

        let totalBytesPerSecond = queue
            .filter { $0.status == .downloading }
            .reduce(0.0) { $0 + max(0.0, $1.bytesPerSecond) }

        let downloadedBytes = tracked.reduce(Int64(0)) { acc, item in
            if item.status == .completed {
                return acc + max(item.downloadedBytes, item.totalBytes)
            }
            return acc + max(Int64(0), item.downloadedBytes)
        }
        let totalBytes = tracked.reduce(Int64(0)) { acc, item in
            return acc + max(item.totalBytes, item.downloadedBytes)
        }

        let primary = queue.first(where: { $0.status == .downloading || $0.status == .extracting })
            ?? queue.first(where: { $0.status == .queued })
            ?? queue.first(where: { $0.status == .paused })
            ?? queue.first!

        let isAllPaused = activeCount > 0 && downloadingCount == 0 && queuedCount == 0 && pausedCount > 0
        let isAllFinished = activeCount == 0
        let hasError = isAllFinished && queue.allSatisfy { $0.status == .failed }

        return DownloadAggregateSummary(
            averageProgress: averageProgress,
            averagePercent: averagePercent,
            activeCount: activeCount,
            totalBatchCount: totalBatchCount,
            completedCount: completedCount,
            downloadingCount: downloadingCount,
            queuedCount: queuedCount,
            pausedCount: pausedCount,
            totalBytesPerSecond: totalBytesPerSecond,
            downloadedBytes: downloadedBytes,
            totalBytes: totalBytes,
            primaryModName: primary.summary.name,
            primaryFilename: primary.file.filename,
            primaryPhase: primary.phase,
            isAllPaused: isAllPaused,
            isAllFinished: isAllFinished,
            hasError: hasError
        )
    }
}

struct GBModSummary: Identifiable, Equatable {
    let id: Int
    let modelName: String
    let name: String
    let author: String
    let category: String
    let likes: Int
    let thumbnailUrl: String?
    let profileUrl: String
}

struct GBModFile: Identifiable, Equatable {
    let id: Int
    let filename: String
    let filesize: Int
    let descriptionText: String
    let downloadUrl: String
    let isZip: Bool
    let isSevenZip: Bool
    let isRar: Bool
    let mayContainDll: Bool
}

struct GBModDetail: Identifiable, Equatable {
    var id: Int { summary.id }
    let summary: GBModSummary
    let descriptionText: String
    let screenshots: [String]
    let files: [GBModFile]
}

struct ParsedModIni {
    var name: String
    var author: String
    var version: String
    var descriptionText: String
    var category: String
    var modId: String?
    var dllFile: String?
    var gameBananaId: Int?
}

enum ModIniParser {
    static func parse(_ content: String, fallbackFolder: String) -> ParsedModIni {
        var result = ParsedModIni(
            name: fallbackFolder.replacingOccurrences(of: "_", with: " "),
            author: "Community",
            version: "1.0",
            descriptionText: "",
            category: "Mod",
            modId: nil,
            dllFile: nil,
            gameBananaId: nil
        )

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix(";") || line.hasPrefix("#") || (line.hasPrefix("[") && line.hasSuffix("]")) {
                continue
            }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<eq]).trimmingCharacters(in: .whitespaces).lowercased()
            var value = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if (value.hasPrefix("\"") && value.hasSuffix("\"")) || (value.hasPrefix("'") && value.hasSuffix("'")) {
                if value.count >= 2 {
                    value = String(value.dropFirst().dropLast())
                }
            }
            switch key {
            case "name", "title":
                if !value.isEmpty { result.name = value }
            case "author":
                if !value.isEmpty { result.author = value }
            case "version":
                if !value.isEmpty { result.version = value }
            case "description":
                result.descriptionText = value
            case "category":
                if !value.isEmpty { result.category = value }
            case "modid":
                if !value.isEmpty { result.modId = value }
            case "dllfile":
                if !value.isEmpty { result.dllFile = value }
            case "gamebananaitemid", "itemid":
                if let num = Int(value), num > 0 { result.gameBananaId = num }
            default:
                break
            }
        }
        return result
    }

    static func serialize(name: String, author: String, version: String, descriptionText: String, category: String, modId: String? = nil, gameBananaId: Int?) -> String {
        var lines = [
            "Name=\(name)",
            "Author=\(author)",
            "Version=\(version)",
            "Description=\(descriptionText.replacingOccurrences(of: "\n", with: " ").prefix(200))",
            "Category=\(category)",
            "IncludeDir0=."
        ]
        if let mid = modId, !mid.isEmpty {
            lines.append("ModID=\(mid)")
        }
        if let gbId = gameBananaId {
            lines.append("GameBananaItemId=\(gbId)")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func sanitizeFolderName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._- "))
        let filtered = String(raw.unicodeScalars.filter { allowed.contains($0) })
        let underscored = filtered
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "_")
        let trimmed = underscored.trimmingCharacters(in: CharacterSet(charactersIn: "._-"))
        return trimmed.isEmpty ? "Custom_Mod" : String(trimmed.prefix(64))
    }

    static func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 B" }
        let kb = Double(bytes) / 1024.0
        if kb < 1024.0 { return String(format: "%.1f KB", kb) }
        return String(format: "%.2f MB", kb / 1024.0)
    }

    static func formatSpeed(_ bytesPerSecond: Double) -> String {
        guard bytesPerSecond.isFinite, bytesPerSecond > 0 else { return "0 KB/s" }
        let kb = bytesPerSecond / 1024.0
        if kb < 1.0 { return "\(Int(bytesPerSecond.rounded())) B/s" }
        if kb < 1024.0 { return String(format: "%.0f KB/s", kb) }
        return String(format: "%.2f MB/s", kb / 1024.0)
    }
}

struct OneClickModLink: Equatable {
    let downloadUrl: String
    let fileId: Int?
    let itemType: String
    let itemId: Int?
    let targetGame: ManagedGameID
}

enum OneClickInstallParser {
    /// Parses GameBanana 1-Click URLs for EdgyiOS (`shthrmm:`) and KronosiOS (`sonic06mm:`, `hedgemm:`), e.g.:
    /// - `shthrmm:https://gamebanana.com/mmdl/1900841,gb_itemtype:Mod,gb_itemid:741459`
    /// - `sonic06mm://https://gamebanana.com/mmdl/1870843,Mod,616041`
    /// - `hedgemm:https://gamebanana.com/mmdl/1870843,Mod,616041`
    static func parse(_ rawInput: String) -> OneClickModLink? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let decoded = trimmed.removingPercentEncoding ?? trimmed
        let lower = decoded.lowercased()

        let matchedPrefix: String
        let targetGame: ManagedGameID
        if lower.hasPrefix("shthrmm:") {
            matchedPrefix = "shthrmm:"
            targetGame = .edgyios
        } else if lower.hasPrefix("sonic06mm:") {
            matchedPrefix = "sonic06mm:"
            targetGame = .kronosios
        } else if lower.hasPrefix("hedgemm:") {
            matchedPrefix = "hedgemm:"
            targetGame = .kronosios
        } else {
            return nil
        }

        var payload = String(decoded.dropFirst(matchedPrefix.count))
        if payload.lowercased().hasPrefix("//http://") || payload.lowercased().hasPrefix("//https://") {
            payload = String(payload.dropFirst(2))
        }

        let segments = payload
            .split(separator: ",", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }

        guard let rawDownload = segments.first, !rawDownload.isEmpty else { return nil }
        let normalizedUrlString: String
        if rawDownload.lowercased().hasPrefix("http://") {
            normalizedUrlString = "https://" + rawDownload.dropFirst("http://".count)
        } else {
            normalizedUrlString = rawDownload
        }

        guard let parsedUrl = URL(string: normalizedUrlString),
              let scheme = parsedUrl.scheme?.lowercased(),
              scheme == "https",
              let host = parsedUrl.host?.lowercased(),
              host == "gamebanana.com" || host.hasSuffix(".gamebanana.com") else {
            return nil
        }

        var itemType = "Mod"
        var itemId: Int? = nil

        for (index, token) in segments.dropFirst().enumerated() {
            let lowerToken = token.lowercased()
            if lowerToken.hasPrefix("gb_itemtype:") {
                let candidate = String(token.dropFirst("gb_itemtype:".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty, candidate.allSatisfy({ $0.isLetter }) {
                    itemType = candidate
                }
            } else if lowerToken.hasPrefix("gb_itemid:") {
                let candidate = String(token.dropFirst("gb_itemid:".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let num = Int(candidate), num > 0 {
                    itemId = num
                }
            } else if index == 0, token.allSatisfy({ $0.isLetter }), !token.isEmpty {
                itemType = token
            } else if let num = Int(token), num > 0, itemId == nil {
                itemId = num
            }
        }

        var fileId: Int? = nil
        let pathParts = parsedUrl.pathComponents.filter { $0 != "/" }
        if pathParts.count >= 2 {
            let marker = pathParts[pathParts.count - 2].lowercased()
            if marker == "mmdl" || marker == "dl", let num = Int(pathParts[pathParts.count - 1]), num > 0 {
                fileId = num
            }
        }

        return OneClickModLink(
            downloadUrl: parsedUrl.absoluteString,
            fileId: fileId,
            itemType: itemType,
            itemId: itemId,
            targetGame: targetGame
        )
    }
}

