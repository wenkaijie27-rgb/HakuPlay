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
        pattern: #"(?i)(["']?(?:api[_-]?key|access[_-]?token|auth[_-]?token|authorization|password|passwd|client[_-]?secret|secret[_-]?key|token)["']?\s*[:=]\s*)(?:\[REDACTED\]|"[^"]*"|'[^']*'|[^\s,;}\]]+)"#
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

/// Configurable retention & size limits for per-game diagnostic logs.
public struct DiagnosticRetentionPolicy: Codable, Sendable, Equatable {
    public var maxSessionsPerGame: Int
    public var maxAgeDays: Int
    public var maxLogSizeMB: Int
    /// Optional global session cap used by legacy tests/callers.
    public var maxTotalSessions: Int?

    public init(
        maxSessionsPerGame: Int = 10,
        maxAgeDays: Int = 14,
        maxLogSizeMB: Int = 5,
        maxTotalSessions: Int? = nil
    ) {
        self.maxSessionsPerGame = min(100, max(1, maxSessionsPerGame))
        self.maxAgeDays = min(3650, max(1, maxAgeDays))
        self.maxLogSizeMB = min(50, max(1, maxLogSizeMB))
        self.maxTotalSessions = maxTotalSessions.map { max(1, $0) }
    }

    public var maxLogSizeBytes: Int {
        maxLogSizeMB * 1024 * 1024
    }
}

public enum DiagnosticSessionOutcome: Sendable, Equatable {
    case running
    case normalExit
    case stoppedByUser
    case crashed(Int32)

    public var isAbnormal: Bool {
        if case .crashed = self { return true }
        return false
    }

    public func localizedBadge(_ lang: AppLanguage) -> String {
        switch self {
        case .running:
            return L10n.t("运行中", "Running", lang)
        case .normalExit:
            return L10n.t("正常退出", "Normal Exit", lang)
        case .stoppedByUser:
            return L10n.t("手动停止", "Stopped by User", lang)
        case .crashed(let code):
            return L10n.t("异常退出 (Exit \(code))", "Crashed (Exit \(code))", lang)
        }
    }
}

public struct DiagnosticStorageStats: Sendable, Equatable {
    public var totalSessions: Int
    public var gameCount: Int
    public var totalBytes: Int64

    public init(totalSessions: Int = 0, gameCount: Int = 0, totalBytes: Int64 = 0) {
        self.totalSessions = totalSessions
        self.gameCount = gameCount
        self.totalBytes = totalBytes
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

    public var outcome: DiagnosticSessionOutcome {
        guard let code = manifest.exitCode else { return .running }
        if manifest.wasTerminatedByUser { return .stoppedByUser }
        if code == 0 { return .normalExit }
        return .crashed(code)
    }

    public var durationSeconds: TimeInterval? {
        guard let ended = manifest.endedAt else { return nil }
        return max(0, ended.timeIntervalSince(manifest.startedAt))
    }

    public var resolvedBackend: RuntimeBackend? {
        RuntimeBackend(rawValue: manifest.backend)
    }

    public func userFacingBackendName(_ lang: AppLanguage) -> String {
        if let resolved = resolvedBackend {
            return resolved.localizedUserFacingName(lang)
        }
        return manifest.backend
    }

    public var logFileSizeBytes: Int64 {
        let attrs = try? FileManager.default.attributesOfItem(atPath: runtimeLogURL.path)
        if let num = attrs?[.size] as? NSNumber {
            return num.int64Value
        }
        return 0
    }

    public func formattedLocalTimestamp(_ lang: AppLanguage, now: Date = Date(), calendar: Calendar = .current) -> String {
        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "en_US_POSIX")
        timeFmt.dateFormat = "HH:mm"
        let timeStr = timeFmt.string(from: manifest.startedAt)

        if calendar.isDate(manifest.startedAt, inSameDayAs: now) {
            return L10n.t("今天 \(timeStr)", "Today \(timeStr)", lang)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(manifest.startedAt, inSameDayAs: yesterday) {
            return L10n.t("昨天 \(timeStr)", "Yesterday \(timeStr)", lang)
        }

        let sameYear = calendar.component(.year, from: manifest.startedAt) == calendar.component(.year, from: now)
        let df = DateFormatter()
        if lang == .zhHans {
            df.locale = Locale(identifier: "zh_CN")
            df.dateFormat = sameYear ? "M月d日 HH:mm" : "yyyy年M月d日 HH:mm"
        } else {
            df.locale = Locale(identifier: "en_US_POSIX")
            df.dateFormat = sameYear ? "MMM d HH:mm" : "yyyy-MM-dd HH:mm"
        }
        return df.string(from: manifest.startedAt)
    }

    public func formattedExactTimestamp() -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df.string(from: manifest.startedAt)
    }

