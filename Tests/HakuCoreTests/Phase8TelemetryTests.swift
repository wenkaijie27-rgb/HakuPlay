import Darwin
import Foundation
import Testing
@testable import HakuCore

@Suite("Phase 8B Telemetry, Selective Parallax & Menu Bar Pinning Tests")
struct Phase8TelemetryTests {
    @Test("GameSessionTelemetry formats metrics cleanly and caps ring buffer at 30")
    func testTelemetryFormattingAndHistoryCap() {
        var hist: [Double] = []
        for i in 1...40 {
            hist = GameSessionTelemetry.appendSample(Double(i), to: hist)
        }
        #expect(hist.count == GameSessionTelemetry.maxHistorySamples)
        #expect(hist.first == 11.0)
        #expect(hist.last == 40.0)

        let id = UUID()
        let telMB = GameSessionTelemetry(
            sessionID: id,
            gameTitle: "Demo RPG",
            backend: .wkWebView,
            fps: 59.6,
            fpsSource: .webRuntimeRAF,
            memoryBytes: 512 * 1024 * 1024,
            cpuPercent: 24.4,
            gpuUtilizationPercent: 17.8,
            gpuMemoryBytes: 256 * 1024 * 1024
        )
        #expect(telMB.formattedFPS == "60")
        #expect(telMB.formattedMemory == "512 MB")
        #expect(telMB.compactMemory == "512M")
        #expect(telMB.formattedCPU == "24%")
        #expect(telMB.formattedGPU == "18%")
        #expect(telMB.formattedGPUMemory == "256 MB")

        let telGB = GameSessionTelemetry(
            sessionID: id,
            gameTitle: "Wine RPG",
            backend: .microWine,
            memoryBytes: UInt64(1.5 * 1024 * 1024 * 1024)
        )
        #expect(telGB.formattedFPS == "—")
        #expect(telGB.formattedMemory == "1.50 GB")
        #expect(telGB.compactMemory == "1.5G")
        #expect(telGB.formattedGPU == "—")
    }

    @Test("Live Darwin process-tree sampler measures current process RAM and count")
    func testDarwinProcessTreeSampling() {
        let first = GameTelemetryMonitor.sampleProcessTree(
            rootPID: getpid(),
            includeWebContentChildren: false,
            previousCPUNs: [:],
            elapsedSeconds: 1.0
        )
        #expect(first.processCount >= 1)
        #expect(first.memoryBytes > 0)
        #expect(first.nextCPUNs[getpid()] != nil)

        let second = GameTelemetryMonitor.sampleProcessTree(
            rootPID: getpid(),
            includeWebContentChildren: false,
            previousCPUNs: first.nextCPUNs,
            elapsedSeconds: 1.0
        )
        #expect(second.cpuPercent >= 0.0)
    }

    @Test("IOKit GPU sampler executes safely and stays within valid percentage bounds")
    func testIOKitGPUSampling() {
        let gpu = GameTelemetryMonitor.sampleSystemGPU()
        if let util = gpu.utilizationPercent {
            #expect(util >= 0.0 && util <= 100.0)
        }
        if let mem = gpu.memoryBytes {
            #expect(mem >= 0)
        }
    }

