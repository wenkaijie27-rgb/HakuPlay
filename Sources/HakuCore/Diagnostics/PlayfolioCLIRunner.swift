import Foundation

public struct PlayfolioCLIResult: Sendable, Equatable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String = "") {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

/// Read-only / validation-only headless CLI invoked via `Playfolio --cli <subcommand>`.
public enum PlayfolioCLIRunner {
    public nonisolated static func shouldHandle(arguments: [String]) -> Bool {
        arguments.contains("--cli")
    }

    public nonisolated static func run(arguments: [String]) -> Int32 {
        let result = execute(arguments: arguments)
        if !result.stdout.isEmpty {
            let out = result.stdout.hasSuffix("\n") ? result.stdout : result.stdout + "\n"
            FileHandle.standardOutput.write(Data(out.utf8))
        }
        if !result.stderr.isEmpty {
            let err = result.stderr.hasSuffix("\n") ? result.stderr : result.stderr + "\n"
            FileHandle.standardError.write(Data(err.utf8))
        }
        return result.exitCode
    }

    public nonisolated static func execute(
        arguments: [String],
        libraryDirectory: URL? = nil,
        diagnosticsRoot: URL? = nil,
        runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults(),
        stdinData: Data? = nil
    ) -> PlayfolioCLIResult {
        guard let cliIndex = arguments.firstIndex(of: "--cli") else {
            return PlayfolioCLIResult(exitCode: 1, stdout: "", stderr: "Missing --cli flag.")
        }
        let subArgs = Array(arguments[(cliIndex + 1)...])
        let command = subArgs.first ?? "help"
        let rest = Array(subArgs.dropFirst())
        let wantsJSON = rest.contains("--json")

        let saveMgr = SaveManager()
        let appSupportRoot = libraryDirectory ?? {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            return base.appendingPathComponent("HakuPlay", isDirectory: true)
        }()
        let diagRoot = diagnosticsRoot ?? saveMgr.diagnosticsRootURL
        let diagStore = SessionDiagnosticsStore(rootURL: diagRoot)
        let games = loadLibraryGames(from: appSupportRoot)

        switch command {
        case "help", "--help", "-h":
            return PlayfolioCLIResult(exitCode: 0, stdout: usageText())

        case "diagnose":
            let target = rest.first(where: { !$0.hasPrefix("--") }) ?? "latest"
            guard target == "latest" else {
                return PlayfolioCLIResult(exitCode: 2, stdout: "", stderr: "Unsupported diagnose target '\(target)'. Use 'latest'.")
            }
            guard let session = diagStore.latestSession() else {
                if wantsJSON {
                    return PlayfolioCLIResult(exitCode: 0, stdout: #"{"found":false,"message":"No diagnostic sessions recorded yet."}"#)
                }
                return PlayfolioCLIResult(exitCode: 0, stdout: "No diagnostic sessions recorded yet.")
            }
            let logText = SensitiveDataRedactor.redact(diagStore.readRuntimeLog(for: session, maxBytes: 65_536))
            let errors = readErrors(from: session.errorsURL)
            if wantsJSON {
                let payload = makeSessionJSONObject(session: session, errors: errors, logText: logText)
                return jsonResult(payload)
            }
            let text = """
            Session: \(session.manifest.sessionID.uuidString)
            Game: \(session.manifest.gameTitle) (\(session.manifest.gameEngine) / \(session.manifest.backend))
            Exit: \(session.manifest.exitCode.map(String.init) ?? "running") (userTerminated=\(session.manifest.wasTerminatedByUser))
            Manifest: \(session.directoryURL.appendingPathComponent("manifest.json").path)
            Log: \(session.runtimeLogURL.path)
            Errors (\(errors.count)):
            \(errors.joined(separator: "\n"))
            """
            return PlayfolioCLIResult(exitCode: 0, stdout: text)

        case "list-games":
            if wantsJSON {
                let list: [[String: Any]] = games.map { g in
                    [
                        "id": g.id.uuidString,
                        "title": g.displayTitle,
                        "engine": g.engine.rawValue,
                        "backend": g.preferredBackend.rawValue,
                        "rootPath": g.rootPath,
                        "isFavorite": g.isFavorite
                    ]
                }
                return jsonResult(["count": list.count, "games": list])
            }
            if games.isEmpty {
                return PlayfolioCLIResult(exitCode: 0, stdout: "No games in library.")
            }
            let lines = games.map { "\($0.id.uuidString)\t\($0.preferredBackend.rawValue)\t\($0.displayTitle)\t\($0.rootPath)" }
            return PlayfolioCLIResult(exitCode: 0, stdout: lines.joined(separator: "\n"))

        case "inspect-game":
            guard let query = rest.first(where: { !$0.hasPrefix("--") }), !query.isEmpty else {
                return PlayfolioCLIResult(exitCode: 2, stdout: "", stderr: "Usage: --cli inspect-game <gameID|title|path> [--json]")
            }
            guard let game = findGame(matching: query, in: games) else {
                return PlayfolioCLIResult(exitCode: 2, stdout: "", stderr: "Game not found for query: \(query)")
            }
            let saveDir = (try? saveMgr.saveDirectory(for: game.id)) ?? saveMgr.savesRootURL
            let cfgDir = (try? saveMgr.configDirectory(for: game.id)) ?? saveMgr.configsRootURL
            let launcher = RuntimeLauncher()
            let preview = launcher.previewLaunchSummary(
                for: game,
                runtimeURL: nil,
                saveDirectoryURL: saveDir,
                configDirectoryURL: cfgDir,
                runtimeDefaults: runtimeDefaults,
                lang: .en
            )
            let latestMatching = diagStore.listRecentSessions(limit: 20)
                .first(where: { $0.manifest.gameID == game.id })
            if wantsJSON {
                var obj: [String: Any] = [
                    "id": game.id.uuidString,
                    "title": game.displayTitle,
                    "engine": game.engine.rawValue,
                    "backend": game.preferredBackend.rawValue,
                    "rootPath": game.rootPath,
                    "saveDirectoryPath": saveDir.path,
                    "configDirectoryPath": cfgDir.path,
                    "launchPreview": [
                        "backend": preview.backend.rawValue,
                        "scope": preview.scope.rawValue,
                        "commandLineSummary": SensitiveDataRedactor.redact(preview.commandLineSummary),
                        "envOverrides": SensitiveDataRedactor.redactEnvironment(preview.envOverrides),
                        "isolationNote": preview.isolationNote,
                        "concurrencyNotes": preview.concurrencyNotes
                    ]
                ]
                if let s = latestMatching {
                    obj["latestSession"] = [
                        "sessionID": s.manifest.sessionID.uuidString,
                        "exitCode": s.manifest.exitCode as Any,
                        "wasTerminatedByUser": s.manifest.wasTerminatedByUser,
                        "manifestPath": s.directoryURL.appendingPathComponent("manifest.json").path,
                        "runtimeLogPath": s.runtimeLogURL.path,
                        "errors": readErrors(from: s.errorsURL)
                    ]
                }
                return jsonResult(obj)
            }
            let text = """
            Game: \(game.displayTitle) (\(game.id.uuidString))
            Engine: \(game.engine.displayName) · Backend: \(game.preferredBackend.rawValue)
            Root: \(game.rootPath)
            Scope: \(preview.scope.rawValue)
            Command: \(preview.commandLineSummary)
            Isolation: \(preview.isolationNote)
            """
            return PlayfolioCLIResult(exitCode: 0, stdout: text)

        case "schema":
            let kind = rest.first ?? "overrides"
            guard kind == "overrides" else {
                return PlayfolioCLIResult(exitCode: 2, stdout: "", stderr: "Unknown schema '\(kind)'. Use 'overrides'.")
            }
            return PlayfolioCLIResult(exitCode: 0, stdout: AIFixPatchCodec.overrideSchemaJSON())

        case "validate-patch":
            guard let pathArg = rest.first(where: { !$0.hasPrefix("--") }), !pathArg.isEmpty else {
                return PlayfolioCLIResult(exitCode: 2, stdout: "", stderr: "Usage: --cli validate-patch <patch.json|->")
            }
            let rawData: Data
            if pathArg == "-" {
                rawData = stdinData ?? FileHandle.standardInput.readDataToEndOfFile()
            } else {
                let url = URL(fileURLWithPath: pathArg)
                guard let data = try? Data(contentsOf: url) else {
                    return jsonResult([
                        "valid": false,
                        "error": "Could not read patch file: \(pathArg)"
                    ], exitCode: 2)
                }
                rawData = data
            }
            let rawString = String(decoding: rawData, as: UTF8.self)
            do {
                let preview = try AIFixPatchCodec.parseAndPreview(
                    rawInput: rawString,
                    games: games,
                    sourceLabel: "CLI validate-patch"
                )
                let diffObjects: [[String: String]] = preview.diffs.map {
                    [
                        "fieldKey": $0.fieldKey,
                        "before": $0.beforeValue,
                        "after": $0.afterValue
                    ]
                }
                return jsonResult([
                    "valid": true,
                    "targetGameID": preview.targetGameID.uuidString,
                    "targetGameTitle": preview.targetGameTitle,
                    "diffCount": preview.diffs.count,
                    "diffs": diffObjects,
                    "rejectedFields": preview.rejectedFields,
                    "warnings": preview.warnings
                ], exitCode: 0)
            } catch {
                return jsonResult([
                    "valid": false,
                    "error": error.localizedDescription
                ], exitCode: 2)
            }

        default:
            return PlayfolioCLIResult(
                exitCode: 2,
                stdout: "",
                stderr: "Unknown --cli command '\(command)'.\n\n\(usageText())"
            )
        }
    }

    // MARK: - Helpers

    public nonisolated static func usageText() -> String {
        """
        Playfolio Read-Only Diagnostics CLI
        Usage:
          Playfolio --cli diagnose latest [--json]
          Playfolio --cli list-games [--json]
          Playfolio --cli inspect-game <gameID|title|path> [--json]
          Playfolio --cli schema overrides
          Playfolio --cli validate-patch <patch.json|->
        """
    }

    public nonisolated static func loadLibraryGames(from baseDir: URL) -> [GameEntry] {
        let url = baseDir.appendingPathComponent("library.json")
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(LibraryState.self, from: data).games) ?? []
    }

