import Foundation
import Testing
@testable import HakuCore

@Suite("Playfolio upgrade")
struct PlayfolioUpgradeTests {
    @Test func legacyLibraryAndSaves() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = SaveManager(baseDirectoryURL: root)
        #expect(SaveManager().baseDirectoryURL.lastPathComponent == "HakuPlay")
        let defaultRoot = await GameLibraryStore().baseDirectoryURL
        #expect(defaultRoot == SaveManager().baseDirectoryURL)
        let legacy = GameEntry(title: "星屑の冒険者 (HakuPlay Demo)",
                               rootPath: root.appendingPathComponent("Games/HakuPlay-Demo-RPG").path,
                               engine: .windowsNative, isFavorite: true)
        let library = GameLibraryStore(baseDirectoryURL: root)
        try await library.addOrUpdate(legacy)
        try await library.setCustomRuntimePath("/test/Wine", for: .microWine)
        let file = try saves.saveDirectory(for: legacy.id).appendingPathComponent("slot1")
        try Data([0, 2, 5]).write(to: file)
        let reopened = GameLibraryStore(baseDirectoryURL: root)
        let entries = await reopened.games()
        let game = try #require(entries.first)
        #expect(game.id == legacy.id && game.rootPath == legacy.rootPath && game.isFavorite)
        #expect(game.title == legacy.title)
        #expect(game.displayTitle == "星屑の冒険者 (Playfolio Demo)")
        var custom = game
        custom.title = "My HakuPlay Demo"
        #expect(custom.displayTitle == custom.title)
        let paths = await reopened.customRuntimePaths()
        #expect(paths[.microWine] == "/test/Wine")
        let slot = try saves.saveDirectory(for: game.id).appendingPathComponent("slot1")
        #expect(try Data(contentsOf: slot) == Data([0, 2, 5]))
    }

    @Test func newAssetsUseExistingArchitectureFilter() {
        let assets = ["Playfolio-0.9.0-arm64-macOS27.zip", "Playfolio-Lite-0.9.0-x86_64-macOS26.zip"].map {
            GitHubReleaseAssetPayload(name:$0, size:1, browser_download_url:"https://example.invalid/\($0)")
        }
        #expect(AppUpdateManager.selectAsset(from:assets, edition:.full) == assets[0])
        #expect(AppUpdateManager.selectAsset(from:assets, edition:.lite) == assets[1])
        #expect(AppUpdateManager.isNewerVersion("0.9.0", than:"0.8.0"))
    }

    @MainActor @Test func gpuRoutingUsesSessionReport() {
        let game = GameEntry(title: "Test", rootPath: "/tmp", engine: .windowsNative)
        let session = RunningSession(game:game, backend:.microWine)
        let metalFX = MetalFXCapability(deviceName:"Test GPU", supportsMetalFXSpatial:true)
        let fsr = MetalFXCapability(deviceName:"Test GPU", supportsMetalFXSpatial:false)
        session.upscaleFactor = .x4
        let report = GameSessionTelemetry(sessionID:session.id, gameTitle:game.title, backend:.microWine, nativeUpscaleBackend:.metalFSR1)
        #expect(session.usesFSRControls(telemetry:report, capability:metalFX))
        #expect(!session.usesFSRControls(telemetry:nil, capability:metalFX))
        #expect(session.usesFSRControls(telemetry:nil, capability:fsr))
        #expect(!RunningSession(game:game,backend:.wkWebView).usesFSRControls(telemetry:report,capability:fsr))
        session.upscaleStyle = .retroPixel
        #expect(!session.usesFSRControls(telemetry:report, capability:fsr))
        let plan = UpscalePlanner.plan(factor:.x6, style:.artworkAndText, sourceWidth:640, sourceHeight:480, supportsHardwareMetalFX:false)
        #expect(plan.pipeline == .fsr1EASU)
        #expect(ResolvedUpscalePipeline(rawValue: "fsr1EASURCAS") == .fsr1EASU)
        #expect(plan.outputWidth == 3840 && plan.outputHeight == 2880)
    }
}
