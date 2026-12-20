import Foundation
import Testing
@testable import HakuCore

@Suite("Stage P4 Portable Save Archives, BYOS Community Feeds & Conflict-Safe Merge")
struct Stage4MigrationAndCommunityTests {

    @Test("SaveArchiveCodec exports, inspects, replaces live saves with auto-backup, and merges non-conflicting snapshots")
    func testSaveArchiveExportInspectAndReplaceWithAutoBackup() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("PlayfolioP4Save-\(UUID().uuidString)", isDirectory: true)
        let srcSaveDir = root.appendingPathComponent("src_saves", isDirectory: true)
        let dstSaveDir = root.appendingPathComponent("dst_saves", isDirectory: true)
        let archiveURL = root.appendingPathComponent("backup.playfolio-save.zip")
        try fm.createDirectory(at: srcSaveDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: dstSaveDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let game = GameEntry(title: "Chrono Test", rootPath: root.path, engine: .rpgMakerMV, preferredBackend: .wkWebView)
        try "slot1-exported".write(to: srcSaveDir.appendingPathComponent("file1.rpgsave"), atomically: true, encoding: .utf8)
        let snapMgr = SaveSnapshotManager()
        let exportedSnap = try snapMgr.createSnapshot(in: srcSaveDir, label: "Chapter 2")

        let codec = SaveArchiveCodec()
        let manifest = try codec.exportArchive(from: srcSaveDir, game: game, appVersion: "0.9.1", includeSnapshots: true, to: archiveURL)
        #expect(manifest.saveFileCount == 1)
        #expect(manifest.snapshotCount == 1)
        #expect(manifest.gameID == game.id)
        #expect(fm.fileExists(atPath: archiveURL.path))

        let inspection = try codec.inspectArchive(at: archiveURL, targetGame: game)
        #expect(inspection.matchesTargetGameID == true)
        #expect(inspection.matchesTargetEngine == true)
        #expect(inspection.actualSaveFileCount == 1)
        #expect(inspection.actualSnapshotCount == 1)

        // Seed existing destination save & local snapshot
        try "slot1-local".write(to: dstSaveDir.appendingPathComponent("file1.rpgsave"), atomically: true, encoding: .utf8)
        let localSnap = try snapMgr.createSnapshot(in: dstSaveDir, label: "Local Before Import")

        let result = try codec.importArchive(at: archiveURL, into: dstSaveDir, mode: .replaceCurrentSaves, snapshotManager: snapMgr)
        #expect(result.importedSaveFiles == 1)
        #expect(result.importedSnapshots == 1)
        #expect(result.createdSafetyBackupLabel == "Auto-backup before archive import")

        let liveContent = try String(contentsOf: dstSaveDir.appendingPathComponent("file1.rpgsave"), encoding: .utf8)
        #expect(liveContent == "slot1-exported")

        let allSnaps = snapMgr.listSnapshots(in: dstSaveDir)
        let labels = Set(allSnaps.map(\.label))
        #expect(labels.contains(localSnap.label))
        #expect(labels.contains(exportedSnap.label))
        #expect(labels.contains("Auto-backup before archive import"))
    }

    @Test("SaveArchiveCodec importAsSnapshotOnly preserves live saves untouched")
    func testSaveArchiveImportAsSnapshotOnlyPreservesLiveSaves() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("PlayfolioP4SnapOnly-\(UUID().uuidString)", isDirectory: true)
        let srcSaveDir = root.appendingPathComponent("src_saves", isDirectory: true)
        let dstSaveDir = root.appendingPathComponent("dst_saves", isDirectory: true)
        let archiveURL = root.appendingPathComponent("snaponly.playfolio-save.zip")
        try fm.createDirectory(at: srcSaveDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: dstSaveDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let game = GameEntry(title: "VN Test", rootPath: root.path, engine: .kirikiri, preferredBackend: .microWine)
        try "archived-route".write(to: srcSaveDir.appendingPathComponent("save01.ksd"), atomically: true, encoding: .utf8)
        try "local-route".write(to: dstSaveDir.appendingPathComponent("save01.ksd"), atomically: true, encoding: .utf8)

        let codec = SaveArchiveCodec()
        try codec.exportArchive(from: srcSaveDir, game: game, appVersion: "0.9.1", includeSnapshots: false, to: archiveURL)

        let result = try codec.importArchive(at: archiveURL, into: dstSaveDir, mode: .importAsSnapshotOnly)
        #expect(result.mode == .importAsSnapshotOnly)
        #expect(result.importedAsSnapshotLabel == "Imported: VN Test")

        // Live save must stay untouched
        let live = try String(contentsOf: dstSaveDir.appendingPathComponent("save01.ksd"), encoding: .utf8)
        #expect(live == "local-route")

        // Restoring the imported snapshot brings back archived-route
        let snapMgr = SaveSnapshotManager()
        let importedSnap = snapMgr.listSnapshots(in: dstSaveDir).first { $0.label == "Imported: VN Test" }
        #expect(importedSnap != nil)
        if let importedSnap {
            try snapMgr.restoreSnapshot(importedSnap, into: dstSaveDir)
            let restored = try String(contentsOf: dstSaveDir.appendingPathComponent("save01.ksd"), encoding: .utf8)
            #expect(restored == "archived-route")
        }
    }

