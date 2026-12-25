import Foundation
import Testing
@testable import HakuCore
@testable import HakuOCR

@Suite("Phase 15 QA Fix Regression Tests (v0.9.6 build 37)")
struct Stage15QAFixTests {
    @Test("SensitiveDataRedactor is idempotent without double closing bracket")
    func testRedactorIdempotency() {
        let once = SensitiveDataRedactor.redact("token=secretTest123")
        #expect(once == "token=[REDACTED]")
        let twice = SensitiveDataRedactor.redact(once)
        #expect(twice == "token=[REDACTED]")
        let thrice = SensitiveDataRedactor.redact(twice)
        #expect(thrice == "token=[REDACTED]")

        let quoted = SensitiveDataRedactor.redact("api_key=\"abc123def\"")
        #expect(quoted == "api_key=[REDACTED]")
        #expect(SensitiveDataRedactor.redact(quoted) == "api_key=[REDACTED]")

        let bearer = SensitiveDataRedactor.redact("Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.foo")
        #expect(!bearer.contains("eyJhbGciOiJIUzI1NiJ9"))
        #expect(!bearer.contains("]]"))
        #expect(bearer.contains("[REDACTED]"))
        #expect(SensitiveDataRedactor.redact(bearer) == bearer)

        // End-to-end inside AIDiagnosticPromptBuilder (redacts description AND final prompt)
        let game = GameEntry(title: "Demo", rootPath: "/tmp/demo", engine: .rpgMakerMV, preferredBackend: .wkWebView)
        let ctx = AIDiagnosticContext(
            game: game,
            session: nil,
            appVersion: "0.9.6",
            appBuild: "37",
            diagnosticsRootPath: "/tmp/diag",
            runtimesRootPath: "/tmp/rt",
            savesRootPath: "/tmp/saves",
            userSymptoms: [.blackScreenOrMissingVisual],
            userDescription: "黑屏，token=secretTest123",
            language: .zhHans
        )
        let built = AIDiagnosticPromptBuilder.build(template: .guideMe, context: ctx)
        #expect(built.prompt.contains("token=[REDACTED]"))
        #expect(!built.prompt.contains("[REDACTED]]"))
        #expect(!built.prompt.contains("secretTest123"))
    }

    @Test("TroubleshooterGameGroup deduplicates archived logs by path/title and labels truly removed games")
    func testTroubleshooterDeduplication() throws {
        let activeID = UUID()
        let oldDemoID = UUID()
        let removedID1 = UUID()
        let removedID2 = UUID()

        let activeGame = GameEntry(
            id: activeID,
            title: "星屑の冒険者 (Playfolio Demo)",
            rootPath: "/tmp/games/demo",
            engine: .rpgMakerMV,
            preferredBackend: .wkWebView
        )

        func makeSession(id: UUID = UUID(), gameID: UUID, title: String, rootPath: String, offset: TimeInterval, exitCode: Int32 = 0) -> StoredDiagnosticSession {
            let manifest = SessionDiagnosticManifest(
                sessionID: id,
                startedAt: Date().addingTimeInterval(offset),
                endedAt: Date().addingTimeInterval(offset + 5),
                exitCode: exitCode,
                wasTerminatedByUser: false,
                appVersion: "0.9.6",
                appBuild: "37",
                appEdition: "Apple Silicon",
                gameID: gameID,
                gameTitle: title,
                gameEngine: "RPG Maker MV",
                gameRootPath: rootPath,
                saveDirectoryPath: "/tmp/saves",
                backend: RuntimeBackend.wkWebView.rawValue,
                workingDirectoryPath: rootPath
            )
            return StoredDiagnosticSession(
                directoryURL: URL(fileURLWithPath: "/tmp/diag/\(id.uuidString)"),
                manifest: manifest
            )
        }

        let sessions = [
            makeSession(gameID: activeID, title: "星屑の冒険者 (Playfolio Demo)", rootPath: "/tmp/games/demo", offset: -10),
            makeSession(gameID: oldDemoID, title: "星屑の冒険者 (Playfolio Demo)", rootPath: "/tmp/old-demo", offset: -100, exitCode: 1),
            makeSession(gameID: removedID1, title: "Archived VN", rootPath: "/tmp/vn1", offset: -50),
            makeSession(gameID: removedID2, title: "archived vn", rootPath: "/tmp/vn2", offset: -200, exitCode: 2)
        ]

        let groups = TroubleshooterGameGroup.build(games: [activeGame], sessions: sessions)
        #expect(groups.count == 2)

        let activeGroup = try #require(groups.first(where: { $0.id == activeID }))
        #expect(activeGroup.isInLibrary == true)
        #expect(activeGroup.runCount == 2)
        #expect(activeGroup.matchedGameIDs == Set([activeID, oldDemoID]))
        #expect(activeGroup.hasRecentCrash == false) // newest run exited 0

        let removedGroup = try #require(groups.first(where: { $0.isInLibrary == false }))
        #expect(removedGroup.title == "Archived VN")
        #expect(removedGroup.runCount == 2)
        #expect(removedGroup.matchedGameIDs == Set([removedID1, removedID2]))
        #expect(removedGroup.hasRecentCrash == false)
    }

