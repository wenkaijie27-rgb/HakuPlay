import Foundation
import Network
import Security

public struct LocalMCPStatus: Sendable, Equatable {
    public var isRunning: Bool
    public var port: UInt16?
    public var endpointURL: String?
    public var lastError: String?

    public init(isRunning: Bool = false, port: UInt16? = nil, endpointURL: String? = nil, lastError: String? = nil) {
        self.isRunning = isRunning
        self.port = port
        self.endpointURL = endpointURL
        self.lastError = lastError
    }
}

/// Opt-in localhost-only, Bearer-authenticated read-only + proposal-only MCP JSON-RPC 2.0 server.
/// Never mutates user settings or games directly; `propose_fix_patch` only queues a UI Diff preview.
public final class LocalMCPServer: @unchecked Sendable {
    public static let defaultPort: UInt16 = 47831
    private static let maxRequestBytes = 512 * 1024

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.hakuplay.localmcp", qos: .userInitiated)
    private var listener: NWListener?
    private var currentStatus = LocalMCPStatus()
    private var token: String
    private let appVersion: String
    private let diagnosticsStore: SessionDiagnosticsStore
    private let gamesProvider: @Sendable () -> [GameEntry]
    private let previewBuilder: @Sendable (GameEntry) -> ResolvedLaunchPreview
    private var onProposalReceived: @Sendable (AIFixPatchPreview) -> Void
    private var onStatusChanged: @Sendable (LocalMCPStatus) -> Void

    public init(
        appVersion: String,
        diagnosticsStore: SessionDiagnosticsStore,
        gamesProvider: @escaping @Sendable () -> [GameEntry],
        previewBuilder: @escaping @Sendable (GameEntry) -> ResolvedLaunchPreview,
        onProposalReceived: @escaping @Sendable (AIFixPatchPreview) -> Void = { _ in },
        onStatusChanged: @escaping @Sendable (LocalMCPStatus) -> Void = { _ in }
    ) {
        self.appVersion = appVersion
        self.diagnosticsStore = diagnosticsStore
        self.gamesProvider = gamesProvider
        self.previewBuilder = previewBuilder
        self.onProposalReceived = onProposalReceived
        self.onStatusChanged = onStatusChanged
        self.token = Self.generateToken()
    }

    public func setCallbacks(
        onProposalReceived: @escaping @Sendable (AIFixPatchPreview) -> Void,
        onStatusChanged: @escaping @Sendable (LocalMCPStatus) -> Void
    ) {
        lock.withLock {
            self.onProposalReceived = onProposalReceived
            self.onStatusChanged = onStatusChanged
        }
    }

    public var status: LocalMCPStatus {
        lock.withLock { currentStatus }
    }

    public var authToken: String {
        lock.withLock { token }
    }

    @discardableResult
    public func rotateToken() -> String {
        let fresh = Self.generateToken()
        lock.withLock { token = fresh }
        return fresh
    }

    public func start(preferredPort: UInt16 = LocalMCPServer.defaultPort) {
        lock.lock()
        if listener != nil {
            lock.unlock()
            return
        }
        lock.unlock()

        startListener(on: preferredPort, allowEphemeralFallback: preferredPort != 0)
    }

    public func stop() {
        let (activeListener, cb, st): (NWListener?, @Sendable (LocalMCPStatus) -> Void, LocalMCPStatus) = lock.withLock {
            let l = listener
            listener = nil
            currentStatus = LocalMCPStatus(isRunning: false, port: nil, endpointURL: nil, lastError: nil)
            return (l, onStatusChanged, currentStatus)
        }
        activeListener?.cancel()
        cb(st)
    }