    @Test("SaveArchiveCodec rejects archives containing escaping symlinks")
    func testSaveArchiveRejectsUnsafeSymlinkTraversal() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("PlayfolioP4EvilZip-\(UUID().uuidString)", isDirectory: true)
        let payload = root.appendingPathComponent("payload", isDirectory: true)
        let saves = payload.appendingPathComponent("saves", isDirectory: true)
        let zipURL = root.appendingPathComponent("evil.zip")
        try fm.createDirectory(at: saves, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let manifest = SaveArchiveManifest(
            appVersion: "0.9.1",
            gameID: UUID(),
            gameTitle: "Evil",
            engine: .rpgMakerMV,
            includesSnapshots: false,
            saveFileCount: 1,
            snapshotCount: 0,
            totalBytes: 0
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(manifest).write(to: payload.appendingPathComponent("manifest.json"))
        try fm.createSymbolicLink(atPath: saves.appendingPathComponent("escape.txt").path, withDestinationPath: "/etc/hosts")

        let zipProc = Process()
        zipProc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        zipProc.currentDirectoryURL = payload
        zipProc.arguments = ["-r", "--symlinks", zipURL.path, "manifest.json", "saves"]
        try zipProc.run()
        zipProc.waitUntilExit()
        #expect(zipProc.terminationStatus == 0)

        let codec = SaveArchiveCodec()
        do {
            _ = try codec.inspectArchive(at: zipURL)
            Issue.record("Expected SaveArchiveError.unsafeSymlinkOrPath")
        } catch let err as SaveArchiveError {
            guard case .unsafeSymlinkOrPath = err else {
                Issue.record("Unexpected SaveArchiveError: \(err)")
                return
            }
        }
    }

    @Test("MToolDictionary previews conflicts accurately and applies fillMissingOnly vs overwriteExisting safely")
    func testMToolDictionaryPreviewAndConflictSafeMerge() async {
        let dict = MToolDictionary(entries: [
            "こんにちは": "你好（本地）",
            "セーブ": "存档"
        ])
        let incoming = [
            "こんにちは": "您好（订阅）",
            "セーブ": "存档",
            "ロード": "读档"
        ]

        let preview = await dict.previewMerge(incoming: incoming)
        #expect(preview.totalIncoming == 3)
        #expect(preview.newKeysCount == 1)
        #expect(preview.conflictKeysCount == 1)
        #expect(preview.identicalKeysCount == 1)
        #expect(preview.sampleConflicts.first?.key == "こんにちは")

        let safeRes = await dict.applyMerge(incoming: incoming, strategy: .fillMissingOnly)
        #expect(safeRes.addedCount == 1)
        #expect(safeRes.overwrittenCount == 0)
        #expect(safeRes.skippedConflictCount == 1)
        #expect(await dict.lookup("こんにちは") == "你好（本地）")
        #expect(await dict.lookup("ロード") == "读档")

        let overwriteRes = await dict.applyMerge(incoming: incoming, strategy: .overwriteExisting)
        #expect(overwriteRes.addedCount == 0)
        #expect(overwriteRes.overwrittenCount == 1)
        #expect(await dict.lookup("こんにちは") == "您好（订阅）")
    }

    @Test("CommunityFeedManager strips unsafe recipe fields, skips ambiguous titles, and respects existing overrides")
    func testCommunityRecipeFeedFiltersUnsafeFieldsAndAppliesSafely() throws {
        let rawJSON = """
        {
          "name": "Community Test Recipes",
          "recipes": [
            {
              "id": "r1",
              "title": "Unique VN",
              "engine": "kirikiri",
              "recommendedBackend": "microWine",
              "encodingPreference": "gbk",
              "wineGraphicsBackend": "wined3d",
              "wineMouseWarpOverride": "disable",
              "dllOverrides": "d3d9=n,b",
              "customArguments": ["--evil"],
              "env": { "LD_PRELOAD": "/tmp/bad.dylib" },
              "executablePath": "/bin/sh"
            },
            {
              "id": "r2",
              "title": "Duplicate",
              "engine": "rpgMakerMV",
              "recommendedBackend": "wkWebView"
            }
          ]
        }
        """
        let mgr = CommunityFeedManager()
        let parsed = try mgr.parseRecipeFeedData(Data(rawJSON.utf8))
        #expect(parsed.name == "Community Test Recipes")
        #expect(parsed.recipes.count == 2)
        #expect(parsed.ignoredUnsafeFields.contains("dllOverrides"))
        #expect(parsed.ignoredUnsafeFields.contains("customArguments"))
        #expect(parsed.ignoredUnsafeFields.contains("env"))
        #expect(parsed.ignoredUnsafeFields.contains("executablePath"))

        var uniqueGame = GameEntry(
            title: "Unique VN",
            rootPath: "/tmp/unique",
            engine: .kirikiri,
            preferredBackend: .microWine,
            encodingPreference: .shiftJIS
        )
        let dup1 = GameEntry(title: "Duplicate", rootPath: "/tmp/d1", engine: .rpgMakerMV, preferredBackend: .wkWebView)
        let dup2 = GameEntry(title: "Duplicate", rootPath: "/tmp/d2", engine: .rpgMakerMV, preferredBackend: .wkWebView)

        let preview = mgr.previewRecipes(
            parsed.recipes,
            feedName: parsed.name ?? "",
            matching: [uniqueGame, dup1, dup2],
            ignoredUnsafeFields: parsed.ignoredUnsafeFields
        )
        #expect(preview.matchedGames.count == 1)
        #expect(preview.matchedGames.first?.gameID == uniqueGame.id)
        #expect(preview.matchedGames.first?.conflictsWithExistingOverrides.contains { $0.contains("Encoding") } == true)

        // Safe merge preserves existing encodingPreference (.shiftJIS), only fills unset fields
        let appliedSafe = mgr.applyRecipe(parsed.recipes[0], to: &uniqueGame, overwriteExistingOverrides: false)
        #expect(uniqueGame.encodingPreference == .shiftJIS)
        #expect(uniqueGame.wineConfig?.graphicsBackend == .wined3d)
        #expect(uniqueGame.wineConfig?.mouseWarpOverride == .disable)
        #expect(uniqueGame.customArguments.isEmpty)
        #expect(!appliedSafe.isEmpty)
    }

    @MainActor
    @Test("AppSettings defaults communityFeeds to empty (BYOS) and round-trips via SettingsBackupCodec")
    func testAppSettingsCommunityFeedsDefaultAndBackupRoundTrip() throws {
        let suiteName = "PlayfolioP4Test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        #expect(settings.communityFeeds.isEmpty)

        let feed = CommunityFeedSource(
            name: "My Local Dict",
            kind: .mtoolDictionary,
            urlString: "file:///tmp/dict.json",
            addedAt: Date(timeIntervalSince1970: 1_797_780_000)
        )
        settings.communityFeeds = [feed]

        let backupData = try settings.exportBackupData(
            edition: "Apple Silicon",
            appVersion: "0.9.1",
            translationSettings: nil
        )
        let restoredDefaults = UserDefaults(suiteName: suiteName + ".restored")!
        defer { restoredDefaults.removePersistentDomain(forName: suiteName + ".restored") }
        let restored = AppSettings(defaults: restoredDefaults)
        var tx = TranslationSettings()
        _ = try restored.importBackupData(backupData, translationSettings: &tx)
        #expect(restored.communityFeeds == [feed])
    }
}
