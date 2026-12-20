import Foundation

/// Display identity only. Preference domains, library roots and save namespaces
/// intentionally retain their original identifiers for in-place upgrades.
public enum PlayfolioBrand {
    public static let name = AppUpdateManager.detectCurrentEdition() == .lite ? "Playfolio Lite" : "Playfolio"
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