    public func formattedDuration(_ lang: AppLanguage) -> String {
        guard let seconds = durationSeconds else {
            return L10n.t("进行中", "Running", lang)
        }
        let total = Int(seconds.rounded())
        if total < 1 {
            return L10n.t("< 1 秒", "< 1s", lang)
        }
        if total < 60 {
            return L10n.t("\(total) 秒", "\(total)s", lang)
        }
        let mins = total / 60
        let secs = total % 60
        if mins < 60 {
            return secs > 0
                ? L10n.t("\(mins) 分 \(secs) 秒", "\(mins)m \(secs)s", lang)
                : L10n.t("\(mins) 分钟", "\(mins)m", lang)
        }
        let hours = mins / 60
        let remMins = mins % 60
        return L10n.t("\(hours) 小时 \(remMins) 分", "\(hours)h \(remMins)m", lang)
    }

    public var errorCount: Int {
        guard let data = try? Data(contentsOf: errorsURL),
              let arr = try? JSONDecoder().decode([String].self, from: data) else {
            return 0
        }
        return arr.count
    }
}

private struct LatestSessionPointer: Codable, Sendable {
    let sessionID: UUID
    /// Preferred relative path from `diagnosticsRootURL` (e.g. `games/<gameDir>/<runDir>`).
    let relativePath: String?
    /// Legacy folder name under `sessions/`.
    let directoryName: String
    let updatedAt: Date
}

/// Persistent per-game black-box diagnostics store with secret redaction, timestamped logs, and triple retention pruning.
public final class SessionDiagnosticsStore: @unchecked Sendable {
    public let rootURL: URL
    public let gamesRootURL: URL
    public let sessionsRootURL: URL
    public let latestPointerURL: URL

    public var maxRetainedSessions: Int {
        lock.withLock { policy.maxTotalSessions ?? policy.maxSessionsPerGame }
    }

    private let ioQueue = DispatchQueue(label: "com.hakuplay.diagnostics.io", qos: .utility)
    private let lock = NSLock()
    private var policy: DiagnosticRetentionPolicy
    private var activeDirectories: [UUID: URL] = [:]
    private var activeManifests: [UUID: SessionDiagnosticManifest] = [:]

    public init(
        rootURL: URL = SaveManager().diagnosticsRootURL,
        policy: DiagnosticRetentionPolicy = DiagnosticRetentionPolicy()
    ) {
        self.rootURL = rootURL
        self.gamesRootURL = rootURL.appendingPathComponent("games", isDirectory: true)
        self.sessionsRootURL = rootURL.appendingPathComponent("sessions", isDirectory: true)
        self.latestPointerURL = rootURL.appendingPathComponent("latest_session.json")
        self.policy = policy
    }

    public convenience init(
        rootURL: URL = SaveManager().diagnosticsRootURL,
        maxRetainedSessions: Int
    ) {
        let clamped = max(1, maxRetainedSessions)
        self.init(
            rootURL: rootURL,
            policy: DiagnosticRetentionPolicy(
                maxSessionsPerGame: clamped,
                maxAgeDays: 3650,
                maxLogSizeMB: 5,
                maxTotalSessions: clamped
            )
        )
    }

    public var currentPolicy: DiagnosticRetentionPolicy {
        lock.withLock { policy }
    }

    public func updateRetentionPolicy(_ newPolicy: DiagnosticRetentionPolicy, pruneImmediately: Bool = true) {
        lock.withLock {
            policy = newPolicy
        }
        guard pruneImmediately else { return }
        let snapshotPolicy = newPolicy
        let gamesRoot = gamesRootURL
        let legacyRoot = sessionsRootURL
        let root = rootURL
        ioQueue.async {
            let activeDirs = self.lock.withLock { Set(self.activeDirectories.values.map { $0.standardizedFileURL.path }) }
            _ = Self.performPrune(
                rootURL: root,
                gamesRootURL: gamesRoot,
                legacySessionsRootURL: legacyRoot,
                policy: snapshotPolicy,
                activeDirPaths: activeDirs,
                now: Date()
            )
        }
    }

