import Foundation

struct ModConfigEnumMember: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let display: String
}

struct ModConfigEnum: Equatable {
    let name: String
    let members: [ModConfigEnumMember]
}

struct ModConfigProperty: Identifiable, Equatable {
    var id: String { "\(groupName).\(name)" }
    let groupName: String
    let name: String
    let display: String
    let type: String
    let defaultValue: String
    let minValue: Double?
    let maxValue: Double?
    let helpText: String
}

struct ModConfigGroup: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let display: String
    let properties: [ModConfigProperty]
}

struct ModConfigSchema: Equatable {
    let groups: [ModConfigGroup]
    let enums: [String: ModConfigEnum]

    var isEmpty: Bool {
        groups.allSatisfy { $0.properties.isEmpty }
    }

    func enumDefinition(for typeName: String) -> ModConfigEnum? {
        if let exact = enums[typeName] { return exact }
        return enums.first(where: { $0.key.caseInsensitiveCompare(typeName) == .orderedSame })?.value
    }

    func defaultValuesMap() -> [String: [String: String]] {
        var result: [String: [String: String]] = [:]
        for group in groups {
            var groupMap: [String: String] = [:]
            for prop in group.properties {
                if !prop.defaultValue.isEmpty {
                    groupMap[prop.name] = prop.defaultValue
                } else if let enumDef = enumDefinition(for: prop.type), let first = enumDef.members.first {
                    groupMap[prop.name] = first.name
                } else if prop.type.lowercased() == "bool" {
                    groupMap[prop.name] = "False"
                } else {
                    groupMap[prop.name] = ""
                }
            }
            result[group.name] = groupMap
        }
        return result
    }
}

/// Parses SonicRetro SA Mod Manager `configschema.xml`, reads `config.ini` / `mod.ini`,
/// and writes both `config.ini` and synced `IncludeDir*` keys in `mod.ini` for ShadowRecomp / EdgyiOS.
enum ModConfigSchemaIO {
    static func schemaFileURL(in modFolder: URL) -> URL? {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(atPath: modFolder.path) else { return nil }
        guard let match = items.first(where: { $0.lowercased() == "configschema.xml" }) else { return nil }
        return modFolder.appendingPathComponent(match)
    }

    static func hasConfigSchema(in modFolder: URL) -> Bool {
        schemaFileURL(in: modFolder) != nil
    }