    public nonisolated static func findGame(matching query: String, in games: [GameEntry]) -> GameEntry? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let uuid = UUID(uuidString: trimmed),
           let exact = games.first(where: { $0.id == uuid }) {
            return exact
        }
        let lower = trimmed.lowercased()
        if let byTitle = games.first(where: {
            $0.title.lowercased() == lower || $0.displayTitle.lowercased() == lower
        }) {
            return byTitle
        }
        if let byPath = games.first(where: { $0.rootPath == trimmed }) {
            return byPath
        }
        return games.first(where: {
            $0.title.lowercased().contains(lower) || $0.displayTitle.lowercased().contains(lower)
        })
    }

    public nonisolated static func readErrors(from url: URL) -> [String] {
        guard let data = try? Data(contentsOf: url),
              let arr = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return arr.map { SensitiveDataRedactor.redact($0) }
    }

    public nonisolated static func makeSessionJSONObject(
        session: StoredDiagnosticSession,
        errors: [String],
        logText: String
    ) -> [String: Any] {
        let m = session.manifest
        let iso = ISO8601DateFormatter()
        let compacted = AIDiagnosticPromptBuilder.compactAndRedactLogs(logText)
        return [
            "found": true,
            "sessionID": m.sessionID.uuidString,
            "startedAt": iso.string(from: m.startedAt),
            "endedAt": m.endedAt.map { iso.string(from: $0) } as Any,
            "exitCode": m.exitCode as Any,
            "wasTerminatedByUser": m.wasTerminatedByUser,
            "appVersion": m.appVersion,
            "appBuild": m.appBuild,
            "gitCommit": m.gitCommit,
            "gitRepoURL": m.gitRepoURL,
            "osVersion": m.osVersion,
            "cpuArchitecture": m.cpuArchitecture,
            "gameID": m.gameID.uuidString,
            "gameTitle": m.gameTitle,
            "gameEngine": m.gameEngine,
            "gameRootPath": m.gameRootPath,
            "backend": m.backend,
            "manifestPath": session.directoryURL.appendingPathComponent("manifest.json").path,
            "runtimeLogPath": session.runtimeLogURL.path,
            "errorsPath": session.errorsURL.path,
            "errors": errors,
            "logExcerpt": compacted.text,
            "truncatedLogLines": compacted.truncatedLines
        ]
    }

    private nonisolated static func jsonResult(_ object: [String: Any], exitCode: Int32 = 0) -> PlayfolioCLIResult {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) else {
            return PlayfolioCLIResult(exitCode: 1, stdout: "", stderr: "Failed to encode JSON output.")
        }
        return PlayfolioCLIResult(exitCode: exitCode, stdout: String(decoding: data, as: UTF8.self))
    }
}
