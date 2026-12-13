import Foundation

public enum AppUpdateStatus: Sendable, Hashable {
    case idle
    case checking
    case upToDate(current: String)
    case updateAvailable(current: String, latest: String, releaseURL: URL)
    case failed(String)
}

@MainActor
@Observable
public final class AppUpdateChecker {
    public private(set) var status: AppUpdateStatus = .idle
    public private(set) var lastCheckedAt: Date?

    public let currentVersion: String
    public let repositorySlug: String

    public init(
        currentVersion: String = AppUpdateChecker.bundleVersion(),
        repositorySlug: String = AppUpdateChecker.bundleRepositorySlug()
    ) {
        self.currentVersion = currentVersion
        self.repositorySlug = repositorySlug
    }

    public static func bundleVersion() -> String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "0.5.1"
    }

    public static func bundleRepositorySlug() -> String {
        (Bundle.main.infoDictionary?["HakuPlayGitHubRepo"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "wenkaijie27-rgb/HakuPlay"
    }

    public static func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        RuntimeVersionComparator.isNewer(latest: candidate, than: current)
    }

    public func checkForAppUpdate() async {
        status = .checking
        let slug = repositorySlug
        let current = currentVersion
        do {
            let releasesURLString = "https://github.com/\(slug)/releases"
            let html = try await RuntimeInstallCatalog.fetchText(releasesURLString)
            let tags = RuntimeInstallCatalog.regexCaptureGroups(
                in: html,
                pattern: #"href="/[^"]+/releases/tag/([^"/?#]+)""#
            )
            guard let latestTag = tags.first(where: { !$0.isEmpty }) else {
                status = .upToDate(current: current)
                lastCheckedAt = Date()
                return
            }

            let normalizedLatest = latestTag.hasPrefix("v") ? String(latestTag.dropFirst()) : latestTag
            if Self.isNewerVersion(normalizedLatest, than: current),
               let tagURL = URL(string: "https://github.com/\(slug)/releases/tag/\(latestTag)") {
                status = .updateAvailable(current: current, latest: normalizedLatest, releaseURL: tagURL)
            } else {
                status = .upToDate(current: current)
            }
            lastCheckedAt = Date()
        } catch {
            status = .failed(error.localizedDescription)
        }
    }
}