    public func clientConfigSnippet() -> String {
        let st = status
        let url = st.endpointURL ?? "http://127.0.0.1:\(Self.defaultPort)/mcp"
        let currentToken = authToken
        let obj: [String: Any] = [
            "mcpServers": [
                "playfolio-local": [
                    "url": url,
                    "headers": [
                        "Authorization": "Bearer \(currentToken)"
                    ]
                ]
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]) else {
            return "{}"
        }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - Network Listener

    private func startListener(on port: UInt16, allowEphemeralFallback: Bool) {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let nwPort = port == 0 ? NWEndpoint.Port.any : (NWEndpoint.Port(rawValue: port) ?? .any)
        params.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: nwPort)

        let newListener: NWListener
        do {
            newListener = try NWListener(using: params)
        } catch {
            if allowEphemeralFallback {
                startListener(on: 0, allowEphemeralFallback: false)
                return
            }
            let st = LocalMCPStatus(isRunning: false, port: nil, endpointURL: nil, lastError: error.localizedDescription)
            let cb = lock.withLock {
                currentStatus = st
                return onStatusChanged
            }
            cb(st)
            return
        }

        newListener.stateUpdateHandler = { [weak self, weak newListener] state in
            guard let self, let newListener else { return }
            switch state {
            case .ready:
                let boundPort = newListener.port?.rawValue
                let endpoint = boundPort.map { "http://127.0.0.1:\($0)/mcp" }
                let st = LocalMCPStatus(isRunning: true, port: boundPort, endpointURL: endpoint, lastError: nil)
                let cb = self.lock.withLock {
                    self.currentStatus = st
                    return self.onStatusChanged
                }
                cb(st)
            case .failed(let error):
                let shouldRetry = allowEphemeralFallback && port != 0
                newListener.cancel()
                self.lock.withLock {
                    if self.listener === newListener { self.listener = nil }
                }
                if shouldRetry {
                    self.startListener(on: 0, allowEphemeralFallback: false)
                } else {
                    let st = LocalMCPStatus(isRunning: false, port: nil, endpointURL: nil, lastError: error.localizedDescription)
                    let cb = self.lock.withLock {
                        self.currentStatus = st
                        return self.onStatusChanged
                    }
                    cb(st)
                }
            case .cancelled:
                break
            default:
                break
            }
        }

        newListener.newConnectionHandler = { [weak self] connection in
            self?.handleConnection(connection)
        }

        lock.withLock { listener = newListener }
        newListener.start(queue: queue)
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveHTTPRequest(on: connection, buffer: Data())
    }

