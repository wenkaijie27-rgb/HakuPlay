import AppKit
import Foundation
import Observation

public enum AppEdition: String, Codable, Sendable {
    case full
    case lite

    public func displayName(_ lang: AppLanguage) -> String {
        switch self {
        case .full: L10n.t("Playfolio (Apple Silicon)", "Playfolio (Apple Silicon)", lang)
        case .lite: L10n.t("Playfolio Lite (Intel)", "Playfolio Lite (Intel)", lang)
        }
    }
}

public struct SemanticVersion: Comparable, Equatable, Hashable, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: String

    public init?(parsing raw: String) {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreParts = parts[0].split(separator: ".").map(String.init)
        guard !coreParts.isEmpty, coreParts.count <= 4 else { return nil }
        guard let maj = Int(coreParts[0]) else { return nil }
        let min = coreParts.count >= 2 ? Int(coreParts[1]) : 0
        let pat = coreParts.count >= 3 ? Int(coreParts[2]) : 0
        guard let min, let pat, maj >= 0, min >= 0, pat >= 0 else { return nil }
        self.major = maj
        self.minor = min
        self.patch = pat
        self.prerelease = parts.count > 1 ? String(parts[1]) : ""
    }

    public init(major: Int, minor: Int, patch: Int, prerelease: String = "") {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease
    }

    public var formatted: String {
        prerelease.isEmpty ? "\(major).\(minor).\(patch)" : "\(major).\(minor).\(patch)-\(prerelease)"
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        if lhs.prerelease.isEmpty && !rhs.prerelease.isEmpty { return false }
        if !lhs.prerelease.isEmpty && rhs.prerelease.isEmpty { return true }
        return lhs.prerelease.localizedStandardCompare(rhs.prerelease) == .orderedAscending
    }
}

public struct GitHubReleaseAssetPayload: Decodable, Sendable, Equatable {
    public let name: String
    public let size: Int64
    public let browser_download_url: String

    public init(name: String, size: Int64, browser_download_url: String) {
        self.name = name
        self.size = size
        self.browser_download_url = browser_download_url
    }
}

public struct GitHubLatestReleasePayload: Decodable, Sendable {
    public let tag_name: String
    public let name: String?
    public let body: String?
    public let html_url: String
    public let published_at: String?
    public let prerelease: Bool?
    public let assets: [GitHubReleaseAssetPayload]

    public init(
        tag_name: String,
        name: String? = nil,
        body: String? = nil,
        html_url: String,
        published_at: String? = nil,
        prerelease: Bool? = nil,
        assets: [GitHubReleaseAssetPayload]
    ) {
        self.tag_name = tag_name
        self.name = name
        self.body = body
        self.html_url = html_url
        self.published_at = published_at
        self.prerelease = prerelease
        self.assets = assets
    }
}

public struct AppReleaseInfo: Equatable, Sendable {
    public let tagName: String
    public let version: SemanticVersion
    public let releaseNotes: String
    public let publishedAt: String
    public let htmlURL: URL
    public let assetName: String?
    public let assetDownloadURL: URL?
    public let assetSizeBytes: Int64

    public var formattedSize: String {
        guard assetSizeBytes > 0 else { return "" }
        let mb = Double(assetSizeBytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }
}

public enum AppUpdateState: Equatable, Sendable {
    case idle
    case checking
    case upToDate(currentVersion: String)
    case available(AppReleaseInfo)
    case downloading(AppReleaseInfo, progress: Double)
    case preparingSignature(AppReleaseInfo)
    case readyToRestart(AppReleaseInfo, stagedAppPath: String)
    case failed(String)

    public var isBusy: Bool {
        switch self {
        case .checking, .downloading, .preparingSignature:
            return true
        case .idle, .upToDate, .available, .readyToRestart, .failed:
            return false
        }
    }

