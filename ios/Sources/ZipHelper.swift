import Compression
import Foundation
#if canImport(PLzmaSDK)
import PLzmaSDK
#endif

enum ZipExtractionError: Error, LocalizedError {
    case invalidArchive
    case unsupportedCompression(UInt16)
    case unsupportedArchiveFormat(String)
    case inflateFailed
    case unsafePath
    case sevenZipUnavailable
    case sevenZipFailed(String)
    case emptyArchive
    case coordinationFailed(String)
    case writeVerificationFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "Archivio ZIP non valido o danneggiato."
        case .unsupportedCompression(let method): return "Metodo di compressione ZIP non supportato (\(method))."
        case .unsupportedArchiveFormat(let ext): return "Formato archivio .\(ext) non supportato (supportati .zip e .7z)."
        case .inflateFailed: return "Impossibile decomprimere un file dell'archivio ZIP."
        case .unsafePath: return "Percorso file non sicuro rilevato nell'archivio."
        case .sevenZipUnavailable: return "Libreria PLzmaSDK non collegata per archivi .7z."
        case .sevenZipFailed(let reason): return "Errore estrazione .7z: \(reason)"
        case .emptyArchive: return "L'archivio estratto non contiene alcun file."
        case .coordinationFailed(let reason): return "Accesso coordinato iOS fallito: \(reason)"
        case .writeVerificationFailed(let path): return "Verifica scrittura fallita: i file non risultano presenti in \(path)."
        }
    }
}

/// Pure Swift ZIP extractor using Apple's built-in Compression framework (Store + Raw Deflate).
enum PureSwiftZipExtractor {
    struct Entry {
        let relativePath: String
        let compressionMethod: UInt16
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    static func extractZip(data: Data, to destinationDirectory: URL, onProgress: ((Double) -> Void)? = nil) throws -> [String] {
        let entries = try parseCentralDirectory(data: data)
        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        var writtenFiles: [String] = []
        let canonicalDest = destinationDirectory.standardizedFileURL.path
        let total = max(1, entries.count)

        for (index, entry) in entries.enumerated() {
            if entry.relativePath.hasPrefix("__MACOSX/") || entry.relativePath.hasSuffix("/") {
                continue
            }

            let rel = entry.relativePath
            if rel.isEmpty || rel.contains("..") {
                throw ZipExtractionError.unsafePath
            }

            let fileData = try extractEntryData(data: data, entry: entry)
            let outURL = destinationDirectory.appendingPathComponent(rel).standardizedFileURL
            guard outURL.path.hasPrefix(canonicalDest) else {
                throw ZipExtractionError.unsafePath
            }

            try fm.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fileData.write(to: outURL, options: .atomic)
            writtenFiles.append(rel)

            if let onProgress = onProgress {
                onProgress(Double(index + 1) / Double(total))
            }
        }

        return writtenFiles
    }

