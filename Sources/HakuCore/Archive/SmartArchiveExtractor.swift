import Compression
import Foundation

public struct ArchiveExtractionResult: Sendable, Hashable {
    public let destinationURL: URL
    public let extractedFileCount: Int
    public let detectedFilenameEncoding: String

    public init(destinationURL: URL, extractedFileCount: Int, detectedFilenameEncoding: String) {
        self.destinationURL = destinationURL
        self.extractedFileCount = extractedFileCount
        self.detectedFilenameEncoding = detectedFilenameEncoding
    }
}

public enum ArchiveExtractorError: LocalizedError, Sendable {
    case unsupportedFormat(String)
    case invalidZipStructure(String)
    case unsafePathTraversal(String)
    case unsupportedCompressionMethod(UInt16, String)
    case decompressionFailed(String)
    case externalToolMissing(String)
    case externalToolFailed(Int32, String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return "Unsupported archive format: .\(ext)"
        case .invalidZipStructure(let reason):
            return "Invalid ZIP archive: \(reason)"
        case .unsafePathTraversal(let entry):
            return "Blocked unsafe archive path traversal: \(entry)"
        case .unsupportedCompressionMethod(let method, let entry):
            return "Unsupported ZIP compression method (\(method)) for \(entry)"
        case .decompressionFailed(let entry):
            return "Failed to decompress ZIP entry: \(entry)"
        case .externalToolMissing(let ext):
            return "Extracting .\(ext) archives requires `7zz`, `7z`, or `unar` installed (e.g. via Homebrew: `brew install sevenzip` or `brew install unar`)."
        case .externalToolFailed(let code, let output):
            return "Archive extraction tool exited with status \(code): \(output)"
        }
    }
}

/// Extracts ZIP archives with automatic UTF-8 / Shift-JIS / GBK filename decoding to prevent macOS mojibake,
/// and delegates 7z/RAR archives to installed external tools (`7zz`, `7z`, `unar`) when present.
public struct SmartArchiveExtractor: Sendable {
    public init() {}

    public func extract(
        archiveURL: URL,
        to destinationURL: URL,
        encodingPreference: TextEncodingPreference = .auto
    ) throws -> ArchiveExtractionResult {
        let ext = archiveURL.pathExtension.lowercased()
        switch ext {
        case "zip":
            return try extractZIP(archiveURL: archiveURL, to: destinationURL, encodingPreference: encodingPreference)
        case "7z", "rar":
            return try extractWithExternalTool(archiveURL: archiveURL, to: destinationURL, ext: ext)
        default:
            throw ArchiveExtractorError.unsupportedFormat(ext)
        }
    }

    // MARK: - Pure-Swift Shift-JIS / GBK / UTF-8 ZIP Extractor

    private struct CentralDirEntry {
        let versionMadeBy: UInt16
        let flags: UInt16
        let compressionMethod: UInt16
        let compressedSize: UInt32
        let uncompressedSize: UInt32
        let localHeaderOffset: UInt32
        let rawNameData: Data
        let externalAttrs: UInt32
    }