    @Test("Selective Apple TV 3D parallax is strictly limited to single-action tiles")
    func testSelectiveActionTileClassificationAndMenuBarPins() {
        // Single-action tiles
        #expect(HakuPopoverWidgetID.localOCR.isActionTile == true)
        #expect(HakuPopoverWidgetID.openLibrary.isActionTile == true)
        #expect(HakuPopoverWidgetID.importFolder.isActionTile == true)
        #expect(HakuPopoverWidgetID.importArchive.isActionTile == true)
        #expect(HakuPopoverWidgetID.discoverGames.isActionTile == true)
        #expect(HakuPopoverWidgetID.upscalerToggle.isActionTile == true)

        // Multi-control / list / telemetry cards must remain calm & non-tilting
        #expect(HakuPopoverWidgetID.activeSessions.isActionTile == false)
        #expect(HakuPopoverWidgetID.telemetryOverview.isActionTile == false)
        #expect(HakuPopoverWidgetID.fpsMeter.isActionTile == false)
        #expect(HakuPopoverWidgetID.memoryMeter.isActionTile == false)
        #expect(HakuPopoverWidgetID.cpuMeter.isActionTile == false)
        #expect(HakuPopoverWidgetID.gpuMeter.isActionTile == false)
        #expect(HakuPopoverWidgetID.gameBoostBar.isActionTile == false)
        #expect(HakuPopoverWidgetID.quickLaunch.isActionTile == false)
        #expect(HakuPopoverWidgetID.quickDropZone.isActionTile == false)

        // Menu Bar pin mapping & telemetry classification
        #expect(HakuPopoverWidgetID.fpsMeter.menuBarPinID == .fps)
        #expect(HakuPopoverWidgetID.memoryMeter.menuBarPinID == .memory)
        #expect(HakuPopoverWidgetID.cpuMeter.menuBarPinID == .cpu)
        #expect(HakuPopoverWidgetID.gpuMeter.menuBarPinID == .gpu)
        #expect(HakuPopoverWidgetID.telemetryOverview.menuBarPinID == .telemetryCombo)
        #expect(HakuPopoverWidgetID.localOCR.menuBarPinID == .localOCR)
        #expect(HakuPopoverWidgetID.upscalerToggle.menuBarPinID == .hdUpscaler)
        #expect(HakuPopoverWidgetID.gameBoostBar.menuBarPinID == .quickMute)
        #expect(HakuPopoverWidgetID.quickLaunch.menuBarPinID == nil)

        #expect(HakuMenuBarPinID.fps.isTelemetryMetric == true)
        #expect(HakuMenuBarPinID.localOCR.isTelemetryMetric == false)
        #expect(HakuPopoverLayoutPreset.telemetryHUD.widgets.contains(.fpsMeter))
    }

    @MainActor
    @Test("AppSettings menu bar pins default to gaming-only telemetry and round-trip via backup codec")
    func testMenuBarPinPersistenceAndBackupRoundTrip() throws {
        let suiteA = "io.github.hakuplay.pins.a.\(UUID().uuidString)"
        let suiteB = "io.github.hakuplay.pins.b.\(UUID().uuidString)"
        let defA = UserDefaults(suiteName: suiteA)!
        let defB = UserDefaults(suiteName: suiteB)!
        defer {
            defA.removePersistentDomain(forName: suiteA)
            defB.removePersistentDomain(forName: suiteB)
        }

        let src = AppSettings(defaults: defA)
        #expect(src.pinnedMenuBarItems.isEmpty)
        #expect(src.showTelemetryInMenuBarOnlyWhenGaming == true)

        src.pinToMenuBar(.fps)
        src.pinToMenuBar(.memory)
        src.pinToMenuBar(.localOCR, at: 0)
        src.showTelemetryInMenuBarOnlyWhenGaming = false
        #expect(src.pinnedMenuBarItems == [.localOCR, .fps, .memory])

        let data = try src.exportBackupData(edition: "Apple Silicon", appVersion: "0.8.0", translationSettings: nil)
        let dst = AppSettings(defaults: defB)
        var trans = TranslationSettings()
        let (summary, _) = try dst.importBackupData(data, translationSettings: &trans)

        #expect(summary.restoredSettingCount == 27)
        #expect(dst.pinnedMenuBarItems == [.localOCR, .fps, .memory])
        #expect(dst.showTelemetryInMenuBarOnlyWhenGaming == false)
    }

