import AppKit
import Foundation
import Testing
import WebKit
@testable import HakuCore
@testable import HakuWebRuntime

@Suite("Phase 14C Advanced 8-Runtime Settings, Isolation, Custom Env & Per-Game WebRuntime Toggles")
struct Stage8AdvancedRuntimeAndIsolationTests {

    private func makeTempDir(_ prefix: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("mkxp-z creates isolated per-game .app launcher and mkxp.json without mutating shared runtime")
    func testMkxpZIsolatedPerGameLauncherAndNoSharedRace() throws {
        let fm = FileManager.default
        let root = try makeTempDir("PlayfolioMkxpIso")
        defer { try? fm.removeItem(at: root) }

        let runtimeRoot = root.appendingPathComponent("Runtimes/mkxpZ", isDirectory: true)
        let appMacOS = runtimeRoot.appendingPathComponent("mkxp-z.app/Contents/MacOS", isDirectory: true)
        try fm.createDirectory(at: appMacOS, withIntermediateDirectories: true)
        let exe = appMacOS.appendingPathComponent("mkxp-z")
        try "#!/bin/sh\necho ok\n".write(to: exe, atomically: true, encoding: .utf8)
        let sharedCfg = runtimeRoot.appendingPathComponent("mkxp.json")
        try "{\"sentinel\":true}".write(to: sharedCfg, atomically: true, encoding: .utf8)

        let gameA = root.appendingPathComponent("GameA", isDirectory: true)
        let gameB = root.appendingPathComponent("GameB", isDirectory: true)
        try fm.createDirectory(at: gameA, withIntermediateDirectories: true)
        try fm.createDirectory(at: gameB, withIntermediateDirectories: true)

        let entryA = GameEntry(
            title: "RGSS A",
            rootPath: gameA.path,
            engine: .rpgMakerRGSS,
            preferredBackend: .mkxpZ,
            engineOverrides: EngineLaunchOverrides(mkxpZ: MkxpZOverrides(frameSkip: true, solidFonts: true))
        )
        let entryB = GameEntry(
            title: "RGSS B",
            rootPath: gameB.path,
            engine: .rpgMakerRGSS,
            preferredBackend: .mkxpZ,
            engineOverrides: EngineLaunchOverrides(mkxpZ: MkxpZOverrides(frameSkip: false, solidFonts: false))
        )

        let cfgA = root.appendingPathComponent("cfgA", isDirectory: true)
        let cfgB = root.appendingPathComponent("cfgB", isDirectory: true)
        let saveA = root.appendingPathComponent("saveA", isDirectory: true)
        let saveB = root.appendingPathComponent("saveB", isDirectory: true)

        let launcher = RuntimeLauncher()
        let planA = try launcher.buildLaunchPlan(for: entryA, runtimeURL: exe, saveDirectoryURL: saveA, configDirectoryURL: cfgA)
        let planB = try launcher.buildLaunchPlan(for: entryB, runtimeURL: exe, saveDirectoryURL: saveB, configDirectoryURL: cfgB)

        #expect(planA.generatedConfigURL != planB.generatedConfigURL)
        #expect(planA.executableURL != planB.executableURL)
        #expect(planA.executableURL?.path.contains("cfgA/mkxp_launcher/") == true)
        #expect(planB.executableURL?.path.contains("cfgB/mkxp_launcher/") == true)

        // Shared mkxp.json must remain untouched
        let sharedAfter = try String(contentsOf: sharedCfg, encoding: .utf8)
        #expect(sharedAfter == "{\"sentinel\":true}")

        let jsonA = try JSONSerialization.jsonObject(with: Data(contentsOf: try #require(planA.generatedConfigURL))) as? [String: Any]
        let jsonB = try JSONSerialization.jsonObject(with: Data(contentsOf: try #require(planB.generatedConfigURL))) as? [String: Any]
        #expect((jsonA?["frameSkip"] as? Bool) == true)
        #expect((jsonA?["solidFonts"] as? Bool) == true)
        #expect((jsonB?["frameSkip"] as? Bool) == false)
        #expect((jsonB?["solidFonts"] as? Bool) == false)
    }

    @Test("NW.js assigns isolated --user-data-dir per game and respects override")
    func testNWJSProfileIsolationAndOverride() throws {
        let fm = FileManager.default
        let root = try makeTempDir("PlayfolioNWJSIso")
        defer { try? fm.removeItem(at: root) }

        let fakeNW = root.appendingPathComponent("nwjs")
        try "".write(to: fakeNW, atomically: true, encoding: .utf8)
        let gameDir = root.appendingPathComponent("Game", isDirectory: true)
        let cfgDir = root.appendingPathComponent("cfg", isDirectory: true)
        let saveDir = root.appendingPathComponent("save", isDirectory: true)
        try fm.createDirectory(at: gameDir, withIntermediateDirectories: true)

        let launcher = RuntimeLauncher()
        let gameIso = GameEntry(title: "NW Iso", rootPath: gameDir.path, engine: .rpgMakerMV, preferredBackend: .nwjs)
        let planIso = try launcher.buildLaunchPlan(for: gameIso, runtimeURL: fakeNW, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(planIso.arguments.contains { $0.hasPrefix("--user-data-dir=") && $0.contains("nwjs_profile") })

        let gameOff = GameEntry(
            title: "NW NoIso",
            rootPath: gameDir.path,
            engine: .rpgMakerMV,
            preferredBackend: .nwjs,
            engineOverrides: EngineLaunchOverrides(nwjs: NWJSOverrides(isolateUserDataDir: false, ignoreGPUBlocklist: false))
        )
        let planOff = try launcher.buildLaunchPlan(for: gameOff, runtimeURL: fakeNW, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(!planOff.arguments.contains { $0.hasPrefix("--user-data-dir=") })
        #expect(!planOff.arguments.contains("--ignore-gpu-blocklist"))
    }

    @Test("4-layer inheritance covers all 8 runtimes and sanitizes customEnvironment safely")
    func testEightRuntimeInheritanceAndEnvSanitization() throws {
        var defaults = GlobalRuntimeDefaults()
        defaults.webEnableMissingImageGuard = false
        defaults.webEnableAudioSiblingFallback = false
        defaults.easyRPGDisableAudio = true
        defaults.mkxpZFrameSkip = true
        defaults.kirikiriRenderer = "metal"
        defaults.kirikiriHighDPI = false
        defaults.onscripterRenderFontOutline = true
        defaults.ruffleQuality = .best
        defaults.renpyRenderer = .gles2
        defaults.renpyGLVSync = false

        let game = GameEntry(
            title: "Inherit Test",
            rootPath: "/tmp/game",
            engine: .rpgMakerMV,
            preferredBackend: .wkWebView,
            customEnvironment: [
                "MY_FLAG": "1",
                "DYLD_INSERT_LIBRARIES": "/evil.dylib",
                "HAKU_SESSION_ID": "spoof",
                "BAD KEY": "x",
                "A=B": "y"
            ],
            engineOverrides: EngineLaunchOverrides(
                webRuntime: WebRuntimeOverrides(enableMissingImageGuard: true, customUserScript: "window.__u = 1;"),
                mkxpZ: MkxpZOverrides(frameSkip: false)
            )
        )

        let resolved = GameLaunchConfigResolver.resolve(
            game: game,
            globalEnhancementMode: .original,
            globalEnhancementLimit: .window,
            globalSpeed: 1.0,
            globalVolume: 1.0,
            globalStartMuted: false,
            runtimeDefaults: defaults
        )
        #expect(resolved.webEnableMissingImageGuard == true)
        #expect(resolved.webEnableAudioSiblingFallback == false)
        #expect(resolved.webCustomUserScript == "window.__u = 1;")
        #expect(resolved.easyRPGDisableAudio == true)
        #expect(resolved.mkxpZFrameSkip == false)
        #expect(resolved.kirikiriRenderer == "metal")
        #expect(resolved.kirikiriHighDPI == false)
        #expect(resolved.onscripterRenderFontOutline == true)
        #expect(resolved.ruffleQuality == .best)
        #expect(resolved.renpyRenderer == .gles2)
        #expect(resolved.renpyGLVSync == false)
        #expect(resolved.customEnvironment == ["MY_FLAG": "1"])
    }

    @Test("External runtime flags wire EasyRPG --no-audio/--disable-rtp, KirikiriSDL2 SDL_*, and Ren'Py RENPY_*")
    func testExternalRuntimeFlagsAndEnv() throws {
        let fm = FileManager.default
        let root = try makeTempDir("PlayfolioFlags")
        defer { try? fm.removeItem(at: root) }
        let gameDir = root.appendingPathComponent("Game", isDirectory: true)
        let saveDir = root.appendingPathComponent("Save", isDirectory: true)
        let cfgDir = root.appendingPathComponent("Cfg", isDirectory: true)
        let bin = root.appendingPathComponent("runner")
        try fm.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try "".write(to: bin, atomically: true, encoding: .utf8)

        let launcher = RuntimeLauncher()

        let easy = GameEntry(
            title: "Easy", rootPath: gameDir.path, engine: .rpgMaker2k, preferredBackend: .easyRPG,
            customEnvironment: ["CUSTOM_TEST": "yes"],
            engineOverrides: EngineLaunchOverrides(easyRPG: EasyRPGOverrides(disableAudio: true, disableRTP: true))
        )
        let easyPlan = try launcher.buildLaunchPlan(for: easy, runtimeURL: bin, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(easyPlan.arguments.contains("--no-audio"))
        #expect(easyPlan.arguments.contains("--disable-rtp"))
        #expect(easyPlan.environment["CUSTOM_TEST"] == "yes")

        let krkr = GameEntry(
            title: "Krkr", rootPath: gameDir.path, engine: .kirikiri, preferredBackend: .kirikiriSDL2,
            engineOverrides: EngineLaunchOverrides(kirikiriSDL2: KirikiriSDL2Overrides(renderer: "software", highDPI: false))
        )
        let krkrPlan = try launcher.buildLaunchPlan(for: krkr, runtimeURL: bin, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(krkrPlan.environment["SDL_RENDER_DRIVER"] == "software")
        #expect(krkrPlan.environment["SDL_VIDEO_HIGHDPI_DISABLED"] == "1")

        let renpy = GameEntry(
            title: "Ren", rootPath: gameDir.path, engine: .renpy, preferredBackend: .renpySDK,
            engineOverrides: EngineLaunchOverrides(renpy: RenpyOverrides(renderer: .gles2, glVSync: false, performanceTest: true))
        )
        let renpyPlan = try launcher.buildLaunchPlan(for: renpy, runtimeURL: bin, saveDirectoryURL: saveDir, configDirectoryURL: cfgDir)
        #expect(renpyPlan.environment["RENPY_RENDERER"] == "gles2")
        #expect(renpyPlan.environment["RENPY_GL_VSYNC"] == "0")
        #expect(renpyPlan.environment["RENPY_PERFORMANCE_TEST"] == "1")
    }

    @Test("SettingsBackupCodec v2 round-trips customEnvironment and expanded GlobalRuntimeDefaults")
    func testBackupV2RoundTripsCustomEnvAndExpandedDefaults() throws {
        var defaults = GlobalRuntimeDefaults()
        defaults.mkxpZFrameSkip = true
        defaults.mkxpZSolidFonts = true
        defaults.kirikiriRenderer = "metal"
        defaults.nwjsIsolateUserDataDir = false
        defaults.webEnableAudioSiblingFallback = false

        let game = GameEntry(
            title: "EnvGame",
            rootPath: "/tmp/envgame",
            engine: .kirikiri,
            preferredBackend: .kirikiriSDL2,
            customEnvironment: ["SDL_VIDEODRIVER": "cocoa"]
        )
        let snap = HakuPlaySettingsSnapshot(
            appLanguage: .zhHans,
            hasCompletedOnboarding: true,
            keepResidentInMenuBar: true,
            confirmQuitWithRunningGames: true,
            defaultGameSpeed: 1.0,
            defaultGameVolume: 1.0,
            defaultStartMuted: false,
            autoSnapshotBeforeTrainer: true,
            autoCheckAppUpdates: true,
            autoDownloadAppUpdates: true,
            popoverWidgets: HakuPopoverLayoutPreset.fullLauncher.widgets,
            popoverWidgetSpans: [:],
            popoverCustomWidth: 0,
            popoverCustomHeight: 0,
            catalogSources: [],
            runtimeDefaults: defaults
        )
        let env = HakuPlayBackupEnvelope(appEdition: "Test", appVersion: "0.9.1", settings: snap, gameRecipes: [GameRecipeBackup(from: game)])
        let data = try SettingsBackupCodec.encodeBackup(envelope: env)
        let decoded = try SettingsBackupCodec.decodeBackup(from: data)
        #expect(decoded.settings.runtimeDefaults?.mkxpZFrameSkip == true)
        #expect(decoded.settings.runtimeDefaults?.kirikiriRenderer == "metal")
        #expect(decoded.settings.runtimeDefaults?.nwjsIsolateUserDataDir == false)
        #expect(decoded.settings.runtimeDefaults?.webEnableAudioSiblingFallback == false)
        #expect(decoded.gameRecipes?.first?.customEnvironment == ["SDL_VIDEODRIVER": "cocoa"])
    }

    @Test("SettingsSearchCatalog surfaces advanced runtime entries only when advanced mode is enabled")
    func testSearchCatalogFiltersAdvancedRuntimes() {
        #expect(!SettingsSearchCatalog.search("frameskip", includeAdvanced: false).contains { $0.id == .mkxpZFrameSkip })
        #expect(SettingsSearchCatalog.search("frameskip", includeAdvanced: true).contains { $0.id == .mkxpZFrameSkip })
        #expect(SettingsSearchCatalog.search("user-data-dir", includeAdvanced: true).contains { $0.id == .nwjsIsolateProfile })
        #expect(SettingsSearchCatalog.search("音频回退", includeAdvanced: true).contains { $0.id == .webAudioSiblingFallback })
    }
}
