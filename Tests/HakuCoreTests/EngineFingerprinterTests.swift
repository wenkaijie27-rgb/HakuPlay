import Foundation
import Testing
@testable import HakuCore

@Suite("EngineFingerprinter Tests")
struct EngineFingerprinterTests {
    private let fingerprinter = EngineFingerprinter()

    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HakuPlayTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Detects RPG Maker MZ with WKWebView and falls back to NW.js on native node modules")
    func detectsRPGMakerMZ() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        try FileManager.default.createDirectory(at: dir.appendingPathComponent("js/plugins"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("data"), withIntermediateDirectories: true)
        try "<html></html>".write(to: dir.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "// rmmz".write(to: dir.appendingPathComponent("js/rmmz_core.js"), atomically: true, encoding: .utf8)
        try "{\"gameTitle\":\"MZ Quest\"}".write(to: dir.appendingPathComponent("data/System.json"), atomically: true, encoding: .utf8)

        let res1 = try fingerprinter.detect(at: dir)
        #expect(res1.engine == .rpgMakerMZ)
        #expect(res1.recommendedBackend == .wkWebView)
        #expect(res1.suggestedTitle == "MZ Quest")
        #expect(res1.warnings.isEmpty)

        // Add hard native Node addon plugin
        try "const gw = require('greenworks');".write(
            to: dir.appendingPathComponent("js/plugins/NativeExt.js"),
            atomically: true,
            encoding: .utf8
        )
        let res2 = try fingerprinter.detect(at: dir)
        #expect(res2.recommendedBackend == .nwjs)
        #expect(!res2.warnings.isEmpty)
    }

    @Test("Detects RPG Maker MV and unwraps nested wrapper directory")
    func detectsRPGMakerMVNested() throws {
        let outer = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: outer) }

        let inner = outer.appendingPathComponent("MyGameFolder", isDirectory: true)
        let www = inner.appendingPathComponent("www", isDirectory: true)
        try FileManager.default.createDirectory(at: www.appendingPathComponent("js"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: www.appendingPathComponent("data"), withIntermediateDirectories: true)
        try "<html></html>".write(to: www.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "// mv".write(to: www.appendingPathComponent("js/rpg_core.js"), atomically: true, encoding: .utf8)
        try "{\"gameTitle\":\"Starlight MV\"}".write(to: www.appendingPathComponent("data/System.json"), atomically: true, encoding: .utf8)

        let res = try fingerprinter.detect(at: outer)
        #expect(res.engine == .rpgMakerMV)
        #expect(res.resolvedRootURL.standardizedFileURL == inner.standardizedFileURL)
        #expect(res.entryRelativePath == "www/index.html")
        #expect(res.suggestedTitle == "Starlight MV")
    }

    @Test("Detects RPG Maker XP/VX/Ace (RGSS) and reads Shift-JIS Game.ini Title")
    func detectsRGSS() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let iniText = "[Game]\r\nLibrary=RGSS301.dll\r\nTitle=星の勇者\r\n"
        try iniText.data(using: .shiftJIS)!.write(to: dir.appendingPathComponent("Game.ini"))
        try Data([0x52, 0x47, 0x53, 0x53]).write(to: dir.appendingPathComponent("Game.rgss3a"))

        let res = try fingerprinter.detect(at: dir)
        #expect(res.engine == .rpgMakerRGSS)
        #expect(res.recommendedBackend == .mkxpZ)
        #expect(res.suggestedTitle == "星の勇者")
    }