    @discardableResult
    public func beginSession(manifest rawManifest: SessionDiagnosticManifest) -> URL {
        var manifest = rawManifest
        let slug = Self.safeSlug(manifest.gameTitle)
        let stamp = Self.fileTimestamp(from: manifest.startedAt)
        if manifest.runtimeLogFileName == "runtime.log" {
            manifest.runtimeLogFileName = "\(slug)_\(stamp).log"
        }

        let gameDirName = "\(slug)-\(String(manifest.gameID.uuidString.prefix(8)))"
        let shortSessionID = String(manifest.sessionID.uuidString.prefix(8))
        let runDirName = "\(stamp)-\(shortSessionID)"
        let sessionDir = gamesRootURL
            .appendingPathComponent(gameDirName, isDirectory: true)
            .appendingPathComponent(runDirName, isDirectory: true)

        let fm = FileManager.default
        try? fm.createDirectory(at: sessionDir, withIntermediateDirectories: true)

        let snapshotPolicy = lock.withLock {
            activeDirectories[manifest.sessionID] = sessionDir
            activeManifests[manifest.sessionID] = manifest
            return policy
        }

        let snapshotManifest = manifest
        let logURL = sessionDir.appendingPathComponent(snapshotManifest.runtimeLogFileName)
        let relative = "games/\(gameDirName)/\(runDirName)"
        let pointer = LatestSessionPointer(
            sessionID: snapshotManifest.sessionID,
            relativePath: relative,
            directoryName: runDirName,
            updatedAt: Date()
        )
        let pointerURL = latestPointerURL
        let root = rootURL
        let gamesRoot = gamesRootURL
        let legacyRoot = sessionsRootURL

        ioQueue.async {
            let localFM = FileManager.default
            if let data = Self.encodeJSON(snapshotManifest) {
                try? data.write(to: sessionDir.appendingPathComponent("manifest.json"), options: .atomic)
            }
            if !localFM.fileExists(atPath: logURL.path) {
                localFM.createFile(atPath: logURL.path, contents: Data())
            }
            if let pData = Self.encodeJSON(pointer) {
                try? pData.write(to: pointerURL, options: .atomic)
            }
            let activeDirs = self.lock.withLock { Set(self.activeDirectories.values.map { $0.standardizedFileURL.path }) }
            _ = Self.performPrune(
                rootURL: root,
                gamesRootURL: gamesRoot,
                legacySessionsRootURL: legacyRoot,
                policy: snapshotPolicy,
                activeDirPaths: activeDirs,
                now: Date()
            )
        }

        return sessionDir
    }

    public func appendLog(sessionID: UUID, chunk: String) {
        guard !chunk.isEmpty else { return }
        let info: (URL, String, Int)? = lock.withLock {
            guard let dir = activeDirectories[sessionID],
                  let manifest = activeManifests[sessionID] else { return nil }
            return (dir, manifest.runtimeLogFileName, policy.maxLogSizeBytes)
        }
        guard let (dir, fileName, maxBytes) = info else { return }
        let redacted = SensitiveDataRedactor.redact(chunk)
        let logURL = dir.appendingPathComponent(fileName)

        ioQueue.async {
            guard let data = redacted.data(using: .utf8), !data.isEmpty else { return }
            let fm = FileManager.default
            if !fm.fileExists(atPath: logURL.path) {
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                try? Self.cappedData(data, maxBytes: maxBytes).write(to: logURL, options: .atomic)
                return
            }
            if let handle = try? FileHandle(forWritingTo: logURL) {
                do {
                    try handle.seekToEnd()
                    try handle.write(contentsOf: data)
                    try handle.close()
                } catch {
                    try? handle.close()
                }
            }
            Self.enforceLogFileCap(at: logURL, maxBytes: maxBytes)
        }
    }