    @Test("WineGameConfig defaults enableMetalHUD to false, decodes legacy JSON, and injects MTL_HUD_ENABLED")
    func testWineMetalHUDConfigAndEnvInjection() throws {
        let legacyJSON = """
        {
          "graphicsBackend": "dxmt",
          "prefixMode": "isolated",
          "windowsVersion": "win10",
          "enableESync": true,
          "enableRetinaMode": false,
          "dllOverrides": ""
        }
        """
        let decoded = try JSONDecoder().decode(WineGameConfig.self, from: Data(legacyJSON.utf8))
        #expect(decoded.enableMetalHUD == false)
        #expect(decoded.graphicsBackend == .dxmt)

        var hudConfig = decoded
        hudConfig.enableMetalHUD = true

        let game = GameEntry(
            title: "Test Wine Game",
            rootPath: "/tmp/haku-test-game",
            engine: .windowsNative,
            preferredBackend: .microWine,
            wineConfig: hudConfig
        )
        let mgr = MicroWineManager()
        let built = mgr.buildLaunchEnvironmentAndArgs(
            for: game,
            wineExecutable: URL(fileURLWithPath: "/usr/bin/true"),
            targetExeURL: URL(fileURLWithPath: "/tmp/haku-test-game/game.exe"),
            prefixURL: URL(fileURLWithPath: "/tmp/haku-prefix"),
            saveDirectoryURL: URL(fileURLWithPath: "/tmp/haku-saves")
        )
        #expect(built.environment["MTL_HUD_ENABLED"] == "1")
        #expect(built.notes.contains("Metal HUD: ON"))
    }

    @Test("AggregateGameTelemetry sums multi-game RAM, CPU, process counts, and preserves rolling histories")
    func testMultiGameAggregateTelemetry() {
        #expect(GameTelemetryMonitor.buildAggregate(from: [], previous: nil, gpu: (nil, nil)) == nil)

        let g1 = GameSessionTelemetry(
            sessionID: UUID(),
            gameTitle: "God of Arena",
            backend: .microWine,
            processCount: 4,
            fps: 60,
            memoryBytes: 500 * 1024 * 1024,
            cpuPercent: 120.5
        )
        let g2 = GameSessionTelemetry(
            sessionID: UUID(),
            gameTitle: "传说陨落",
            backend: .microWine,
            processCount: 3,
            fps: 30,
            memoryBytes: 600 * 1024 * 1024,
            cpuPercent: 45.0
        )
        let g3 = GameSessionTelemetry(
            sessionID: UUID(),
            gameTitle: "Demo RPG",
            backend: .wkWebView,
            processCount: 2,
            fps: 120,
            memoryBytes: 200 * 1024 * 1024,
            cpuPercent: 15.0
        )

        let agg1 = GameTelemetryMonitor.buildAggregate(from: [g1, g2, g3], previous: nil, gpu: (32.4, 512 * 1024 * 1024))
        #expect(agg1 != nil)
        #expect(agg1?.activeGameCount == 3)
        #expect(agg1?.totalProcessCount == 9)
        #expect(agg1?.totalMemoryBytes == UInt64(1300) * 1024 * 1024)
        #expect(agg1?.compactTotalMemory == "1.3G")
        #expect(agg1?.formattedTotalCPU == "181%")
        #expect(agg1?.formattedGPU == "32%")
        #expect(agg1?.formattedGPUMemory == "512 MB")
        #expect(agg1?.totalMemoryHistoryMB.count == 1)

        var rolling = agg1
        for _ in 0..<35 {
            rolling = GameTelemetryMonitor.buildAggregate(from: [g1, g2], previous: rolling, gpu: (20.0, nil))
        }
        #expect(rolling?.totalMemoryHistoryMB.count == GameSessionTelemetry.maxHistorySamples)
        #expect(rolling?.totalCPUHistory.count == GameSessionTelemetry.maxHistorySamples)
        #expect(rolling?.gpuHistory.count == GameSessionTelemetry.maxHistorySamples)
    }

    @MainActor
    @Test("SystemPermissionsManager initializes and refreshes safely")
    func testSystemPermissionsManagerRefresh() {
        let mgr = SystemPermissionsManager()
        let firstDate = mgr.lastCheckedAt
        mgr.refresh()
        #expect(mgr.lastCheckedAt >= firstDate)
    }
}