    public var hasActionableUpdate: Bool {
        switch self {
        case .available, .downloading, .preparingSignature, .readyToRestart:
            return true
        default:
            return false
        }
    }
}

@MainActor
@Observable
public final class AppUpdateManager {
    public let edition: AppEdition
    public let repositorySlug: String
    public private(set) var state: AppUpdateState = .idle
    public private(set) var lastCheckedDate: Date?
    public private(set) var currentVersion: SemanticVersion

    private var activeTask: Task<Void, Never>?
    private var stagingRootDir: URL?

    public init(
        edition: AppEdition = AppUpdateManager.detectCurrentEdition(),
        currentVersionString: String = AppUpdateManager.bundleVersion(),
        repositorySlug: String = AppUpdateManager.bundleRepositorySlug()
    ) {
        self.edition = edition
        self.repositorySlug = repositorySlug
        self.currentVersion = SemanticVersion(parsing: currentVersionString) ?? SemanticVersion(major: 0, minor: 7, patch: 0)
    }

    public nonisolated static func detectCurrentEdition() -> AppEdition {
        #if arch(x86_64)
        return .lite
        #else
        if let bundleID = Bundle.main.bundleIdentifier?.lowercased(), bundleID.contains("lite") {
            return .lite
        }
        return .full
        #endif
    }

    public nonisolated static func bundleVersion() -> String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "0.9.5"
    }

    public nonisolated static func bundleRepositorySlug() -> String {
        (Bundle.main.infoDictionary?["HakuPlayGitHubRepo"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "wenkaijie27-rgb/HakuPlay"
    }

    public var currentVersionBadge: String {
        "v\(currentVersion.formatted)"
    }

    public var canSelfReplaceCurrentBundle: Bool {
        let bundlePath = Bundle.main.bundlePath
        return bundlePath.hasSuffix(".app")
            && !bundlePath.contains("/AppTranslocation/")
            && !bundlePath.hasPrefix("/Volumes/")
    }

    public func checkIfDue(settings: AppSettings) {
        guard settings.autoCheckAppUpdates else { return }
        let now = Date().timeIntervalSince1970
        let interval: TimeInterval = 12 * 3600
        if now - settings.lastAppUpdateCheckTime < interval {
            return
        }
        checkForUpdates(settings: settings, userInitiated: false)
    }

    public func checkForUpdates(settings: AppSettings, userInitiated: Bool) {
        if case .downloading = state { return }
        if case .preparingSignature = state { return }
        if case .readyToRestart = state, !userInitiated { return }

        activeTask?.cancel()
        state = .checking
        let edition = self.edition
        let current = self.currentVersion
        let slug = self.repositorySlug
        let lang = settings.appLanguage

        activeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let release = try await Self.fetchLatestRelease(edition: edition, repositorySlug: slug)
                try Task.checkCancellation()
                settings.lastAppUpdateCheckTime = Date().timeIntervalSince1970
                self.lastCheckedDate = Date()

                if release.version > current {
                    if !userInitiated && settings.skippedAppUpdateVersion == release.tagName {
                        self.state = .upToDate(currentVersion: current.formatted)
                        return
                    }
                    self.state = .available(release)
                    if settings.autoDownloadAppUpdates,
                       release.assetDownloadURL != nil,
                       self.canSelfReplaceCurrentBundle {
                        self.downloadAndPrepareUpdate(release: release, settings: settings)
                    }
                } else {
                    self.state = .upToDate(currentVersion: current.formatted)
                }
            } catch is CancellationError {
                return
            } catch {
                if userInitiated {
                    self.state = .failed(Self.friendlyErrorMessage(for: error, language: lang))
                } else {
                    self.state = .idle
                }
            }
        }
    }

