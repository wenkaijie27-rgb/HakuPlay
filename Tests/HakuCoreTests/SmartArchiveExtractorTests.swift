import Compression
import Foundation
import Testing
@testable import HakuCore

@Suite("SmartArchiveExtractor Tests")
struct SmartArchiveExtractorTests {
    private let extractor = SmartArchiveExtractor()

    private struct ZipEntrySpec {
        let nameData: Data
        let flags: UInt16
        let method: UInt16
        let uncompressedData: Data
        let compressedData: Data
    }

    private func buildMinimalZip(entries: [ZipEntrySpec]) -> Data {
        var archive = Data()
        var centralDirectory = Data()

        for entry in entries {
            let localOffset = UInt32(archive.count)

            // Local file header (30 bytes + name)
            archive.appendUInt32(0x0403_4b50)
            archive.appendUInt16(20) // version needed
            archive.appendUInt16(entry.flags)
            archive.appendUInt16(entry.method)
            archive.appendUInt16(0) // mod time
            archive.appendUInt16(0) // mod date
            archive.appendUInt32(0) // crc32 (unused by our reader)
            archive.appendUInt32(UInt32(entry.compressedData.count))
            archive.appendUInt32(UInt32(entry.uncompressedData.count))
            archive.appendUInt16(UInt16(entry.nameData.count))
            archive.appendUInt16(0) // extra len
            archive.append(entry.nameData)
            archive.append(entry.compressedData)

            // Central directory header (46 bytes + name)
            centralDirectory.appendUInt32(0x0201_4b50)
            centralDirectory.appendUInt16(20)
            centralDirectory.appendUInt16(20)
            centralDirectory.appendUInt16(entry.flags)
            centralDirectory.appendUInt16(entry.method)
            centralDirectory.appendUInt16(0)
            centralDirectory.appendUInt16(0)
            centralDirectory.appendUInt32(0)
            centralDirectory.appendUInt32(UInt32(entry.compressedData.count))
            centralDirectory.appendUInt32(UInt32(entry.uncompressedData.count))
            centralDirectory.appendUInt16(UInt16(entry.nameData.count))
            centralDirectory.appendUInt16(0) // extra
            centralDirectory.appendUInt16(0) // comment
            centralDirectory.appendUInt16(0) // disk start
            centralDirectory.appendUInt16(0) // internal attrs
            centralDirectory.appendUInt32(0) // external attrs
            centralDirectory.appendUInt32(localOffset)
            centralDirectory.append(entry.nameData)
        }

        let cdOffset = UInt32(archive.count)
        let cdSize = UInt32(centralDirectory.count)
        archive.append(centralDirectory)

        // End of central directory (22 bytes)
        archive.appendUInt32(0x0605_4b50)
        archive.appendUInt16(0)
        archive.appendUInt16(0)
        archive.appendUInt16(UInt16(entries.count))
        archive.appendUInt16(UInt16(entries.count))
        archive.appendUInt32(cdSize)
        archive.appendUInt32(cdOffset)
        archive.appendUInt16(0)
        return archive
    }

    private func rawDeflate(_ input: Data) -> Data {
        let outCapacity = max(64, input.count + 64)
        var out = Data(count: outCapacity)
        let count: Int = input.withUnsafeBytes { src in
            out.withUnsafeMutableBytes { dst in
                compression_encode_buffer(
                    dst.bindMemory(to: UInt8.self).baseAddress!,
                    outCapacity,
                    src.bindMemory(to: UInt8.self).baseAddress!,
                    input.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        return out.prefix(count)
    }

    @Test("Extracts Shift-JIS Japanese filenames without mojibake (Stored & DEFLATE)")
    func extractsShiftJISFilenamesAndDeflate() throws {
        let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("HakuZip-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let jpName1 = "日本語ゲーム/ゲーム開始.txt"
        let jpName2 = "日本語ゲーム/圧縮データ.json"
        let sjisName1 = jpName1.data(using: .shiftJIS)!
        let sjisName2 = jpName2.data(using: .shiftJIS)!

        let content1 = Data("こんにちは Shift-JIS!".utf8)
        let content2 = Data(String(repeating: "{\"hello\":\"world\"}", count: 8).utf8)
        let deflated2 = rawDeflate(content2)

        let zipData = buildMinimalZip(entries: [
            ZipEntrySpec(nameData: sjisName1, flags: 0, method: 0, uncompressedData: content1, compressedData: content1),
            ZipEntrySpec(nameData: sjisName2, flags: 0, method: 8, uncompressedData: content2, compressedData: deflated2)
        ])
        let zipURL = tmpRoot.appendingPathComponent("test_sjis.zip")
        try zipData.write(to: zipURL)

        let outDir = tmpRoot.appendingPathComponent("out", isDirectory: true)
        let result = try extractor.extract(archiveURL: zipURL, to: outDir)

        #expect(result.extractedFileCount == 2)
        #expect(result.detectedFilenameEncoding.contains("Shift-JIS"))

        let extracted1 = try Data(contentsOf: outDir.appendingPathComponent(jpName1))
        let extracted2 = try Data(contentsOf: outDir.appendingPathComponent(jpName2))
        #expect(extracted1 == content1)
        #expect(extracted2 == content2)
    }

    @Test("Blocks Zip-Slip path traversal attempts")
    func blocksPathTraversal() throws {
        let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("HakuZipSlip-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let badName = Data("../../evil.txt".utf8)
        let payload = Data("bad".utf8)
        let zipData = buildMinimalZip(entries: [
            ZipEntrySpec(nameData: badName, flags: 0x0800, method: 0, uncompressedData: payload, compressedData: payload)
        ])
        let zipURL = tmpRoot.appendingPathComponent("evil.zip")
        try zipData.write(to: zipURL)

        let outDir = tmpRoot.appendingPathComponent("out", isDirectory: true)
        #expect(throws: ArchiveExtractorError.self) {
            _ = try extractor.extract(archiveURL: zipURL, to: outDir)
        }
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
    }

    mutating func appendUInt32(_ value: UInt32) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8((value >> 16) & 0xFF))
        append(UInt8((value >> 24) & 0xFF))
    }
}