    public func finishSession(
        sessionID: UUID,
        exitCode: Int32?,
        wasTerminatedByUser: Bool,
        filteredErrors: [String]
    ) {
        let state: (URL, SessionDiagnosticManifest, DiagnosticRetentionPolicy)? = lock.withLock {
            guard let dir = activeDirectories[sessionID],
                  var manifest = activeManifests[sessionID] else { return nil }
            manifest.endedAt = Date()
            manifest.exitCode = exitCode
            manifest.wasTerminatedByUser = wasTerminatedByUser
            activeDirectories.removeValue(forKey: sessionID)
            activeManifests.removeValue(forKey: sessionID)
            return (dir, manifest, policy)
        }
        guard let (dir, manifest, snapshotPolicy) = state else { return }

        var seen: Set<String> = []
        let dedupedErrors: [String] = filteredErrors.compactMap { line in
            let redacted = SensitiveDataRedactor.redact(line.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !redacted.isEmpty, seen.insert(redacted).inserted else { return nil }
            return redacted
        }

        let relative = Self.relativePath(of: dir, from: rootURL)
        let pointer = LatestSessionPointer(
            sessionID: manifest.sessionID,
            relativePath: relative,
            directoryName: dir.lastPathComponent,
            updatedAt: Date()
        )
        let pointerURL = latestPointerURL
        let root = rootURL
        let gamesRoot = gamesRootURL
        let legacyRoot = sessionsRootURL
        let logURL = dir.appendingPathComponent(manifest.runtimeLogFileName)

        ioQueue.async {
            Self.enforceLogFileCap(at: logURL, maxBytes: snapshotPolicy.maxLogSizeBytes)
            if let data = Self.encodeJSON(manifest) {
                try? data.write(to: dir.appendingPathComponent("manifest.json"), options: .atomic)
            }
            if let errData = Self.encodeJSON(dedupedErrors) {
                try? errData.write(to: dir.appendingPathComponent(manifest.errorsFileName), options: .atomic)
            }
            if let pData = Self.encodeJSON(pointer) {
                try? pData.write(to: pointerURL, options: .atomic)
            }
            let activeDirs = self.lock.withLock { Set(self.activeDirectories.values.map { $0.standardizedFileURL.path }) }
            _ = Self.performPrune(
                rootURL: root,
                gamesRootURL: gamesRoot,
                legacySessionsRootURL: legacyRoot,
                policy: snapshotPolicy,
                activeDirPaths: activeDirs,
                now: Date()
            )
        }
    }

    public func listRecentSessions(limit: Int = 200) -> [StoredDiagnosticSession] {
        flushSync()
        var loaded = Self.loadAllStoredSessions(gamesRootURL: gamesRootURL, legacySessionsRootURL: sessionsRootURL)
        loaded.sort { $0.manifest.startedAt > $1.manifest.startedAt }
        if limit > 0, loaded.count > limit {
            return Array(loaded.prefix(limit))
        }
        return loaded
    }

    public func sessions(forGameID gameID: UUID) -> [StoredDiagnosticSession] {
        listRecentSessions(limit: 500).filter { $0.manifest.gameID == gameID }
    }

    public func latestSession() -> StoredDiagnosticSession? {
        flushSync()
        let decoder = Self.makeDecoder()
        if let pData = try? Data(contentsOf: latestPointerURL),
           let pointer = try? decoder.decode(LatestSessionPointer.self, from: pData) {
            let candidateURL: URL
            if let rel = pointer.relativePath, !rel.isEmpty {
                candidateURL = rootURL.appendingPathComponent(rel, isDirectory: true)
            } else {
                candidateURL = sessionsRootURL.appendingPathComponent(pointer.directoryName, isDirectory: true)
            }
            let manifestURL = candidateURL.appendingPathComponent("manifest.json")
            if let mData = try? Data(contentsOf: manifestURL),
               let manifest = try? decoder.decode(SessionDiagnosticManifest.self, from: mData) {
                return StoredDiagnosticSession(directoryURL: candidateURL, manifest: manifest)
            }
        }
        return listRecentSessions(limit: 1).first
    }

    public func readRuntimeLog(for session: StoredDiagnosticSession, maxBytes: Int = 65_536) -> String {
        flushSync()
        guard let data = try? Data(contentsOf: session.runtimeLogURL), !data.isEmpty else {
            return ""
        }
        let slice = data.count > maxBytes ? data.suffix(maxBytes) : data
        return String(decoding: slice, as: UTF8.self)
    }

    public func readErrors(for session: StoredDiagnosticSession) -> [String] {
        flushSync()
        guard let data = try? Data(contentsOf: session.errorsURL),
              let arr = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return arr
    }

    @discardableResult
    public func pruneNow(now: Date = Date()) -> Int {
        flushSync()
        let snapshotPolicy = lock.withLock { policy }
        let activeDirs = lock.withLock { Set(activeDirectories.values.map { $0.standardizedFileURL.path }) }
        return ioQueue.sync {
            Self.performPrune(
                rootURL: rootURL,
                gamesRootURL: gamesRootURL,
                legacySessionsRootURL: sessionsRootURL,
                policy: snapshotPolicy,
                activeDirPaths: activeDirs,
                now: now
            )
        }
    }

    @discardableResult
    public func deleteSession(_ session: StoredDiagnosticSession) -> Bool {
        flushSync()
        let targetPath = session.directoryURL.standardizedFileURL.path
        let isActive = lock.withLock {
            activeDirectories.values.contains { $0.standardizedFileURL.path == targetPath }
        }
        guard !isActive else { return false }

        return ioQueue.sync {
            let fm = FileManager.default
            guard fm.fileExists(atPath: targetPath) else { return false }
            do {
                try fm.removeItem(at: session.directoryURL)
                Self.cleanupEmptyGameDirectories(in: gamesRootURL)
                Self.refreshLatestPointerIfNeeded(
                    rootURL: rootURL,
                    gamesRootURL: gamesRootURL,
                    legacySessionsRootURL: sessionsRootURL,
                    latestPointerURL: latestPointerURL
                )
                return true
            } catch {
                return false
            }
        }
    }

    @discardableResult
    public func clearAllSessions() -> Int {
        flushSync()
        let activeDirs = lock.withLock { Set(activeDirectories.values.map { $0.standardizedFileURL.path }) }
        return ioQueue.sync {
            let fm = FileManager.default
            let all = Self.loadAllStoredSessions(gamesRootURL: gamesRootURL, legacySessionsRootURL: sessionsRootURL)
            var removed = 0
            for session in all {
                let p = session.directoryURL.standardizedFileURL.path
                if activeDirs.contains(p) { continue }
                if (try? fm.removeItem(at: session.directoryURL)) != nil {
                    removed += 1
                }
            }
            Self.cleanupEmptyGameDirectories(in: gamesRootURL)
            Self.refreshLatestPointerIfNeeded(
                rootURL: rootURL,
                gamesRootURL: gamesRootURL,
                legacySessionsRootURL: sessionsRootURL,
                latestPointerURL: latestPointerURL
            )
            return removed
        }
    }

    public func storageStats() -> DiagnosticStorageStats {
        flushSync()
        return ioQueue.sync {
            let all = Self.loadAllStoredSessions(gamesRootURL: gamesRootURL, legacySessionsRootURL: sessionsRootURL)
            let uniqueGames = Set(all.map { $0.manifest.gameID })
            let totalBytes = Self.directorySize(at: rootURL)
            return DiagnosticStorageStats(
                totalSessions: all.count,
                gameCount: uniqueGames.count,
                totalBytes: totalBytes
            )
        }
    }

    public func flushSync() {
        ioQueue.sync {}
    }

    // MARK: - Helpers

    private nonisolated static func safeSlug(_ title: String) -> String {
        let disallowed = CharacterSet(charactersIn: "/\\:*?\"<>|\r\n\t").union(.whitespacesAndNewlines)
        let pieces = title.components(separatedBy: disallowed).filter { !$0.isEmpty }
        let joined = pieces.joined(separator: "-")
        let cleaned = joined.trimmingCharacters(in: CharacterSet(charactersIn: ".-_"))
        return cleaned.isEmpty ? "game" : String(cleaned.prefix(32))
    }

    private nonisolated static func fileTimestamp(from date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return df.string(from: date)
    }

    private nonisolated static func relativePath(of child: URL, from root: URL) -> String? {
        let rootPath = root.standardizedFileURL.path
        let childPath = child.standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard childPath.hasPrefix(prefix) else { return nil }
        return String(childPath.dropFirst(prefix.count))
    }

    private nonisolated static func loadAllStoredSessions(
        gamesRootURL: URL,
        legacySessionsRootURL: URL
    ) -> [StoredDiagnosticSession] {
        let fm = FileManager.default
        let decoder = makeDecoder()
        var loaded: [StoredDiagnosticSession] = []
        var seenIDs: Set<UUID> = []

        func loadDir(_ dir: URL) {
            let manifestURL = dir.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifestURL),
                  let manifest = try? decoder.decode(SessionDiagnosticManifest.self, from: data),
                  seenIDs.insert(manifest.sessionID).inserted else {
                return
            }
            loaded.append(StoredDiagnosticSession(directoryURL: dir, manifest: manifest))
        }

        // New per-game layout: games/<gameDir>/<runDir>/
        if let gameDirs = try? fm.contentsOfDirectory(
            at: gamesRootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for gameDir in gameDirs {
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: gameDir.path, isDirectory: &isDir), isDir.boolValue else { continue }
                if let runDirs = try? fm.contentsOfDirectory(
                    at: gameDir,
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles]
                ) {
                    for runDir in runDirs {
                        loadDir(runDir)
                    }
                }
            }
        }

        // Legacy flat layout: sessions/<runDir>/
        if let legacyDirs = try? fm.contentsOfDirectory(
            at: legacySessionsRootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for dir in legacyDirs {
                loadDir(dir)
            }
        }

        return loaded
    }

    private nonisolated static func performPrune(
        rootURL: URL,
        gamesRootURL: URL,
        legacySessionsRootURL: URL,
        policy: DiagnosticRetentionPolicy,
        activeDirPaths: Set<String>,
        now: Date
    ) -> Int {
        let fm = FileManager.default
        let all = loadAllStoredSessions(gamesRootURL: gamesRootURL, legacySessionsRootURL: legacySessionsRootURL)
        guard !all.isEmpty else { return 0 }

        var toDelete: Set<String> = []
        let expireCutoff = now.addingTimeInterval(-Double(policy.maxAgeDays) * 86_400)

        // 1. Age expiration (never touch active runs)
        var surviving: [StoredDiagnosticSession] = []
        for s in all {
            let p = s.directoryURL.standardizedFileURL.path
            if activeDirPaths.contains(p) {
                surviving.append(s)
                continue
            }
            if s.manifest.startedAt < expireCutoff {
                toDelete.insert(p)
            } else {
                surviving.append(s)
            }
        }

        // 2. Per-game retention cap (prefer keeping abnormal crashes up to ~1/3 of quota)
        let grouped = Dictionary(grouping: surviving, by: { $0.manifest.gameID })
        var afterPerGame: [StoredDiagnosticSession] = []
        for (_, group) in grouped {
            let sorted = group.sorted { $0.manifest.startedAt > $1.manifest.startedAt }
            let cap = policy.maxSessionsPerGame
            if sorted.count <= cap {
                afterPerGame.append(contentsOf: sorted)
                continue
            }

            var keepIDs: Set<UUID> = []
            // Always protect active sessions
            for s in sorted where activeDirPaths.contains(s.directoryURL.standardizedFileURL.path) {
                keepIDs.insert(s.id)
            }
            // Reserve up to max(1, cap / 3) slots for most recent crashes
            let crashSlots = max(1, cap / 3)
            var keptCrashes = 0
            for s in sorted where s.outcome.isAbnormal && !keepIDs.contains(s.id) {
                if keptCrashes < crashSlots && keepIDs.count < cap {
                    keepIDs.insert(s.id)
                    keptCrashes += 1
                }
            }
            // Fill remaining slots with newest sessions
            for s in sorted where !keepIDs.contains(s.id) {
                if keepIDs.count < cap {
                    keepIDs.insert(s.id)
                }
            }

            for s in sorted {
                if keepIDs.contains(s.id) {
                    afterPerGame.append(s)
                } else {
                    toDelete.insert(s.directoryURL.standardizedFileURL.path)
                }
            }
        }

        // 3. Optional global cap (legacy compatibility)
        if let maxTotal = policy.maxTotalSessions, afterPerGame.count > maxTotal {
            let sorted = afterPerGame.sorted { $0.manifest.startedAt > $1.manifest.startedAt }
            var keptCount = 0
            for s in sorted {
                let p = s.directoryURL.standardizedFileURL.path
                if activeDirPaths.contains(p) || keptCount < maxTotal {
                    keptCount += 1
                } else {
                    toDelete.insert(p)
                }
            }
        }

        var removed = 0
        for s in all {
            let p = s.directoryURL.standardizedFileURL.path
            guard toDelete.contains(p) else { continue }
            if (try? fm.removeItem(at: s.directoryURL)) != nil {
                removed += 1
            }
        }

        cleanupEmptyGameDirectories(in: gamesRootURL)
        return removed
    }

    private nonisolated static func cleanupEmptyGameDirectories(in gamesRootURL: URL) {
        let fm = FileManager.default
        guard let gameDirs = try? fm.contentsOfDirectory(
            at: gamesRootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }
        for dir in gameDirs {
            let contents = (try? fm.contentsOfDirectory(atPath: dir.path))?.filter { $0 != ".DS_Store" } ?? []
            if contents.isEmpty {
                try? fm.removeItem(at: dir)
            }
        }
    }

    private nonisolated static func refreshLatestPointerIfNeeded(
        rootURL: URL,
        gamesRootURL: URL,
        legacySessionsRootURL: URL,
        latestPointerURL: URL
    ) {
        let fm = FileManager.default
        let decoder = makeDecoder()
        if let data = try? Data(contentsOf: latestPointerURL),
           let pointer = try? decoder.decode(LatestSessionPointer.self, from: data) {
            let candidate: URL
            if let rel = pointer.relativePath, !rel.isEmpty {
                candidate = rootURL.appendingPathComponent(rel, isDirectory: true)
            } else {
                candidate = legacySessionsRootURL.appendingPathComponent(pointer.directoryName, isDirectory: true)
            }
            if fm.fileExists(atPath: candidate.appendingPathComponent("manifest.json").path) {
                return
            }
        }

        let remaining = loadAllStoredSessions(gamesRootURL: gamesRootURL, legacySessionsRootURL: legacySessionsRootURL)
            .sorted { $0.manifest.startedAt > $1.manifest.startedAt }
        if let newest = remaining.first {
            let ptr = LatestSessionPointer(
                sessionID: newest.id,
                relativePath: relativePath(of: newest.directoryURL, from: rootURL),
                directoryName: newest.directoryURL.lastPathComponent,
                updatedAt: Date()
            )
            if let encoded = encodeJSON(ptr) {
                try? encoded.write(to: latestPointerURL, options: .atomic)
            }
        } else {
            try? fm.removeItem(at: latestPointerURL)
        }
    }

    private nonisolated static func enforceLogFileCap(at url: URL, maxBytes: Int) {
        guard maxBytes >= 1024 else { return }
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = (attrs[.size] as? NSNumber)?.intValue,
              size > maxBytes,
              let data = try? Data(contentsOf: url) else {
            return
        }
        let capped = cappedData(data, maxBytes: maxBytes)
        try? capped.write(to: url, options: .atomic)
    }

    private nonisolated static func cappedData(_ data: Data, maxBytes: Int) -> Data {
        guard data.count > maxBytes else { return data }
        let marker = Data("\n\n... [Playfolio log truncated to stay within size limit; head and tail preserved] ...\n\n".utf8)
        let available = max(0, maxBytes - marker.count)
        let headCount = min(512_000, available / 4)
        let tailCount = max(0, available - headCount)
        var out = Data()
        out.reserveCapacity(headCount + marker.count + tailCount)
        out.append(data.prefix(headCount))
        out.append(marker)
        out.append(data.suffix(tailCount))
        return out
    }

    private nonisolated static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               vals.isRegularFile == true,
               let sz = vals.fileSize {
                total += Int64(sz)
            }
        }
        return total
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

