import Foundation

/// Masks API keys, tokens, passwords, and sensitive headers before writing diagnostics or prompts.
public enum SensitiveDataRedactor {
    private nonisolated static let bearerRegex = try? NSRegularExpression(
        pattern: #"(?i)\bBearer\s+[A-Za-z0-9\-._~+/]+=*"#
    )
    private nonisolated static let skKeyRegex = try? NSRegularExpression(
        pattern: #"\bsk-[A-Za-z0-9_\-]{12,}\b"#
    )
    private nonisolated static let kvSecretRegex = try? NSRegularExpression(
        pattern: #"(?i)(["']?(?:api[_-]?key|access[_-]?token|auth[_-]?token|authorization|password|passwd|client[_-]?secret|secret[_-]?key|token)["']?\s*[:=]\s*)(?:"[^"]*"|'[^']*'|[^\s,;}\]]+)"#
    )
    private nonisolated static let sensitiveEnvSubstrings: [String] = [
        "KEY", "TOKEN", "SECRET", "PASS", "AUTH", "CREDENTIAL", "COOKIE", "SESSION"
    ]
    private nonisolated static let allowedEnvKeys: Set<String> = [
        "HAKU_SESSION_ID",
        "HAKU_SESSION_SHM"
    ]

    public nonisolated static func redact(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var out = text
        if let bearerRegex {
            let range = NSRange(out.startIndex..., in: out)
            out = bearerRegex.stringByReplacingMatches(in: out, range: range, withTemplate: "Bearer [REDACTED]")
        }
        if let skKeyRegex {
            let range = NSRange(out.startIndex..., in: out)
            out = skKeyRegex.stringByReplacingMatches(in: out, range: range, withTemplate: "[REDACTED]")
        }
        if let kvSecretRegex {
            let range = NSRange(out.startIndex..., in: out)
            out = kvSecretRegex.stringByReplacingMatches(in: out, range: range, withTemplate: "$1[REDACTED]")
        }
        return out
    }

    public nonisolated static func redactEnvironment(_ env: [String: String]) -> [String: String] {
        var result: [String: String] = [:]
        result.reserveCapacity(env.count)
        for (key, value) in env {
            if allowedEnvKeys.contains(key) {
                result[key] = value
                continue
            }
            let upper = key.uppercased()
            if sensitiveEnvSubstrings.contains(where: { upper.contains($0) }) {
                result[key] = "[REDACTED]"
            } else {
                result[key] = redact(value)
            }
        }
        return result
    }
}

public struct SessionDiagnosticManifest: Codable, Sendable, Equatable {
    public var sessionID: UUID
    public var startedAt: Date
    public var endedAt: Date?
    public var exitCode: Int32?
    public var wasTerminatedByUser: Bool
    public var appVersion: String
    public var appBuild: String
    public var appEdition: String
    public var gitCommit: String
    public var gitRepoURL: String
    public var appBundlePath: String
    public var osVersion: String
    public var cpuArchitecture: String
    public var isAppleSilicon: Bool
    public var isRosettaInstalled: Bool
    public var physicalMemoryGB: Double
    public var gameID: UUID
    public var gameTitle: String
    public var gameEngine: String
    public var gameRootPath: String
    public var saveDirectoryPath: String
    public var backend: String
    public var executablePath: String?
    public var arguments: [String]
    public var workingDirectoryPath: String
    public var redactedEnvironment: [String: String]
    public var winePrefixPath: String?
    public var generatedConfigPath: String?
    public var launchNotes: [String]
    public var runtimeLogFileName: String
    public var errorsFileName: String

    public init(
        sessionID: UUID,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        exitCode: Int32? = nil,
        wasTerminatedByUser: Bool = false,
        appVersion: String,
        appBuild: String = PlayfolioBrand.buildNumber,
        appEdition: String,
        gitCommit: String = PlayfolioBrand.gitCommit,
        gitRepoURL: String = PlayfolioBrand.gitRepoURL,
        appBundlePath: String = Bundle.main.bundlePath,
        hardware: HardwareProfile = .current(),
        gameID: UUID,
        gameTitle: String,
        gameEngine: String,
        gameRootPath: String,
        saveDirectoryPath: String,
        backend: String,
        executablePath: String? = nil,
        arguments: [String] = [],
        workingDirectoryPath: String,
        environment: [String: String] = [:],
        winePrefixPath: String? = nil,
        generatedConfigPath: String? = nil,
        launchNotes: [String] = [],
        runtimeLogFileName: String = "runtime.log",
        errorsFileName: String = "errors.json"
    ) {
        self.sessionID = sessionID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.exitCode = exitCode
        self.wasTerminatedByUser = wasTerminatedByUser
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.appEdition = appEdition
        self.gitCommit = gitCommit
        self.gitRepoURL = gitRepoURL
        self.appBundlePath = appBundlePath
        self.osVersion = hardware.osVersionString
        self.cpuArchitecture = hardware.isAppleSilicon ? "arm64" : "x86_64"
        self.isAppleSilicon = hardware.isAppleSilicon
        self.isRosettaInstalled = hardware.isRosettaInstalled
        self.physicalMemoryGB = Double(ProcessInfo.processInfo.physicalMemory) / (1024.0 * 1024.0 * 1024.0)
        self.gameID = gameID
        self.gameTitle = gameTitle
        self.gameEngine = gameEngine
        self.gameRootPath = gameRootPath
        self.saveDirectoryPath = saveDirectoryPath
        self.backend = backend
        self.executablePath = executablePath
        self.arguments = arguments.map { SensitiveDataRedactor.redact($0) }
        self.workingDirectoryPath = workingDirectoryPath
        self.redactedEnvironment = SensitiveDataRedactor.redactEnvironment(environment)
        self.winePrefixPath = winePrefixPath
        self.generatedConfigPath = generatedConfigPath
        self.launchNotes = launchNotes.map { SensitiveDataRedactor.redact($0) }
        self.runtimeLogFileName = runtimeLogFileName
        self.errorsFileName = errorsFileName
    }
}