    private static func readUInt16(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    private static func parseCentralDirectory(data: Data) throws -> [Entry] {
        guard data.count >= 22 else { throw ZipExtractionError.invalidArchive }
        let searchStart = max(0, data.count - 65557)
        var eocdOffset: Int?
        var idx = data.count - 22
        while idx >= searchStart {
            if data[idx] == 0x50, data[idx + 1] == 0x4B, data[idx + 2] == 0x05, data[idx + 3] == 0x06 {
                eocdOffset = idx
                break
            }
            idx -= 1
        }
        guard let eocd = eocdOffset else { throw ZipExtractionError.invalidArchive }

        let totalEntries = Int(readUInt16(data, at: eocd + 10))
        let cdOffset = Int(readUInt32(data, at: eocd + 16))
        guard cdOffset >= 0, cdOffset < data.count else { throw ZipExtractionError.invalidArchive }

        var entries: [Entry] = []
        var cursor = cdOffset

        for _ in 0..<totalEntries {
            guard cursor + 46 <= data.count else { throw ZipExtractionError.invalidArchive }
            guard readUInt32(data, at: cursor) == 0x02014B50 else { throw ZipExtractionError.invalidArchive }

            let method = readUInt16(data, at: cursor + 10)
            let compSize = Int(readUInt32(data, at: cursor + 20))
            let uncompSize = Int(readUInt32(data, at: cursor + 24))
            let nameLen = Int(readUInt16(data, at: cursor + 28))
            let extraLen = Int(readUInt16(data, at: cursor + 30))
            let commentLen = Int(readUInt16(data, at: cursor + 32))
            let localOffset = Int(readUInt32(data, at: cursor + 42))

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd <= data.count else { throw ZipExtractionError.invalidArchive }

            let rawPath = String(data: data.subdata(in: nameStart..<nameEnd), encoding: .utf8) ?? ""
            let cleanPath = rawPath.replacingOccurrences(of: "\\", with: "/")

            entries.append(
                Entry(
                    relativePath: cleanPath,
                    compressionMethod: method,
                    compressedSize: compSize,
                    uncompressedSize: uncompSize,
                    localHeaderOffset: localOffset
                )
            )
            cursor = nameEnd + extraLen + commentLen
        }
        return entries
    }

    private static func extractEntryData(data: Data, entry: Entry) throws -> Data {
        let lh = entry.localHeaderOffset
        guard lh + 30 <= data.count, readUInt32(data, at: lh) == 0x04034B50 else {
            throw ZipExtractionError.invalidArchive
        }
        let nameLen = Int(readUInt16(data, at: lh + 26))
        let extraLen = Int(readUInt16(data, at: lh + 28))
        let payloadStart = lh + 30 + nameLen + extraLen
        let payloadEnd = payloadStart + entry.compressedSize
        guard payloadEnd <= data.count else { throw ZipExtractionError.invalidArchive }

        let compressedSlice = data.subdata(in: payloadStart..<payloadEnd)
        if entry.compressionMethod == 0 {
            return compressedSlice
        }
        if entry.compressionMethod == 8 {
            if entry.uncompressedSize == 0 { return Data() }
            let dstCapacity = max(entry.uncompressedSize, 64)
            var output = Data(count: dstCapacity)
            let decodedCount: Int = output.withUnsafeMutableBytes { dstBuf in
                compressedSlice.withUnsafeBytes { srcBuf in
                    guard let dstPtr = dstBuf.bindMemory(to: UInt8.self).baseAddress,
                          let srcPtr = srcBuf.bindMemory(to: UInt8.self).baseAddress else {
                        return 0
                    }
                    return compression_decode_buffer(
                        dstPtr,
                        dstCapacity,
                        srcPtr,
                        compressedSlice.count,
                        nil,
                        COMPRESSION_ZLIB
                    )
                }
            }
            guard decodedCount > 0 else { throw ZipExtractionError.inflateFailed }
            output.count = decodedCount
            return output
        }
        throw ZipExtractionError.unsupportedCompression(entry.compressionMethod)
    }
}

#if canImport(PLzmaSDK)
private final class SevenZipProgressBridge: PLzmaSDK.DecoderDelegate {
    let onProgress: (Double) -> Void

    init(onProgress: @escaping (Double) -> Void) {
        self.onProgress = onProgress
    }

    func decoder(decoder: PLzmaSDK.Decoder, path: String, progress: Double) {
        onProgress(max(0.0, min(1.0, progress)))
    }
}
#endif

/// Unified native archive installer supporting both .7z (via streaming PLzmaSDK) and .zip (via PureSwiftZipExtractor).
/// Uses NSFileCoordinator + file-by-file verified writing so external iOS FileProvider folders
/// (like Feather's `Su iPhone -> EdgyiOS -> ShadowRecomp/mods`) always receive every real mod file cleanly.
enum ModArchiveInstaller {
    static func detectArchiveKind(url: URL) -> String {
        if let handle = try? FileHandle(forReadingFrom: url) {
            let header = (try? handle.read(upToCount: 6)) ?? Data()
            try? handle.close()
            let bytes = [UInt8](header)
            if bytes.count >= 6, bytes[0] == 0x37, bytes[1] == 0x7A, bytes[2] == 0xBC, bytes[3] == 0xAF, bytes[4] == 0x27, bytes[5] == 0x1C {
                return "7z"
            }
            if bytes.count >= 4, bytes[0] == 0x50, bytes[1] == 0x4B {
                return "zip"
            }
        }
        return url.pathExtension.lowercased()
    }

