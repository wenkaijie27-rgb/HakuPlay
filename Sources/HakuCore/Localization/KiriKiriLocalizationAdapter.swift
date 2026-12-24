import Compression
import Foundation

// MARK: - Pure-Swift RFC 1950 Zlib Wrapper (Zero C Module Map Required)

enum PureZlib {
    static func adler32(_ data: Data) -> UInt32 {
        var a: UInt32 = 1
        var b: UInt32 = 0
        let mod: UInt32 = 65_521
        for byte in data {
            a = (a + UInt32(byte)) % mod
            b = (b + a) % mod
        }
        return (b << 16) | a
    }

    static func decompress(_ data: Data, expectedSize: Int = 0) -> Data? {
        guard data.count >= 6 else { return nil }
        // RFC 1950: 2-byte header + raw deflate stream + 4-byte Adler-32 trailer
        let rawDeflate = data.subdata(in: 2..<(data.count - 4))
        var dstCapacity = max(expectedSize, max(rawDeflate.count * 4, 65_536))
        for _ in 0..<8 {
            var dst = Data(count: dstCapacity)
            let decodedCount = rawDeflate.withUnsafeBytes { srcBuf -> Int in
                guard let srcPtr = srcBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return dst.withUnsafeMutableBytes { dstBuf -> Int in
                    guard let dstPtr = dstBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                    return compression_decode_buffer(dstPtr, dstCapacity, srcPtr, rawDeflate.count, nil, COMPRESSION_ZLIB)
                }
            }
            if decodedCount > 0 && decodedCount < dstCapacity {
                dst.count = decodedCount
                return dst
            }
            if decodedCount > 0 && expectedSize > 0 && decodedCount == expectedSize {
                return dst
            }
            dstCapacity *= 2
        }
        return nil
    }