public struct StoredDiagnosticSession: Identifiable, Sendable, Equatable {
    public var id: UUID { manifest.sessionID }
    public let directoryURL: URL
    public let manifest: SessionDiagnosticManifest
    public let runtimeLogURL: URL
    public let errorsURL: URL

    public init(directoryURL: URL, manifest: SessionDiagnosticManifest) {
        self.directoryURL = directoryURL
        self.manifest = manifest
        self.runtimeLogURL = directoryURL.appendingPathComponent(manifest.runtimeLogFileName)
        self.errorsURL = directoryURL.appendingPathComponent(manifest.errorsFileName)
    }
}

private struct LatestSessionPointer: Codable, Sendable {
    let sessionID: UUID
    let directoryName: String
    let updatedAt: Date
}

/// Persistent per-session black-box diagnostics store with secret redaction and retention pruning.
public final class SessionDiagnosticsStore: @unchecked Sendable {
    public let rootURL: URL
    public let sessionsRootURL: URL
    public let latestPointerURL: URL
    public let maxRetainedSessions: Int

    private let ioQueue = DispatchQueue(label: "com.hakuplay.diagnostics.io", qos: .utility)
    private let lock = NSLock()
    private var activeDirectories: [UUID: URL] = [:]
    private var activeManifests: [UUID: SessionDiagnosticManifest] = [:]

    public init(rootURL: URL = SaveManager().diagnosticsRootURL, maxRetainedSessions: Int = 30) {
        self.rootURL = rootURL
        self.sessionsRootURL = rootURL.appendingPathComponent("sessions", isDirectory: true)
        self.latestPointerURL = rootURL.appendingPathComponent("latest_session.json")
        self.maxRetainedSessions = max(1, maxRetainedSessions)
    }

    @discardableResult
    public func beginSession(manifest: SessionDiagnosticManifest) -> URL {
        let dirName = Self.makeFolderName(for: manifest)
        let sessionDir = sessionsRootURL.appendingPathComponent(dirName, isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: sessionDir, withIntermediateDirectories: true)

        lock.withLock {
            activeDirectories[manifest.sessionID] = sessionDir
            activeManifests[manifest.sessionID] = manifest
        }

        let logURL = sessionDir.appendingPathComponent(manifest.runtimeLogFileName)
        let pointer = LatestSessionPointer(sessionID: manifest.sessionID, directoryName: dirName, updatedAt: Date())
        let maxKeep = self.maxRetainedSessions
        let sessionsRoot = self.sessionsRootURL
        let pointerURL = self.latestPointerURL

        ioQueue.async {
            let localFM = FileManager.default
            if let data = Self.encodeJSON(manifest) {
                try? data.write(to: sessionDir.appendingPathComponent("manifest.json"), options: .atomic)
            }
            if !localFM.fileExists(atPath: logURL.path) {
                localFM.createFile(atPath: logURL.path, contents: Data())
            }
            if let pData = Self.encodeJSON(pointer) {
                try? pData.write(to: pointerURL, options: .atomic)
            }
            Self.pruneOldSessions(in: sessionsRoot, maxRetained: maxKeep)
        }

        return sessionDir
    }

    public func appendLog(sessionID: UUID, chunk: String) {
        guard !chunk.isEmpty else { return }
        let pair: (URL, String)? = lock.withLock {
            guard let dir = activeDirectories[sessionID],
                  let manifest = activeManifests[sessionID] else { return nil }
            return (dir, manifest.runtimeLogFileName)
        }
        guard let (dir, fileName) = pair else { return }
        let redacted = SensitiveDataRedactor.redact(chunk)
        let logURL = dir.appendingPathComponent(fileName)

        ioQueue.async {
            guard let data = redacted.data(using: .utf8), !data.isEmpty else { return }
            let fm = FileManager.default
            if !fm.fileExists(atPath: logURL.path) {
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                try? data.write(to: logURL, options: .atomic)
                return
            }
            if let handle = try? FileHandle(forWritingTo: logURL) {
                defer { try? handle.close() }
                do {
                    try handle.seekToEnd()
                    try handle.write(contentsOf: data)
                } catch {}
            }
        }
    }