    private func extractZIP(
        archiveURL: URL,
        to destinationURL: URL,
        encodingPreference: TextEncodingPreference
    ) throws -> ArchiveExtractionResult {
        let data = try Data(contentsOf: archiveURL)
        let eocdOffset = try findEndOfCentralDirectory(in: data)

        let totalEntries = readUInt16(data, at: eocdOffset + 10)
        let cdOffset = Int(readUInt32(data, at: eocdOffset + 16))
        let cdSize = Int(readUInt32(data, at: eocdOffset + 12))

        guard cdOffset >= 0, cdOffset + cdSize <= data.count else {
            throw ArchiveExtractorError.invalidZipStructure("Central directory bounds out of range")
        }

        var entries: [CentralDirEntry] = []
        entries.reserveCapacity(Int(totalEntries))
        var cursor = cdOffset
        let cdEnd = cdOffset + cdSize

        while cursor < cdEnd {
            guard cursor + 46 <= data.count, readUInt32(data, at: cursor) == 0x0201_4b50 else {
                throw ArchiveExtractorError.invalidZipStructure("Malformed central directory header at \(cursor)")
            }
            let versionMadeBy = readUInt16(data, at: cursor + 4)
            let flags = readUInt16(data, at: cursor + 8)
            let method = readUInt16(data, at: cursor + 10)
            let compSize = readUInt32(data, at: cursor + 20)
            let uncompSize = readUInt32(data, at: cursor + 24)
            let nameLen = Int(readUInt16(data, at: cursor + 28))
            let extraLen = Int(readUInt16(data, at: cursor + 30))
            let commentLen = Int(readUInt16(data, at: cursor + 32))
            let externalAttrs = readUInt32(data, at: cursor + 38)
            let localOffset = readUInt32(data, at: cursor + 42)

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd + extraLen + commentLen <= data.count else {
                throw ArchiveExtractorError.invalidZipStructure("Central directory entry truncated")
            }

            let nameData = data.subdata(in: nameStart..<nameEnd)
            entries.append(
                CentralDirEntry(
                    versionMadeBy: versionMadeBy,
                    flags: flags,
                    compressionMethod: method,
                    compressedSize: compSize,
                    uncompressedSize: uncompSize,
                    localHeaderOffset: localOffset,
                    rawNameData: nameData,
                    externalAttrs: externalAttrs
                )
            )
            cursor = nameEnd + extraLen + commentLen
        }

        let chosenEncoding = chooseEncoding(for: entries, preference: encodingPreference)
        let fm = FileManager.default
        try fm.createDirectory(at: destinationURL, withIntermediateDirectories: true)
        let standardizedRoot = destinationURL.standardizedFileURL.path

        var fileCount = 0
        for entry in entries {
            let decodedPath = decodeFilename(entry.rawNameData, flags: entry.flags, fallbackEncoding: chosenEncoding.encoding)
                .replacingOccurrences(of: "\\", with: "/")

            if decodedPath.isEmpty || decodedPath.hasPrefix("__MACOSX/") {
                continue
            }

            let cleanComponents = decodedPath
                .split(separator: "/", omittingEmptySubsequences: true)
                .map(String.init)
            if cleanComponents.contains("..") || cleanComponents.contains(".") && cleanComponents.count == 1 {
                throw ArchiveExtractorError.unsafePathTraversal(decodedPath)
            }

            let targetURL = cleanComponents.reduce(destinationURL) { $0.appendingPathComponent($1) }
            let standardizedTarget = targetURL.standardizedFileURL.path
            guard standardizedTarget == standardizedRoot || standardizedTarget.hasPrefix(standardizedRoot + "/") else {
                throw ArchiveExtractorError.unsafePathTraversal(decodedPath)
            }

            let isDirectory = decodedPath.hasSuffix("/") || ((entry.externalAttrs & 0x10) != 0 && entry.uncompressedSize == 0)
            if isDirectory {
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                continue
            }

            try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)

            let localOffset = Int(entry.localHeaderOffset)
            guard localOffset + 30 <= data.count, readUInt32(data, at: localOffset) == 0x0403_4b50 else {
                throw ArchiveExtractorError.invalidZipStructure("Malformed local file header for \(decodedPath)")
            }

            let localNameLen = Int(readUInt16(data, at: localOffset + 26))
            let localExtraLen = Int(readUInt16(data, at: localOffset + 28))
            let payloadStart = localOffset + 30 + localNameLen + localExtraLen
            let payloadEnd = payloadStart + Int(entry.compressedSize)
            guard payloadEnd <= data.count else {
                throw ArchiveExtractorError.invalidZipStructure("Compressed payload out of bounds for \(decodedPath)")
            }

            let compressedSlice = data.subdata(in: payloadStart..<payloadEnd)
            let outputData: Data
            switch entry.compressionMethod {
            case 0:
                outputData = compressedSlice
            case 8:
                outputData = try inflateRawDeflate(
                    compressedSlice,
                    expectedSize: Int(entry.uncompressedSize),
                    entryName: decodedPath
                )
            default:
                throw ArchiveExtractorError.unsupportedCompressionMethod(entry.compressionMethod, decodedPath)
            }

            try outputData.write(to: targetURL, options: .atomic)
            if (entry.versionMadeBy >> 8) == 3 {
                let posixMode = UInt16((entry.externalAttrs >> 16) & 0o777)
                if posixMode != 0 {
                    try? fm.setAttributes([.posixPermissions: NSNumber(value: posixMode)], ofItemAtPath: targetURL.path)
                }
            }
            fileCount += 1
        }