    static func parseSchema(at url: URL) -> ModConfigSchema? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return parseSchema(data: data)
    }

    static func parseSchema(data: Data) -> ModConfigSchema? {
        let delegate = ConfigSchemaXMLDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { return nil }
        let schema = ModConfigSchema(groups: delegate.groups, enums: delegate.enums)
        return schema.isEmpty ? nil : schema
    }

    /// Loads current values: schema defaults -> mod.ini (`IncludeDir*` / `[Group]`) -> config.ini -> pending overrides.
    static func loadCurrentValues(
        modFolder: URL,
        schema: ModConfigSchema,
        pendingOverrides: [String: [String: String]]? = nil
    ) -> [String: [String: String]] {
        var values = schema.defaultValuesMap()

        // Overlay mod.ini values (e.g., IncludeDir0=Default under [Config] or flat)
        if let modIniURL = findFileCaseInsensitive(named: "mod.ini", in: modFolder),
           let modIniText = try? String(contentsOf: modIniURL, encoding: .utf8) {
            let parsedModIni = parseIniSections(modIniText)
            let flatConfig = parsedModIni["config"] ?? [:]
            let rootKeys = parsedModIni[""] ?? [:]
            for group in schema.groups {
                let sectionDict = parsedModIni[group.name.lowercased()] ?? [:]
                for prop in group.properties {
                    let keyLow = prop.name.lowercased()
                    if let val = sectionDict[keyLow] {
                        values[group.name, default: [:]][prop.name] = val
                    } else if keyLow.hasPrefix("includedir"), let val = flatConfig[keyLow] ?? rootKeys[keyLow] {
                        values[group.name, default: [:]][prop.name] = val
                    }
                }
            }
        }

        // Overlay config.ini values (highest on-disk precedence)
        if let configIniURL = findFileCaseInsensitive(named: "config.ini", in: modFolder),
           let configText = try? String(contentsOf: configIniURL, encoding: .utf8) {
            let parsedConfig = parseIniSections(configText)
            for group in schema.groups {
                let sectionDict = parsedConfig[group.name.lowercased()] ?? [:]
                for prop in group.properties {
                    if let val = sectionDict[prop.name.lowercased()] {
                        values[group.name, default: [:]][prop.name] = val
                    }
                }
            }
        }

        // Overlay unsaved in-memory staged changes if any
        if let overrides = pendingOverrides {
            for (groupName, props) in overrides {
                for (propName, val) in props {
                    values[groupName, default: [:]][propName] = val
                }
            }
        }

        return values
    }

    /// Writes `<modFolder>/config.ini` and syncs any `IncludeDir*` (or folder-switching enum) properties into `<modFolder>/mod.ini`.
    static func saveConfigValues(
        _ values: [String: [String: String]],
        modFolder: URL,
        schema: ModConfigSchema
    ) throws {
        // 1. Write config.ini
        var iniLines: [String] = []
        for group in schema.groups {
            iniLines.append("[\(group.name)]")
            for prop in group.properties {
                let rawVal = values[group.name]?[prop.name] ?? prop.defaultValue
                iniLines.append("\(prop.name)=\(rawVal)")
            }
            iniLines.append("")
        }
        let configURL = modFolder.appendingPathComponent("config.ini")
        let configText = iniLines.joined(separator: "\n")
        try configText.write(to: configURL, atomically: true, encoding: .utf8)

        // 2. Sync IncludeDir* and matching mod.ini keys so ShadowRecomp ModLoader mounts the chosen subfolder
        guard let modIniURL = findFileCaseInsensitive(named: "mod.ini", in: modFolder),
              let existingModIni = try? String(contentsOf: modIniURL, encoding: .utf8) else {
            return
        }

        var includeDirUpdates: [(key: String, value: String)] = []
        let fm = FileManager.default
        var subdirsByLower: [String: String] = [:]
        for item in ((try? fm.contentsOfDirectory(at: modFolder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []) {
            if (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                let name = item.lastPathComponent
                subdirsByLower[name.lowercased()] = name
            }
        }

        for group in schema.groups {
            for prop in group.properties {
                let rawVal = values[group.name]?[prop.name] ?? prop.defaultValue
                let resolvedVal = subdirsByLower[rawVal.lowercased()] ?? rawVal
                if prop.name.lowercased().hasPrefix("includedir") {
                    includeDirUpdates.append((prop.name, resolvedVal))
                } else if let enumDef = schema.enumDefinition(for: prop.type),
                          !enumDef.members.isEmpty,
                          enumDef.members.contains(where: { subdirsByLower[$0.name.lowercased()] != nil }),
                          existingModIni.lowercased().contains("includedir0=") {
                    includeDirUpdates.append(("IncludeDir0", resolvedVal))
                }
            }
        }

        guard !includeDirUpdates.isEmpty else { return }

        let updatedModIni = applyIncludeDirUpdates(to: existingModIni, updates: includeDirUpdates)
        try updatedModIni.write(to: modIniURL, atomically: true, encoding: .utf8)
    }

    private static func applyIncludeDirUpdates(to modIni: String, updates: [(key: String, value: String)]) -> String {
        var lines = modIni.components(separatedBy: .newlines)
        // Drop single trailing empty line to re-add cleanly at end
        if lines.last == "" { lines.removeLast() }

        var remaining = Dictionary(uniqueKeysWithValues: updates.map { ($0.key.lowercased(), $0) })

        for idx in lines.indices {
            let trimmed = lines[idx].trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix(";") || trimmed.hasPrefix("#") || trimmed.hasPrefix("[") {
                continue
            }
            guard let eq = trimmed.firstIndex(of: "=") else { continue }
            let key = String(trimmed[..<eq]).trimmingCharacters(in: .whitespaces).lowercased()
            if let update = remaining.removeValue(forKey: key) {
                lines[idx] = "\(update.key)=\(update.value)"
            }
        }

        if !remaining.isEmpty {
            let sortedLeftovers = remaining.values.sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
            if let configHeaderIdx = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).lowercased() == "[config]" }) {
                var insertAt = configHeaderIdx + 1
                for item in sortedLeftovers {
                    lines.insert("\(item.key)=\(item.value)", at: insertAt)
                    insertAt += 1
                }
            } else {
                lines.append("")
                lines.append("[Config]")
                for item in sortedLeftovers {
                    lines.append("\(item.key)=\(item.value)")
                }
            }
        }

        return lines.joined(separator: "\n") + "\n"
    }

    private static func findFileCaseInsensitive(named target: String, in folder: URL) -> URL? {
        let lower = target.lowercased()
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: folder.path),
              let match = items.first(where: { $0.lowercased() == lower }) else {
            return nil
        }
        return folder.appendingPathComponent(match)
    }

    private static func parseIniSections(_ content: String) -> [String: [String: String]] {
        var sections: [String: [String: String]] = [:]
        var currentSection = ""
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix(";") || line.hasPrefix("#") { continue }
            if line.hasPrefix("[") && line.hasSuffix("]") && line.count >= 2 {
                currentSection = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces).lowercased()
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
            sections[currentSection, default: [:]][key] = value
        }
        return sections
    }
}

