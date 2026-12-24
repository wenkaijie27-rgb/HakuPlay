import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 14A & 14B Foundation, Diagnostics, Signing, Undo/Redo, Backup v2 & Search")
struct Stage7FoundationAndUndoTests {

    @Test("SensitiveDataRedactor masks Bearer tokens, sk keys, secret assignments, and env vars")
    func testSensitiveDataRedactorMasksKeysTokensAndEnv() {
        let raw = "Authorization: Bearer abcDEF12345.xyz apiKey=\"sk-test1234567890abcdef\" token=mysecret123 password='pw!' ok=true"
        let redacted = SensitiveDataRedactor.redact(raw)
        #expect(!redacted.contains("abcDEF12345"))
        #expect(!redacted.contains("sk-test1234567890abcdef"))
        #expect(!redacted.contains("mysecret123"))
        #expect(!redacted.contains("pw!"))
        #expect(redacted.contains("[REDACTED]"))
        #expect(redacted.contains("ok=true"))

        let envOut = SensitiveDataRedactor.redactEnvironment([
            "PATH": "/usr/bin",
            "OPENAI_API_KEY": "sk-secret999999999999",
            "HAKU_SESSION_ID": "abc-123",
            "DB_PASSWORD": "hidden"
        ])
        #expect(envOut["PATH"] == "/usr/bin")
        #expect(envOut["HAKU_SESSION_ID"] == "abc-123")
        #expect(envOut["OPENAI_API_KEY"] == "[REDACTED]")
        #expect(envOut["DB_PASSWORD"] == "[REDACTED]")
    }

    @Test("SessionDiagnosticsStore records manifests, redacts logs, tracks latest pointer, and prunes old sessions")
    func testSessionDiagnosticsStoreLifecycleAndRetentionPruning() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("PlayfolioDiagTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = SessionDiagnosticsStore(rootURL: root, maxRetainedSessions: 3)
        var lastID = UUID()

        for i in 1...5 {
            let sid = UUID()
            lastID = sid
            let manifest = SessionDiagnosticManifest(
                sessionID: sid,
                startedAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(i * 60)),
                appVersion: "0.9.1",
                appBuild: "25",
                appEdition: "Test",
                gameID: UUID(),
                gameTitle: "Game \(i)",
                gameEngine: "rpgMakerMV",
                gameRootPath: "/tmp/game\(i)",
                saveDirectoryPath: "/tmp/save\(i)",
                backend: "wkWebView",
                arguments: ["--token=secret\(i)"],
                workingDirectoryPath: "/tmp/game\(i)",
                environment: ["API_KEY": "secret-\(i)", "LANG": "ja_JP.UTF-8"]
            )
            store.beginSession(manifest: manifest)
            store.appendLog(sessionID: sid, chunk: "Boot ok token=logsecret\(i)\n")
            store.finishSession(
                sessionID: sid,
                exitCode: i == 5 ? 1 : 0,
                wasTerminatedByUser: false,
                filteredErrors: ["ERR_\(i)", "ERR_\(i)"]
            )
        }
        store.flushSync()

        let recent = store.listRecentSessions(limit: 10)
        #expect(recent.count == 3)
        #expect(recent.first?.manifest.gameTitle == "Game 5")

        let latest = try #require(store.latestSession())
        #expect(latest.manifest.sessionID == lastID)
        #expect(latest.manifest.exitCode == 1)
        #expect(latest.manifest.redactedEnvironment["API_KEY"] == "[REDACTED]")
        #expect(latest.manifest.redactedEnvironment["LANG"] == "ja_JP.UTF-8")
        #expect(latest.manifest.arguments.first?.contains("[REDACTED]") == true)

        let logText = store.readRuntimeLog(for: latest)
        #expect(logText.contains("Boot ok"))
        #expect(!logText.contains("logsecret5"))

