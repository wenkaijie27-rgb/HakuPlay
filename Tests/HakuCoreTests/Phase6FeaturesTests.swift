import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 6 v0.6.0 Tests")
struct Phase6FeaturesTests {

    @Test("L10n returns expected translations for zhHans, en, and system")
    func testL10nTranslations() {
        #expect(L10n.t("中文", "English", .zhHans) == "中文")
        #expect(L10n.t("中文", "English", .en) == "English")
        #expect(L10n.isEnglish(.en) == true)
        #expect(L10n.isEnglish(.zhHans) == false)

        let sysOut = L10n.t("中文", "English", .system)
        #expect(sysOut == "中文" || sysOut == "English")
    }

    @Test("PopoverWidgetModels gridColumns thresholds, clamping, and presets")
    func testPopoverWidgetModels() {
        #expect(HakuPopoverWidgetSpan.gridColumns(forContentWidth: 260) == 3)
        #expect(HakuPopoverWidgetSpan.gridColumns(forContentWidth: 360) == 4)
        #expect(HakuPopoverWidgetSpan.gridColumns(forContentWidth: 500) == 5)
        #expect(HakuPopoverWidgetSpan.gridColumns(forContentWidth: 600) == 6)

        let oversized = HakuPopoverWidgetSpan(cols: 6, rows: 4)
        let clamped = oversized.clamped(
            minSpan: HakuPopoverWidgetID.localOCR.minSpan,
            maxSpan: HakuPopoverWidgetID.localOCR.maxSpan,
            maxColumns: 2
        )
        #expect(clamped.cols == 2)
        #expect(clamped.rows == 2)

        for preset in HakuPopoverLayoutPreset.allCases {
            #expect(!preset.widgets.isEmpty)
        }
    }

