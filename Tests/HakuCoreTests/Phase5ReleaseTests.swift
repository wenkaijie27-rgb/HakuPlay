import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 4.4 & Phase 5 Tests")
struct Phase5ReleaseTests {

    @Test("RunningSession.terminate() marks user-initiated stop")
    @MainActor
    func testRunningSessionTerminateMarksUserStop() {
        let game = GameEntry(
            title: "TestGame",
            rootPath: "/tmp/TestGame",
            engine: .kirikiri,
            preferredBackend: .microWine
        )
        let session = RunningSession(game: game, backend: .microWine)
        #expect(session.wasTerminatedByUser == false)
        session.terminate()
        #expect(session.wasTerminatedByUser == true)
    }

    @Test("GameEntry.activeWarnings hides resolved Micro-Wine warnings and keeps relevant ones")
    func testActiveWarningsFiltering() {
        let kirikiriWarning = "Contains Windows DLL plugins (plugin/agg.dll). KirikiriSDL2 cannot load x86 Windows DLLs; switch backend to Micro-Wine in Game Settings if needed."
        let customWarning = "Missing optional voice pack."

        var game = GameEntry(
            title: "FallenLegend",
            rootPath: "/tmp/FallenLegend",
            engine: .kirikiri,
            preferredBackend: .microWine,
            warnings: [kirikiriWarning, customWarning]
        )
        #expect(game.activeWarnings == [customWarning])

        game.preferredBackend = .kirikiriSDL2
        #expect(game.activeWarnings.count == 2)
    }

    @Test("Fingerprinter auto-routes KiriKiri2 with Windows DLLs to Micro-Wine without redundant warnings")
    func testFingerprinterNoRedundantMicroWineWarning() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("haku-krkr-clean-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempDir.appendingPathComponent("plugin", isDirectory: true), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        try Data("XP3".utf8).write(to: tempDir.appendingPathComponent("Data.xp3"))
        try Data().write(to: tempDir.appendingPathComponent("plugin/agg.dll"))
        try Data().write(to: tempDir.appendingPathComponent("Game.exe"))

        let result = try EngineFingerprinter().detect(at: tempDir)
        #expect(result.recommendedBackend == .microWine)
        #expect(result.warnings.isEmpty)
    }

