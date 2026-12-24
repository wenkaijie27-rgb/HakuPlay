import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 15C Native Game Localization Studio")
struct Stage12NativeLocalizationTests {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("playfolio_15c_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("RPG Maker MV/MZ full round-trip preserves notes, merges 401 dialogue, and leaves original untouched")
    func rpgMakerMVMZRoundTrip() throws {
        let root = try makeTempDir()
        let outRoot = try makeTempDir()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: outRoot)
        }

        let dataDir = root.appendingPathComponent("www/data", isDirectory: true)
        try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)

        let systemJSON = #"{"gameTitle":"星屑の冒険者","currencyUnit":"G","terms":{"basic":["LV"],"commands":["Fight"],"params":["HP"],"messages":{"actionFailure":"ミス！"}}}"#
        let actorsJSON = #"[null,{"id":1,"name":"アリス","nickname":"勇者","profile":"旅の少女","note":"<KeepTag:1>"}]"#
        let mapInfosJSON = #"[null,{"id":1,"name":"始まりの村"}]"#
        let map001JSON = """
        {
          "displayName": "始まりの村",
          "events": [null, {
            "id": 1,
            "pages": [{
              "list": [
                {"code": 101, "indent": 0, "parameters": ["Actor1", 0, 0, 2, "アリス"]},
                {"code": 401, "indent": 0, "parameters": ["こんにちは、\\\\N[1]！"]},
                {"code": 401, "indent": 0, "parameters": ["旅に出ましょう。"]},
                {"code": 102, "indent": 0, "parameters": [["はい", "いいえ"], 1]}
              ]
            }]
          }]
        }
        """
        let systemURL = dataDir.appendingPathComponent("System.json")
        let actorsURL = dataDir.appendingPathComponent("Actors.json")
        try Data(systemJSON.utf8).write(to: systemURL)
        try Data(actorsJSON.utf8).write(to: actorsURL)
        try Data(mapInfosJSON.utf8).write(to: dataDir.appendingPathComponent("MapInfos.json"))
        try Data(map001JSON.utf8).write(to: dataDir.appendingPathComponent("Map001.json"))

        let originalActorsData = try Data(contentsOf: actorsURL)

        let game = GameEntry(title: "星屑の冒険者", rootPath: root.path, engine: .rpgMakerMV, preferredBackend: .wkWebView)
        let engine = NativeLocalizationEngine()
        let pkg = try engine.extractPackage(for: game, targetLanguage: .zhHans)

        #expect(pkg.adapter == .rpgMakerMVMZ)
        #expect(pkg.glossary.contains { $0.source == "アリス" })
        #expect(pkg.allSegments.contains { $0.speaker == "アリス" && $0.sourceText.contains("こんにちは") && $0.sourceText.contains("旅に出ましょう") })
        #expect(!pkg.allSegments.contains { $0.sourceText.contains("<KeepTag:1>") })

        let chunks = NativeLocalizationMarkdownCodec.exportMarkdownChunks(package: pkg)
        #expect(chunks.count == 1)
        #expect(chunks[0].markdown.contains("## 术语表 (Glossary)"))

        // Build simulated LLM reply translating the merged dialogue & title
        let titleSeg = pkg.allSegments.first { $0.sourceText == "星屑の冒険者" }!
        let dlgSeg = pkg.allSegments.first { $0.speaker == "アリス" }!
        let llmReply = """
        好的，以下是翻译结果：

        ### [ID: \(titleSeg.id)]
        ```tl
        星屑冒险者
        ```

        ### [ID: \(dlgSeg.id)]
        ```tl
        你好，\\\\N[1]！
        我们出发旅行吧。
        ```

        翻译完成！
        """
        let parsed = NativeLocalizationMarkdownCodec.parseTranslatedMarkdown(llmReply)
        #expect(parsed[titleSeg.id] == "星屑冒险者")

        let validation = NativeLocalizationMarkdownCodec.validateImport(translationsByID: parsed, against: pkg)
        #expect(validation.changedCount == 2)
        #expect(validation.controlCodeIssues.isEmpty)

        let clone = try engine.cloneAndApply(package: pkg, validation: validation, sourceGame: game, destinationRootURL: outRoot)
        #expect(clone.appliedSegmentsCount == 2)
        #expect(clone.patchedFilesCount == 2)

        // Verify cloned JSON updated & original directory untouched
        let clonedSystem = try String(contentsOf: clone.clonedGameURL.appendingPathComponent("www/data/System.json"), encoding: .utf8)
        let clonedMap = try String(contentsOf: clone.clonedGameURL.appendingPathComponent("www/data/Map001.json"), encoding: .utf8)
        #expect(clonedSystem.contains("星屑冒险者"))
        #expect(clonedMap.contains("我们出发旅行吧。"))
        #expect(try Data(contentsOf: actorsURL) == originalActorsData)
        #expect(FileManager.default.fileExists(atPath: clone.clonedGameURL.appendingPathComponent(".playfolio_translation_meta.json").path))
    }

    @Test("Control-code validator catches missing RPG Maker tokens")
    func controlCodeValidatorCatchesMissingToken() {
        let seg = LocalizationSegment(
            id: "M001_0001",
            sectionID: "map_001",
            speaker: "Hero",
            sourceText: "Hello \\N[1], your rank is \\C[2]S\\C[0]!",
            controlTokens: LocalizationControlTokenExtractor.extractTokens(from: "Hello \\N[1], your rank is \\C[2]S\\C[0]!", adapter: .rpgMakerMVMZ),
            locator: .rpgMakerJSON(relativePath: "www/data/Map001.json", jsonPath: [], commandIndices: [0])
        )
        let pkg = LocalizationPackage(
            gameID: UUID(), gameTitle: "Test", engine: .rpgMakerMV, adapter: .rpgMakerMVMZ,
            targetLanguage: .zhHans, glossary: [], sections: [LocalizationSection(id: "map_001", title: "Map 001", segments: [seg])]
        )
        let val = NativeLocalizationMarkdownCodec.validateImport(translationsByID: ["M001_0001": "你好，你的评级是 S！"], against: pkg)
        #expect(val.controlCodeIssues.count == 1)
        #expect(val.controlCodeIssues[0].missingTokens.contains("\\N[1]"))
    }

    @Test("Built-in Demo RPG extracts and patches cleanly end-to-end")
    func demoGameRoundTrip() throws {
        let root = try makeTempDir()
        let outRoot = try makeTempDir()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: outRoot)
        }

        _ = try DemoGameBuilder().createDemoGame(at: root)
        let game = GameEntry(title: "Demo", rootPath: root.path, engine: .rpgMakerMV, preferredBackend: .wkWebView)
        let engine = NativeLocalizationEngine()
        let pkg = try engine.extractPackage(for: game, targetLanguage: .zhHans)
        #expect(pkg.totalSegmentCount >= 4)

        let first = pkg.allSegments[0]
        let val = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [first.id: "测试翻译标题"], against: pkg)
        let res = try engine.cloneAndApply(package: pkg, validation: val, sourceGame: game, destinationRootURL: outRoot)
        #expect(res.appliedSegmentsCount == 1)
    }

    @Test("Ren'Py, TyranoScript, ONScripter, and HTML5 adapters extract & patch cleanly")
    func otherAdaptersRoundTrip() throws {
        let engine = NativeLocalizationEngine()

        // 1. Ren'Py
        let rpyDir = try makeTempDir()
        let outDir = try makeTempDir()
        defer {
            try? FileManager.default.removeItem(at: rpyDir)
            try? FileManager.default.removeItem(at: outDir)
        }
        try FileManager.default.createDirectory(at: rpyDir.appendingPathComponent("game"), withIntermediateDirectories: true)
        let rpySrc = """
        define e = Character("Eileen")
        label start:
            e "Hello [player_name]!"
        """
        try Data(rpySrc.utf8).write(to: rpyDir.appendingPathComponent("game/script.rpy"))
        let rpyGame = GameEntry(title: "RPY", rootPath: rpyDir.path, engine: .renpy, preferredBackend: .renpySDK)
        let rpyPkg = try engine.extractPackage(for: rpyGame, targetLanguage: .zhHans)
        #expect(rpyPkg.glossary.contains { $0.source == "Eileen" })
        let rpySeg = rpyPkg.allSegments.first!
        let rpyVal = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [rpySeg.id: "你好 [player_name]！"], against: rpyPkg)
        #expect(rpyVal.controlCodeIssues.isEmpty)
        let rpyClone = try engine.cloneAndApply(package: rpyPkg, validation: rpyVal, sourceGame: rpyGame, destinationRootURL: outDir)
        let rpyPatched = try String(contentsOf: rpyClone.clonedGameURL.appendingPathComponent("game/script.rpy"), encoding: .utf8)
        #expect(rpyPatched.contains("e \"你好 [player_name]！\""))

        // 2. TyranoScript
        let ksDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: ksDir) }
        try FileManager.default.createDirectory(at: ksDir.appendingPathComponent("data/scenario"), withIntermediateDirectories: true)
        let ksSrc = "*scene1\n#Akane\nWelcome home![p]\n"
        try Data(ksSrc.utf8).write(to: ksDir.appendingPathComponent("data/scenario/first.ks"))
        let ksGame = GameEntry(title: "KS", rootPath: ksDir.path, engine: .tyrano, preferredBackend: .wkWebView)
        let ksPkg = try engine.extractPackage(for: ksGame, targetLanguage: .zhHans)
        let ksSeg = ksPkg.allSegments.first!
        let ksVal = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [ksSeg.id: "欢迎回家！[p]"], against: ksPkg)
        let ksClone = try engine.cloneAndApply(package: ksPkg, validation: ksVal, sourceGame: ksGame, destinationRootURL: outDir)
        let ksPatched = try String(contentsOf: ksClone.clonedGameURL.appendingPathComponent("data/scenario/first.ks"), encoding: .utf8)
        #expect(ksPatched.contains("欢迎回家！[p]"))

        // 3. ONScripter (Shift-JIS)
        let onsDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: onsDir) }
        let onsSrc = "*start\nこんにちは世界！@\n"
        let sjisEnc = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.shiftJIS.rawValue)))
        try onsSrc.data(using: sjisEnc)!.write(to: onsDir.appendingPathComponent("0.txt"))
        let onsGame = GameEntry(title: "ONS", rootPath: onsDir.path, engine: .onscripter, preferredBackend: .onscripterYuri)
        let onsPkg = try engine.extractPackage(for: onsGame, targetLanguage: .zhHans)
        let onsSeg = onsPkg.allSegments.first!
        let onsVal = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [onsSeg.id: "你好世界！"], against: onsPkg)
        let onsClone = try engine.cloneAndApply(package: onsPkg, validation: onsVal, sourceGame: onsGame, destinationRootURL: outDir)
        let onsPatched = try String(contentsOf: onsClone.clonedGameURL.appendingPathComponent("0.txt"), encoding: .utf8)
        #expect(onsPatched.contains("你好世界！@"))

        // 4. HTML5 JSON locale
        let webDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: webDir) }
        try FileManager.default.createDirectory(at: webDir.appendingPathComponent("locales"), withIntermediateDirectories: true)
        try Data(#"{"ui":{"start":"Start Game"}}"#.utf8).write(to: webDir.appendingPathComponent("locales/en.json"))
        let webGame = GameEntry(title: "WEB", rootPath: webDir.path, engine: .html5, preferredBackend: .wkWebView)
        let webPkg = try engine.extractPackage(for: webGame, targetLanguage: .zhHans)
        let webSeg = webPkg.allSegments.first!
        let webVal = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [webSeg.id: "开始游戏"], against: webPkg)
        let webClone = try engine.cloneAndApply(package: webPkg, validation: webVal, sourceGame: webGame, destinationRootURL: outDir)
        let webPatched = try String(contentsOf: webClone.clonedGameURL.appendingPathComponent("locales/en.json"), encoding: .utf8)
        #expect(webPatched.contains("开始游戏"))
    }

    @Test("Multi-chunk Markdown splitting repeats glossary and unsupported engines report honestly")
    func multiChunkAndUnsupported() throws {
        let segs = (1...5).map { i in
            LocalizationSegment(id: "S_\(i)", sectionID: "sec", sourceText: "Line \(i)", locator: .jsonKeyPath(relativePath: "a.json", keyPath: ["k\(i)"]))
        }
        let pkg = LocalizationPackage(
            gameID: UUID(),
            gameTitle: "Chunked",
            engine: .html5,
            adapter: .html5JSON,
            targetLanguage: .zhHans,
            glossary: [LocalizationGlossaryEntry(id: "g1", source: "Hero", category: "角色")],
            sections: [LocalizationSection(id: "sec", title: "Chapter 1", segments: segs)]
        )
        let chunks = NativeLocalizationMarkdownCodec.exportMarkdownChunks(package: pkg, maxSegmentsPerChunk: 2)
        #expect(chunks.count == 3)
        #expect(chunks.allSatisfy { $0.markdown.contains("## 术语表 (Glossary)") })

        let engine = NativeLocalizationEngine()
        let report = try engine.inspect(game: GameEntry(title: "Flash", rootPath: "/tmp", engine: .flash, preferredBackend: .ruffle))
        #expect(report.isSupported == false)
        #expect(report.adapter == .unsupported)
    }
}
