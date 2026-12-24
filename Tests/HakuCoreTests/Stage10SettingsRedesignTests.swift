import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 15A Settings Redesign & Scoped Resets")
struct Stage10SettingsRedesignTests {
    @Test("SettingsSearchCatalog contains zero Safari marketing copy")
    func zeroSafariCopy() {
        for item in SettingsSearchCatalog.allItems {
            let fields = [
                item.categoryZh, item.categoryEn,
                item.titleZh, item.titleEn,
                item.subtitleZh, item.subtitleEn
            ]
            for field in fields {
                #expect(!field.localizedCaseInsensitiveContains("safari"),
                        "Unexpected Safari copy in \(item.id): \(field)")
            }
            #expect(!item.keywords.contains(where: { $0.localizedCaseInsensitiveContains("safari") }),
                    "Unexpected Safari keyword in \(item.id)")
        }
    }

    @Test("Every SettingsSearchItem targets one of the 8 redesigned Settings panes and has an anchor")
    func validSearchTargets() {
        let validSections: Set<String> = [
            "general",
            "updatesAndPermissions",
            "menuBarPopover",
            "gameplayDisplay",
            "translationOCR",
            "backupReset",
            "advancedRuntimes",
            "diagnosticsAI"
        ]
        for item in SettingsSearchCatalog.allItems {
            #expect(validSections.contains(item.targetSection),
                    "Invalid targetSection '\(item.targetSection)' for \(item.id)")
            #expect(!item.id.scrollAnchorID.isEmpty)
        }
    }

    @Test("Scoped resets only mutate their own pane's settings")
    @MainActor
    func scopedResetsAreIsolated() {
        let suiteName = "HakuPlay.Stage10Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults, persistenceDebounceSeconds: 0)
        settings.appLanguage = .en
        settings.appAppearanceMode = .dark
        settings.autoCheckAppUpdates = false
        settings.skippedAppUpdateVersion = "v9.9.9"
        settings.popoverCustomWidth = 500
        settings.pinnedMenuBarItems = [.fps]
        settings.defaultGameSpeed = 2.5
        settings.defaultStartMuted = true
        settings.runtimeDefaults.wineGraphicsBackend = .wined3d
        settings.runtimeDefaults.mkxpZFrameSkip = true

        settings.resetUpdatesToDefaults()
        #expect(settings.autoCheckAppUpdates == true)
        #expect(settings.skippedAppUpdateVersion == "")
        #expect(settings.appLanguage == .en)
        #expect(settings.appAppearanceMode == .dark)
        #expect(settings.popoverCustomWidth == 500)
        #expect(settings.defaultGameSpeed == 2.5)

        settings.resetMenuBarPopoverToDefaults()
        #expect(settings.popoverCustomWidth == 0)
        #expect(settings.pinnedMenuBarItems.isEmpty)
        #expect(settings.appLanguage == .en)
        #expect(settings.defaultGameSpeed == 2.5)

        settings.resetGameplayDisplayOnlyToDefaults()
        #expect(settings.defaultGameSpeed == 1.0)
        #expect(settings.defaultStartMuted == false)
        // Runtime defaults moved exclusively to Engine Defaults (advancedRuntimes)
        #expect(settings.runtimeDefaults.wineGraphicsBackend == .wined3d)
        #expect(settings.runtimeDefaults.mkxpZFrameSkip == true)
        #expect(settings.appLanguage == .en)
        #expect(settings.appAppearanceMode == .dark)

        settings.showAdvancedDeveloperTools = true
        settings.localSourceRepoPath = "/tmp/repo"
        settings.enableLocalMCPServer = true
        settings.diagnosticLogMaxSessionsPerGame = 50
        settings.diagnosticLogMaxAgeDays = 90
        settings.diagnosticLogMaxSizeMB = 20
        settings.resetDeveloperAndLogsToDefaults()
        #expect(settings.showAdvancedDeveloperTools == false)
        #expect(settings.localSourceRepoPath == "")
        #expect(settings.enableLocalMCPServer == false)
        #expect(settings.diagnosticLogMaxSessionsPerGame == 10)
        #expect(settings.diagnosticLogMaxAgeDays == 14)
        #expect(settings.diagnosticLogMaxSizeMB == 5)
        #expect(settings.appLanguage == .en)
        #expect(settings.appAppearanceMode == .dark)

        settings.resetGeneralCoreToDefaults(preservingOnboarding: true)
        #expect(settings.appLanguage == .system)
        #expect(settings.appAppearanceMode == .system)
    }
}