    @Test("Wine registry UTF-16LE encoding, REG_MULTI_SZ FontLink, and CJK symlinks")
    func testWineCJKFontRegistryAndSymlinks() throws {
        let multi = MicroWineManager.encodeRegMultiSZ(["a"])
        #expect(multi == "hex(7):61,00,00,00,00,00")

        let regText = MicroWineManager.buildPrefixRegistryFile(config: WineGameConfig())
        #expect(regText.contains(#"FontLink\SystemLink"#))
        #expect(regText.contains(#""Tahoma"=hex(7):"#))
        #expect(regText.contains(#""MS Sans Serif"=hex(7):"#))
        #expect(regText.contains(#""Arial Unicode MS (TrueType)"="arialuni.ttf""#))
        #expect(regText.contains(#""宋体"="Arial Unicode MS""#))

        let encoded = MicroWineManager.encodeRegFileUTF16LE(regText)
        #expect(encoded.starts(with: [0xFF, 0xFE]))
        let decoded = String(data: encoded.dropFirst(2), encoding: .utf16LittleEndian)
        #expect(decoded?.contains("\r\n") == true)
        #expect(decoded?.contains("宋体") == true)

        let fm = FileManager.default
        let tempPrefix = fm.temporaryDirectory.appendingPathComponent("haku-wine-prefix-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempPrefix, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempPrefix) }

        let linked = MicroWineManager.installSystemCJKFontLinks(into: tempPrefix, fm: fm)
        if fm.fileExists(atPath: "/System/Library/Fonts/Supplemental/Arial Unicode.ttf") {
            #expect(linked >= 1)
            #expect(fm.fileExists(atPath: tempPrefix.appendingPathComponent("drive_c/windows/Fonts/arialuni.ttf").path))
        }

        // Verify schema v1 prefix triggers needsPrefixUpgrade
        try Data(#"{"createdAt":"2026-12-12T00:00:00Z","schemaVersion":1,"windowsVersion":"win10"}"#.utf8)
            .write(to: tempPrefix.appendingPathComponent(MicroWineManager.prefixMarkerFilename))
        #expect(MicroWineManager().needsPrefixUpgrade(at: tempPrefix) == true)
    }

    @Test("CompatibilityPresetCatalog applies settings to GameEntry")
    func testCompatibilityPresetApplication() {
        var game = GameEntry(
            title: "VN",
            rootPath: "/tmp/VN",
            engine: .kirikiri,
            preferredBackend: .kirikiriSDL2
        )
        let preset = CompatibilityPresetCatalog.presets.first { $0.id == "krkr-cn-dll" }
        #expect(preset != nil)
        preset?.apply(to: &game)
        #expect(game.preferredBackend == .microWine)
        #expect(game.localePreset == .zhCN)
        #expect(game.encodingPreference == .gbk)
        #expect(game.wineConfig?.graphicsBackend == .wined3d)
    }

    @Test("MToolDictionary mergeFromFile preserves existing translations by default")
    func testMToolDictionaryMergeFromFile() async throws {
        let fm = FileManager.default
        let tempFile = fm.temporaryDirectory.appendingPathComponent("mtool-merge-\(UUID().uuidString).json")
        defer { try? fm.removeItem(at: tempFile) }

        let patchJSON = """
        {
          "こんにちは": "新问候",
          "ありがとう": "谢谢"
        }
        """
        try Data(patchJSON.utf8).write(to: tempFile)

        let dict = MToolDictionary(entries: ["こんにちは": "你好"])
        let added = try await dict.mergeFromFile(at: tempFile, overwriteExisting: false)
        #expect(added == 1)
        let existing = await dict.lookup("こんにちは")
        let newlyAdded = await dict.lookup("ありがとう")
        #expect(existing == "你好")
        #expect(newlyAdded == "谢谢")
    }

    @Test("AppUpdateChecker version comparator compares semver accurately")
    @MainActor
    func testAppUpdateVersionComparison() {
        #expect(AppUpdateChecker.isNewerVersion("0.5.1", than: "0.5.0") == true)
        #expect(AppUpdateChecker.isNewerVersion("v1.0.0", than: "0.5.0") == true)
        #expect(AppUpdateChecker.isNewerVersion("v0.5.0", than: "0.5.0") == false)
        #expect(AppUpdateChecker.isNewerVersion("0.4.9", than: "0.5.0") == false)
    }

    @Test("RuntimeManifest caches diskSizeBytes and RuntimeRegistry skips walk when includeDiskSize is false")
    func testRuntimeDiskSizeCacheAndSkip() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("haku-rt-cache-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }

        let managed = root.appendingPathComponent("easyRPG/EasyRPG Player.app/Contents/MacOS", isDirectory: true)
        try fm.createDirectory(at: managed, withIntermediateDirectories: true)
        let exe = managed.appendingPathComponent("EasyRPG Player")
        try Data("#!/bin/sh\n".utf8).write(to: exe)
        try fm.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: exe.path)

        let storage = RuntimeStorageManager(runtimesRootURL: root)
        let manifest = RuntimeManifest(
            backend: .easyRPG,
            version: "0.8.1.1",
            assetName: "EasyRPG-Player-macos.app.zip",
            downloadURL: "https://example.com/easyrpg.zip",
            architecture: "arm64",
            diskSizeBytes: 12_345_678
        )
        try storage.writeManifest(manifest)

        let reg = RuntimeRegistry(runtimesRootURL: root)
        let cached = reg.resolve(.easyRPG, includeDiskSize: true, forceRecalculateSize: false)
        #expect(cached.diskSizeBytes == 12_345_678)

        let skipped = reg.resolve(.easyRPG, includeDiskSize: false)
        #expect(skipped.diskSizeBytes == 0)
        #expect(skipped.isAvailable == true)

        let recalculated = reg.resolve(.easyRPG, includeDiskSize: true, forceRecalculateSize: true)
        #expect(recalculated.diskSizeBytes > 0)
        #expect(recalculated.diskSizeBytes != 12_345_678)
    }

    @Test("MicroWineManager.inspectStatus populates hasWine32on64 cleanly")
    func testInspectStatusPopulatesHasWine32on64() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("haku-wine-status-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: base) }

        let binDir = base.appendingPathComponent("Wine-Crossover-23.7.1-1/Contents/Resources/wine/bin", isDirectory: true)
        try fm.createDirectory(at: binDir, withIntermediateDirectories: true)
        let wineExe = binDir.appendingPathComponent("wine")
        let wine32Exe = binDir.appendingPathComponent("wine32on64")
        try Data("#!/bin/sh\n".utf8).write(to: wineExe)
        try Data("#!/bin/sh\n".utf8).write(to: wine32Exe)
        try fm.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: wineExe.path)
        try fm.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: wine32Exe.path)

        let mgr = MicroWineManager(saveManager: SaveManager(baseDirectoryURL: base))
        let status = mgr.inspectStatus(wineExecutableURL: wineExe)
        #expect(status.hasWine32on64 == true)
        #expect(status.wineRuntimeBroken == false)
    }
}