        let errData = try Data(contentsOf: latest.errorsURL)
        let errs = try JSONDecoder().decode([String].self, from: errData)
        #expect(errs == ["ERR_5"])
    }

    @Test("AppUpdateManager parses release tags from web redirect fallback URLs")
    func testAppUpdateManagerRedirectTagFallback() {
        #expect(AppUpdateManager.parseTagFromRedirectURL(URL(string: "https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.2")!) == "v0.9.2")
        #expect(AppUpdateManager.parseTagFromRedirectURL(URL(string: "https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/0.10.0")!) == "0.10.0")
        #expect(AppUpdateManager.parseTagFromRedirectURL(URL(string: "https://github.com/wenkaijie27-rgb/HakuPlay/releases")!) == nil)

        let fallback = AppUpdateManager.synthesizeFallbackRelease(tagName: "v0.9.2", edition: .lite, repositorySlug: "wenkaijie27-rgb/HakuPlay")
        #expect(fallback?.version == SemanticVersion(major: 0, minor: 9, patch: 2))
        #expect(fallback?.assetName == "Playfolio-Lite-0.9.2-x86_64-macOS26.zip")
    }

    @Test("LocalSigningManager signs Frameworks dylibs and detects foreign-Mac signatures")
    func testLocalSigningManagerSignsFrameworksAndDetectsForeignSignature() {
        let script = LocalSigningManager.makeSignAppBundleScript(
            appBundlePath: "/Applications/Playfolio.app",
            identityHash: "0123456789ABCDEF0123456789ABCDEF01234567",
            keychainPath: "/Users/test/Library/Keychains/login.keychain-db"
        )
        #expect(script.contains("Contents/Frameworks"))
        #expect(script.contains("*.dylib"))

        let localAuth = AppSignatureStatus.persistentLocal(identity: LocalSigningManager.certificateCommonName)
        let hashA = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
        let hashB = "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB"

        let sameMac = LocalSigningManager.classifySignatureStatus(
            authorityStatus: localAuth,
            bundleCertSHA1: hashA,
            localKeychainHashes: [hashA]
        )
        #expect(sameMac.isPersistent == true)

        let foreignMac = LocalSigningManager.classifySignatureStatus(
            authorityStatus: localAuth,
            bundleCertSHA1: hashA,
            localKeychainHashes: [hashB]
        )
        #expect(foreignMac == .persistentForeign(identity: LocalSigningManager.certificateCommonName))
        #expect(foreignMac.isPersistent == false)

        let adhoc = LocalSigningManager.classifySignatureStatus(
            authorityStatus: .adHoc,
            bundleCertSHA1: nil,
            localKeychainHashes: []
        )
        #expect(adhoc == .adHoc)
    }

    @MainActor
    @Test("AppConfigurationUndoManager coalesces slider drags, caps at 50 steps, and undoes full resets")
    func testAppConfigurationUndoManagerCoalescingCapAndResetUndo() {
        let suite = "PlayfolioUndoTest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AppSettings(defaults: defaults)
        let undo = AppConfigurationUndoManager(maxHistoryCount: 50, coalesceWindowSeconds: 0.8)

        let s0 = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings())
        settings.defaultGameSpeed = 1.5
        let s1 = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings())
        settings.defaultGameSpeed = 2.5
        let s2 = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings())

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        undo.record(scope: .gameplayAndBoost, coalesceKey: "speed", titleZh: "调倍速", titleEn: "Speed", before: s0, after: s1, at: t0)
        undo.record(scope: .gameplayAndBoost, coalesceKey: "speed", titleZh: "调倍速", titleEn: "Speed", before: s1, after: s2, at: t0.addingTimeInterval(0.3))
        #expect(undo.undoCount == 1)

        let undone = undo.undo()
        #expect(undone?.before.settings.defaultGameSpeed == 1.0)
        #expect(undo.canRedo == true)

        let redone = undo.redo()
        #expect(redone?.after.settings.defaultGameSpeed == 2.5)

        // Cap enforcement at 50
        undo.clear()
        for i in 1...60 {
            var b = s0
            var a = s0
            b.settings.popoverCustomWidth = Double(i - 1)
            a.settings.popoverCustomWidth = Double(i)
            undo.record(scope: .appearanceAndPopover, titleZh: "step \(i)", titleEn: "step \(i)", before: b, after: a, at: t0.addingTimeInterval(Double(i * 5)))
        }
        #expect(undo.undoCount == 50)

        // Undo after full reset
        settings.showAdvancedDeveloperTools = true
        let beforeReset = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings())
        settings.resetAllToDefaults(preservingOnboarding: true)
        #expect(settings.showAdvancedDeveloperTools == false)
        let afterReset = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings())
        undo.record(scope: .allSettings, titleZh: "恢复全部默认", titleEn: "Reset All", before: beforeReset, after: afterReset)
        let resetUndo = undo.undo()
        #expect(resetUndo?.before.settings.showAdvancedDeveloperTools == true)
    }

    @MainActor
    @Test("SettingsBackupCodec v2 round-trips new fields, stays v1-compatible, and prunes checkpoints at 10")
    func testSettingsBackupCodecV2RoundTripV1CompatAndCheckpoints() throws {
        let suite = "PlayfolioBackupV2Test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AppSettings(defaults: defaults)
        settings.showAdvancedDeveloperTools = true
        settings.localSourceRepoPath = "/Users/dev/HY"
        settings.enableLocalMCPServer = true

        let encoded = try settings.exportBackupData(
            edition: "Test",
            appVersion: "0.9.1",
            translationSettings: TranslationSettings(),
            includeAPIKey: false
        )
        let decoded = try SettingsBackupCodec.decodeBackup(from: encoded)
        #expect(decoded.schemaVersion == 2)
        #expect(decoded.settings.showAdvancedDeveloperTools == true)
        #expect(decoded.settings.localSourceRepoPath == "/Users/dev/HY")
        #expect(decoded.settings.enableLocalMCPServer == true)

        // Legacy schema v1 payload must still decode cleanly
        var rawObj = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        rawObj["schemaVersion"] = 1
        let v1Data = try JSONSerialization.data(withJSONObject: rawObj)
        let v1Decoded = try SettingsBackupCodec.decodeBackup(from: v1Data)
        #expect(v1Decoded.schemaVersion == 1)

        // Checkpoint rolling retention
        let cpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PlayfolioCP-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: cpDir) }
        let mgr = SettingsCheckpointManager(directoryURL: cpDir, maxCheckpoints: 10)
        for i in 1...13 {
            _ = try mgr.saveCheckpoint(reason: "CP \(i)", envelope: decoded)
            usleep(2000)
        }
        let list = mgr.listCheckpoints()
        #expect(list.count == 10)
        #expect(list.first?.reason == "CP 13")
        let loaded = try mgr.loadCheckpoint(list.first!)
        #expect(loaded.settings.localSourceRepoPath == "/Users/dev/HY")
    }

    @Test("SettingsSearchCatalog matches bilingual queries, technical keywords, and filters advanced items")
    func testSettingsSearchCatalogBilingualAndKeywordMatching() {
        #expect(SettingsSearchCatalog.search("签名", includeAdvanced: false).contains { $0.id == .persistentSigning })
        #expect(SettingsSearchCatalog.search("p12", includeAdvanced: false).contains { $0.id == .signingP12Transfer })
        // Wine defaults moved exclusively to Engine Defaults (advancedRuntimes) in Phase 15C.1
        #expect(!SettingsSearchCatalog.search("wine dxmt", includeAdvanced: false).contains { $0.id == .wineGraphicsBackend })
        #expect(SettingsSearchCatalog.search("wine dxmt", includeAdvanced: true).contains { $0.id == .wineGraphicsBackend })
        #expect(SettingsSearchCatalog.search("reset", includeAdvanced: false).contains { $0.id == .restoreAllDefaults })

        let mcpHidden = SettingsSearchCatalog.search("mcp", includeAdvanced: false)
        #expect(!mcpHidden.contains { $0.id == .localMCPServer })

        let mcpShown = SettingsSearchCatalog.search("mcp", includeAdvanced: true)
        #expect(mcpShown.contains { $0.id == .localMCPServer })
    }
}
