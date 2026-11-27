import Compression
import Foundation

enum ZipExtractionError: Error, LocalizedError {
    case invalidArchive
    case unsupportedCompression(UInt16)
    case inflateFailed
    case unsafePath

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "Archivio ZIP non valido o danneggiato."
        case .unsupportedCompression(let method): return "Metodo di compressione ZIP non supportato (\(method))."
        case .inflateFailed: return "Impossibile decomprimere un file dell'archivio ZIP."
        case .unsafePath: return "Percorso file non sicuro rilevato nell'archivio ZIP."
        }
    }
}

/// Pure Swift ZIP extractor using Apple's built-in Compression framework (Store + Raw Deflate).
/// Zero third-party SPM dependencies required for offline GitHub Actions builds.
enum PureSwiftZipExtractor {
    struct Entry {
        let relativePath: String
        let compressionMethod: UInt16
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    static func extractZip(data: Data, to destinationDirectory: URL) throws -> [String] {
        let entries = try parseCentralDirectory(data: data)
        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        // Strip a redundant single top-level directory if every entry shares it
        let nonDirPaths = entries
            .map { $0.relativePath }
            .filter { !$0.hasSuffix("/") && !$0.hasPrefix("__MACOSX/") }
        let topRoots = Set(nonDirPaths.compactMap { $0.split(separator: "/").first.map(String.init) })
        let stripPrefix: String? = (topRoots.count == 1 && nonDirPaths.allSatisfy { $0.contains("/") })
            ? (topRoots.first! + "/")
            : nil

        var writtenFiles: [String] = []
        let canonicalDest = destinationDirectory.standardizedFileURL.path

        for entry in entries {
            if entry.relativePath.hasPrefix("__MACOSX/") || entry.relativePath.hasSuffix("/") {
                continue
            }

            var rel = entry.relativePath
            if let prefix = stripPrefix, rel.hasPrefix(prefix) {
                rel = String(rel.dropFirst(prefix.count))
            }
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