    public func finishSession(
        sessionID: UUID,
        exitCode: Int32?,
        wasTerminatedByUser: Bool,
        filteredErrors: [String]
    ) {
        let state: (URL, SessionDiagnosticManifest)? = lock.withLock {
            guard let dir = activeDirectories[sessionID],
                  var manifest = activeManifests[sessionID] else { return nil }
            manifest.endedAt = Date()
            manifest.exitCode = exitCode
            manifest.wasTerminatedByUser = wasTerminatedByUser
            activeDirectories.removeValue(forKey: sessionID)
            activeManifests.removeValue(forKey: sessionID)
            return (dir, manifest)
        }
        guard let (dir, manifest) = state else { return }

        var seen: Set<String> = []
        let dedupedErrors: [String] = filteredErrors.compactMap { line in
            let redacted = SensitiveDataRedactor.redact(line.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !redacted.isEmpty, seen.insert(redacted).inserted else { return nil }
            return redacted
        }
        let pointer = LatestSessionPointer(
            sessionID: manifest.sessionID,
            directoryName: dir.lastPathComponent,
            updatedAt: Date()
        )
        let pointerURL = self.latestPointerURL

        ioQueue.async {
            if let data = Self.encodeJSON(manifest) {
                try? data.write(to: dir.appendingPathComponent("manifest.json"), options: .atomic)
            }
            if let errData = Self.encodeJSON(dedupedErrors) {
                try? errData.write(to: dir.appendingPathComponent(manifest.errorsFileName), options: .atomic)
            }
            if let pData = Self.encodeJSON(pointer) {
                try? pData.write(to: pointerURL, options: .atomic)
            }
        }
    }

    public func listRecentSessions(limit: Int = 30) -> [StoredDiagnosticSession] {
        flushSync()
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: sessionsRootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let decoder = Self.makeDecoder()
        var loaded: [StoredDiagnosticSession] = []
        for dir in entries {
            let manifestURL = dir.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifestURL),
                  let manifest = try? decoder.decode(SessionDiagnosticManifest.self, from: data) else {
                continue
            }
            loaded.append(StoredDiagnosticSession(directoryURL: dir, manifest: manifest))
        }
        loaded.sort { $0.manifest.startedAt > $1.manifest.startedAt }
        if limit > 0, loaded.count > limit {
            return Array(loaded.prefix(limit))
        }
        return loaded
    }

    public func latestSession() -> StoredDiagnosticSession? {
        flushSync()
        let decoder = Self.makeDecoder()
        if let pData = try? Data(contentsOf: latestPointerURL),
           let pointer = try? decoder.decode(LatestSessionPointer.self, from: pData) {
            let dir = sessionsRootURL.appendingPathComponent(pointer.directoryName, isDirectory: true)
            let manifestURL = dir.appendingPathComponent("manifest.json")
            if let mData = try? Data(contentsOf: manifestURL),
               let manifest = try? decoder.decode(SessionDiagnosticManifest.self, from: mData) {
                return StoredDiagnosticSession(directoryURL: dir, manifest: manifest)
            }
        }
        return listRecentSessions(limit: 1).first
    }

    public func readRuntimeLog(for session: StoredDiagnosticSession, maxBytes: Int = 65_536) -> String {
        flushSync()
        guard let data = try? Data(contentsOf: session.runtimeLogURL), !data.isEmpty else {
            return ""
        }
        let slice: Data
        if data.count > maxBytes {
            slice = data.suffix(maxBytes)
        } else {
            slice = data
        }
        return String(decoding: slice, as: UTF8.self)
    }

    public func flushSync() {
        ioQueue.sync {}
    }

    // MARK: - Helpers

    private nonisolated static func makeFolderName(for manifest: SessionDiagnosticManifest) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = df.string(from: manifest.startedAt)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = manifest.gameTitle
            .components(separatedBy: allowed.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let slug = cleaned.isEmpty ? "game" : String(cleaned.prefix(28))
        let shortID = String(manifest.sessionID.uuidString.prefix(8))
        return "\(stamp)-\(slug)-\(shortID)"
    }

    private nonisolated static func pruneOldSessions(in sessionsRoot: URL, maxRetained: Int) {
        let fm = FileManager.default
        guard let dirs = try? fm.contentsOfDirectory(
            at: sessionsRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ), dirs.count > maxRetained else {
            return
        }
        let sorted = dirs.sorted { lhs, rhs in
            // Folder names begin with yyyyMMdd-HHmmss so lexicographical sort matches chronological order.
            if lhs.lastPathComponent != rhs.lastPathComponent {
                return lhs.lastPathComponent > rhs.lastPathComponent
            }
            let ld = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            let rd = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            return ld > rd
        }
        for obsolete in sorted.dropFirst(maxRetained) {
            try? fm.removeItem(at: obsolete)
        }
    }

    private nonisolated static func encodeJSON<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(value)
    }

    private nonisolated static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