private final class ConfigSchemaXMLDelegate: NSObject, XMLParserDelegate {
    var groups: [ModConfigGroup] = []
    var enums: [String: ModConfigEnum] = [:]

    private var currentGroupName: String?
    private var currentGroupDisplay: String?
    private var currentGroupProps: [ModConfigProperty] = []

    private var currentPropName: String?
    private var currentPropDisplay: String?
    private var currentPropType: String?
    private var currentPropDefault: String = ""
    private var currentPropMin: Double?
    private var currentPropMax: Double?
    private var capturingHelpText: Bool = false
    private var currentHelpTextBuffer: String = ""

    private var currentEnumName: String?
    private var currentEnumMembers: [ModConfigEnumMember] = []

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let tag = elementName.lowercased()
        let attrs = Dictionary(uniqueKeysWithValues: attributeDict.map { ($0.key.lowercased(), $0.value) })

        switch tag {
        case "group":
            let name = attrs["name"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Main"
            let display = attrs["display"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? attrs["displayname"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? name
            currentGroupName = name
            currentGroupDisplay = display.isEmpty ? name : display
            currentGroupProps = []

        case "property":
            let name = attrs["name"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let display = attrs["display"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? attrs["displayname"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? name
            currentPropName = name
            currentPropDisplay = display.isEmpty ? name : display
            currentPropType = attrs["type"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "string"
            currentPropDefault = attrs["defaultvalue"] ?? attrs["default"] ?? ""
            currentPropMin = attrs["minvalue"].flatMap { Double($0) }
            currentPropMax = attrs["maxvalue"].flatMap { Double($0) }
            currentHelpTextBuffer = ""

        case "helptext":
            capturingHelpText = true
            currentHelpTextBuffer = ""

        case "enum":
            currentEnumName = attrs["name"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            currentEnumMembers = []

        case "enummember":
            if let memberName = attrs["name"], !memberName.isEmpty {
                let display = attrs["display"] ?? attrs["displayname"] ?? memberName
                currentEnumMembers.append(
                    ModConfigEnumMember(
                        name: memberName,
                        display: display.isEmpty ? memberName : display
                    )
                )
            }

        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if capturingHelpText {
            currentHelpTextBuffer += string
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let tag = elementName.lowercased()
        switch tag {
        case "helptext":
            capturingHelpText = false

        case "property":
            if let groupName = currentGroupName,
               let propName = currentPropName,
               !propName.isEmpty {
                let help = currentHelpTextBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
                currentGroupProps.append(
                    ModConfigProperty(
                        groupName: groupName,
                        name: propName,
                        display: currentPropDisplay ?? propName,
                        type: currentPropType ?? "string",
                        defaultValue: currentPropDefault,
                        minValue: currentPropMin,
                        maxValue: currentPropMax,
                        helpText: help
                    )
                )
            }
            currentPropName = nil
            currentPropDisplay = nil
            currentPropType = nil
            currentPropDefault = ""
            currentPropMin = nil
            currentPropMax = nil
            currentHelpTextBuffer = ""

        case "group":
            if let groupName = currentGroupName {
                groups.append(
                    ModConfigGroup(
                        name: groupName,
                        display: currentGroupDisplay ?? groupName,
                        properties: currentGroupProps
                    )
                )
            }
            currentGroupName = nil
            currentGroupDisplay = nil
            currentGroupProps = []

        case "enum":
            if let enumName = currentEnumName, !enumName.isEmpty {
                enums[enumName] = ModConfigEnum(name: enumName, members: currentEnumMembers)
            }
            currentEnumName = nil
            currentEnumMembers = []

        default:
            break
        }
    }
}
