import Foundation

public enum RuntimeUpdateStatus: Sendable, Hashable {
    case unknown
    case checking
    case upToDate(latest: String)
    case updateAvailable(installed: String, latest: String)
    case notInstalled(latest: String)
    case failed(String)
}

public enum RuntimeVersionComparator {
    /// Compares two version/release strings (semver `v0.121.0`, `8.6.2`, `nightly-2026-12-12`, `dev-a8f9d9e`).
    public static func isNewer(latest: String, than installed: String) -> Bool {
        let normLatest = normalize(latest)
        let normInstalled = normalize(installed)
        guard !normLatest.isEmpty, !normInstalled.isEmpty else { return false }
        if normLatest == normInstalled { return false }

        // If both have numeric dot/dash sequences (e.g. `0.121.0` vs `0.120.0` or `2026.12.12` vs `2026.12.11`)
        if let lNums = extractNumericTuple(normLatest),
           let iNums = extractNumericTuple(normInstalled),
           !lNums.isEmpty, !iNums.isEmpty {
            let count = max(lNums.count, iNums.count)
            for idx in 0..<count {
                let a = idx < lNums.count ? lNums[idx] : 0
                let b = idx < iNums.count ? iNums[idx] : 0
                if a != b { return a > b }
            }
            // Same base numbers (e.g., `0.7.7` vs `0.7.7beta` or identical)
            return false
        }

        // For rolling tags such as `dev-<hash>` or `latest` where dates/commits differ
        if normInstalled == "installed" || normInstalled == "unknown" {
            return true
        }
        return normLatest != normInstalled
    }

    private static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if s.hasPrefix("v") && s.dropFirst().first?.isNumber == true {
            s.removeFirst()
        }
        return s
    }

    private static let digitsRegex = try? NSRegularExpression(pattern: #"\d+"#)

    private static func extractNumericTuple(_ s: String) -> [Int]? {
        guard let regex = digitsRegex else { return nil }
        let matches = regex.matches(in: s, range: NSRange(s.startIndex..., in: s))
        // Ignore pure hex commit strings like `dev-a8f9d9e` (where digits are mixed inside hex letters)
        if s.hasPrefix("dev-") {
            return nil
        }
        let nums = matches.compactMap { match -> Int? in
            guard let r = Range(match.range, in: s) else { return nil }
            return Int(s[r])
        }
        return nums.isEmpty ? nil : nums
    }
}

@MainActor
@Observable
public final class RuntimeUpdateChecker {
    public private(set) var statuses: [RuntimeBackend: RuntimeUpdateStatus] = [:]
    public private(set) var isChecking: Bool = false
    public private(set) var lastCheckedAt: Date?

    private let hardware: HardwareProfile

    public init(hardware: HardwareProfile = .current()) {
        self.hardware = hardware
    }

    public func status(for backend: RuntimeBackend) -> RuntimeUpdateStatus {
        statuses[backend] ?? .unknown
    }

    nonisolated public static func localizedFailureSummary(for rawMessage: String, lang: AppLanguage) -> String {
        let trimmed = rawMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        if lower.contains("403") {
            return L10n.t("源站限流 (HTTP 403)", "Rate limited (HTTP 403)", lang)
        }
        if lower.contains("429") {
            return L10n.t("源站限流 (HTTP 429)", "Rate limited (HTTP 429)", lang)
        }
        if lower.contains("rate limit") {
            return L10n.t("源站限流", "Rate limited", lang)
        }
        if lower.contains("404") {
            return L10n.t("发布页未找到 (HTTP 404)", "Not found (HTTP 404)", lang)
        }
        if let http5xx = extractHTTP5xxCode(from: lower) {
            return L10n.t("源站异常 (HTTP \(http5xx))", "Upstream error (HTTP \(http5xx))", lang)
        }
        if lower.contains("timed out") || lower.contains("timeout") {
            return L10n.t("请求超时", "Request timed out", lang)
        }
        if lower.contains("offline")
            || lower.contains("not connected")
            || lower.contains("cannot connect")
            || lower.contains("hostname")
            || lower.contains("network")
            || lower.contains("connection lost") {
            return L10n.t("网络连接失败", "Network error", lang)
        }
        if lower.contains("compatible macos release asset") || lower.contains("nomatchingmacosasset") {
            return L10n.t("暂无匹配 macOS 构建", "No macOS build found", lang)
        }
        if trimmed.count > 36 {
            return String(trimmed.prefix(36)) + "…"
        }
        return trimmed.isEmpty ? L10n.t("未知错误", "Unknown error", lang) : trimmed
    }

    nonisolated private static let httpStatusRegex = try? NSRegularExpression(pattern: #"\b(5\d{2})\b"#)

    nonisolated private static func extractHTTP5xxCode(from lower: String) -> String? {
        guard let regex = httpStatusRegex,
              let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
              let range = Range(match.range(at: 1), in: lower) else {
            return nil
        }
        return String(lower[range])
    }

    public var availableUpdateCount: Int {
        statuses.values.filter {
            if case .updateAvailable = $0 { return true }
            return false
        }.count
    }

    public func checkAll(resolvedRuntimes: [ResolvedRuntime]) async {
        guard !isChecking else { return }
        isChecking = true
        defer {
            isChecking = false
            lastCheckedAt = Date()
        }

        let preferARM64 = hardware.isAppleSilicon
        let targets = resolvedRuntimes.filter { RuntimeInstallCatalog.canAutoInstall($0.descriptor.id) }

        for target in targets {
            statuses[target.descriptor.id] = .checking
        }

        let results = await withTaskGroup(of: (RuntimeBackend, RuntimeUpdateStatus).self) { group in
            for target in targets {
                group.addTask {
                    await Self.evaluateTarget(target, preferARM64: preferARM64)
                }
            }

            var collected: [(RuntimeBackend, RuntimeUpdateStatus)] = []
            for await item in group {
                collected.append(item)
            }
            return collected
        }

        for (backend, status) in results {
            statuses[backend] = status
        }
    }

    public func checkSingle(resolvedRuntime target: ResolvedRuntime) async {
        let backend = target.descriptor.id
        guard RuntimeInstallCatalog.canAutoInstall(backend) else { return }
        statuses[backend] = .checking
        let (_, result) = await Self.evaluateTarget(target, preferARM64: hardware.isAppleSilicon)
        statuses[backend] = result
        lastCheckedAt = Date()
    }

    private static func evaluateTarget(_ target: ResolvedRuntime, preferARM64: Bool) async -> (RuntimeBackend, RuntimeUpdateStatus) {
        let backend = target.descriptor.id
        do {
            let release = try await RuntimeInstallCatalog.resolveLatestRelease(for: backend, preferARM64: preferARM64)
            if !target.isAvailable {
                return (backend, .notInstalled(latest: release.version))
            }
            if target.isManagedByHakuPlay, let installedVersion = target.installedVersion {
                if RuntimeVersionComparator.isNewer(latest: release.version, than: installedVersion) {
                    return (backend, .updateAvailable(installed: installedVersion, latest: release.version))
                }
                return (backend, .upToDate(latest: release.version))
            }
            return (backend, .upToDate(latest: release.version))
        } catch {
            return (backend, .failed(error.localizedDescription))
        }
    }
}