/// Deduplicated game selector row for the AI Troubleshooter.
/// Merges orphaned historical `gameID` logs back into matching library games
/// (by standardized root path or normalized title), and groups truly removed games by title.
public struct TroubleshooterGameGroup: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let matchedGameIDs: Set<UUID>
    public let runCount: Int
    public let hasRecentCrash: Bool
    public let isInLibrary: Bool

    public init(
        id: UUID,
        title: String,
        matchedGameIDs: Set<UUID>,
        runCount: Int,
        hasRecentCrash: Bool,
        isInLibrary: Bool
    ) {
        self.id = id
        self.title = title
        self.matchedGameIDs = matchedGameIDs
        self.runCount = runCount
        self.hasRecentCrash = hasRecentCrash
        self.isInLibrary = isInLibrary
    }

    private nonisolated static func normalizedTitle(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private nonisolated static func normalizedPath(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return URL(fileURLWithPath: trimmed).standardizedFileURL.path
    }

    public nonisolated static func build(
        games: [GameEntry],
        sessions: [StoredDiagnosticSession]
    ) -> [TroubleshooterGameGroup] {
        let groupedByID = Dictionary(grouping: sessions, by: { $0.manifest.gameID })
        var libraryBuckets: [(game: GameEntry, ids: Set<UUID>, runs: [StoredDiagnosticSession])] = games.map { game in
            (game: game, ids: [game.id], runs: groupedByID[game.id] ?? [])
        }
        let libraryIDs = Set(games.map(\.id))

        var removedByTitle: [String: (primaryID: UUID, title: String, ids: Set<UUID>, runs: [StoredDiagnosticSession])] = [:]

        // Deterministic traversal (newest session first for primaryID selection).
        let orphaned = groupedByID
            .filter { !libraryIDs.contains($0.key) }
            .sorted { lhs, rhs in
                let ld = lhs.value.map(\.manifest.startedAt).max() ?? .distantPast
                let rd = rhs.value.map(\.manifest.startedAt).max() ?? .distantPast
                return ld > rd
            }

        for (gid, runs) in orphaned {
            guard let newest = runs.max(by: { $0.manifest.startedAt < $1.manifest.startedAt }) else { continue }
            let runPath = normalizedPath(newest.manifest.gameRootPath)
            let runTitleKey = normalizedTitle(newest.manifest.gameTitle)

            // Prefer matching an active library game by standardized root path, then normalized title.
            if let matchIdx = libraryBuckets.firstIndex(where: { bucket in
                let libPath = normalizedPath(bucket.game.rootPath)
                return !runPath.isEmpty && !libPath.isEmpty && libPath == runPath
            }) ?? libraryBuckets.firstIndex(where: { bucket in
                let libDisplay = normalizedTitle(bucket.game.displayTitle)
                let libTitle = normalizedTitle(bucket.game.title)
                return !runTitleKey.isEmpty && (libDisplay == runTitleKey || libTitle == runTitleKey)
            }) {
                libraryBuckets[matchIdx].ids.insert(gid)
                libraryBuckets[matchIdx].runs.append(contentsOf: runs)
            } else {
                let bucketKey = runTitleKey.isEmpty ? gid.uuidString : runTitleKey
                if var existing = removedByTitle[bucketKey] {
                    existing.ids.insert(gid)
                    existing.runs.append(contentsOf: runs)
                    removedByTitle[bucketKey] = existing
                } else {
                    removedByTitle[bucketKey] = (
                        primaryID: gid,
                        title: newest.manifest.gameTitle,
                        ids: [gid],
                        runs: runs
                    )
                }
            }
        }

        var result: [TroubleshooterGameGroup] = libraryBuckets.map { bucket in
            let sortedRuns = bucket.runs.sorted { $0.manifest.startedAt > $1.manifest.startedAt }
            return TroubleshooterGameGroup(
                id: bucket.game.id,
                title: bucket.game.displayTitle,
                matchedGameIDs: bucket.ids,
                runCount: sortedRuns.count,
                hasRecentCrash: sortedRuns.first?.outcome.isAbnormal ?? false,
                isInLibrary: true
            )
        }

        let removedGroups = removedByTitle.values.map { entry -> (group: TroubleshooterGameGroup, newestDate: Date) in
            let sortedRuns = entry.runs.sorted { $0.manifest.startedAt > $1.manifest.startedAt }
            let group = TroubleshooterGameGroup(
                id: entry.primaryID,
                title: entry.title,
                matchedGameIDs: entry.ids,
                runCount: sortedRuns.count,
                hasRecentCrash: sortedRuns.first?.outcome.isAbnormal ?? false,
                isInLibrary: false
            )
            return (group, sortedRuns.first?.manifest.startedAt ?? .distantPast)
        }
        .sorted { $0.newestDate > $1.newestDate }
        .map(\.group)

        result.append(contentsOf: removedGroups)
        return result
    }
}