    public func downloadAndPrepareUpdate(release: AppReleaseInfo, settings: AppSettings) {
        let lang = settings.appLanguage
        guard let downloadURL = release.assetDownloadURL else {
            state = .failed(L10n.t("最新 Release 中未找到适配当前架构的 .zip 升级包。", "No compatible .zip asset found in the latest release.", lang))
            return
        }
        if !canSelfReplaceCurrentBundle {
            NSWorkspace.shared.open(release.htmlURL)
            state = .failed(L10n.t(
                "当前运行在 SwiftPM 开发模式或只读磁盘映像中，已为您打开 GitHub Releases 下载页；移入「应用程序 (/Applications)」后即可启用原地无缝自动更新。",
                "Running from SwiftPM, DMG, or AppTranslocation. Opened GitHub Releases page instead; move \(PlayfolioBrand.name) to /Applications for seamless auto-updates.",
                lang
            ))
            return
        }

        activeTask?.cancel()
        state = .downloading(release, progress: 0.02)
        let expectedBundleID = Bundle.main.bundleIdentifier
            ?? (edition == .lite ? "io.github.hakuplay.HakuPlayLite" : "io.github.hakuplay.HakuPlay")

        activeTask = Task { [weak self] in
            guard let self else { return }
            let fm = FileManager.default
            let stageDir = fm.temporaryDirectory.appendingPathComponent("hakuplay_update_\(UUID().uuidString)", isDirectory: true)
            self.stagingRootDir = stageDir

            do {
                try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
                let zipURL = stageDir.appendingPathComponent(release.assetName ?? "PlayfolioUpdate.zip")
                let extractDir = stageDir.appendingPathComponent("extracted", isDirectory: true)
                try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)

                try await Self.downloadArchive(from: downloadURL, to: zipURL) { [weak self] fraction in
                    Task { @MainActor in
                        guard let self else { return }
                        if case .downloading = self.state {
                            self.state = .downloading(release, progress: fraction)
                        }
                    }
                }
                try Task.checkCancellation()

                self.state = .preparingSignature(release)

                let unzipRes = try await Self.runTool(
                    executable: "/usr/bin/ditto",
                    arguments: ["-x", "-k", zipURL.path, extractDir.path]
                )
                guard unzipRes.code == 0 else {
                    throw NSError(domain: "HakuPlayUpdate", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: L10n.t("解压升级包失败：\(unzipRes.output)", "Failed to unpack update archive: \(unzipRes.output)", lang),
                    ])
                }

                guard let stagedAppURL = Self.locateAppBundle(in: extractDir) else {
                    throw NSError(domain: "HakuPlayUpdate", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: L10n.t("升级包内未找到 .app 应用包。", "No .app bundle found inside the update archive.", lang),
                    ])
                }

                let newBundleID = Bundle(url: stagedAppURL)?.bundleIdentifier ?? ""
                if newBundleID != expectedBundleID {
                    throw NSError(domain: "HakuPlayUpdate", code: 4, userInfo: [
                        NSLocalizedDescriptionKey: "Bundle ID mismatch (\(newBundleID) != \(expectedBundleID)). Update aborted for safety.",
                    ])
                }

                // Clear Gatekeeper quarantine so user never sees "unidentified developer" prompts
                _ = try? await Self.runTool(executable: "/usr/bin/xattr", arguments: ["-cr", stagedAppURL.path])

                // Re-sign staged app with user's persistent keychain identity so TCC Screen Recording & Accessibility stay granted
                let keychainPath = fm.homeDirectoryForCurrentUser
                    .appendingPathComponent("Library/Keychains/login.keychain-db")
                    .path
                let ensureScript = LocalSigningManager.makeEnsureSigningIdentityScript(keychainPath: keychainPath)
                let ensureRes = try await Self.runTool(executable: "/bin/bash", arguments: ["-c", ensureScript])
                guard ensureRes.code == 0,
                      let identityHash = LocalSigningManager.extractIdentityHash(from: ensureRes.output) else {
                    throw NSError(domain: "HakuPlayUpdate", code: 5, userInfo: [
                        NSLocalizedDescriptionKey: L10n.t(
                            "无法获取本机持久签名证书，为避免更新后重置系统权限已中止安装。请确认登录钥匙串已解锁。",
                            "Could not access persistent local signing identity. Aborted update to avoid resetting macOS permissions; verify your login keychain is unlocked.",
                            lang
                        ),
                    ])
                }
                let signScript = LocalSigningManager.makeSignAppBundleScript(
                    appBundlePath: stagedAppURL.path,
                    identityHash: identityHash,
                    keychainPath: keychainPath
                )
                let signRes = try await Self.runTool(executable: "/bin/bash", arguments: ["-c", signScript])
                if signRes.code != 0 {
                    throw NSError(domain: "HakuPlayUpdate", code: 5, userInfo: [
                        NSLocalizedDescriptionKey: L10n.t("新版应用持久签名失败：\(signRes.output)", "Failed to re-sign staged update with persistent certificate: \(signRes.output)", lang),
                    ])
                }

