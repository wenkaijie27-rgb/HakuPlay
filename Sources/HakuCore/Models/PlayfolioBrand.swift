import Foundation

/// Display identity only. Preference domains, library roots and save namespaces
/// intentionally retain their original identifiers for in-place upgrades.
public enum PlayfolioBrand {
    public static let name = AppUpdateManager.detectCurrentEdition() == .lite ? "Playfolio Lite" : "Playfolio"

    public static var buildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "dev"
    }

    public static var gitCommit: String {
        (Bundle.main.infoDictionary?["PlayfolioGitCommit"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown"
    }

    public static var gitRepoURL: String {
        (Bundle.main.infoDictionary?["PlayfolioGitRepoURL"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "https://github.com/wenkaijie27-rgb/HakuPlay"
    }
}

extension GameEntry {
    /// Rebrand the bundled demo in the UI without changing stored names or save keys.
    public var displayTitle: String {
        if title == "星屑の冒険者 (HakuPlay Demo)" && rootURL.lastPathComponent == "HakuPlay-Demo-RPG" {
            return "星屑の冒険者 (Playfolio Demo)"
        }
        return title
    }
}