    @Test("AppSettings persists state, clamps speed/volume, and keeps catalog sources disabled by default")
    @MainActor
    func testAppSettingsPersistenceAndDefaults() {
        let suiteName = "haku-settings-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        #expect(settings.catalogSources.allSatisfy { !$0.isEnabled })
        #expect(settings.hasCompletedOnboarding == false)

        settings.appLanguage = .zhHans
        settings.hasCompletedOnboarding = true
        settings.defaultGameSpeed = 99.0 // clamps to 5.0
        #expect(settings.defaultGameSpeed == 5.0)
        settings.defaultGameSpeed = 0.1 // clamps to 0.5
        #expect(settings.defaultGameSpeed == 0.5)
        settings.defaultGameSpeed = 1.5

        settings.defaultGameVolume = 2.5
        #expect(settings.defaultGameVolume == 1.0)
        settings.defaultGameVolume = 0.65
        settings.defaultStartMuted = true
        settings.popoverCustomWidth = 440
        settings.popoverCustomHeight = 550
        settings.setSpan(HakuPopoverWidgetSpan(cols: 3, rows: 2), for: .localOCR)

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.appLanguage == .zhHans)
        #expect(reloaded.hasCompletedOnboarding == true)
        #expect(reloaded.defaultGameSpeed == 1.5)
        #expect(reloaded.defaultGameVolume == 0.65)
        #expect(reloaded.defaultStartMuted == true)
        #expect(reloaded.popoverCustomWidth == 440)
        #expect(reloaded.popoverCustomHeight == 550)
        #expect(reloaded.span(for: .localOCR) == HakuPopoverWidgetSpan(cols: 3, rows: 2))
    }

    @Test("SaveSnapshotManager creates, lists, restores (with auto-backup), and deletes snapshots cleanly")
    func testSaveSnapshotLifecycle() throws {
        let fm = FileManager.default
        let saveDir = fm.temporaryDirectory.appendingPathComponent("haku-snap-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: saveDir) }

        let saveFile = saveDir.appendingPathComponent("slot1.json")
        try Data("{\"gold\":100}".utf8).write(to: saveFile)

        let mgr = SaveSnapshotManager()
        let snap1 = try mgr.createSnapshot(in: saveDir, label: "Before Boss")
        #expect(snap1.fileCount == 1)
        #expect(snap1.sizeBytes > 0)

        var listed = mgr.listSnapshots(in: saveDir)
        #expect(listed.count == 1)
        #expect(listed.first?.label == "Before Boss")

        // Mutate save file
        try Data("{\"gold\":0,\"dead\":true}".utf8).write(to: saveFile)
        try mgr.restoreSnapshot(snap1, into: saveDir)

        let restoredText = try String(contentsOf: saveFile, encoding: .utf8)
        #expect(restoredText == "{\"gold\":100}")

        listed = mgr.listSnapshots(in: saveDir)
        #expect(listed.count == 2) // includes auto-backup
        #expect(listed.contains { $0.label == "Auto-backup before restore" })
        #expect(!fm.fileExists(atPath: saveDir.appendingPathComponent("payload").path))

        try mgr.deleteSnapshot(snap1, in: saveDir)
        #expect(mgr.listSnapshots(in: saveDir).count == 1)
    }

    @Test("GameSourceParser parses itch.io RSS XML and JSON catalogs while defaultPresets are all disabled")
    func testGameSourceParserAndCatalogDefaults() throws {
        let presets = GameSourceCatalog.defaultPresets()
        #expect(!presets.isEmpty)
        #expect(presets.allSatisfy { !$0.isEnabled })

        let rssSource = presets[0]
        let sampleXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <title>itch.io</title>
            <item>
              <title>Starlight Quest &amp; Knuckles</title>
              <link>https://itch.io/starlight-quest</link>
              <description>&lt;p&gt;A &lt;b&gt;free&lt;/b&gt; RPG Maker demo.&lt;/p&gt;</description>
              <pubDate>Sun, 13 Dec 2026 10:00:00 +0000</pubDate>
              <enclosure url="https://cdn.example.com/starlight.zip" length="12345" type="application/zip" />
            </item>
          </channel>
        </rss>
        """
        let rssItems = GameSourceParser.parseRSS(Data(sampleXML.utf8), source: rssSource)
        #expect(rssItems.count == 1)
        #expect(rssItems[0].title == "Starlight Quest & Knuckles")
        #expect(rssItems[0].summary == "A free RPG Maker demo.")
        #expect(rssItems[0].directDownloadURL?.absoluteString == "https://cdn.example.com/starlight.zip")

        let customSource = GameCatalogSource(
            id: "custom-json",
            name: "Custom Indie Feed",
            kind: .jsonCatalog,
            urlString: "https://example.com/feed.json",
            summary: "Test",
            tag: "Ren'Py"
        )
        let sampleJSON = """
        {
          "items": [
            {
              "title": "Winter Cafe VN",
              "summary": "<p>Short cozy visual novel.</p>",
              "engine": "Ren'Py",
              "pageURL": "https://example.com/winter-cafe",
              "downloadURL": "https://example.com/winter-cafe.zip"
            }
          ]
        }
        """
        let jsonItems = try GameSourceParser.parseJSONCatalog(Data(sampleJSON.utf8), source: customSource)
        #expect(jsonItems.count == 1)
        #expect(jsonItems[0].title == "Winter Cafe VN")
        #expect(jsonItems[0].summary == "Short cozy visual novel.")
        #expect(jsonItems[0].engineHint == "Ren'Py")
        #expect(jsonItems[0].directDownloadURL?.absoluteString == "https://example.com/winter-cafe.zip")
    }

    @Test("GameEntry decodes legacy v0.5.1 JSON without v0.6.0 optional enhancement fields")
    func testGameEntryBackwardsCompat() throws {
        let legacyJSON = """
        {
          "addedAt": "2026-12-13T00:00:00Z",
          "customArguments": [],
          "encodingPreference": "auto",
          "engine": "rpgMakerMV",
          "id": "11111111-1111-1111-1111-111111111111",
          "isFavorite": false,
          "localePreset": "auto",
          "playTimeSeconds": 120,
          "preferredBackend": "wkWebView",
          "rootPath": "/tmp/LegacyGame",
          "title": "Legacy RPG",
          "warnings": []
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(GameEntry.self, from: Data(legacyJSON.utf8))
        #expect(decoded.title == "Legacy RPG")
        #expect(decoded.defaultSpeed == nil)
        #expect(decoded.defaultVolume == nil)
        #expect(decoded.startMuted == nil)
        #expect(decoded.effectiveDefaultSpeed == 1.0)
        #expect(decoded.effectiveDefaultVolume == 1.0)
        #expect(decoded.effectiveStartMuted == false)
    }

    @Test("DemoGameBuilder.upgradeDemoGameIfNeeded upgrades legacy Demo assets in-place and preserves marker")
    func testDemoGameAutoUpgrade() throws {
        let fm = FileManager.default
        let demoRoot = fm.temporaryDirectory.appendingPathComponent("haku-demo-upgrade-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: demoRoot) }

        let wwwDir = demoRoot.appendingPathComponent("www/data", isDirectory: true)
        try fm.createDirectory(at: wwwDir, withIntermediateDirectories: true)
        try Data("{\"gameTitle\":\"星屑の冒険者 (HakuPlay Demo)\"}".utf8).write(to: wwwDir.appendingPathComponent("System.json"))
        try Data("<html>old v1</html>".utf8).write(to: demoRoot.appendingPathComponent("www/index.html"))

        let upgraded = DemoGameBuilder().upgradeDemoGameIfNeeded(at: demoRoot)
        #expect(upgraded == true)

        let html = try String(contentsOf: demoRoot.appendingPathComponent("www/index.html"), encoding: .utf8)
        #expect(html.contains("playTestChime"))

        let versionRaw = try String(contentsOf: demoRoot.appendingPathComponent(DemoGameBuilder.versionMarkerFile), encoding: .utf8)
        #expect(Int(versionRaw.trimmingCharacters(in: .whitespacesAndNewlines)) == DemoGameBuilder.currentDemoVersion)

        // Second check should be a fast no-op
        #expect(DemoGameBuilder().upgradeDemoGameIfNeeded(at: demoRoot) == false)
    }

    @Test("GameSourceParser.stripHTML decodes decimal, hex, and named HTML entities cleanly")
    func testStripHTMLNumericEntities() {
        let input = "<p>An old friend&#039;s wedding &#x2014; &ldquo;hello&rdquo;&nbsp;&#x27;test&#x27; &amp; more!</p>"
        let cleaned = GameSourceParser.stripHTML(input)
        #expect(!cleaned.contains("&#039;"))
        #expect(!cleaned.contains("&#x27;"))
        #expect(cleaned.contains("friend's wedding"))
        #expect(cleaned.contains("'test'"))
        #expect(cleaned.contains("& more!"))
    }

    @Test("SaveSnapshot formats small sizes as < 1 KB and localizes file counts accurately")
    func testSaveSnapshotFormattingAndCounts() {
        let snap1 = SaveSnapshot(label: "Node", fileCount: 1, sizeBytes: 180, folderName: "s1")
        #expect(snap1.formattedSize == "< 1 KB")
        #expect(snap1.localizedFileCount(.en) == "1 file")
        #expect(snap1.localizedFileCount(.zhHans) == "1 个文件")

        let snap0 = SaveSnapshot(label: "Empty", fileCount: 0, sizeBytes: 0, folderName: "s0")
        #expect(snap0.formattedSize == "0 B")

        let snap2 = SaveSnapshot(label: "Full", fileCount: 3, sizeBytes: 2048, folderName: "s2")
        #expect(snap2.localizedFileCount(.en) == "3 files")
        #expect(snap2.formattedSize != "< 1 KB")
    }

    @Test("AppSettings persists unified HD Upscaling preferences and migrates legacy v0.6.x payloads")
    @MainActor
    func testUpscaleSettingsPersistenceAndMigration() {
        let suiteName = "haku-upscale-settings-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Legacy v0.6.x payload without v0.7.0 keys
        let legacyData = Data("{\"appLanguage\":\"zh-Hans\",\"hasCompletedOnboarding\":true}".utf8)
        defaults.set(legacyData, forKey: "HakuPlay.AppSettings.v1")

        let migrated = AppSettings(defaults: defaults)
        #expect(migrated.appLanguage == .zhHans)
        #expect(migrated.enableHDUpscaling == true)
        #expect(migrated.upscaleStyle == .auto)
        #expect(migrated.upscaleWindowPreset == .large1_5x)
        #expect(migrated.autoAttachUpscalerOnLaunch == true)
        #expect(migrated.autoCheckAppUpdates == true)
        #expect(migrated.autoDownloadAppUpdates == true)

        migrated.enableHDUpscaling = false
        migrated.upscaleStyle = .retroPixel
        migrated.upscaleWindowPreset = .nativeSizeRetina
        migrated.autoAttachUpscalerOnLaunch = false
        migrated.autoCheckAppUpdates = false

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.enableHDUpscaling == false)
        #expect(reloaded.upscaleStyle == .retroPixel)
        #expect(reloaded.upscaleWindowPreset == .nativeSizeRetina)
        #expect(reloaded.autoAttachUpscalerOnLaunch == false)
        #expect(reloaded.autoCheckAppUpdates == false)
    }
}