    @Test("AIFixPatchError provides clear Chinese and English localized messages")
    func testAIFixPatchErrorLocalization() {
        #expect(AIFixPatchError.unparseableJSONObject.localizedMessage(.zhHans).contains("无法解析"))
        #expect(AIFixPatchError.unparseableJSONObject.localizedMessage(.en).contains("Could not parse"))
        #expect(AIFixPatchError.missingSchemaVersion.localizedMessage(.zhHans).contains("schemaVersion"))
        #expect(AIFixPatchError.unsupportedSchemaVersion(2).localizedMessage(.zhHans).contains("不支持"))
        #expect(AIFixPatchError.targetGameNotFound("Foo").localizedMessage(.zhHans).contains("未能"))
        #expect(AIFixPatchError.targetGameNotFound("Foo").localizedMessage(.en).contains("Could not match"))
    }

    @Test("WindowCaptureRegion.excludingTopChrome excludes titlebar and HUD accurately and clamps safely")
    func testExcludingTopChrome() {
        let region = WindowCaptureRegion.excludingTopChrome(topChromePoints: 70, windowHeightPoints: 700)
        guard case .custom(let rect) = region else {
            Issue.record("Expected custom region")
            return
        }
        #expect(abs(rect.origin.x - 0.0) < 0.0001)
        #expect(abs(rect.origin.y - 0.1) < 0.0001)
        #expect(abs(rect.size.width - 1.0) < 0.0001)
        #expect(abs(rect.size.height - 0.9) < 0.0001)

        #expect(WindowCaptureRegion.excludingTopChrome(topChromePoints: 0, windowHeightPoints: 700) == .fullWindow)
        #expect(WindowCaptureRegion.excludingTopChrome(topChromePoints: 50, windowHeightPoints: 0) == .fullWindow)

        let clamped = WindowCaptureRegion.excludingTopChrome(topChromePoints: 500, windowHeightPoints: 600)
        guard case .custom(let cRect) = clamped else {
            Issue.record("Expected clamped custom region")
            return
        }
        #expect(abs(cRect.origin.y - 0.35) < 0.0001)
        #expect(abs(cRect.size.height - 0.65) < 0.0001)
    }

    @Test("Custom OpenAI subtitle stays concise to avoid truncation")
    func testCustomOpenAISubtitleConcise() {
        let zh = OnlineTranslationEngine.customOpenAI.localizedSubtitle(.zhHans)
        let en = OnlineTranslationEngine.customOpenAI.localizedSubtitle(.en)
        #expect(zh.count <= 32)
        #expect(en.count <= 32)
    }
}
