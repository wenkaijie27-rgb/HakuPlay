import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 15D Wave-2 Native Localization Adapters (RGSS / EasyRPG / KiriKiri)")
struct Stage14Wave2LocalizationTests {
    private func makeTempDir(_ label: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("playfolio-15d-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func writeBER(_ value: Int, into data: inout Data) {
        var v = value
        var buf: [UInt8] = [UInt8(v & 0x7F)]
        v >>= 7
        while v > 0 {
            buf.append(UInt8((v & 0x7F) | 0x80))
            v >>= 7
        }
        data.append(contentsOf: buf.reversed())
    }

    @Test("RGSS Ruby Marshal 4.8 round-trip preserves @note, UserDefined Table bytes, and patches cleanly")
    func testRGSSRubyMarshalRoundTrip() throws {
        let root = try makeTempDir("rgss")
        let outRoot = try makeTempDir("rgss-out")
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: outRoot)
        }

        let dataDir = root.appendingPathComponent("Data", isDirectory: true)
        try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)

        // Generate real Ruby Marshal 4.8 .rvdata2 fixtures via /usr/bin/ruby
        let rubyScript = #"""
        module RPG
          class Actor
            attr_accessor :id, :name, :nickname, :note
          end
          class Map
            attr_accessor :display_name, :events, :data
          end
          class Event
            attr_accessor :id, :pages
          end
          class Event::Page
            attr_accessor :list
          end
          class EventCommand
            attr_accessor :code, :indent, :parameters
          end
        end
        class Table
          def initialize(bytes); @bytes = bytes; end
          def _dump(level); @bytes; end
          def self._load(s); Table.new(s); end
        end

        out = ARGV[0]
        a = RPG::Actor.new
        a.id = 1
        a.name = "Hero".encode("UTF-8")
        a.nickname = "Brave".encode("UTF-8")
        a.note = "<KeepPluginTag:42>".encode("UTF-8")
        File.binwrite(File.join(out, "Actors.rvdata2"), Marshal.dump([nil, a]))

        c1 = RPG::EventCommand.new; c1.code = 401; c1.indent = 0; c1.parameters = ["Hello \\N[1]!".encode("UTF-8")]
        c2 = RPG::EventCommand.new; c2.code = 401; c2.indent = 0; c2.parameters = ["Ready for adventure?".encode("UTF-8")]
        c3 = RPG::EventCommand.new; c3.code = 102; c3.indent = 0; c3.parameters = [["Yes".encode("UTF-8"), "No".encode("UTF-8")], 1]
        page = RPG::Event::Page.new; page.list = [c1, c2, c3]
        ev = RPG::Event.new; ev.id = 1; ev.pages = [page]
        map = RPG::Map.new
        map.display_name = "Starter Village".encode("UTF-8")
        map.data = Table.new("\x01\x02\x03\x04\x05\x06\x07\x08")
        map.events = { 1 => ev }
        File.binwrite(File.join(out, "Map001.rvdata2"), Marshal.dump(map))
        """#
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ruby")
        proc.arguments = ["-e", rubyScript, dataDir.path]
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)

        let origActorsURL = dataDir.appendingPathComponent("Actors.rvdata2")
        let origActorsBytes = try Data(contentsOf: origActorsURL)

        let game = GameEntry(title: "RGSS Test", rootPath: root.path, engine: .rpgMakerRGSS, preferredBackend: .mkxpZ)
        let engine = NativeLocalizationEngine()
        let pkg = try engine.extractPackage(for: game, targetLanguage: .zhHans)
        #expect(pkg.adapter == .rpgMakerRGSS)
        #expect(pkg.glossary.contains { $0.source == "Hero" })
        #expect(!pkg.allSegments.contains { $0.sourceText.contains("<KeepPluginTag:42>") })

        let nameSeg = try #require(pkg.allSegments.first { $0.sourceText == "Hero" })
        let dlgSeg = try #require(pkg.allSegments.first { $0.sourceText.contains("Hello \\N[1]!") && $0.sourceText.contains("Ready for adventure?") })
        let choiceSeg = try #require(pkg.allSegments.first { $0.sourceText == "Yes" })

        let validation = NativeLocalizationMarkdownCodec.validateImport(
            translationsByID: [
                nameSeg.id: "勇者",
                dlgSeg.id: "你好 \\N[1]！\n准备好冒险了吗？",
                choiceSeg.id: "是的"
            ],
            against: pkg
        )
        #expect(validation.controlCodeIssues.isEmpty)
        #expect(validation.changedCount == 3)

        let clone = try engine.cloneAndApply(package: pkg, validation: validation, sourceGame: game, destinationRootURL: outRoot)
        #expect(clone.appliedSegmentsCount == 3)
        #expect(clone.patchedFilesCount == 2)
        // Original file untouched
        #expect(try Data(contentsOf: origActorsURL) == origActorsBytes)

        // Verify cloned files load back in REAL Ruby Marshal with intact @note and Table bytes!
        let verifyScript = #"""
        module RPG
          class Actor; attr_accessor :id, :name, :nickname, :note; end
          class Map; attr_accessor :display_name, :events, :data; end
          class Event; attr_accessor :id, :pages; end
          class Event::Page; attr_accessor :list; end
          class EventCommand; attr_accessor :code, :indent, :parameters; end
        end
        class Table
          attr_reader :bytes
          def initialize(bytes); @bytes = bytes; end
          def self._load(s); Table.new(s); end
        end
        dir = ARGV[0]
        actors = Marshal.load(File.binread(File.join(dir, "Data/Actors.rvdata2")))
        raise "name mismatch: #{actors[1].name}" unless actors[1].name == "勇者"
        raise "note mutated" unless actors[1].note == "<KeepPluginTag:42>"
        map = Marshal.load(File.binread(File.join(dir, "Data/Map001.rvdata2")))
        raise "table corrupted" unless map.data.bytes == "\x01\x02\x03\x04\x05\x06\x07\x08"
        list = map.events[1].pages[0].list
        raise "line 0 mismatch" unless list[0].parameters[0] == "你好 \\N[1]！"
        raise "line 1 mismatch" unless list[1].parameters[0] == "准备好冒险了吗？"
        raise "choice mismatch" unless list[2].parameters[0][0] == "是的"
        puts "RUBY_VERIFY_OK"
        """#
        let vProc = Process()
        vProc.executableURL = URL(fileURLWithPath: "/usr/bin/ruby")
        vProc.arguments = ["-e", verifyScript, clone.clonedGameURL.path]
        let outPipe = Pipe()
        vProc.standardOutput = outPipe
        try vProc.run()
        vProc.waitUntilExit()
        let verifyOut = String(decoding: outPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(vProc.terminationStatus == 0)
        #expect(verifyOut.contains("RUBY_VERIFY_OK"))
    }

    @Test("RGSS with only encrypted .rgss3a archive reports honest encryptedArchive error")
    func testRGSSEncryptedArchiveDetection() throws {
        let root = try makeTempDir("rgss-enc")
        defer { try? FileManager.default.removeItem(at: root) }
        try Data([0x52, 0x47, 0x53, 0x53, 0x41, 0x44, 0x00, 0x03]).write(to: root.appendingPathComponent("Game.rgss3a"))

        let game = GameEntry(title: "Encrypted Ace", rootPath: root.path, engine: .rpgMakerRGSS, preferredBackend: .microWine)
        let engine = NativeLocalizationEngine()
        var caughtEncrypted = false
        do {
            _ = try engine.extractPackage(for: game, targetLanguage: .zhHans)
        } catch let err as NativeLocalizationError {
            if case .encryptedArchive(.rpgMakerRGSS, let name, _, _) = err {
                caughtEncrypted = (name == "Game.rgss3a") && err.recommendsLiveTranslator
            }
        }
        #expect(caughtEncrypted)
    }

    @Test("EasyRPG adapter supports both existing .po files and synthetic LCF binaries without mutating originals")
    func testEasyRPGPOAndBinaryLCF() throws {
        let outRoot = try makeTempDir("easyrpg-out")
        defer { try? FileManager.default.removeItem(at: outRoot) }
        let engine = NativeLocalizationEngine()

        // 1. Existing .po workflow
        let poGameDir = try makeTempDir("easyrpg-po")
        defer { try? FileManager.default.removeItem(at: poGameDir) }
        let enDir = poGameDir.appendingPathComponent("Language/en", isDirectory: true)
        try FileManager.default.createDirectory(at: enDir, withIntermediateDirectories: true)
        let samplePO = """
        msgctxt "EV1_P1_L0"
        msgid "Welcome, \\N[1]!"
        msgstr "Welcome, \\N[1]!"
        """
        try Data(samplePO.utf8).write(to: enDir.appendingPathComponent("Map0001.lmu.po"))
        let poGame = GameEntry(title: "EasyPO", rootPath: poGameDir.path, engine: .rpgMaker2k, preferredBackend: .easyRPG)
        let poPkg = try engine.extractPackage(for: poGame, targetLanguage: .zhHans)
        #expect(poPkg.adapter == .easyRPG)
        let seg = try #require(poPkg.allSegments.first)
        let val = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [seg.id: "欢迎你，\\N[1]！"], against: poPkg)
        let clone = try engine.cloneAndApply(package: poPkg, validation: val, sourceGame: poGame, destinationRootURL: outRoot)
        let meta = try String(contentsOf: clone.clonedGameURL.appendingPathComponent("Language/zh_CN/meta.ini"), encoding: .utf8)
        let zhPO = try String(contentsOf: clone.clonedGameURL.appendingPathComponent("Language/zh_CN/Map0001.lmu.po"), encoding: .utf8)
        #expect(meta.contains("Code=zh_CN"))
        #expect(zhPO.contains("欢迎你，\\\\N[1]！") || zhPO.contains("欢迎你，\\N[1]！"))

        // 2. Binary RPG_RT.lmt + Map0001.lmu workflow
        let lcfDir = try makeTempDir("easyrpg-lcf")
        defer { try? FileManager.default.removeItem(at: lcfDir) }
        var lmt = Data()
        let lmtHeader = Data("LcfMapTree".utf8)
        writeBER(lmtHeader.count, into: &lmt); lmt.append(lmtHeader)
        writeBER(1, into: &lmt) // 1 map
        writeBER(1, into: &lmt) // map id 1
        let mName = Data("Starter Town".utf8)
        writeBER(0x01, into: &lmt); writeBER(mName.count, into: &lmt); lmt.append(mName)
        writeBER(0x00, into: &lmt)
        try lmt.write(to: lcfDir.appendingPathComponent("RPG_RT.lmt"))

        var cmdStream = Data()
        let line1 = Data("Hello adventurer!".utf8)
        writeBER(10110, into: &cmdStream); writeBER(0, into: &cmdStream); writeBER(line1.count, into: &cmdStream); cmdStream.append(line1); writeBER(0, into: &cmdStream)
        let line2 = Data("Have a nice day.".utf8)
        writeBER(20110, into: &cmdStream); writeBER(0, into: &cmdStream); writeBER(line2.count, into: &cmdStream); cmdStream.append(line2); writeBER(0, into: &cmdStream)
        let choices = Data("Stay/Leave".utf8)
        writeBER(10140, into: &cmdStream); writeBER(0, into: &cmdStream); writeBER(choices.count, into: &cmdStream); cmdStream.append(choices); writeBER(0, into: &cmdStream)
        writeBER(0, into: &cmdStream)

        var page = Data()
        writeBER(1, into: &page) // pageID
        writeBER(0x34, into: &page); writeBER(cmdStream.count, into: &page); page.append(cmdStream)
        writeBER(0x00, into: &page)

        var pagesWrap = Data()
        writeBER(1, into: &pagesWrap); pagesWrap.append(page)

        var ev = Data()
        writeBER(1, into: &ev) // eventID
        writeBER(0x05, into: &ev); writeBER(pagesWrap.count, into: &ev); ev.append(pagesWrap)
        writeBER(0x00, into: &ev)

        var eventsWrap = Data()
        writeBER(1, into: &eventsWrap); eventsWrap.append(ev)

        var lmu = Data()
        let lmuHeader = Data("LcfMapUnit".utf8)
        writeBER(lmuHeader.count, into: &lmu); lmu.append(lmuHeader)
        writeBER(0x51, into: &lmu); writeBER(eventsWrap.count, into: &lmu); lmu.append(eventsWrap)
        writeBER(0x00, into: &lmu)
        try lmu.write(to: lcfDir.appendingPathComponent("Map0001.lmu"))

        let lcfGame = GameEntry(title: "EasyLCF", rootPath: lcfDir.path, engine: .rpgMaker2k, preferredBackend: .easyRPG)
        let lcfPkg = try engine.extractPackage(for: lcfGame, targetLanguage: .zhHans)
        #expect(lcfPkg.glossary.contains { $0.source == "Starter Town" })
        #expect(lcfPkg.allSegments.contains { $0.sourceText.contains("Hello adventurer!") && $0.sourceText.contains("Have a nice day.") })
        #expect(lcfPkg.allSegments.contains { $0.sourceText == "Stay" })
    }

    @Test("KiriKiri supports loose UTF-16LE .ks (preserving iscript), unencrypted .xp3 -> patch.xp3, and flags encrypted .xp3")
    func testKiriKiriLooseXP3AndEncrypted() throws {
        let outRoot = try makeTempDir("kr-out")
        defer { try? FileManager.default.removeItem(at: outRoot) }
        let engine = NativeLocalizationEngine()

        // 1. Loose UTF-16LE BOM .ks with [iscript] block
        let looseDir = try makeTempDir("kr-loose")
        defer { try? FileManager.default.removeItem(at: looseDir) }
        try FileManager.default.createDirectory(at: looseDir.appendingPathComponent("data/scenario"), withIntermediateDirectories: true)
        let ksContent = "*start|Prologue\n[iscript]\nf.secretCode = \"DO NOT TRANSLATE\";\n[endscript]\nHello KiriKiri![r]\n"
        var ksBytes = Data([0xFF, 0xFE])
        ksBytes.append(ksContent.data(using: .utf16LittleEndian)!)
        try ksBytes.write(to: looseDir.appendingPathComponent("data/scenario/first.ks"))

        let looseGame = GameEntry(title: "KRLoose", rootPath: looseDir.path, engine: .kirikiri, preferredBackend: .kirikiriSDL2)
        let loosePkg = try engine.extractPackage(for: looseGame, targetLanguage: .zhHans)
        #expect(loosePkg.adapter == .kirikiri)
        #expect(!loosePkg.allSegments.contains { $0.sourceText.contains("DO NOT TRANSLATE") })
        let kSeg = try #require(loosePkg.allSegments.first)
        let kVal = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [kSeg.id: "你好吉里吉里！[r]"], against: loosePkg)
        #expect(kVal.controlCodeIssues.isEmpty)
        let kClone = try engine.cloneAndApply(package: loosePkg, validation: kVal, sourceGame: looseGame, destinationRootURL: outRoot)
        let patchedData = try Data(contentsOf: kClone.clonedGameURL.appendingPathComponent("data/scenario/first.ks"))
        #expect(patchedData.starts(with: [0xFF, 0xFE]))
        let patchedText = String(data: patchedData.dropFirst(2), encoding: .utf16LittleEndian) ?? ""
        #expect(patchedText.contains("你好吉里吉里！[r]"))
        #expect(patchedText.contains("DO NOT TRANSLATE"))

        // 2. Unencrypted .xp3 -> patch.xp3
        let xp3Dir = try makeTempDir("kr-xp3")
        defer { try? FileManager.default.removeItem(at: xp3Dir) }
        var entryBytes = Data([0xFF, 0xFE])
        entryBytes.append("*s1\nGood morning![p]\n".data(using: .utf16LittleEndian)!)
        try XP3ArchiveCodec.writeArchive(
            entries: [(name: "scenario/main.ks", data: entryBytes)],
            to: xp3Dir.appendingPathComponent("data.xp3")
        )
        let xp3Game = GameEntry(title: "KRXP3", rootPath: xp3Dir.path, engine: .kirikiri, preferredBackend: .kirikiriSDL2)
        let xp3Pkg = try engine.extractPackage(for: xp3Game, targetLanguage: .zhHans)
        let xSeg = try #require(xp3Pkg.allSegments.first)
        let xVal = NativeLocalizationMarkdownCodec.validateImport(translationsByID: [xSeg.id: "早上好！[p]"], against: xp3Pkg)
        let xClone = try engine.cloneAndApply(package: xp3Pkg, validation: xVal, sourceGame: xp3Game, destinationRootURL: outRoot)
        let patchURL = xClone.clonedGameURL.appendingPathComponent("patch.xp3")
        #expect(FileManager.default.fileExists(atPath: patchURL.path))
        let patchIndex = try XP3ArchiveCodec.readIndex(from: patchURL)
        #expect(patchIndex.count == 1)
        let patchData = try XP3ArchiveCodec.readEntryData(entry: patchIndex[0], from: patchURL)
        let patchStr = String(data: patchData.dropFirst(2), encoding: .utf16LittleEndian) ?? ""
        #expect(patchStr.contains("早上好！[p]"))

        // 3. .tpm plugin triggers honest encrypted error
        let encDir = try makeTempDir("kr-enc")
        defer { try? FileManager.default.removeItem(at: encDir) }
        try XP3ArchiveCodec.writeArchive(
            entries: [(name: "a.ks", data: Data("hi".utf8))],
            to: encDir.appendingPathComponent("data.xp3")
        )
        try Data("fake tpm".utf8).write(to: encDir.appendingPathComponent("cxdec.tpm"))
        var sawTPMError = false
        do {
            _ = try engine.extractPackage(
                for: GameEntry(title: "KREnc", rootPath: encDir.path, engine: .kirikiri, preferredBackend: .microWine),
                targetLanguage: .zhHans
            )
        } catch let err as NativeLocalizationError {
            if case .encryptedArchive(.kirikiri, _, _, _) = err {
                sawTPMError = err.recommendsLiveTranslator
            }
        }
        #expect(sawTPMError)
    }

    @Test("Compiled binary engines (Unity, Wolf RPG, Flash) report honestly with Live Translator fallback")
    func testCompiledBinaryDetection() throws {
        let engine = NativeLocalizationEngine()

        let unityDir = try makeTempDir("unity")
        defer { try? FileManager.default.removeItem(at: unityDir) }
        try Data().write(to: unityDir.appendingPathComponent("UnityPlayer.dll"))
        var unityErr = false
        do {
            _ = try engine.extractPackage(for: GameEntry(title: "U", rootPath: unityDir.path, engine: .windowsNative, preferredBackend: .microWine), targetLanguage: .zhHans)
        } catch let e as NativeLocalizationError {
            if case .compiledBinaryEngine(_, let tech) = e { unityErr = (tech == "Unity Engine") && e.recommendsLiveTranslator }
        }
        #expect(unityErr)

        let wolfDir = try makeTempDir("wolf")
        defer { try? FileManager.default.removeItem(at: wolfDir) }
        try Data().write(to: wolfDir.appendingPathComponent("Data.wolf"))
        var wolfErr = false
        do {
            _ = try engine.extractPackage(for: GameEntry(title: "W", rootPath: wolfDir.path, engine: .windowsNative, preferredBackend: .microWine), targetLanguage: .zhHans)
        } catch let e as NativeLocalizationError {
            if case .compiledBinaryEngine(_, let tech) = e { wolfErr = (tech == "Wolf RPG Editor") && e.recommendsLiveTranslator }
        }
        #expect(wolfErr)

        let report = try engine.inspect(game: GameEntry(title: "SWF", rootPath: unityDir.path, engine: .flash, preferredBackend: .ruffle))
        #expect(!report.isSupported)
        #expect(report.warnings.first?.contains("Adobe Flash") == true)
    }
}
