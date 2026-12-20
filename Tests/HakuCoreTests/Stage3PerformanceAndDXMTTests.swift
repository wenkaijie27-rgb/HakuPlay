import Foundation
import Testing
@testable import HakuCore
@testable import HakuWebRuntime

@Suite("Stage P3 Audio Hardening, RCAS Fix, DXMT Swapchain Mutual Exclusion & Capabilities")
struct Stage3PerformanceAndDXMTTests {

    @Test("WineGameConfig decodes legacy JSON without dxmtMetalFXSwapchain cleanly")
    func testLegacyWineConfigDecoding() throws {
        let legacyJSON = """
        {
          "graphicsBackend": "auto",
          "prefixMode": "shared",
          "windowsVersion": "win10",
          "enableESync": true,
          "useNativeWindow": false,
          "enableRetinaMode": false,
          "enableMetalHUD": false,
          "dllOverrides": ""
        }
        """
        let decoded = try JSONDecoder().decode(WineGameConfig.self, from: Data(legacyJSON.utf8))
        #expect(decoded.dxmtMetalFXSwapchain == .off)
        #expect(decoded.dxmtConfigOverride == "")
        #expect(decoded.mouseWarpOverride == .inherit)
    }

    @Test("DXMT MetalFX swapchain inspection respects precedence and merges DXMT_CONFIG safely")
    func testDXMTSwapchainInspectionAndMerge() throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.appendingPathComponent("PlayfolioP3DXMT-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let mgr = MicroWineManager(saveManager: SaveManager(baseDirectoryURL: tempRoot))

        // 1. WineD3D (useDXMT=false) never activates DXMT swapchain
        let wineD3DCfg = WineGameConfig(graphicsBackend: .wined3d, dxmtMetalFXSwapchain: .x2_0)
        let offInspect = mgr.inspectDXMTConfig(config: wineD3DCfg, gameRootURL: tempRoot, useDXMT: false)
        #expect(offInspect.isSwapchainUpscalingActive == false)
        #expect(offInspect.source == .none)

        // 2. Playfolio setting activates when useDXMT=true
        let playfolioCfg = WineGameConfig(graphicsBackend: .dxmt, dxmtMetalFXSwapchain: .x1_5)
        let pfInspect = mgr.inspectDXMTConfig(config: playfolioCfg, gameRootURL: tempRoot, useDXMT: true)
        #expect(pfInspect.isSwapchainUpscalingActive == true)
        #expect(pfInspect.effectiveFactor == 1.5)
        #expect(pfInspect.source == .playfolioSetting)

        // 3. Explicit DXMT_CONFIG override takes priority over Playfolio setting
        let overrideCfg = WineGameConfig(
            graphicsBackend: .dxmt,
            dxmtConfigOverride: "d3d11.preferredMaxFrameRate=60; d3d11.metalSpatialUpscaleFactor=2.0",
            dxmtMetalFXSwapchain: .x1_5
        )
        let ovInspect = mgr.inspectDXMTConfig(config: overrideCfg, gameRootURL: tempRoot, useDXMT: true)
        #expect(ovInspect.isSwapchainUpscalingActive == true)
        #expect(ovInspect.effectiveFactor == 2.0)
        #expect(ovInspect.source == .dxmtConfigOverride)

        // 4. Explicit DXMT_CONFIG=1.0 disables swapchain even if picker was set
        let disableOverrideCfg = WineGameConfig(
            graphicsBackend: .dxmt,
            dxmtConfigOverride: "d3d11.metalSpatialUpscaleFactor=1.0",
            dxmtMetalFXSwapchain: .x2_0
        )
        let disInspect = mgr.inspectDXMTConfig(config: disableOverrideCfg, gameRootURL: tempRoot, useDXMT: true)
        #expect(disInspect.isSwapchainUpscalingActive == false)
        #expect(disInspect.source == .dxmtConfigOverride)

        // 5. Read-only game directory dxmt.conf detected when no override/setting
        let confURL = tempRoot.appendingPathComponent("dxmt.conf")
        try "# Comment\nd3d11.metalSpatialUpscaleFactor = 1.7\n".write(to: confURL, atomically: true, encoding: .utf8)
        let defaultCfg = WineGameConfig(graphicsBackend: .dxmt)
        let confInspect = mgr.inspectDXMTConfig(config: defaultCfg, gameRootURL: tempRoot, useDXMT: true)
        #expect(confInspect.hasGameLocalConf == true)
        #expect(confInspect.isSwapchainUpscalingActive == true)
        #expect(confInspect.effectiveFactor == 1.7)
        #expect(confInspect.source == .gameConfFile)
    }

    @MainActor
    @Test("RunningSession disables outer window enhancement when DXMT MetalFX swapchain is active")
    func testDXMTSwapchainMutualExclusionOnSession() {
        let game = GameEntry(title: "D3D11 Game", rootPath: "/tmp", engine: .windowsNative, preferredBackend: .microWine)
        let session = RunningSession(game: game, backend: .microWine)
        #expect(session.isDXMTSwapchainUpscalingActive == false)
        #expect(session.allowsEnhancement == true)

        session.dxmtSwapchainUpscalingFactor = 1.5
        #expect(session.isDXMTSwapchainUpscalingActive == true)
        #expect(session.allowsEnhancement == false)
    }

    @Test("MetalFXCapability detects hardware memory and texture metadata without M2 hardcoding")
    func testMetalFXCapabilityMetadata() {
        let cap = MetalFXCapability.detect()
        #expect(!cap.deviceName.isEmpty)
        if cap.deviceName != "Unavailable" {
            #expect(cap.maxTextureDimension >= 8192)
            #expect(cap.recommendedMaxWorkingSetBytes > 0)
        }
    }

    @Test("WebGL2 fsCrisp RCAS shader uses positive denominator without sign-inversion clamp bug")
    func testWebGL2RCASPositiveDenominator() {
        let script = NodeShimScript.buildDocumentStartScript(
            initialTranslationEnabled: false,
            initialSpeed: 1.0,
            initialVolume: 1.0,
            initialMuted: false,
            initialUpscaleFactor: 0,
            initialUpscaleFilter: "crisp"
        )
        #expect(script.contains("4.0 * (1.0 - mn)"))
        #expect(!script.contains("4.0 * mn - 4.0"))
        #expect(script.contains("-0.1875"))
    }
}