                self.state = .readyToRestart(release, stagedAppPath: stagedAppURL.path)
            } catch is CancellationError {
                try? fm.removeItem(at: stageDir)
                self.state = .available(release)
            } catch {
                try? fm.removeItem(at: stageDir)
                self.state = .failed(error.localizedDescription)
            }
        }
    }

    public func installAndRelaunch(language: AppLanguage) {
        guard case .readyToRestart(let release, let stagedAppPath) = state else { return }
        guard canSelfReplaceCurrentBundle else {
            state = .failed(L10n.t("当前运行环境不支持原地覆盖更新。", "In-place update replacement is unavailable here.", language))
            return
        }

        let targetAppPath = Bundle.main.bundlePath
        let targetParent = (targetAppPath as NSString).deletingLastPathComponent
        let fm = FileManager.default
        let pid = ProcessInfo.processInfo.processIdentifier
        let stageDir = URL(fileURLWithPath: stagedAppPath).deletingLastPathComponent().deletingLastPathComponent().path
        let helperScriptURL = fm.temporaryDirectory.appendingPathComponent("hakuplay_apply_update_\(UUID().uuidString).sh")
        let needsAdmin = !fm.isWritableFile(atPath: targetParent) || !fm.isWritableFile(atPath: targetAppPath)

        let script = Self.makeAtomicSwapAndRelaunchScript(
            oldPID: pid,
            stagedAppPath: stagedAppPath,
            targetAppPath: targetAppPath,
            stagingDirPath: stageDir,
            needsAdmin: needsAdmin
        )

        do {
            try script.write(to: helperScriptURL, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helperScriptURL.path)

            if needsAdmin {
                let prepScript = Self.makeImmediateAdminSwapPreparation(
                    stagedAppPath: stagedAppPath,
                    targetAppPath: targetAppPath
                )
                let escaped = prepScript
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"")
                let appleScript = "do shell script \"\(escaped)\" with administrator privileges"
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                proc.arguments = ["-e", appleScript]
                try proc.run()
                proc.waitUntilExit()
                guard proc.terminationStatus == 0 else {
                    state = .failed(L10n.t(
                        "未获管理员权限，无法替换受保护目录中的 \(release.assetName ?? PlayfolioBrand.name)。",
                        "Administrator authorization is required to replace \(release.assetName ?? PlayfolioBrand.name).",
                        language
                    ))
                    return
                }
            }

            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/bash")
            launcher.arguments = [helperScriptURL.path]
            launcher.standardOutput = FileHandle.nullDevice
            launcher.standardError = FileHandle.nullDevice
            try launcher.run()

            NSApp.terminate(nil)
        } catch {
            state = .failed(L10n.t(
                "启动更新替换器失败：\(error.localizedDescription)",
                "Failed to start update installer: \(error.localizedDescription)",
                language
            ))
        }
    }

    public func skipVersion(_ tagName: String, settings: AppSettings) {
        settings.skippedAppUpdateVersion = tagName
        state = .upToDate(currentVersion: currentVersion.formatted)
    }

    public func cancelUpdate() {
        activeTask?.cancel()
        activeTask = nil
        if let dir = stagingRootDir {
            try? FileManager.default.removeItem(at: dir)
            stagingRootDir = nil
        }
        state = .idle
    }

    // MARK: - Pure Testable Helpers

    public nonisolated static func friendlyErrorMessage(for error: Error, language: AppLanguage) -> String {
        let ns = error as NSError
        if (ns.domain == "HakuPlayUpdate" && (ns.code == 403 || ns.code == 429))
            || ns.localizedDescription.contains("HTTP 403")
            || ns.localizedDescription.contains("HTTP 429") {
            return L10n.t(
                "GitHub API 请求受限（限流），请稍后重试或点击右侧 GitHub ↗ 手动查看。",
                "GitHub API rate limit reached. Try again later or open GitHub ↗ manually.",
                language
            )
        }
        if ns.domain == "HakuPlayUpdate" && ns.code == 404 {
            return L10n.t(
                "暂未找到已发布的 GitHub Release，请点击右侧 GitHub ↗ 查看。",
                "No published GitHub Release found yet. Click GitHub ↗ to view manually.",
                language
            )
        }
        if let urlErr = error as? URLError {
            switch urlErr.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost:
                return L10n.t(
                    "网络连接超时或不可达，请检查网络后重试。",
                    "Network timeout or unreachable. Check your connection and retry.",
                    language
                )
            default:
                break
            }
        }
        return error.localizedDescription
    }

    public nonisolated static func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        guard let c = SemanticVersion(parsing: candidate), let cur = SemanticVersion(parsing: current) else {
            return RuntimeVersionComparator.isNewer(latest: candidate, than: current)
        }
        return c > cur
    }

    public nonisolated static func selectAsset(
        from assets: [GitHubReleaseAssetPayload],
        edition: AppEdition
    ) -> GitHubReleaseAssetPayload? {
        let zipAssets = assets.filter { $0.name.lowercased().hasSuffix(".zip") }
        switch edition {
        case .full:
            if let preferred = zipAssets.first(where: {
                let low = $0.name.lowercased()
                return !low.contains("lite") && (low.contains("arm64") || low.contains("applesilicon") || low.contains("macos27"))
            }) {
                return preferred
            }
            return zipAssets.first { !$0.name.lowercased().contains("lite") && !$0.name.lowercased().contains("x86_64") }
        case .lite:
            return zipAssets.first {
                let low = $0.name.lowercased()
                return low.contains("lite") || low.contains("x86_64") || low.contains("intel")
            }
        }
    }

    public nonisolated static func parseLatestRelease(
        data: Data,
        edition: AppEdition,
        repositorySlug: String = "wenkaijie27-rgb/HakuPlay"
    ) throws -> AppReleaseInfo {
        let payload = try JSONDecoder().decode(GitHubLatestReleasePayload.self, from: data)
        guard let version = SemanticVersion(parsing: payload.tag_name) else {
            throw NSError(domain: "HakuPlayUpdate", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Invalid release version tag: \(payload.tag_name)",
            ])
        }
        let asset = selectAsset(from: payload.assets, edition: edition)
        let fallbackWeb = URL(string: "https://github.com/\(repositorySlug)/releases")!
        let htmlURL = URL(string: payload.html_url) ?? fallbackWeb
        let dlURL = asset.flatMap { URL(string: $0.browser_download_url) }
        return AppReleaseInfo(
            tagName: payload.tag_name,
            version: version,
            releaseNotes: (payload.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            publishedAt: payload.published_at ?? "",
            htmlURL: htmlURL,
            assetName: asset?.name,
            assetDownloadURL: dlURL,
            assetSizeBytes: asset?.size ?? 0
        )
    }

    public nonisolated static func parseTagFromRedirectURL(_ url: URL) -> String? {
        let components = url.pathComponents
        guard let tagIdx = components.firstIndex(of: "tag"),
              tagIdx + 1 < components.count else {
            return nil
        }
        let candidate = components[tagIdx + 1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty, SemanticVersion(parsing: candidate) != nil else {
            return nil
        }
        return candidate
    }

    public nonisolated static func synthesizeFallbackRelease(
        tagName: String,
        edition: AppEdition,
        repositorySlug: String
    ) -> AppReleaseInfo? {
        guard let version = SemanticVersion(parsing: tagName) else { return nil }
        let ver = version.formatted
        let assetName = edition == .lite
            ? "Playfolio-Lite-\(ver)-x86_64-macOS26.zip"
            : "Playfolio-\(ver)-arm64-macOS27.zip"
        let htmlURL = URL(string: "https://github.com/\(repositorySlug)/releases/tag/\(tagName)")
            ?? URL(string: "https://github.com/\(repositorySlug)/releases")!
        let dlURL = URL(string: "https://github.com/\(repositorySlug)/releases/download/\(tagName)/\(assetName)")
        return AppReleaseInfo(
            tagName: tagName,
            version: version,
            releaseNotes: "",
            publishedAt: "",
            htmlURL: htmlURL,
            assetName: assetName,
            assetDownloadURL: dlURL,
            assetSizeBytes: 0
        )
    }

    private nonisolated static func fetchLatestRelease(
        edition: AppEdition,
        repositorySlug: String
    ) async throws -> AppReleaseInfo {
        let apiURL = URL(string: "https://api.github.com/repos/\(repositorySlug)/releases/latest")!
        let etagKey = "HakuPlay.UpdateETag.\(repositorySlug).\(edition.rawValue)"
        let cacheDataKey = "HakuPlay.UpdateCache.\(repositorySlug).\(edition.rawValue)"

        var req = URLRequest(url: apiURL, timeoutInterval: 15)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("Playfolio-Updater", forHTTPHeaderField: "User-Agent")
        if let cachedETag = UserDefaults.standard.string(forKey: etagKey), !cachedETag.isEmpty {
            req.setValue(cachedETag, forHTTPHeaderField: "If-None-Match")
        }

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 304,
               let cachedData = UserDefaults.standard.data(forKey: cacheDataKey) {
                return try parseLatestRelease(data: cachedData, edition: edition, repositorySlug: repositorySlug)
            }
            if (200...299).contains(http.statusCode) {
                if let etag = http.value(forHTTPHeaderField: "ETag"), !etag.isEmpty {
                    UserDefaults.standard.set(etag, forKey: etagKey)
                    UserDefaults.standard.set(data, forKey: cacheDataKey)
                }
                return try parseLatestRelease(data: data, edition: edition, repositorySlug: repositorySlug)
            }
            if http.statusCode == 403 || http.statusCode == 429 {
                if let fallback = try? await fetchLatestReleaseViaWebRedirect(edition: edition, repositorySlug: repositorySlug) {
                    return fallback
                }
            }
            throw NSError(domain: "HakuPlayUpdate", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: "GitHub API HTTP \(http.statusCode)",
            ])
        }
        return try parseLatestRelease(data: data, edition: edition, repositorySlug: repositorySlug)
    }

    private nonisolated static func fetchLatestReleaseViaWebRedirect(
        edition: AppEdition,
        repositorySlug: String
    ) async throws -> AppReleaseInfo {
        let webURL = URL(string: "https://github.com/\(repositorySlug)/releases/latest")!
        for method in ["HEAD", "GET"] {
            var req = URLRequest(url: webURL, timeoutInterval: 15)
            req.httpMethod = method
            req.setValue("Playfolio-Updater", forHTTPHeaderField: "User-Agent")
            if let (_, response) = try? await URLSession.shared.data(for: req),
               let finalURL = response.url,
               let tagName = parseTagFromRedirectURL(finalURL),
               let info = synthesizeFallbackRelease(tagName: tagName, edition: edition, repositorySlug: repositorySlug) {
                return info
            }
        }
        throw NSError(domain: "HakuPlayUpdate", code: 403, userInfo: [
            NSLocalizedDescriptionKey: "GitHub API HTTP 403",
        ])
    }

    private nonisolated static func locateAppBundle(in root: URL) -> URL? {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else {
            return nil
        }
        if let direct = items.first(where: { $0.pathExtension.lowercased() == "app" }) {
            return direct
        }
        for item in items {
            if let sub = try? fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil),
               let nested = sub.first(where: { $0.pathExtension.lowercased() == "app" }) {
                return nested
            }
        }
        return nil
    }

    private nonisolated static func makeImmediateAdminSwapPreparation(
        stagedAppPath: String,
        targetAppPath: String
    ) -> String {
        let escStaged = stagedAppPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        let escTarget = targetAppPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        return """
        set -euo pipefail
        BACKUP='\(escTarget).hakuplay_old'
        rm -rf "$BACKUP"
        if [ -e '\(escTarget)' ]; then
          mv '\(escTarget)' "$BACKUP"
        fi
        if /usr/bin/ditto '\(escStaged)' '\(escTarget)'; then
          /usr/bin/xattr -cr '\(escTarget)' 2>/dev/null || true
          rm -rf "$BACKUP"
        else
          rm -rf '\(escTarget)'
          [ -e "$BACKUP" ] && mv "$BACKUP" '\(escTarget)'
          exit 1
        fi
        """
    }

    public nonisolated static func makeAtomicSwapAndRelaunchScript(
        oldPID: Int32,
        stagedAppPath: String,
        targetAppPath: String,
        stagingDirPath: String,
        needsAdmin: Bool
    ) -> String {
        let escStaged = stagedAppPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        let escTarget = targetAppPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        let escStageDir = stagingDirPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        let swapBlock: String
        if needsAdmin {
            swapBlock = "# Admin swap already completed prior to process termination"
        } else {
            swapBlock = """
            BACKUP='\(escTarget).hakuplay_old'
            rm -rf "$BACKUP"
            if [ -e '\(escTarget)' ]; then
              mv '\(escTarget)' "$BACKUP"
            fi
            if mv '\(escStaged)' '\(escTarget)' || /usr/bin/ditto '\(escStaged)' '\(escTarget)'; then
              /usr/bin/xattr -cr '\(escTarget)' 2>/dev/null || true
              rm -rf "$BACKUP"
            else
              rm -rf '\(escTarget)'
              [ -e "$BACKUP" ] && mv "$BACKUP" '\(escTarget)'
              open -n '\(escTarget)' || true
              exit 1
            fi
            """
        }

        return """
        #!/usr/bin/env bash
        set -u
        for _ in $(seq 1 100); do
          if ! kill -0 \(oldPID) 2>/dev/null; then
            break
          fi
          sleep 0.1
        done
        \(swapBlock)
        rm -rf '\(escStageDir)' "$0" 2>/dev/null || true
        open -n '\(escTarget)'
        """
    }

    private nonisolated static func downloadArchive(
        from remoteURL: URL,
        to destinationURL: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws {
        final class Delegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
            var continuation: CheckedContinuation<URL, Error>?
            let onFraction: @Sendable (Double) -> Void
            init(onFraction: @escaping @Sendable (Double) -> Void) {
                self.onFraction = onFraction
            }
            func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
                if totalBytesExpectedToWrite > 0 {
                    onFraction(min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))))
                }
            }
            func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
                let copyURL = FileManager.default.temporaryDirectory.appendingPathComponent("dl_haku_upd_\(UUID().uuidString).zip")
                do {
                    try FileManager.default.copyItem(at: location, to: copyURL)
                    continuation?.resume(returning: copyURL)
                    continuation = nil
                } catch {
                    continuation?.resume(throwing: error)
                    continuation = nil
                }
            }
            func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
                if let error {
                    continuation?.resume(throwing: error)
                    continuation = nil
                }
            }
        }

        let box = Delegate(onFraction: onProgress)
        let session = URLSession(configuration: .default, delegate: box, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        let tempLocation: URL = try await withCheckedThrowingContinuation { cont in
            box.continuation = cont
            let req = URLRequest(url: remoteURL, timeoutInterval: 60)
            session.downloadTask(with: req).resume()
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: destinationURL.path) {
            try fm.removeItem(at: destinationURL)
        }
        try fm.moveItem(at: tempLocation, to: destinationURL)
    }

    private nonisolated static func runTool(
        executable: String,
        arguments: [String]
    ) async throws -> (code: Int32, output: String) {
        try await Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: executable)
            proc.arguments = arguments
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = pipe
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let out = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return (proc.terminationStatus, out)
        }.value
    }
}