    static func compress(_ data: Data) -> Data? {
        let dstCapacity = max(data.count + 1024, 65_536)
        var dst = Data(count: dstCapacity)
        let encodedCount = data.withUnsafeBytes { srcBuf -> Int in
            let srcPtr = srcBuf.bindMemory(to: UInt8.self).baseAddress
            return dst.withUnsafeMutableBytes { dstBuf -> Int in
                guard let dstPtr = dstBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                if data.isEmpty {
                    let empty: [UInt8] = []
                    return empty.withUnsafeBufferPointer { ep in
                        compression_encode_buffer(dstPtr, dstCapacity, ep.baseAddress!, 0, nil, COMPRESSION_ZLIB)
                    }
                }
                guard let srcPtr else { return 0 }
                return compression_encode_buffer(dstPtr, dstCapacity, srcPtr, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard encodedCount > 0 else { return nil }
        dst.count = encodedCount

        var out = Data()
        out.reserveCapacity(encodedCount + 6)
        out.append(0x78)
        out.append(0x9C)
        out.append(dst)
        let checksum = adler32(data)
        out.append(UInt8((checksum >> 24) & 0xFF))
        out.append(UInt8((checksum >> 16) & 0xFF))
        out.append(UInt8((checksum >> 8) & 0xFF))
        out.append(UInt8(checksum & 0xFF))
        return out
    }
}

// MARK: - Pure-Swift KiriKiri XP3 Archive Codec (Unencrypted Only)

public struct XP3EntryInfo: Sendable, Equatable {
    public let name: String
    public let isEncrypted: Bool
    public let originalSize: UInt64
    public let compressedSize: UInt64
    public let segments: [XP3Segment]

    public struct XP3Segment: Sendable, Equatable {
        public let isCompressed: Bool
        public let offset: UInt64
        public let originalSize: UInt64
        public let compressedSize: UInt64
    }
}

public enum XP3Error: LocalizedError, Sendable {
    case invalidHeader
    case encrypted
    case corruptIndex

    public var errorDescription: String? {
        switch self {
        case .invalidHeader: return "Invalid XP3 archive header."
        case .encrypted: return "Encrypted XP3 archive."
        case .corruptIndex: return "Corrupt or unsupported XP3 index."
        }
    }
}

public enum XP3ArchiveCodec {
    public static let signature: [UInt8] = [0x58, 0x50, 0x33, 0x0D, 0x0A, 0x20, 0x0A, 0x1A, 0x8B, 0x67, 0x01]

    public static func readIndex(from archiveURL: URL) throws -> [XP3EntryInfo] {
        let data = try Data(contentsOf: archiveURL, options: [.mappedIfSafe])
        guard data.count >= signature.count + 8 else { throw XP3Error.invalidHeader }
        for (idx, b) in signature.enumerated() where data[idx] != b {
            throw XP3Error.invalidHeader
        }
        var offset = signature.count
        var indexOffset = readUInt64LE(data, offset: offset)
        offset += 8

        // XP3 v2 extended header check (0x17 flag at offset 11 indicates extra header before indexOffset)
        if indexOffset == 0x17 && data.count >= offset + 12 {
            // 1 byte flag + 8 bytes index offset
            let flag = data[offset]
            if flag == 0x01 {
                indexOffset = readUInt64LE(data, offset: offset + 1)
            }
        }

        guard indexOffset < UInt64(data.count), Int(indexOffset) + 1 <= data.count else {
            throw XP3Error.corruptIndex
        }
        let idxPos = Int(indexOffset)
        let indexFlag = data[idxPos]
        let rawIndex: Data
        if indexFlag == 0x01 {
            guard idxPos + 17 <= data.count else { throw XP3Error.corruptIndex }
            let compLen = Int(readUInt64LE(data, offset: idxPos + 1))
            let origLen = Int(readUInt64LE(data, offset: idxPos + 9))
            guard idxPos + 17 + compLen <= data.count else { throw XP3Error.corruptIndex }
            let compSlice = data.subdata(in: (idxPos + 17)..<(idxPos + 17 + compLen))
            guard let decomp = PureZlib.decompress(compSlice, expectedSize: origLen) else {
                throw XP3Error.encrypted
            }
            rawIndex = decomp
        } else if indexFlag == 0x00 {
            guard idxPos + 9 <= data.count else { throw XP3Error.corruptIndex }
            let rawLen = Int(readUInt64LE(data, offset: idxPos + 1))
            guard idxPos + 9 + rawLen <= data.count else { throw XP3Error.corruptIndex }
            rawIndex = data.subdata(in: (idxPos + 9)..<(idxPos + 9 + rawLen))
        } else {
            throw XP3Error.encrypted
        }

        return try parseIndexChunks(rawIndex)
    }

    public static func readEntryData(entry: XP3EntryInfo, from archiveURL: URL) throws -> Data {
        if entry.isEncrypted { throw XP3Error.encrypted }
        let handle = try FileHandle(forReadingFrom: archiveURL)
        defer { try? handle.close() }
        var out = Data()
        out.reserveCapacity(Int(min(entry.originalSize, 32_000_000)))
        for seg in entry.segments {
            try handle.seek(toOffset: seg.offset)
            let chunk = try handle.read(upToCount: Int(seg.compressedSize)) ?? Data()
            if seg.isCompressed {
                guard let dec = PureZlib.decompress(chunk, expectedSize: Int(seg.originalSize)) else {
                    throw XP3Error.corruptIndex
                }
                out.append(dec)
            } else {
                out.append(chunk)
            }
        }
        return out
    }

    /// Writes a standard unencrypted XP3 archive (e.g. `patch.xp3`).
    public static func writeArchive(entries: [(name: String, data: Data)], to destinationURL: URL) throws {
        var archive = Data()
        archive.append(contentsOf: signature)
        let indexOffsetPlaceholderPos = archive.count
        archive.append(contentsOf: [UInt8](repeating: 0, count: 8))

        var indexPayload = Data()

        for entry in entries {
            let entryOffset = UInt64(archive.count)
            let uncompressed = entry.data
            let compressed = PureZlib.compress(uncompressed) ?? uncompressed
            let useCompressed = compressed.count < uncompressed.count
            let stored = useCompressed ? compressed : uncompressed
            archive.append(stored)

            let adler = PureZlib.adler32(uncompressed)
            let nameUTF16 = Array(entry.name.utf16)

            var fileChunkBody = Data()
            // info chunk: flags(4) + origSize(8) + compSize(8) + nameLen(2) + UTF-16LE name
            var infoBody = Data()
            appendUInt32LE(&infoBody, 0)
            appendUInt64LE(&infoBody, UInt64(uncompressed.count))
            appendUInt64LE(&infoBody, UInt64(stored.count))
            appendUInt16LE(&infoBody, UInt16(nameUTF16.count))
            for unit in nameUTF16 {
                appendUInt16LE(&infoBody, unit)
            }
            fileChunkBody.append(contentsOf: Array("info".utf8))
            appendUInt64LE(&fileChunkBody, UInt64(infoBody.count))
            fileChunkBody.append(infoBody)

            // segm chunk: flags(4) + offset(8) + origSize(8) + compSize(8)
            var segmBody = Data()
            appendUInt32LE(&segmBody, useCompressed ? 1 : 0)
            appendUInt64LE(&segmBody, entryOffset)
            appendUInt64LE(&segmBody, UInt64(uncompressed.count))
            appendUInt64LE(&segmBody, UInt64(stored.count))
            fileChunkBody.append(contentsOf: Array("segm".utf8))
            appendUInt64LE(&fileChunkBody, UInt64(segmBody.count))
            fileChunkBody.append(segmBody)

            // adlr chunk: adler32(4)
            var adlrBody = Data()
            appendUInt32LE(&adlrBody, adler)
            fileChunkBody.append(contentsOf: Array("adlr".utf8))
            appendUInt64LE(&fileChunkBody, UInt64(adlrBody.count))
            fileChunkBody.append(adlrBody)

            indexPayload.append(contentsOf: Array("File".utf8))
            appendUInt64LE(&indexPayload, UInt64(fileChunkBody.count))
            indexPayload.append(fileChunkBody)
        }

        let actualIndexOffset = UInt64(archive.count)
        let compressedIndex = PureZlib.compress(indexPayload)
        if let comp = compressedIndex {
            archive.append(0x01)
            appendUInt64LE(&archive, UInt64(comp.count))
            appendUInt64LE(&archive, UInt64(indexPayload.count))
            archive.append(comp)
        } else {
            archive.append(0x00)
            appendUInt64LE(&archive, UInt64(indexPayload.count))
            archive.append(indexPayload)
        }

        // Backfill index offset at byte 11
        var offsetBytes = Data()
        appendUInt64LE(&offsetBytes, actualIndexOffset)
        archive.replaceSubrange(indexOffsetPlaceholderPos..<(indexOffsetPlaceholderPos + 8), with: offsetBytes)

        try archive.write(to: destinationURL, options: .atomic)
    }

    private static func parseIndexChunks(_ raw: Data) throws -> [XP3EntryInfo] {
        var entries: [XP3EntryInfo] = []
        var pos = 0
        while pos + 12 <= raw.count {
            let chunkID = String(decoding: raw.subdata(in: pos..<(pos + 4)), as: UTF8.self)
            let chunkSize = Int(readUInt64LE(raw, offset: pos + 4))
            pos += 12
            guard chunkSize >= 0 && pos + chunkSize <= raw.count else { break }
            let bodyEnd = pos + chunkSize

            if chunkID == "File" {
                var subPos = pos
                var name = ""
                var encrypted = false
                var origSize: UInt64 = 0
                var compSize: UInt64 = 0
                var segs: [XP3EntryInfo.XP3Segment] = []

                while subPos + 12 <= bodyEnd {
                    let subID = String(decoding: raw.subdata(in: subPos..<(subPos + 4)), as: UTF8.self)
                    let subSize = Int(readUInt64LE(raw, offset: subPos + 4))
                    subPos += 12
                    guard subSize >= 0 && subPos + subSize <= bodyEnd else { break }
                    let subEnd = subPos + subSize

                    if subID == "info", subSize >= 22 {
                        let flags = readUInt32LE(raw, offset: subPos)
                        if (flags & 0x8000_0000) != 0 { encrypted = true }
                        origSize = readUInt64LE(raw, offset: subPos + 4)
                        compSize = readUInt64LE(raw, offset: subPos + 12)
                        let nameLen = Int(readUInt16LE(raw, offset: subPos + 20))
                        let nameByteCount = nameLen * 2
                        if subPos + 22 + nameByteCount <= subEnd {
                            let nameData = raw.subdata(in: (subPos + 22)..<(subPos + 22 + nameByteCount))
                            name = String(data: nameData, encoding: .utf16LittleEndian) ?? ""
                        }
                    } else if subID == "segm" {
                        var sp = subPos
                        while sp + 28 <= subEnd {
                            let sFlags = readUInt32LE(raw, offset: sp)
                            let sOffset = readUInt64LE(raw, offset: sp + 4)
                            let sOrig = readUInt64LE(raw, offset: sp + 12)
                            let sComp = readUInt64LE(raw, offset: sp + 20)
                            segs.append(XP3EntryInfo.XP3Segment(
                                isCompressed: (sFlags & 0x07) != 0,
                                offset: sOffset,
                                originalSize: sOrig,
                                compressedSize: sComp
                            ))
                            sp += 28
                        }
                    }
                    subPos = subEnd
                }
                if !name.isEmpty {
                    entries.append(XP3EntryInfo(
                        name: name,
                        isEncrypted: encrypted,
                        originalSize: origSize,
                        compressedSize: compSize,
                        segments: segs
                    ))
                }
            }
            pos = bodyEnd
        }
        return entries
    }

    private static func readUInt16LE(_ data: Data, offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32LE(_ data: Data, offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    private static func readUInt64LE(_ data: Data, offset: Int) -> UInt64 {
        var val: UInt64 = 0
        for i in 0..<8 {
            val |= UInt64(data[offset + i]) << (i * 8)
        }
        return val
    }

    private static func appendUInt16LE(_ data: inout Data, _ value: UInt16) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
    }

    private static func appendUInt32LE(_ data: inout Data, _ value: UInt32) {
        for i in 0..<4 { data.append(UInt8((value >> (i * 8)) & 0xFF)) }
    }

    private static func appendUInt64LE(_ data: inout Data, _ value: UInt64) {
        for i in 0..<8 { data.append(UInt8((value >> (i * 8)) & 0xFF)) }
    }
}

// MARK: - Adapter: KiriKiri2 / KiriKiriZ (.ks / unencrypted .xp3)

enum KiriKiriAdapter {
    static func extract(game: GameEntry, rootURL: URL, targetLanguage: TranslationLanguageCode) throws -> LocalizationPackage {
        // Path A: Loose .ks scripts
        let looseKS = ScriptTextLoader.enumerateFiles(under: rootURL, extensions: ["ks"])
        var sections: [LocalizationSection] = []
        var counter = 0

        func nextID() -> String {
            counter += 1
            return String(format: "KR_%04d", counter)
        }

        if !looseKS.isEmpty {
            for url in looseKS {
                guard let loaded = ScriptTextLoader.load(url: url) else { continue }
                let rel = ScriptTextLoader.relativePath(of: url, from: rootURL)
                let segs = parseKAGLines(loaded.text, sectionPrefix: rel, nextID: nextID) { idx, prefix, suffix in
                    .lineReplace(relativePath: rel, lineIndex: idx, prefix: prefix, suffix: suffix)
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: rel, title: rel, segments: segs))
                }
            }
            if !sections.isEmpty {
                return LocalizationPackage(
                    gameID: game.id,
                    gameTitle: game.displayTitle,
                    engine: game.engine,
                    adapter: .kirikiri,
                    targetLanguage: targetLanguage,
                    glossary: [],
                    sections: sections
                )
            }
        }

        // Path B: Inspect .xp3 archives (honestly reject encrypted archives or .tpm crypto plugins)
        let xp3Files = ScriptTextLoader.enumerateFiles(under: rootURL, extensions: ["xp3"])
        guard !xp3Files.isEmpty else {
            throw NativeLocalizationError.noTranslatableTextFound
        }

        let tpmPlugins = ScriptTextLoader.enumerateFiles(under: rootURL, extensions: ["tpm"])
        if !tpmPlugins.isEmpty {
            throw NativeLocalizationError.encryptedArchive(
                engine: .kirikiri,
                archiveName: tpmPlugins.first!.lastPathComponent,
                detailZh: "检测到 KiriKiri 加密/校验插件 (.tpm)。",
                detailEn: "Detected KiriKiri encryption plugin (.tpm)."
            )
        }

        var sawEncrypted = false
        var encryptedName = xp3Files.first!.lastPathComponent

        for xp3URL in xp3Files {
            let archiveName = xp3URL.lastPathComponent
            let entries: [XP3EntryInfo]
            do {
                entries = try XP3ArchiveCodec.readIndex(from: xp3URL)
            } catch XP3Error.encrypted {
                sawEncrypted = true
                encryptedName = archiveName
                continue
            } catch {
                continue
            }

            if entries.contains(where: \.isEncrypted) {
                sawEncrypted = true
                encryptedName = archiveName
                continue
            }

            let ksEntries = entries
                .filter { $0.name.lowercased().hasSuffix(".ks") }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            for entry in ksEntries {
                guard let raw = try? XP3ArchiveCodec.readEntryData(entry: entry, from: xp3URL),
                      let text = ScriptTextLoader.decodeBytes(raw) else { continue }
                let secID = "\(archiveName)::\(entry.name)"
                let segs = parseKAGLines(text, sectionPrefix: secID, nextID: nextID) { idx, prefix, suffix in
                    .xp3EntryLineReplace(xp3ArchiveName: archiveName, internalPath: entry.name, lineIndex: idx, prefix: prefix, suffix: suffix)
                }
                if !segs.isEmpty {
                    sections.append(LocalizationSection(id: secID, title: "\(archiveName) · \(entry.name)", segments: segs))
                }
            }
        }

        if sections.isEmpty {
            if sawEncrypted {
                throw NativeLocalizationError.encryptedArchive(
                    engine: .kirikiri,
                    archiveName: encryptedName,
                    detailZh: "该 .xp3 封包已启用加密标志，无法直接读取剧本。",
                    detailEn: "This .xp3 archive is encrypted and cannot be read directly."
                )
            }
            throw NativeLocalizationError.noTranslatableTextFound
        }

        return LocalizationPackage(
            gameID: game.id,
            gameTitle: game.displayTitle,
            engine: game.engine,
            adapter: .kirikiri,
            targetLanguage: targetLanguage,
            glossary: [],
            sections: sections,
            warnings: [
                L10n.t(
                    "已从未加密 .xp3 提取剧本；生成副本时会写入 patch.xp3（UTF-16LE 编码）覆盖译文，不修改原版封包。",
                    "Extracted from unencrypted .xp3; cloning writes a UTF-16LE patch.xp3 override without modifying original archives.",
                    .zhHans
                )
            ]
        )
    }

    private static func parseKAGLines(
        _ rawText: String,
        sectionPrefix: String,
        nextID: () -> String,
        makeLocator: (Int, String, String) -> LocalizationSegmentLocator
    ) -> [LocalizationSegment] {
        let lines = rawText.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
        var segs: [LocalizationSegment] = []
        var insideIScript = false

        for (idx, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let lower = trimmed.lowercased()
            if lower.hasPrefix("[iscript]") || lower.hasPrefix("@iscript") {
                insideIScript = true
                continue
            }
            if lower.hasPrefix("[endscript]") || lower.hasPrefix("@endscript") {
                insideIScript = false
                continue
            }
            if insideIScript || trimmed.isEmpty || trimmed.hasPrefix(";") || trimmed.hasPrefix("@") || trimmed.hasPrefix("*") {
                continue
            }
            let stripped = trimmed.replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            guard ScriptTextLoader.isMeaningful(stripped) else { continue }

            let leadCount = line.prefix(while: { $0 == " " || $0 == "\t" }).count
            let prefix = String(line.prefix(leadCount))
            let content = String(line.dropFirst(leadCount))
            segs.append(LocalizationSegment(
                id: nextID(),
                sectionID: sectionPrefix,
                sourceText: content,
                controlTokens: LocalizationControlTokenExtractor.extractTokens(from: content, adapter: .kirikiri),
                locator: makeLocator(idx, prefix, "")
            ))
        }
        return segs
    }

    static func applyPatch(
        package: LocalizationPackage,
        translations: [String: String],
        clonedRootURL: URL
    ) throws -> (applied: Int, files: Int) {
        let hasLoose = package.allSegments.contains {
            if case .lineReplace = $0.locator { return true }
            return false
        }
        if hasLoose {
            return try LineReplaceAdapter.applyPatch(
                package: package,
                translations: translations,
                clonedRootURL: clonedRootURL,
                escapeQuotes: false,
                forceUTF16LEForKS: true
            )
        }

        // Group XP3 entry edits by (archiveName, internalPath)
        var grouped: [String: [String: [(lineIndex: Int, prefix: String, suffix: String, value: String)]]] = [:]
        for seg in package.allSegments {
            guard let translated = translations[seg.id], translated != seg.sourceText else { continue }
            if case .xp3EntryLineReplace(let arc, let path, let idx, let prefix, let suffix) = seg.locator {
                grouped[arc, default: [:]][path, default: []].append((idx, prefix, suffix, translated))
            }
        }
        guard !grouped.isEmpty else { return (0, 0) }

        var patchEntries: [(name: String, data: Data)] = []
        var applied = 0
        for (arcName, filesMap) in grouped {
            let arcURL = clonedRootURL.appendingPathComponent(arcName)
            guard let index = try? XP3ArchiveCodec.readIndex(from: arcURL) else { continue }
            let byName = Dictionary(uniqueKeysWithValues: index.map { ($0.name, $0) })
            for (internalPath, edits) in filesMap {
                guard let info = byName[internalPath],
                      let raw = try? XP3ArchiveCodec.readEntryData(entry: info, from: arcURL),
                      let text = ScriptTextLoader.decodeBytes(raw) else { continue }
                let usesCRLF = text.contains("\r\n")
                var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
                var changed = false
                for edit in edits where edit.lineIndex >= 0 && edit.lineIndex < lines.count {
                    let singleLine = edit.value.replacingOccurrences(of: "\n", with: " ")
                    lines[edit.lineIndex] = "\(edit.prefix)\(singleLine)\(edit.suffix)"
                    applied += 1
                    changed = true
                }
                if changed {
                    let outText = lines.joined(separator: usesCRLF ? "\r\n" : "\n")
                    var utf16Data = Data([0xFF, 0xFE])
                    if let body = outText.data(using: .utf16LittleEndian) {
                        utf16Data.append(body)
                    }
                    patchEntries.append((name: internalPath, data: utf16Data))
                }
            }
        }

        guard !patchEntries.isEmpty else { return (0, 0) }

        // Choose patch.xp3 (or patch2.xp3, patch3.xp3 if already exists)
        let fm = FileManager.default
        var patchURL = clonedRootURL.appendingPathComponent("patch.xp3")
        var n = 2
        while fm.fileExists(atPath: patchURL.path) {
            patchURL = clonedRootURL.appendingPathComponent("patch\(n).xp3")
            n += 1
        }
        try XP3ArchiveCodec.writeArchive(entries: patchEntries, to: patchURL)
        return (applied, patchEntries.count)
    }
}