        return ArchiveExtractionResult(
            destinationURL: destinationURL,
            extractedFileCount: fileCount,
            detectedFilenameEncoding: chosenEncoding.label
        )
    }

    private func findEndOfCentralDirectory(in data: Data) throws -> Int {
        let minSize = 22
        guard data.count >= minSize else {
            throw ArchiveExtractorError.invalidZipStructure("File too small to be a ZIP archive")
        }
        let searchStart = max(0, data.count - 65_557)
        for index in stride(from: data.count - minSize, through: searchStart, by: -1) {
            if readUInt32(data, at: index) == 0x0605_4b50 {
                return index
            }
        }
        throw ArchiveExtractorError.invalidZipStructure("End of Central Directory signature not found")
    }

    private func inflateRawDeflate(_ compressed: Data, expectedSize: Int, entryName: String) throws -> Data {
        if expectedSize == 0 {
            return Data()
        }
        var destination = Data(count: expectedSize)
        let decodedCount: Int = compressed.withUnsafeBytes { srcRaw in
            destination.withUnsafeMutableBytes { dstRaw in
                guard let srcPtr = srcRaw.bindMemory(to: UInt8.self).baseAddress,
                      let dstPtr = dstRaw.bindMemory(to: UInt8.self).baseAddress else {
                    return 0
                }
                return compression_decode_buffer(
                    dstPtr,
                    expectedSize,
                    srcPtr,
                    compressed.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard decodedCount == expectedSize else {
            throw ArchiveExtractorError.decompressionFailed(entryName)
        }
        return destination
    }

    // MARK: - Filename Encoding Detection

    private struct EncodingChoice {
        let encoding: String.Encoding
        let label: String
    }

    private func chooseEncoding(for entries: [CentralDirEntry], preference: TextEncodingPreference) -> EncodingChoice {
        switch preference {
        case .utf8:
            return EncodingChoice(encoding: .utf8, label: "UTF-8")
        case .shiftJIS:
            return EncodingChoice(encoding: Self.shiftJISEncoding, label: "Shift-JIS")
        case .gbk:
            return EncodingChoice(encoding: Self.gbkEncoding, label: "GBK")
        case .auto:
            break
        }

        // If any non-ASCII entry explicitly marks bit 11 (UTF-8), prefer UTF-8.
        let nonASCII = entries.filter { entry in
            entry.rawNameData.contains(where: { $0 >= 0x80 })
        }
        if nonASCII.isEmpty {
            return EncodingChoice(encoding: .utf8, label: "ASCII / UTF-8")
        }
        if nonASCII.allSatisfy({ ($0.flags & 0x0800) != 0 }) {
            return EncodingChoice(encoding: .utf8, label: "UTF-8 (Flagged)")
        }

        let candidates: [EncodingChoice] = [
            EncodingChoice(encoding: .utf8, label: "UTF-8"),
            EncodingChoice(encoding: Self.shiftJISEncoding, label: "Shift-JIS"),
            EncodingChoice(encoding: Self.gbkEncoding, label: "GBK / GB18030")
        ]

        var bestChoice = candidates[0]
        var bestScore = Int.min

        for candidate in candidates {
            var score = 0
            for entry in nonASCII {
                guard let decoded = String(data: entry.rawNameData, encoding: candidate.encoding) else {
                    score -= 100
                    continue
                }
                score += scoreDecodedFilename(decoded, encodingLabel: candidate.label)
            }
            if score > bestScore {
                bestScore = score
                bestChoice = candidate
            }
        }
        return bestChoice
    }

    private func scoreDecodedFilename(_ text: String, encodingLabel: String) -> Int {
        var score = 10
        var hasKana = false
        var hasCJK = false

        for scalar in text.unicodeScalars {
            let v = scalar.value
            if v == 0xFFFD {
                score -= 100
            } else if (0x3040...0x309F).contains(v) || (0x30A0...0x30FF).contains(v) {
                hasKana = true
                score += 6
            } else if (0x4E00...0x9FFF).contains(v) {
                hasCJK = true
                score += 3
            } else if (0xFF61...0xFF9F).contains(v) {
                // Half-width katakana often occurs by accident in wrong GBK/Shift-JIS decodes; mild penalty unless paired
                score -= 1
            } else if v < 0x20 || (0x7F...0x9F).contains(v) {
                score -= 20
            }
        }

        if hasKana && encodingLabel.contains("Shift-JIS") {
            score += 12
        }
        if hasCJK && !hasKana && encodingLabel.contains("GBK") {
            score += 4
        }
        return score
    }

    private func decodeFilename(_ data: Data, flags: UInt16, fallbackEncoding: String.Encoding) -> String {
        if (flags & 0x0800) != 0, let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        if let decoded = String(data: data, encoding: fallbackEncoding) {
            return decoded
        }
        return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
    }

    private static let shiftJISEncoding: String.Encoding = {
        let cfEnc = CFStringEncoding(CFStringEncodings.dosJapanese.rawValue)
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEnc))
    }()

    private static let gbkEncoding: String.Encoding = {
        let cfEnc = CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEnc))
    }()

    // MARK: - External 7z/RAR Support

    private func extractWithExternalTool(archiveURL: URL, to destinationURL: URL, ext: String) throws -> ArchiveExtractionResult {
        let fm = FileManager.default
        try fm.createDirectory(at: destinationURL, withIntermediateDirectories: true)

        let candidates = [
            "/opt/homebrew/bin/7zz",
            "/opt/homebrew/bin/7z",
            "/usr/local/bin/7zz",
            "/usr/local/bin/7z",
            "/opt/homebrew/bin/unar",
            "/usr/local/bin/unar"
        ]
        guard let toolPath = candidates.first(where: { fm.isExecutableFile(atPath: $0) }) else {
            throw ArchiveExtractorError.externalToolMissing(ext)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: toolPath)
        if toolPath.hasSuffix("unar") {
            process.arguments = ["-o", destinationURL.path, "-force-overwrite", archiveURL.path]
        } else {
            process.arguments = ["x", archiveURL.path, "-o\(destinationURL.path)", "-y"]
        }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(decoding: data, as: UTF8.self)
            throw ArchiveExtractorError.externalToolFailed(process.terminationStatus, output)
        }

        let count = (try? fm.subpathsOfDirectory(atPath: destinationURL.path).count) ?? 0
        return ArchiveExtractionResult(
            destinationURL: destinationURL,
            extractedFileCount: count,
            detectedFilenameEncoding: URL(fileURLWithPath: toolPath).lastPathComponent
        )
    }

    // MARK: - Little Endian Helpers

    private func readUInt16(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
