import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 8 UX Overhaul, Appearance & Parallax Tests")
struct Phase8UXTests {
    @Test("AppAppearanceMode and ButtonHoverStyle defaults and localization")
    func testAppearanceAndHoverDefaults() {
        #expect(AppAppearanceMode.system.colorScheme == nil)
        #expect(AppAppearanceMode.system.nsAppearance == nil)
        #expect(AppAppearanceMode.light.colorScheme == .light)
        #expect(AppAppearanceMode.dark.colorScheme == .dark)

        #expect(AppAppearanceMode.system.localizedTitle(.zhHans) == "跟随系统")
        #expect(AppAppearanceMode.light.localizedTitle(.en) == "Light")
        #expect(ButtonHoverStyle.appleTVParallax.localizedTitle(.zhHans) == "Apple TV 3D 视差")
        #expect(ButtonHoverStyle.glassHighlight.localizedTitle(.en) == "Liquid Glass Highlight")
        #expect(!ButtonHoverStyle.none.localizedDescription(.zhHans).isEmpty)
    }

    @MainActor
    @Test("AppSettings persists appearance & hover style and migrates legacy v0.7.0 payloads")
    func testAppSettingsAppearancePersistenceAndLegacyDecode() throws {
        let suiteName = "io.github.hakuplay.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Default values
        let initial = AppSettings(defaults: defaults)
        #expect(initial.appAppearanceMode == .system)
        #expect(initial.buttonHoverStyle == .appleTVParallax)

        initial.appAppearanceMode = .light
        initial.buttonHoverStyle = .glassHighlight

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.appAppearanceMode == .light)
        #expect(reloaded.buttonHoverStyle == .glassHighlight)

        // Legacy v0.7.0 backup JSON without appAppearanceMode / buttonHoverStyle decodes cleanly
        let legacyJSON = """
        {
          "schemaVersion": 1,
          "appEdition": "Apple Silicon · macOS 27",
          "appVersion": "0.7.0",
          "exportedAt": "2026-12-14T00:00:00Z",
          "settings": {
            "appLanguage": "zh-Hans",
            "hasCompletedOnboarding": true,
            "keepResidentInMenuBar": true,
            "confirmQuitWithRunningGames": true,
            "defaultGameSpeed": 1.5,
            "defaultGameVolume": 0.8,
            "defaultStartMuted": false,
            "autoSnapshotBeforeTrainer": true,
            "enableHDUpscaling": true,
            "upscaleStyle": "auto",
            "upscaleWindowPreset": "large1_5x",
            "autoCheckAppUpdates": true,
            "autoDownloadAppUpdates": true,
            "popoverWidgets": ["localOCR", "openLibrary"],
            "popoverWidgetSpans": {},
            "popoverCustomWidth": 384,
            "popoverCustomHeight": 520,
            "catalogSources": []
          }
        }
        """
        var trans = TranslationSettings()
        _ = try reloaded.importBackupData(Data(legacyJSON.utf8), translationSettings: &trans)
        #expect(reloaded.appLanguage == .zhHans)
        #expect(reloaded.appAppearanceMode == .light)
        #expect(reloaded.buttonHoverStyle == .glassHighlight)
    }

    @MainActor
    @Test("SettingsBackupCodec round-trips appearance mode and hover style")
    func testBackupCodecAppearanceRoundTrip() throws {
        let suiteA = "io.github.hakuplay.backup.a.\(UUID().uuidString)"
        let suiteB = "io.github.hakuplay.backup.b.\(UUID().uuidString)"
        let defA = UserDefaults(suiteName: suiteA)!
        let defB = UserDefaults(suiteName: suiteB)!
        defer {
            defA.removePersistentDomain(forName: suiteA)
            defB.removePersistentDomain(forName: suiteB)
        }

        let src = AppSettings(defaults: defA)
        src.appAppearanceMode = .dark
        src.buttonHoverStyle = .none

        let data = try src.exportBackupData(edition: "Apple Silicon", appVersion: "0.8.0", translationSettings: nil)
        let dst = AppSettings(defaults: defB)
        var trans = TranslationSettings()
        _ = try dst.importBackupData(data, translationSettings: &trans)

        #expect(dst.appAppearanceMode == .dark)
        #expect(dst.buttonHoverStyle == .none)
    }
}
