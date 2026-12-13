import Foundation
import Testing
@testable import HakuCore

@Suite("RuntimeGovernance & Enhanced Fingerprinting Tests")
struct RuntimeGovernanceTests {
    @Test("RuntimeStorageManager writes/reads manifest, calculates size, and safely uninstalls")
    func storageManifestAndUninstall() throws {
        let tmpRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("HakuGov-\(UUID().uuidString)", isDirectory: true)
        let runtimesRoot = tmpRoot.appendingPathComponent("Runtimes", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let storage = RuntimeStorageManager(runtimesRootURL: runtimesRoot)
        let manifest = RuntimeManifest(
            backend: .ruffle,
            version: "nightly-2026-12-12",
            assetName: "ruffle-macos-universal.tar.gz",
            downloadURL: "https://example.com/ruffle.tar.gz",
            architecture: "arm64"
        )
        try storage.writeManifest(manifest)

        let binaryURL = storage.managedDirectory(for: .ruffle).appendingPathComponent("ruffle")
        try Data(repeating: 0xAB, count: 4096).write(to: binaryURL)

        let readBack = storage.readManifest(for: .ruffle)
        #expect(readBack?.version == "nightly-2026-12-12")
        #expect(readBack?.architecture == "arm64")

        let size = storage.directorySizeBytes(at: storage.managedDirectory(for: .ruffle))
        #expect(size >= 4096)

        let uninstallResult = try storage.uninstall(backend: .ruffle, moveToTrash: false)
        #expect(uninstallResult.reclaimedBytes >= 4096)
        #expect(!FileManager.default.fileExists(atPath: storage.managedDirectory(for: .ruffle).path))
    }

    @Test("RuntimeVersionComparator accurately compares semver, date tags, and dev hashes")
    func versionComparator() {
        #expect(RuntimeVersionComparator.isNewer(latest: "v0.121.0", than: "v0.120.0") == true)
        #expect(RuntimeVersionComparator.isNewer(latest: "v0.120.0", than: "v0.120.0") == false)
        #expect(RuntimeVersionComparator.isNewer(latest: "8.6.2", than: "8.6.1") == true)
        #expect(RuntimeVersionComparator.isNewer(latest: "nightly-2026-12-12", than: "nightly-2026-12-11") == true)
        #expect(RuntimeVersionComparator.isNewer(latest: "nightly-2026-12-11", than: "nightly-2026-12-12") == false)
        #expect(RuntimeVersionComparator.isNewer(latest: "dev-b222222", than: "dev-a111111") == true)
        #expect(RuntimeVersionComparator.isNewer(latest: "dev-a111111", than: "dev-a111111") == false)
    }

    @Test("EngineFingerprinter scanBatch discovers multiple games and extracts Ren'Py, HTML5, and Shift-JIS ONS metadata")
    func batchScanAndMetadataExtraction() throws {
        let tmpRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("HakuBatch-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        // 1. Ren'Py with options.rpy title
        let renpyDir = tmpRoot.appendingPathComponent("VN_A/game", isDirectory: true)
        try FileManager.default.createDirectory(at: renpyDir, withIntermediateDirectories: true)
        try "define config.name = _(\"Moonlit Chronicle\")\n".write(
            to: renpyDir.appendingPathComponent("options.rpy"),
            atomically: true,
            encoding: .utf8
        )
        try "label start:\n".write(to: renpyDir.appendingPathComponent("script.rpy"), atomically: true, encoding: .utf8)

        // 2. HTML5 with <title>
        let htmlDir = tmpRoot.appendingPathComponent("WebGame_B", isDirectory: true)
        try FileManager.default.createDirectory(at: htmlDir, withIntermediateDirectories: true)
        try "<html><head><title>Starry Atelier</title></head></html>".write(
            to: htmlDir.appendingPathComponent("index.html"),
            atomically: true,
            encoding: .utf8
        )

        // 3. ONScripter with Shift-JIS 0.txt
        let onsDir = tmpRoot.appendingPathComponent("ONS_C", isDirectory: true)
        try FileManager.default.createDirectory(at: onsDir, withIntermediateDirectories: true)
        let sjisScript = "*define\ngame\n*start\nこんにちは世界！\n"
        try sjisScript.data(using: .shiftJIS)!.write(to: onsDir.appendingPathComponent("0.txt"))

        let results = try EngineFingerprinter().scanBatch(at: tmpRoot)
        #expect(results.count == 3)

        let renpyHit = results.first { $0.engine == .renpy }
        #expect(renpyHit?.suggestedTitle == "Moonlit Chronicle")

        let htmlHit = results.first { $0.engine == .html5 }
        #expect(htmlHit?.suggestedTitle == "Starry Atelier")

        let onsHit = results.first { $0.engine == .onscripter }
        #expect(onsHit?.suggestedEncoding == .shiftJIS)
    }

    @Test("RuntimeStorageManager repairs non-executable .app Mach-O permissions and RuntimeRegistry resolves CFBundleExecutable")
    func repairsAppBundlePermissionsAndResolvesCFBundleExecutable() throws {
        let tmpRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("HakuRepair-\(UUID().uuidString)", isDirectory: true)
        let runtimesRoot = tmpRoot.appendingPathComponent("Runtimes", isDirectory: true)
        let mkxpDir = runtimesRoot.appendingPathComponent("mkxpZ", isDirectory: true)
        let macOSDir = mkxpDir.appendingPathComponent("mkxp-z.aarch64.app/Contents/MacOS", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        try FileManager.default.createDirectory(at: macOSDir, withIntermediateDirectories: true)
        let infoPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>CFBundleExecutable</key><string>bundle_mkxp-z</string></dict></plist>
        """
        try infoPlist.write(
            to: mkxpDir.appendingPathComponent("mkxp-z.aarch64.app/Contents/Info.plist"),
            atomically: true,
            encoding: .utf8
        )

        let exeURL = macOSDir.appendingPathComponent("bundle_mkxp-z")
        try Data([0xCF, 0xFA, 0xED, 0xFE]).write(to: exeURL)
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o644))], ofItemAtPath: exeURL.path)
        #expect(FileManager.default.isExecutableFile(atPath: exeURL.path) == false)

        let storage = RuntimeStorageManager(runtimesRootURL: runtimesRoot)
        storage.repairAllManagedRuntimes()
        #expect(FileManager.default.isExecutableFile(atPath: exeURL.path) == true)

        let resolved = RuntimeRegistry(runtimesRootURL: runtimesRoot).resolve(.mkxpZ)
        #expect(resolved.isAvailable == true)
        #expect(resolved.executableURL?.standardizedFileURL == exeURL.standardizedFileURL)
    }
}
