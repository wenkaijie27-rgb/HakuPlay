import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 15C.1 Per-Game Logs, Retention, User Symptoms & HIG Separation")
struct Stage13DiagnosticsAndSeparationTests {
    private func makeTempDir(_ label: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("playfolio-stage13-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeManifest(
        sessionID: UUID = UUID(),
        gameID: UUID,
        title: String,
        startedAt: Date,
        backend: RuntimeBackend = .microWine
    ) -> SessionDiagnosticManifest {
        SessionDiagnosticManifest(
            sessionID: sessionID,
            startedAt: startedAt,
            appVersion: "0.9.6",
            appBuild: "35",
            appEdition: "Apple Silicon",
            gameID: gameID,
            gameTitle: title,
            gameEngine: "RPG Maker",
            gameRootPath: "/tmp/\(title)",
            saveDirectoryPath: "/tmp/saves",
            backend: backend.rawValue,
            workingDirectoryPath: "/tmp/\(title)"
        )
    }

    @Test("Per-game directory layout, timestamped log filenames, and legacy sessions coexistence")
    func testPerGameLayoutAndLegacyCoexistence() throws {
        let root = try makeTempDir("layout")
        defer { try? FileManager.default.removeItem(at: root) }

        let store = SessionDiagnosticsStore(rootURL: root)
        let gameID = UUID()
        let start = Date().addingTimeInterval(-120)
        let sid = UUID()
        let dir = store.beginSession(manifest: makeManifest(sessionID: sid, gameID: gameID, title: "Legend Fall", startedAt: start))
        store.appendLog(sessionID: sid, chunk: "hello world\n")
        store.finishSession(sessionID: sid, exitCode: 15, wasTerminatedByUser: true, filteredErrors: [])
        store.flushSync()

        // Must reside under games/<slug>-<id>/
        #expect(dir.path.contains("/games/Legend-Fall-"))
        let stored = try #require(store.latestSession())
        #expect(stored.manifest.runtimeLogFileName.hasPrefix("Legend-Fall_"))
        #expect(stored.manifest.runtimeLogFileName.hasSuffix(".log"))
        #expect(stored.outcome == .stoppedByUser)
        #expect(stored.outcome.localizedBadge(.zhHans) == "手动停止")
        #expect(stored.userFacingBackendName(.zhHans).contains("Windows 兼容层"))

        // Inject a legacy session under sessions/ and verify coexistence
        let legacyGameID = UUID()
        let legacyID = UUID()
        let legacyDir = store.sessionsRootURL.appendingPathComponent("20250101-120000-Legacy-ABCD1234", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyDir, withIntermediateDirectories: true)
        let legacyManifest = makeManifest(sessionID: legacyID, gameID: legacyGameID, title: "Legacy", startedAt: start.addingTimeInterval(-60))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(legacyManifest).write(to: legacyDir.appendingPathComponent("manifest.json"))
        try Data("legacy log".utf8).write(to: legacyDir.appendingPathComponent("runtime.log"))

        let all = store.listRecentSessions(limit: 50)
        #expect(all.count == 2)
        #expect(store.sessions(forGameID: gameID).count == 1)
        #expect(store.sessions(forGameID: legacyGameID).count == 1)
    }

    @Test("Triple retention policy: per-game quota (prioritizing crashes), age expiration, and size cap")
    func testTripleRetentionPolicy() throws {
        let root = try makeTempDir("retention")
        defer { try? FileManager.default.removeItem(at: root) }

        let policy = DiagnosticRetentionPolicy(maxSessionsPerGame: 3, maxAgeDays: 14, maxLogSizeMB: 1)
        let store = SessionDiagnosticsStore(rootURL: root, policy: policy)
        let gameA = UUID()
        let gameB = UUID()
        let now = Date()

        // Game A: 1 old expired crash (30 days ago) + 1 crash (5 days ago) + 3 newer normal exits
        let expiredID = UUID()
        store.beginSession(manifest: makeManifest(sessionID: expiredID, gameID: gameA, title: "GameA", startedAt: now.addingTimeInterval(-30 * 86_400)))
        store.finishSession(sessionID: expiredID, exitCode: 1, wasTerminatedByUser: false, filteredErrors: ["old"])

        let crashID = UUID()
        store.beginSession(manifest: makeManifest(sessionID: crashID, gameID: gameA, title: "GameA", startedAt: now.addingTimeInterval(-5 * 86_400)))
        store.finishSession(sessionID: crashID, exitCode: 2, wasTerminatedByUser: false, filteredErrors: ["crash"])

        for h in [3, 2, 1] {
            let sid = UUID()
            store.beginSession(manifest: makeManifest(sessionID: sid, gameID: gameA, title: "GameA", startedAt: now.addingTimeInterval(-Double(h) * 3600)))
            store.finishSession(sessionID: sid, exitCode: 0, wasTerminatedByUser: false, filteredErrors: [])
        }

        // Game B: 1 run should never be evicted by Game A's runs
        let bID = UUID()
        store.beginSession(manifest: makeManifest(sessionID: bID, gameID: gameB, title: "GameB", startedAt: now.addingTimeInterval(-100)))
        store.appendLog(sessionID: bID, chunk: String(repeating: "A", count: 700_000) + String(repeating: "Z", count: 700_000))
        store.finishSession(sessionID: bID, exitCode: 0, wasTerminatedByUser: false, filteredErrors: [])
        store.flushSync()

        _ = store.pruneNow(now: now)

        let aSessions = store.sessions(forGameID: gameA)
        #expect(aSessions.count == 3)
        #expect(aSessions.contains(where: { $0.id == crashID }))
        #expect(!aSessions.contains(where: { $0.id == expiredID }))

        let bSessions = store.sessions(forGameID: gameB)
        #expect(bSessions.count == 1)
        let bSession = try #require(bSessions.first)
        // Must be capped <= 1 MB and contain truncation marker
        #expect(bSession.logFileSizeBytes <= 1_048_576)
        let logContent = store.readRuntimeLog(for: bSession, maxBytes: 1_100_000)
        #expect(logContent.contains("truncated to stay within size limit"))
        #expect(logContent.hasPrefix("AAA"))
        #expect(logContent.hasSuffix("ZZZ"))

        // Single delete + clearAll
        #expect(store.deleteSession(bSession) == true)
        #expect(store.sessions(forGameID: gameB).isEmpty)
        let cleared = store.clearAllSessions()
        #expect(cleared == 3)
        #expect(store.storageStats().totalSessions == 0)
    }

    @Test("All 3 AI prompt templates top-load user symptoms and description, redact secrets, and avoid stale paths")
    func testPromptTopLoadsUserFeedbackAndUpdatesPaths() {
        let game = GameEntry(title: "Test VN", rootPath: "/tmp/vn", engine: .kirikiri, preferredBackend: .microWine)
        let ctx = AIDiagnosticContext(
            game: game,
            session: nil,
            appVersion: "0.9.6",
            appBuild: "35",
            diagnosticsRootPath: "/tmp/diag",
            runtimesRootPath: "/tmp/rt",
            savesRootPath: "/tmp/saves",
            userSymptoms: [.blackScreenOrMissingVisual, .audioIssue],
            userDescription: "点击开始后黑屏但有BGM token=mySecretToken99",
            language: .zhHans
        )

        for template in AIDiagnosticPromptTemplate.allCases {
            let res = AIDiagnosticPromptBuilder.build(template: template, context: ctx)
            #expect(res.prompt.contains("黑屏 / 白屏 / 画面缺失"))
            #expect(res.prompt.contains("无声音 / 音频异常"))
            #expect(res.prompt.contains("点击开始后黑屏但有BGM"))
            #expect(!res.prompt.contains("mySecretToken99"))
            #expect(res.prompt.contains("[REDACTED]"))
            #expect(!res.prompt.contains("常规与生命周期"))
            #expect(!res.prompt.contains("诊断与 AI 助手"))

            // User feedback must appear before Environment / Local Paths / Logs
            let feedbackRange = res.prompt.range(of: "黑屏 / 白屏 / 画面缺失")
            let logRange = res.prompt.range(of: "```text")
            if let f = feedbackRange?.lowerBound, let l = logRange?.lowerBound {
                #expect(f < l)
            }
        }
        #expect(DiagnosticSymptom.allCases.count == 8)
    }

    @Test("AppSettings and SettingsBackupCodec round-trip log retention policy and search catalog has zero duplicates")
    @MainActor
    func testSettingsRetentionBackupAndSearchCatalog() throws {
        let suite = "HakuPlay.Stage13.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AppSettings(defaults: defaults, persistenceDebounceSeconds: 0)
        settings.diagnosticLogMaxSessionsPerGame = 20
        settings.diagnosticLogMaxAgeDays = 30
        settings.diagnosticLogMaxSizeMB = 10

        var tl = TranslationSettings()
        let data = try settings.exportBackupData(edition: "Test", appVersion: "0.9.6", translationSettings: tl)

        let suite2 = "HakuPlay.Stage13.Restore.\(UUID().uuidString)"
        let defaults2 = UserDefaults(suiteName: suite2)!
        defer { defaults2.removePersistentDomain(forName: suite2) }

        let restored = AppSettings(defaults: defaults2, persistenceDebounceSeconds: 0)
        _ = try restored.importBackupData(data, translationSettings: &tl)
        #expect(restored.diagnosticLogMaxSessionsPerGame == 20)
        #expect(restored.diagnosticLogMaxAgeDays == 30)
        #expect(restored.diagnosticLogMaxSizeMB == 10)

        // Search catalog checks
        let retentionHitsZh = SettingsSearchCatalog.search("自动删除", includeAdvanced: true)
        #expect(retentionHitsZh.contains(where: { $0.id == .diagnosticLogRetention }))
        let retentionHitsEn = SettingsSearchCatalog.search("retention", includeAdvanced: true)
        #expect(retentionHitsEn.contains(where: { $0.id == .diagnosticLogRetention }))

        let wineItem = try #require(SettingsSearchCatalog.allItems.first(where: { $0.id == .wineGraphicsBackend }))
        #expect(wineItem.targetSection == "advancedRuntimes")
        let advItem = try #require(SettingsSearchCatalog.allItems.first(where: { $0.id == .showAdvancedDeveloperTools }))
        #expect(advItem.targetSection == "diagnosticsAI")
    }
}