    private func receiveHTTPRequest(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            if error != nil {
                connection.cancel()
                return
            }
            var acc = buffer
            if let data { acc.append(data) }
            if acc.count > Self.maxRequestBytes {
                self.sendHTTPResponse(on: connection, status: "413 Payload Too Large", body: Data(#"{"error":"Payload too large"}"#.utf8))
                return
            }

            if let headerRange = acc.range(of: Data("\r\n\r\n".utf8)) {
                let headerData = acc[..<headerRange.lowerBound]
                let headerStr = String(decoding: headerData, as: UTF8.self)
                let contentLength = Self.parseContentLength(from: headerStr)
                let bodyStart = headerRange.upperBound
                if acc.count - bodyStart >= contentLength {
                    let bodyData = acc[bodyStart..<(bodyStart + contentLength)]
                    Task {
                        let (statusLine, responseBody) = await self.routeHTTPRequest(headerText: headerStr, body: Data(bodyData))
                        self.sendHTTPResponse(on: connection, status: statusLine, body: responseBody)
                    }
                    return
                }
            }

            if isComplete {
                self.sendHTTPResponse(on: connection, status: "400 Bad Request", body: Data(#"{"error":"Incomplete HTTP request"}"#.utf8))
            } else {
                self.receiveHTTPRequest(on: connection, buffer: acc)
            }
        }
    }

    private func routeHTTPRequest(headerText: String, body: Data) async -> (String, Data) {
        let lines = headerText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            return ("400 Bad Request", Data(#"{"error":"Missing request line"}"#.utf8))
        }
        let parts = requestLine.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2 else {
            return ("400 Bad Request", Data(#"{"error":"Malformed request line"}"#.utf8))
        }
        let method = String(parts[0]).uppercased()
        let path = String(parts[1]).split(separator: "?", maxSplits: 1).first.map(String.init) ?? String(parts[1])

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let k = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[k] = v
            }
        }

        // Defend against DNS rebinding attacks.
        if let hostHeader = headers["host"] {
            let hostOnly = hostHeader.split(separator: ":", maxSplits: 1).first.map { $0.lowercased() } ?? ""
            if hostOnly != "127.0.0.1" && hostOnly != "localhost" {
                return ("403 Forbidden", Data(#"{"error":"Forbidden Host header"}"#.utf8))
            }
        }

        if method == "GET" && path == "/health" {
            return ("200 OK", Data(#"{"status":"ok","service":"playfolio-local-mcp"}"#.utf8))
        }

        guard method == "POST" && path == "/mcp" else {
            return ("404 Not Found", Data(#"{"error":"Not found"}"#.utf8))
        }

        // Enforce Bearer token authentication.
        let expected = "Bearer \(authToken)"
        guard let authHeader = headers["authorization"],
              Self.constantTimeEquals(authHeader, expected) else {
            return ("401 Unauthorized", Data(#"{"error":"Unauthorized"}"#.utf8))
        }

        let rpcResponse = await handleJSONRPCData(body)
        return ("200 OK", rpcResponse)
    }

    private func sendHTTPResponse(on connection: NWConnection, status: String, body: Data) {
        let header = "HTTP/1.1 \(status)\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
        var packet = Data(header.utf8)
        packet.append(body)
        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    // MARK: - JSON-RPC 2.0 MCP Dispatch

    public func handleJSONRPCData(_ body: Data) async -> Data {
        guard let obj = try? JSONSerialization.jsonObject(with: body, options: []) as? [String: Any],
              let method = obj["method"] as? String else {
            return encodeJSONRPCError(id: NSNull(), code: -32700, message: "Invalid JSON-RPC request")
        }
        let rpcID = obj["id"] ?? NSNull()
        let params = obj["params"] as? [String: Any] ?? [:]

        switch method {
        case "initialize":
            return encodeJSONRPCResult(id: rpcID, result: [
                "protocolVersion": "2024-11-05",
                "capabilities": [
                    "tools": [:]
                ],
                "serverInfo": [
                    "name": "playfolio-local-mcp",
                    "version": appVersion
                ]
            ])

        case "notifications/initialized":
            return encodeJSONRPCResult(id: rpcID, result: [:])

        case "tools/list":
            return encodeJSONRPCResult(id: rpcID, result: [
                "tools": Self.toolDefinitions()
            ])

        case "tools/call":
            guard let toolName = params["name"] as? String else {
                return encodeJSONRPCError(id: rpcID, code: -32602, message: "Missing tool name")
            }
            let args = params["arguments"] as? [String: Any] ?? [:]
            return handleToolCall(id: rpcID, name: toolName, arguments: args)

        default:
            return encodeJSONRPCError(id: rpcID, code: -32601, message: "Method not found: \(method)")
        }
    }

    private func handleToolCall(id: Any, name: String, arguments: [String: Any]) -> Data {
        switch name {
        case "get_latest_session":
            guard let session = diagnosticsStore.latestSession() else {
                return toolTextResult(id: id, text: #"{"found":false}"#, isError: false)
            }
            let logText = SensitiveDataRedactor.redact(diagnosticsStore.readRuntimeLog(for: session, maxBytes: 65_536))
            let errors = PlayfolioCLIRunner.readErrors(from: session.errorsURL)
            let obj = PlayfolioCLIRunner.makeSessionJSONObject(session: session, errors: errors, logText: logText)
            return toolJSONResult(id: id, object: obj)

        case "list_games":
            let games = gamesProvider()
            let list: [[String: Any]] = games.map { g in
                [
                    "id": g.id.uuidString,
                    "title": g.displayTitle,
                    "engine": g.engine.rawValue,
                    "backend": g.preferredBackend.rawValue,
                    "rootPath": g.rootPath
                ]
            }
            return toolJSONResult(id: id, object: ["count": list.count, "games": list])

        case "inspect_game":
            guard let query = arguments["query"] as? String, !query.trimmingCharacters(in: .whitespaces).isEmpty else {
                return toolTextResult(id: id, text: "Missing required string argument 'query'.", isError: true)
            }
            let games = gamesProvider()
            guard let game = PlayfolioCLIRunner.findGame(matching: query, in: games) else {
                return toolTextResult(id: id, text: "Game not found for query: \(query)", isError: true)
            }
            let preview = previewBuilder(game)
            let latest = diagnosticsStore.listRecentSessions(limit: 20).first(where: { $0.manifest.gameID == game.id })
            var obj: [String: Any] = [
                "id": game.id.uuidString,
                "title": game.displayTitle,
                "engine": game.engine.rawValue,
                "backend": game.preferredBackend.rawValue,
                "rootPath": game.rootPath,
                "launchPreview": [
                    "backend": preview.backend.rawValue,
                    "scope": preview.scope.rawValue,
                    "commandLineSummary": SensitiveDataRedactor.redact(preview.commandLineSummary),
                    "envOverrides": SensitiveDataRedactor.redactEnvironment(preview.envOverrides),
                    "isolationNote": preview.isolationNote,
                    "concurrencyNotes": preview.concurrencyNotes
                ]
            ]
            if let s = latest {
                obj["latestSession"] = [
                    "sessionID": s.manifest.sessionID.uuidString,
                    "exitCode": s.manifest.exitCode as Any,
                    "errors": PlayfolioCLIRunner.readErrors(from: s.errorsURL)
                ]
            }
            return toolJSONResult(id: id, object: obj)

        case "get_override_schema":
            return toolTextResult(id: id, text: AIFixPatchCodec.overrideSchemaJSON(), isError: false)

        case "propose_fix_patch":
            guard let patchJSON = arguments["patch_json"] as? String, !patchJSON.isEmpty else {
                return toolTextResult(id: id, text: "Missing required string argument 'patch_json'.", isError: true)
            }
            do {
                let preview = try AIFixPatchCodec.parseAndPreview(
                    rawInput: patchJSON,
                    games: gamesProvider(),
                    sourceLabel: "Local MCP Agent"
                )
                let cb = lock.withLock { onProposalReceived }
                cb(preview)
                let diffList: [[String: String]] = preview.diffs.map {
                    ["fieldKey": $0.fieldKey, "before": $0.beforeValue, "after": $0.afterValue]
                }
                return toolJSONResult(id: id, object: [
                    "queuedForUserApproval": true,
                    "targetGameID": preview.targetGameID.uuidString,
                    "targetGameTitle": preview.targetGameTitle,
                    "diffCount": preview.diffs.count,
                    "diffs": diffList,
                    "rejectedFields": preview.rejectedFields,
                    "warnings": preview.warnings,
                    "note": "No settings were modified automatically. The user must review and approve this proposal in Playfolio."
                ])
            } catch {
                return toolTextResult(id: id, text: error.localizedDescription, isError: true)
            }

        default:
            return encodeJSONRPCError(id: id, code: -32601, message: "Unknown tool: \(name)")
        }
    }

    // MARK: - Helpers

    private static func toolDefinitions() -> [[String: Any]] {
        [
            [
                "name": "get_latest_session",
                "description": "Read the latest redacted Playfolio game diagnostic session manifest, filtered errors, and compacted runtime log.",
                "inputSchema": ["type": "object", "properties": [:] as [String: Any]]
            ],
            [
                "name": "list_games",
                "description": "List games currently registered in the Playfolio library (read-only).",
                "inputSchema": ["type": "object", "properties": [:] as [String: Any]]
            ],
            [
                "name": "inspect_game",
                "description": "Inspect a game's resolved 4-layer launch configuration and latest matching diagnostic session (read-only).",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "query": ["type": "string", "description": "Game UUID, title, or root path"]
                    ],
                    "required": ["query"]
                ]
            ],
            [
                "name": "get_override_schema",
                "description": "Get the machine-readable JSON schema of safe whitelisted playfolio-fix.json fields and forbidden fields.",
                "inputSchema": ["type": "object", "properties": [:] as [String: Any]]
            ],
            [
                "name": "propose_fix_patch",
                "description": "Validate and queue a safe playfolio-fix.json proposal for explicit user approval in Playfolio UI. Never mutates settings silently.",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "patch_json": ["type": "string", "description": "JSON string matching playfolio-fix.json schemaVersion 1"]
                    ],
                    "required": ["patch_json"]
                ]
            ]
        ]
    }

    private func toolJSONResult(id: Any, object: [String: Any]) -> Data {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) else {
            return toolTextResult(id: id, text: "{}", isError: false)
        }
        return toolTextResult(id: id, text: String(decoding: data, as: UTF8.self), isError: false)
    }

    private func toolTextResult(id: Any, text: String, isError: Bool) -> Data {
        encodeJSONRPCResult(id: id, result: [
            "content": [
                ["type": "text", "text": text]
            ],
            "isError": isError
        ])
    }

    private func encodeJSONRPCResult(id: Any, result: [String: Any]) -> Data {
        let obj: [String: Any] = ["jsonrpc": "2.0", "id": id, "result": result]
        return (try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])) ?? Data("{}".utf8)
    }

    private func encodeJSONRPCError(id: Any, code: Int, message: String) -> Data {
        let obj: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "error": ["code": code, "message": message]
        ]
        return (try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])) ?? Data("{}".utf8)
    }

    private static func parseContentLength(from headerText: String) -> Int {
        for line in headerText.components(separatedBy: "\r\n") {
            let lower = line.lowercased()
            if lower.hasPrefix("content-length:") {
                let raw = line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
                return max(0, Int(raw) ?? 0)
            }
        }
        return 0
    }

    private static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let lhs = Array(a.utf8)
        let rhs = Array(b.utf8)
        guard lhs.count == rhs.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<lhs.count {
            diff |= lhs[i] ^ rhs[i]
        }
        return diff == 0
    }

    private static func generateToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}
