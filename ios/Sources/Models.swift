import Foundation

struct GamePortInfo: Identifiable, Equatable {
    let id: String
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
    var enabled: Bool
    var hasDllWarning: Bool
    var gameBananaId: Int?
}

struct ShadowCodeRecord: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let category: String
    let descriptionText: String
    var enabled: Bool
}

struct BackupSnapshotRecord: Identifiable, Codable, Equatable {
    let id: String
    let createdAt: Date
    let label: String
    let isOriginal: Bool
    let enabledMods: [String]
    let enabledCodes: [String]
    let modOrder: [String]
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
    let mayContainDll: Bool
}

struct GBModDetail: Equatable {
    let summary: GBModSummary
    let descriptionText: String
    let files: [GBModFile]
}

struct ParsedModIni {
    var name: String
    var author: String
    var version: String
    var descriptionText: String
    var category: String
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

    static func serialize(name: String, author: String, version: String, descriptionText: String, category: String, gameBananaId: Int?) -> String {
        var lines = [
            "Name=\(name)",
            "Author=\(author)",
            "Version=\(version)",
            "Description=\(descriptionText.replacingOccurrences(of: "\n", with: " ").prefix(200))",
            "Category=\(category)",
            "IncludeDir0=."
        ]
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
}