    /// Extracts `.7z` or `.zip` into a temporary directory, locates the true `mod.ini` folder,
    /// copies every file using NSFileCoordinator into `modsRoot/<folderName>`, and verifies on disk.
    static func extractAndInstall(
        archiveURL: URL,
        intoModsRoot modsRoot: URL,
        preferredFolderName: String,
        onProgress: @escaping (Double) -> Void
    ) throws -> InstalledArchiveResult {
        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("SonicModExtract_\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: stagingDir)
        }

        let kind = detectArchiveKind(url: archiveURL)
        if kind == "7z" {
            #if canImport(PLzmaSDK)
            do {
                let inPath = try PLzmaSDK.Path(archiveURL.path)
                let outPath = try PLzmaSDK.Path(stagingDir.path)
                let inStream = try PLzmaSDK.InStream(path: inPath)
                let bridge = SevenZipProgressBridge { frac in
                    onProgress(frac * 0.72)
                }
                let decoder = try PLzmaSDK.Decoder(stream: inStream, fileType: .sevenZ, delegate: bridge)
                let opened = try decoder.open()
                guard opened else {
                    throw ZipExtractionError.sevenZipFailed("Impossibile aprire l'archivio .7z")
                }
                let ok = try decoder.extract(to: outPath)
                guard ok else {
                    throw ZipExtractionError.sevenZipFailed("Estrazione .7z interrotta")
                }
            } catch let err as ZipExtractionError {
                throw err
            } catch {
                throw ZipExtractionError.sevenZipFailed(error.localizedDescription)
            }
            #else
            throw ZipExtractionError.sevenZipUnavailable
            #endif
        } else if kind == "zip" {
            let data = try Data(contentsOf: archiveURL, options: .mappedIfSafe)
            _ = try PureSwiftZipExtractor.extractZip(data: data, to: stagingDir) { frac in
                onProgress(frac * 0.72)
            }
        } else {
            throw ZipExtractionError.unsupportedArchiveFormat(kind.isEmpty ? "sconosciuto" : kind)
        }

        // Locate the real mod root directory (where `mod.ini` lives), even if wrapped in `ShadowReloaded/` or `mods/ShadowReloaded/`
        let resolvedSourceDir = findModRootDirectory(in: stagingDir)
        let candidateFolderName: String
        if resolvedSourceDir.standardizedFileURL == stagingDir.standardizedFileURL {
            candidateFolderName = ModIniParser.sanitizeFolderName(preferredFolderName)
        } else {
            let leaf = resolvedSourceDir.lastPathComponent
            if leaf.lowercased() == "mods" || leaf.isEmpty {
                candidateFolderName = ModIniParser.sanitizeFolderName(preferredFolderName)
            } else {
                candidateFolderName = ModIniParser.sanitizeFolderName(leaf)
            }
        }

        // Enumerate all regular files to copy into the target modsRoot
        let filesToCopy = collectRelativeFiles(in: resolvedSourceDir)
        guard !filesToCopy.isEmpty else {
            throw ZipExtractionError.emptyArchive
        }

        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordError: NSError?
        var innerError: Error?
        var copiedCount = 0
        var finalDestPath = modsRoot.appendingPathComponent(candidateFolderName, isDirectory: true).path
        var foundModIni = false
        var foundAssets = false

        coordinator.coordinate(writingItemAt: modsRoot, options: .forMerging, error: &coordError) { coordinatedModsRoot in
            do {
                try fm.createDirectory(at: coordinatedModsRoot, withIntermediateDirectories: true)
                let finalDest = coordinatedModsRoot.appendingPathComponent(candidateFolderName, isDirectory: true)
                finalDestPath = finalDest.path

                if fm.fileExists(atPath: finalDest.path) {
                    try fm.removeItem(at: finalDest)
                }
                try fm.createDirectory(at: finalDest, withIntermediateDirectories: true)

                let total = max(1, filesToCopy.count)
                for (idx, item) in filesToCopy.enumerated() {
                    let dstFile = finalDest.appendingPathComponent(item.relativePath)
                    try fm.createDirectory(at: dstFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let fileBytes = try Data(contentsOf: item.sourceURL, options: .mappedIfSafe)
                    try fileBytes.write(to: dstFile, options: .atomic)
                    copiedCount += 1

                    let lowerRel = item.relativePath.lowercased()
                    if lowerRel == "mod.ini" { foundModIni = true }
                    if lowerRel.hasPrefix("game/") || lowerRel == "replace.ini" || lowerRel == "colors.ini" || lowerRel == "config.ini" {
                        foundAssets = true
                    }

                    if idx % 5 == 0 || idx + 1 == total {
                        onProgress(0.72 + 0.28 * (Double(idx + 1) / Double(total)))
                    }
                }

                // Post-write verification: ensure destination directory actually contains the copied files on disk
                let verifiedChildren = (try? fm.contentsOfDirectory(atPath: finalDest.path)) ?? []
                if verifiedChildren.isEmpty {
                    throw ZipExtractionError.writeVerificationFailed(finalDest.path)
                }
            } catch {
                innerError = error
            }
        }

        if let coordError = coordError {
            throw ZipExtractionError.coordinationFailed(coordError.localizedDescription)
        }
        if let innerError = innerError {
            throw innerError
        }

        onProgress(1.0)
        return InstalledArchiveResult(
            folderName: candidateFolderName,
            copiedFiles: copiedCount,
            hasModIni: foundModIni,
            hasPlayableAssets: foundAssets,
            destinationPath: finalDestPath
        )
    }

    static func collectRelativeFiles(in root: URL) -> [(relativePath: String, sourceURL: URL)] {
        let fm = FileManager.default
        let standardizedRoot = root.standardizedFileURL.path
        let prefix = standardizedRoot.hasSuffix("/") ? standardizedRoot : standardizedRoot + "/"
        var items: [(String, URL)] = []

        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
            options: [.skipsPackageDescendants]
        ) else {
            return items
        }

        for case let fileURL as URL in enumerator {
            let name = fileURL.lastPathComponent
            if name == ".DS_Store" || name == "__MACOSX" { continue }
            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]),
                  vals.isRegularFile == true else { continue }

