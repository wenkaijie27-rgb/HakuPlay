import Foundation
import Testing
@testable import HakuCore

@Suite("MToolDictionary, RuntimeLauncher & Store Tests")
struct CoreServicesTests {
    @Test("MToolDictionary loads, translates, tracks untranslated lines, and exports")
    func mtoolDictionaryLifecycle() async throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("HakuMTool-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let sourceFile = tmpDir.appendingPathComponent("ManualTransFile.json")
        try "{\"こんにちは\":\"你好\"}".write(to: sourceFile, atomically: true, encoding: .utf8)

        let dict = MToolDictionary()
        try await dict.load(from: sourceFile)

        let hit = await dict.lookup("こんにちは")
        #expect(hit == "你好")

        let miss = await dict.lookup("さようなら")
        #expect(miss == nil)
        #expect(await dict.untranslatedCount == 1)

        let exportedURL = tmpDir.appendingPathComponent("Exported.json")
        try await dict.save(to: exportedURL, includePendingUntranslated: true)
        let exported = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: exportedURL))
        #expect(exported["こんにちは"] == "你好")
        #expect(exported["さようなら"] == "")
    }

    @Test("RuntimeLauncher builds valid launch plans for Tier 1 & Tier 2 engines")
    func runtimeLaunchPlans() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("HakuLaunch-\(UUID().uuidString)", isDirectory: true)
        let gameDir = tmpDir.appendingPathComponent("Game", isDirectory: true)
        let saveDir = tmpDir.appendingPathComponent("Save", isDirectory: true)
        let cfgDir = tmpDir.appendingPathComponent("Cfg", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let launcher = RuntimeLauncher()
        let fakeExe = URL(fileURLWithPath: "/usr/bin/true")

        // EasyRPG
        let g2k = GameEntry(title: "2k", rootPath: gameDir.path, engine: .rpgMaker2k, encodingPreference: .shiftJIS)
        let p2k = try launcher.buildLaunchPlan(for: g2k, runtimeURL: fakeExe, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(p2k.arguments.contains("--project-path"))
        #expect(p2k.arguments.contains("932"))

        // mkxp-z writes mkxp.json pointing to configDir/game_proxy
        let gRGSS = GameEntry(title: "XP", rootPath: gameDir.path, engine: .rpgMakerRGSS)
        let pRGSS = try launcher.buildLaunchPlan(for: gRGSS, runtimeURL: fakeExe, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(pRGSS.generatedConfigURL != nil)
        let mkxpJSON = try Data(contentsOf: pRGSS.generatedConfigURL!)
        let obj = try JSONSerialization.jsonObject(with: mkxpJSON) as? [String: Any]
        #expect(obj?["gameFolder"] as? String == cfgDir.appendingPathComponent("game_proxy").path)
        #expect(obj?["pathCache"] as? Bool == false)

        // ONScripter-Yuri
        let gONS = GameEntry(title: "ONS", rootPath: gameDir.path, engine: .onscripter, encodingPreference: .utf8)
        let pONS = try launcher.buildLaunchPlan(for: gONS, runtimeURL: fakeExe, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(pONS.arguments.contains("--root"))
        #expect(pONS.arguments.contains("--enc:utf8"))

        // WKWebView
        let gMV = GameEntry(title: "MV", rootPath: gameDir.path, engine: .rpgMakerMV)
        let pMV = try launcher.buildLaunchPlan(for: gMV, runtimeURL: nil, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(pMV.usesEmbeddedWebRuntime)
    }

    @Test("GameLibraryStore persists games and runtime path overrides")
    func libraryStorePersistence() async throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("HakuStore-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store1 = GameLibraryStore(baseDirectoryURL: tmpDir)
        let entry = GameEntry(title: "Persisted Game", rootPath: "/tmp/game", engine: .tyrano, isFavorite: true)
        try await store1.addOrUpdate(entry)
        try await store1.setCustomRuntimePath("/Applications/Ruffle.app", for: .ruffle)

        let store2 = GameLibraryStore(baseDirectoryURL: tmpDir)
        let loadedGames = await store2.games()
        let overrides = await store2.customRuntimePaths()
        #expect(loadedGames.count == 1)
        #expect(loadedGames[0].title == "Persisted Game")
        #expect(loadedGames[0].isFavorite == true)
        #expect(overrides[.ruffle] == "/Applications/Ruffle.app")
    }
}
