import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 14D AI Diagnostics, Fix Patch, CLI & Local MCP")
struct Stage9AIDiagnosticsAndMCPTests {
    private func makeTempDir(_ label: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("playfolio-stage9-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeSampleFixture(in root: URL) throws -> (GameEntry, SessionDiagnosticsStore, StoredDiagnosticSession) {
        let gameDir = root.appendingPathComponent("SampleGame", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        let game = GameEntry(
            title: "Test RPG",
            rootPath: gameDir.path,
            engine: .rpgMakerMV,
            preferredBackend: .wkWebView,
            customEnvironment: ["SAFE_FLAG": "1"]
        )
        let store = SessionDiagnosticsStore(rootURL: root.appendingPathComponent("Diagnostics", isDirectory: true))
        let sessionID = UUID()
        let manifest = SessionDiagnosticManifest(
            sessionID: sessionID,
            appVersion: "0.9.2",
            appBuild: "27",
            appEdition: "Apple Silicon",
            gitCommit: "abcdef123456",
            gitRepoURL: "https://github.com/wenkaijie27-rgb/HakuPlay",
            appBundlePath: "/Applications/Playfolio.app",
            gameID: game.id,
            gameTitle: game.title,
            gameEngine: game.engine.displayName,
            gameRootPath: game.rootPath,
            saveDirectoryPath: root.appendingPathComponent("Saves").path,
            backend: game.preferredBackend.rawValue,
            workingDirectoryPath: game.rootPath,
            environment: [
                "OPENAI_API_KEY": "sk-secret1234567890abcdef",
                "HAKU_SESSION_ID": "abc-123"
            ]
        )
        store.beginSession(manifest: manifest)
        let repeatedLine = "warn: frame spike"
        var logLines: [String] = ["[Boot] Starting Test RPG", "Authorization: Bearer super_secret_token_999"]
        logLines.append(contentsOf: Array(repeating: repeatedLine, count: 12))
        logLines.append("api_key=sk-abcdefghijklmnop")
        logLines.append("[JS ERROR] Missing asset img/foo.png")
        store.appendLog(sessionID: sessionID, chunk: logLines.joined(separator: "\n") + "\n")
        store.finishSession(
            sessionID: sessionID,
            exitCode: 1,
            wasTerminatedByUser: false,
            filteredErrors: ["[JS ERROR] Missing asset img/foo.png", "Bearer hidden_tok_abc"]
        )
        store.flushSync()
        let stored = try #require(store.latestSession())
        return (game, store, stored)
    }

    @Test("All 3 AI prompt templates include pinned URLs, compact duplicates, and redact secrets")
    func testPromptTemplatesAndRedaction() throws {
        let root = try makeTempDir("prompts")
        defer { try? FileManager.default.removeItem(at: root) }
        let (game, _, session) = try makeSampleFixture(in: root)

        let ctx = AIDiagnosticContext(
            game: game,
            session: session,
            resolvedPreview: ResolvedLaunchPreview(
                backend: .wkWebView,
                scope: .perGameProcess,
                commandLineSummary: "WKWebView(Test RPG)",
                envOverrides: ["SAFE_FLAG": "1"],
                isolationNote: "Isolated WKWebView sandbox",
                concurrencyNotes: []
            ),
            appVersion: "0.9.2",
            appBuild: "27",
            gitCommit: "abcdef123456",
            gitRepoURL: "https://github.com/wenkaijie27-rgb/HakuPlay",
            appBundlePath: "/Applications/Playfolio.app",
            diagnosticsRootPath: root.appendingPathComponent("Diagnostics").path,
            runtimesRootPath: root.appendingPathComponent("Runtimes").path,
            savesRootPath: root.appendingPathComponent("Saves").path,
            localSourceRepoPath: "/Users/dev/HakuPlay",
            language: .zhHans
        )

        for template in AIDiagnosticPromptTemplate.allCases {
            let result = AIDiagnosticPromptBuilder.build(template: template, context: ctx)
            #expect(!result.prompt.isEmpty)
            #expect(result.redactionApplied)
            #expect(!result.prompt.contains("sk-secret1234567890abcdef"))
            #expect(!result.prompt.contains("super_secret_token_999"))
            #expect(!result.prompt.contains("sk-abcdefghijklmnop"))
            #expect(!result.prompt.contains("hidden_tok_abc"))
            #expect(result.prompt.contains("[REDACTED]"))
            #expect(result.prompt.contains("[repeated 12 times]"))
            #expect(result.sourceReferenceURLs.allSatisfy { $0.contains("/blob/abcdef123456/") })
        }

        let agentPrompt = AIDiagnosticPromptBuilder.build(template: .localAgent, context: ctx).prompt
        #expect(agentPrompt.contains("--cli diagnose latest --json"))
        #expect(agentPrompt.contains("/Users/dev/HakuPlay"))
        #expect(agentPrompt.contains(session.runtimeLogURL.path))

        let guidePrompt = AIDiagnosticPromptBuilder.build(template: .guideMe, context: ctx).prompt
        #expect(guidePrompt.contains("playfolio-fix.json"))
        #expect(guidePrompt.contains("schemaVersion"))
    }

    @Test("Diagnostic zip bundle exports redacted manifest, logs, errors, and prompts")
    func testExportDiagnosticBundle() throws {
        let root = try makeTempDir("bundle")
        defer { try? FileManager.default.removeItem(at: root) }
        let (game, store, session) = try makeSampleFixture(in: root)
        let zipURL = root.appendingPathComponent("diag.zip")

        let ctx = AIDiagnosticContext(
            game: game,
            session: session,
            appVersion: "0.9.2",
            diagnosticsRootPath: store.rootURL.path,
            runtimesRootPath: root.appendingPathComponent("Runtimes").path,
            savesRootPath: root.appendingPathComponent("Saves").path
        )
        try AIDiagnosticPromptBuilder.exportDiagnosticBundle(context: ctx, store: store, to: zipURL)
        #expect(FileManager.default.fileExists(atPath: zipURL.path))

        let listProc = Process()
        listProc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        listProc.arguments = ["-Z1", zipURL.path]
        let pipe = Pipe()
        listProc.standardOutput = pipe
        try listProc.run()
        listProc.waitUntilExit()
        let listing = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(listing.contains("manifest.json"))
        #expect(listing.contains("runtime.log"))
        #expect(listing.contains("errors.json"))
        #expect(listing.contains("prompt_guide_me.md"))
        #expect(listing.contains("prompt_local_agent.md"))
    }

    @Test("AIFixPatchCodec extracts fenced JSON, rejects dangerous fields, builds diff, and applies cleanly")
    @MainActor
    func testFixPatchWhitelistAndUndo() throws {
        let game = GameEntry(
            title: "Chrono Test",
            rootPath: "/tmp/chrono",
            engine: .rpgMakerMV,
            preferredBackend: .wkWebView,
            customEnvironment: ["KEEP": "yes"]
        )
        let aiReply = """
        建议调整以下安全配置：
        ```json
        {
          "schemaVersion": 1,
          "targetGameID": "\(game.id.uuidString)",
          "summary": "Switch to NW.js with isolated profile",
          "shell": "rm -rf /",
          "gameChanges": {
            "preferredBackend": "nwjs",
            "enhancementMode": "pixel",
            "dllOverrides": "d3d9=n,b",
            "customArguments": ["--bad"],
            "executablePath": "/bin/sh",
            "webRuntime": {
              "enableMissingImageGuard": false,
              "customUserScript": "alert(1)"
            },
            "nwjs": {
              "isolateUserDataDir": true,
              "disableGPU": true
            },
            "customEnvironment": {
              "DYLD_INSERT_LIBRARIES": "/evil.dylib",
              "HAKU_SESSION_ID": "spoof",
              "MESA_GL_VERSION_OVERRIDE": "3.3"
            }
          }
        }
        ```
        """

        let preview = try AIFixPatchCodec.parseAndPreview(rawInput: aiReply, games: [game])
        #expect(preview.targetGameID == game.id)
        #expect(preview.rejectedFields.contains("shell"))
        #expect(preview.rejectedFields.contains("gameChanges.dllOverrides"))
        #expect(preview.rejectedFields.contains("gameChanges.customArguments"))
        #expect(preview.rejectedFields.contains("gameChanges.executablePath"))
        #expect(preview.rejectedFields.contains("gameChanges.webRuntime.customUserScript"))
        #expect(preview.rejectedFields.contains("gameChanges.customEnvironment.DYLD_INSERT_LIBRARIES"))
        #expect(preview.rejectedFields.contains("gameChanges.customEnvironment.HAKU_SESSION_ID"))

        let diffKeys = Set(preview.diffs.map(\.fieldKey))
        #expect(diffKeys.contains("preferredBackend"))
        #expect(diffKeys.contains("enhancementMode"))
        #expect(diffKeys.contains("nwjs.disableGPU"))
        #expect(diffKeys.contains("customEnvironment.MESA_GL_VERSION_OVERRIDE"))

        let updated = AIFixPatchCodec.apply(preview: preview, to: game)
        #expect(updated.preferredBackend == .nwjs)
        #expect(updated.enhancementModeOverride == .pixel)
        #expect(updated.engineOverrides?.nwjs?.disableGPU == true)
        #expect(updated.customEnvironment?["KEEP"] == "yes")
        #expect(updated.customEnvironment?["MESA_GL_VERSION_OVERRIDE"] == "3.3")
        #expect(updated.customEnvironment?["DYLD_INSERT_LIBRARIES"] == nil)
        #expect(updated.customArguments.isEmpty)

        // Verify undo manager stores and reverts game snapshots cleanly.
        let suiteName = "playfolio.stage9.undo.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        let undoMgr = AppConfigurationUndoManager()
        let before = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings(), gameEntrySnapshots: [game])
        let after = AppConfigurationState(settings: settings.makeSnapshot(), translation: TranslationSettings(), gameEntrySnapshots: [updated])
        undoMgr.record(scope: .advancedRuntime, titleZh: "修复", titleEn: "Fix", before: before, after: after)
        let undone = try #require(undoMgr.undo())
        #expect(undone.before.gameEntrySnapshots?.first?.preferredBackend == .wkWebView)
        let redone = try #require(undoMgr.redo())
        #expect(redone.after.gameEntrySnapshots?.first?.preferredBackend == .nwjs)
    }

    @Test("Headless CLI runner supports diagnose, list-games, inspect-game, schema, and validate-patch")
    func testHeadlessCLIRunner() throws {
        let root = try makeTempDir("cli")
        defer { try? FileManager.default.removeItem(at: root) }
        let (game, store, _) = try makeSampleFixture(in: root)
        let libDir = root.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: libDir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let libData = try encoder.encode(LibraryState(games: [game]))
        try libData.write(to: libDir.appendingPathComponent("library.json"), options: .atomic)

        let diagRes = PlayfolioCLIRunner.execute(
            arguments: ["Playfolio", "--cli", "diagnose", "latest", "--json"],
            libraryDirectory: libDir,
            diagnosticsRoot: store.rootURL
        )
        #expect(diagRes.exitCode == 0)
        #expect(diagRes.stdout.contains("\"found\" : true"))
        #expect(!diagRes.stdout.contains("super_secret_token_999"))

        let listRes = PlayfolioCLIRunner.execute(
            arguments: ["Playfolio", "--cli", "list-games", "--json"],
            libraryDirectory: libDir,
            diagnosticsRoot: store.rootURL
        )
        #expect(listRes.exitCode == 0)
        #expect(listRes.stdout.contains("Test RPG"))

        let inspectRes = PlayfolioCLIRunner.execute(
            arguments: ["Playfolio", "--cli", "inspect-game", game.id.uuidString, "--json"],
            libraryDirectory: libDir,
            diagnosticsRoot: store.rootURL
        )
        #expect(inspectRes.exitCode == 0)
        #expect(inspectRes.stdout.contains("launchPreview"))

        let schemaRes = PlayfolioCLIRunner.execute(
            arguments: ["Playfolio", "--cli", "schema", "overrides"],
            libraryDirectory: libDir,
            diagnosticsRoot: store.rootURL
        )
        #expect(schemaRes.exitCode == 0)
        #expect(schemaRes.stdout.contains("forbiddenFields"))

        let goodPatch = """
        {"schemaVersion":1,"targetGameID":"\(game.id.uuidString)","gameChanges":{"preferredBackend":"nwjs"}}
        """
        let valGood = PlayfolioCLIRunner.execute(
            arguments: ["Playfolio", "--cli", "validate-patch", "-"],
            libraryDirectory: libDir,
            diagnosticsRoot: store.rootURL,
            stdinData: Data(goodPatch.utf8)
        )
        #expect(valGood.exitCode == 0)
        #expect(valGood.stdout.contains("\"valid\" : true"))

        let valBad = PlayfolioCLIRunner.execute(
            arguments: ["Playfolio", "--cli", "validate-patch", "-"],
            libraryDirectory: libDir,
            diagnosticsRoot: store.rootURL,
            stdinData: Data("{not json}".utf8)
        )
        #expect(valBad.exitCode == 2)
        #expect(valBad.stdout.contains("\"valid\" : false"))
    }

    @Test("LocalMCPServer enforces auth, Host guard, read-only tools, and proposal-only fix queue")
    func testLocalMCPServerSecurityAndTools() async throws {
        let root = try makeTempDir("mcp")
        defer { try? FileManager.default.removeItem(at: root) }
        let (game, store, _) = try makeSampleFixture(in: root)
        let box = ProposalCapture()

        let server = LocalMCPServer(
            appVersion: "0.9.2",
            diagnosticsStore: store,
            gamesProvider: { [game] },
            previewBuilder: { g in
                ResolvedLaunchPreview(
                    backend: g.preferredBackend,
                    scope: .perGameProcess,
                    commandLineSummary: "WKWebView",
                    envOverrides: [:],
                    isolationNote: "Isolated",
                    concurrencyNotes: []
                )
            },
            onProposalReceived: { preview in
                box.record(preview)
            }
        )

        server.start(preferredPort: 0)
        defer { server.stop() }

        // Wait briefly for NWListener ready state.
        var readyPort: UInt16?
        for _ in 0..<40 {
            if server.status.isRunning, let p = server.status.port {
                readyPort = p
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        let port = try #require(readyPort)
        let url = URL(string: "http://127.0.0.1:\(port)/mcp")!

        // 1. Missing Bearer token -> 401
        var unauthReq = URLRequest(url: url)
        unauthReq.httpMethod = "POST"
        unauthReq.httpBody = Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#.utf8)
        let (_, unauthResp) = try await URLSession.shared.data(for: unauthReq)
        #expect((unauthResp as? HTTPURLResponse)?.statusCode == 401)

        // 2. Authorized tools/list -> 200
        var listReq = URLRequest(url: url)
        listReq.httpMethod = "POST"
        listReq.setValue("Bearer \(server.authToken)", forHTTPHeaderField: "Authorization")
        listReq.httpBody = Data(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#.utf8)
        let (listData, listResp) = try await URLSession.shared.data(for: listReq)
        #expect((listResp as? HTTPURLResponse)?.statusCode == 200)
        let listText = String(decoding: listData, as: UTF8.self)
        #expect(listText.contains("propose_fix_patch"))
        #expect(listText.contains("get_latest_session"))

        // 3. propose_fix_patch queues proposal without mutating original game
        let patchStr = #"{"schemaVersion":1,"targetGameID":"\#(game.id.uuidString)","gameChanges":{"preferredBackend":"nwjs"}}"#
        let rpcObj: [String: Any] = [
            "jsonrpc": "2.0",
            "id": 3,
            "method": "tools/call",
            "params": [
                "name": "propose_fix_patch",
                "arguments": ["patch_json": patchStr]
            ]
        ]
        var propReq = URLRequest(url: url)
        propReq.httpMethod = "POST"
        propReq.setValue("Bearer \(server.authToken)", forHTTPHeaderField: "Authorization")
        propReq.httpBody = try JSONSerialization.data(withJSONObject: rpcObj)
        let (propData, propResp) = try await URLSession.shared.data(for: propReq)
        #expect((propResp as? HTTPURLResponse)?.statusCode == 200)
        let propText = String(decoding: propData, as: UTF8.self)
        #expect(propText.contains("queuedForUserApproval"))
        #expect(box.latest?.targetGameID == game.id)
        #expect(game.preferredBackend == .wkWebView) // Original untouched!

        // 4. Direct DNS-rebinding Host check via raw TCP
        let rawResp = try await sendRawHTTP(
            port: port,
            request: "POST /mcp HTTP/1.1\r\nHost: evil.example.com\r\nAuthorization: Bearer \(server.authToken)\r\nContent-Length: 2\r\n\r\n{}"
        )
        #expect(rawResp.contains("403 Forbidden"))
    }

    @Test("SettingsSearchCatalog indexes Phase 14D AI, MCP, and fix patch entries")
    func testSearchCatalogPhase14D() {
        #expect(SettingsSearchCatalog.search("MCP", includeAdvanced: true).contains { $0.id == .localMCPServer })
        #expect(SettingsSearchCatalog.search("playfolio-fix", includeAdvanced: true).contains { $0.id == .aiFixPatchImport })
        #expect(SettingsSearchCatalog.search("提示词", includeAdvanced: true).contains { $0.id == .aiPromptStudio })
        let basicMCP = SettingsSearchCatalog.search("MCP", includeAdvanced: false)
        #expect(!basicMCP.contains { $0.id == .localMCPServer })
        // In Phase 15C.1, showAdvancedDeveloperTools moved to Developer & Logs (no longer gates MCP/Engine tabs)
        #expect(SettingsSearchCatalog.search("环境变量", includeAdvanced: true).contains { $0.id == .showAdvancedDeveloperTools })
        // v0.9.3 regression: Chinese compound synonyms & scroll anchors
        #expect(SettingsSearchCatalog.search("自动检查更新", includeAdvanced: false).contains { $0.id == .autoCheckAppUpdates })
        #expect(SettingsSearchCatalog.search("检查更新", includeAdvanced: false).contains { $0.id == .autoCheckAppUpdates })
        #expect(SettingsSearchCatalog.allItems.allSatisfy { !$0.id.scrollAnchorID.isEmpty })
    }

    @Test("LocalMCPServer.rotateToken invalidates old token and updates config snippet immediately")
    func testMCPTokenRotation() async throws {
        let root = try makeTempDir("mcp-rotate")
        defer { try? FileManager.default.removeItem(at: root) }
        let (game, store, _) = try makeSampleFixture(in: root)
        let server = LocalMCPServer(
            appVersion: "0.9.3",
            diagnosticsStore: store,
            gamesProvider: { [game] },
            previewBuilder: { g in
                ResolvedLaunchPreview(
                    backend: g.preferredBackend,
                    scope: .perGameProcess,
                    commandLineSummary: "WKWebView",
                    envOverrides: [:],
                    isolationNote: "Isolated",
                    concurrencyNotes: []
                )
            }
        )
        server.start(preferredPort: 0)
        defer { server.stop() }

        var readyPort: UInt16?
        for _ in 0..<40 {
            if server.status.isRunning, let p = server.status.port {
                readyPort = p
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        let port = try #require(readyPort)
        let url = URL(string: "http://127.0.0.1:\(port)/mcp")!

        let oldToken = server.authToken
        let newToken = server.rotateToken()
        #expect(newToken != oldToken)
        #expect(server.authToken == newToken)
        #expect(server.clientConfigSnippet().contains(newToken))
        #expect(!server.clientConfigSnippet().contains(oldToken))

        var oldReq = URLRequest(url: url)
        oldReq.httpMethod = "POST"
        oldReq.setValue("Bearer \(oldToken)", forHTTPHeaderField: "Authorization")
        oldReq.httpBody = Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#.utf8)
        let (_, oldResp) = try await URLSession.shared.data(for: oldReq)
        #expect((oldResp as? HTTPURLResponse)?.statusCode == 401)

        var newReq = URLRequest(url: url)
        newReq.httpMethod = "POST"
        newReq.setValue("Bearer \(newToken)", forHTTPHeaderField: "Authorization")
        newReq.httpBody = Data(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#.utf8)
        let (_, newResp) = try await URLSession.shared.data(for: newReq)
        #expect((newResp as? HTTPURLResponse)?.statusCode == 200)
    }

    private func sendRawHTTP(port: UInt16, request: String) async throws -> String {
        let addr = URL(string: "http://127.0.0.1:\(port)/health")!
        _ = addr
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(sock) }
        var sin = sockaddr_in()
        sin.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        sin.sin_family = sa_family_t(AF_INET)
        sin.sin_port = port.bigEndian
        sin.sin_addr.s_addr = inet_addr("127.0.0.1")
        let connectRes = withUnsafePointer(to: &sin) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sptr in
                connect(sock, sptr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connectRes == 0 else { return "" }
        let bytes = Array(request.utf8)
        _ = send(sock, bytes, bytes.count, 0)
        var buf = [UInt8](repeating: 0, count: 4096)
        let n = recv(sock, &buf, buf.count, 0)
        if n <= 0 { return "" }
        return String(decoding: buf[0..<n], as: UTF8.self)
    }
}

private final class ProposalCapture: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: AIFixPatchPreview?
    var latest: AIFixPatchPreview? { lock.withLock { stored } }
    func record(_ p: AIFixPatchPreview) { lock.withLock { stored = p } }
}