    @Test("Detects RPG Maker 2000/2003")
    func detectsRPG2k() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        try Data([1, 2, 3]).write(to: dir.appendingPathComponent("RPG_RT.ldb"))
        let res = try fingerprinter.detect(at: dir)
        #expect(res.engine == .rpgMaker2k)
        #expect(res.recommendedBackend == .easyRPG)
    }

    @Test("Detects KiriKiri2 and warns about Windows DLL plugins")
    func detectsKirikiriWithDLLWarning() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        try Data([0x58, 0x50, 0x33]).write(to: dir.appendingPathComponent("data.xp3"))
        let resNoDLL = try fingerprinter.detect(at: dir)
        #expect(resNoDLL.engine == .kirikiri)
        #expect(resNoDLL.recommendedBackend == .kirikiriSDL2)
        #expect(resNoDLL.warnings.isEmpty)

        try Data([0x4D, 0x5A]).write(to: dir.appendingPathComponent("krkr_decrypt.dll"))
        let resWithDLL = try fingerprinter.detect(at: dir)
        #expect(resWithDLL.engine == .kirikiri)
        #expect(!resWithDLL.warnings.isEmpty)
    }

    @Test("Detects ONScripter V1 and MiNE V3 nt3/ns3")
    func detectsONScripterVariants() throws {
        let dirV1 = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dirV1) }
        try "*define\ngame\n".write(to: dirV1.appendingPathComponent("0.txt"), atomically: true, encoding: .utf8)
        let r1 = try fingerprinter.detect(at: dirV1)
        #expect(r1.engine == .onscripter)
        #expect(r1.recommendedBackend == .onscripterYuri)
        #expect(r1.warnings.isEmpty)

        let dirV3 = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dirV3) }
        try Data([0x00]).write(to: dirV3.appendingPathComponent("onscript.nt3"))
        let r3 = try fingerprinter.detect(at: dirV3)
        #expect(r3.engine == .onscripter)
        #expect(r3.subEngineDetail?.contains("MiNE") == true)
        #expect(!r3.warnings.isEmpty)
    }

    @Test("Detects TyranoScript, Ren'Py, Flash, HTML5/Construct, and Tier 3 Windows Native")
    func detectsRemainingEngines() throws {
        // Tyrano
        let tyranoDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tyranoDir) }
        try FileManager.default.createDirectory(at: tyranoDir.appendingPathComponent("tyrano"), withIntermediateDirectories: true)
        try "<html></html>".write(to: tyranoDir.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        #expect(try fingerprinter.detect(at: tyranoDir).engine == .tyrano)

        // Ren'Py
        let renpyDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: renpyDir) }
        try FileManager.default.createDirectory(at: renpyDir.appendingPathComponent("game"), withIntermediateDirectories: true)
        try "label start:".write(to: renpyDir.appendingPathComponent("game/script.rpy"), atomically: true, encoding: .utf8)
        #expect(try fingerprinter.detect(at: renpyDir).engine == .renpy)

        // Flash .swf
        let swfDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: swfDir) }
        let swfFile = swfDir.appendingPathComponent("retro_game.swf")
        try Data("FWS".utf8).write(to: swfFile)
        let swfRes = try fingerprinter.detect(at: swfFile)
        #expect(swfRes.engine == .flash)
        #expect(swfRes.recommendedBackend == .ruffle)

        // Construct 3 HTML5
        let c3Dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: c3Dir) }
        try FileManager.default.createDirectory(at: c3Dir.appendingPathComponent("scripts"), withIntermediateDirectories: true)
        try "<html></html>".write(to: c3Dir.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "// c3".write(to: c3Dir.appendingPathComponent("scripts/c3runtime.js"), atomically: true, encoding: .utf8)
        #expect(try fingerprinter.detect(at: c3Dir).engine == .html5)

        // Wolf RPG & Artemis
        let wolfDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: wolfDir) }
        try Data([0x57]).write(to: wolfDir.appendingPathComponent("Data.wolf"))
        let wolfRes = try fingerprinter.detect(at: wolfDir)
        #expect(wolfRes.engine == .windowsNative)
        #expect(wolfRes.subEngineDetail == "Wolf RPG Editor")

        let artemisDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: artemisDir) }
        try Data([0x70, 0x66]).write(to: artemisDir.appendingPathComponent("root.pfs"))
        let artemisRes = try fingerprinter.detect(at: artemisDir)
        #expect(artemisRes.engine == .windowsNative)
        #expect(artemisRes.subEngineDetail?.contains("Artemis") == true)
    }
}