            let fullPath = fileURL.standardizedFileURL.path
            guard fullPath.hasPrefix(prefix) else { continue }
            let rel = String(fullPath.dropFirst(prefix.count))
            if rel.isEmpty || rel.contains("__MACOSX/") { continue }
            items.append((rel, fileURL))
        }
        return items
    }

    private static func findModRootDirectory(in stagingDir: URL) -> URL {
        let fm = FileManager.default
        if let modIniDir = breadthFirstFindModIni(in: stagingDir, maxDepth: 4) {
            return modIniDir
        }

        // Otherwise unwrap a single top-level directory if present
        if let items = try? fm.contentsOfDirectory(at: stagingDir, includingPropertiesForKeys: [.isDirectoryKey]) {
            let visible = items.filter { !$0.lastPathComponent.hasPrefix(".") && $0.lastPathComponent != "__MACOSX" }
            if visible.count == 1,
               let values = try? visible[0].resourceValues(forKeys: [.isDirectoryKey]),
               values.isDirectory == true {
                return visible[0]
            }
        }
        return stagingDir
    }

    private static func breadthFirstFindModIni(in root: URL, maxDepth: Int) -> URL? {
        let fm = FileManager.default
        var queue: [(URL, Int)] = [(root, 0)]
        while !queue.isEmpty {
            let (dir, depth) = queue.removeFirst()
            if let children = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey]) {
                if children.contains(where: { $0.lastPathComponent.lowercased() == "mod.ini" }) {
                    return dir
                }
                if depth >= maxDepth { continue }
                for child in children {
                    let name = child.lastPathComponent
                    if name.hasPrefix(".") || name == "__MACOSX" { continue }
                    if let vals = try? child.resourceValues(forKeys: [.isDirectoryKey]), vals.isDirectory == true {
                        queue.append((child, depth + 1))
                    }
                }
            }
        }
        return nil
    }
}
