import Foundation
import Testing
@testable import HakuCore

@Suite("Stage P2 Layered Overrides, Wine Container Inspection & Anti-Pollution")
struct Stage2OverridesTests {
    @Test("Four-layer config inheritance resolves global defaults, per-game overrides, and reset cleanly")
    func testLayeredResolutionAndReset() {
        var globals = GlobalRuntimeDefaults()
        globals.wineMouseWarpOverride = .force
        globals.wineWindowsVersion = .win7
        globals.easyRPGPauseOnFocusLost = true
        globals.mkxpZSmoothScaling = false

        var game = GameEntry(title: "Test RPG", rootPath: "/tmp", engine: .windowsNative, preferredBackend: .microWine)
        let inherited = GameLaunchConfigResolver.resolve(
            game: game,
            globalEnhancementMode: .automatic,
            globalEnhancementLimit: .medium,
            globalSpeed: 1.5,
            globalVolume: 0.7,
            globalStartMuted: true,
            runtimeDefaults: globals
        )
        #expect(inherited.enhancementMode == .automatic)
        #expect(inherited.enhancementModeSource == .runtimeDefault)
        #expect(inherited.enhancementLimit == .medium)
        #expect(inherited.speed == 1.5)
        #expect(inherited.volume == 0.7)
        #expect(inherited.startMuted == true)
        #expect(inherited.effectiveMouseWarp == .force)
        #expect(inherited.mouseWarpSource == .runtimeDefault)
        #expect(inherited.wineConfig.windowsVersion == .win7)
        #expect(inherited.easyRPGPauseOnFocusLost == true)
        #expect(inherited.mkxpZSmoothScaling == false)

        game.enhancementModeOverride = .pixel
        game.enhancementLimitOverride = .compact
        game.defaultSpeed = 2.0
        game.startMuted = false
        game.wineConfig = WineGameConfig(mouseWarpOverride: .disable)
        game.engineOverrides = EngineLaunchOverrides(
            easyRPG: EasyRPGOverrides(pauseOnFocusLost: false, vsync: false, fpsLimit: 90),
            mkxpZ: MkxpZOverrides(smoothScaling: true, vsync: false, fixedAspectRatio: false)
        )
        let overridden = GameLaunchConfigResolver.resolve(
            game: game,
            globalEnhancementMode: .automatic,
            globalEnhancementLimit: .medium,
            globalSpeed: 1.5,
            globalVolume: 0.7,
            globalStartMuted: true,
            runtimeDefaults: globals
        )
        #expect(overridden.enhancementMode == .pixel)
        #expect(overridden.enhancementModeSource == .gameOverride)
        #expect(overridden.enhancementLimit == .compact)
        #expect(overridden.speed == 2.0)
        #expect(overridden.startMuted == false)
        #expect(overridden.effectiveMouseWarp == .disable)
        #expect(overridden.mouseWarpSource == .gameOverride)
        #expect(overridden.easyRPGPauseOnFocusLost == false)
        #expect(overridden.easyRPGVSync == false)
        #expect(overridden.easyRPGFPSLimit == 90)
        #expect(overridden.mkxpZSmoothScaling == true)
        #expect(overridden.mkxpZVSync == false)
        #expect(overridden.mkxpZFixedAspectRatio == false)
    }

    @Test("DLL override parser accurately identifies explicit dinput state")
    func testDLLOverrideParsing() {
        let parsed = GameLaunchConfigResolver.parseDLLOverrides("winemenubuilder.exe=d; dinput,dinput8 = n,b ; foo=b")
        #expect(parsed.count == 4)
        #expect(parsed.contains { $0.module == "dinput" && $0.mode == "n,b" })
        #expect(parsed.contains { $0.module == "dinput8" && $0.mode == "n,b" })

        let krkr = GameEntry(title: "KiriKiri", rootPath: "/tmp", engine: .kirikiri, preferredBackend: .microWine)
        #expect(GameLaunchConfigResolver.isDirectInputDisabled(game: krkr, dllOverrides: "") == true)
        #expect(GameLaunchConfigResolver.isDirectInputDisabled(game: krkr, dllOverrides: "mydinputhelper=n") == true)
        #expect(GameLaunchConfigResolver.isDirectInputDisabled(game: krkr, dllOverrides: "dinput8=n,b") == false)
        #expect(GameLaunchConfigResolver.isDirectInputDisabled(game: krkr, dllOverrides: "dinput=d;dinput8=d") == true)

        let rgss = GameEntry(title: "RGSS", rootPath: "/tmp", engine: .rpgMakerRGSS, preferredBackend: .microWine)
        #expect(GameLaunchConfigResolver.isDirectInputDisabled(game: rgss, dllOverrides: "") == false)
        #expect(GameLaunchConfigResolver.isDirectInputDisabled(game: rgss, dllOverrides: "dinput=d;dinput8=d") == true)
    }

    @Test("Container inspection prevents same-exe collision, pins isolated prefixes, detects dual save branches, and protects non-empty dirs")
    func testContainerInspectionAndAntiPollution() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("Stage2Container-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }

        let gameADir = root.appendingPathComponent("GameA", isDirectory: true)
        let gameBDir = root.appendingPathComponent("GameB", isDirectory: true)
        try fm.createDirectory(at: gameADir, withIntermediateDirectories: true)
        try fm.createDirectory(at: gameBDir, withIntermediateDirectories: true)
        try Data("MZ".utf8).write(to: gameADir.appendingPathComponent("Game.exe"))
        try Data("MZ".utf8).write(to: gameBDir.appendingPathComponent("Game.exe"))

        let gameA = GameEntry(
            id: UUID(),
            title: "Alpha Game.exe",
            rootPath: gameADir.path,
            engine: .windowsNative,
            preferredBackend: .microWine,
            entryRelativePath: "Game.exe"
        )
        let gameB = GameEntry(
            id: UUID(),
            title: "Beta Game.exe",
            rootPath: gameBDir.path,
            engine: .windowsNative,
            preferredBackend: .microWine,
            entryRelativePath: "Game.exe"
        )

        let saveMgr = SaveManager(baseDirectoryURL: root.appendingPathComponent("AppSupport", isDirectory: true))
        let mgr = MicroWineManager(saveManager: saveMgr, hardware: HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.0", isRosettaInstalled: true))

        // Provision default prefix with a save file
        let sharedSaveDir = mgr.defaultPrefixURL.appendingPathComponent("drive_c/users/crossover/AppData/Roaming/Save", isDirectory: true)
        try fm.createDirectory(at: mgr.defaultPrefixURL.appendingPathComponent("drive_c", isDirectory: true), withIntermediateDirectories: true)
        try fm.createDirectory(at: sharedSaveDir, withIntermediateDirectories: true)
        try Data("{\"win\":1}".utf8).write(to: mgr.defaultPrefixURL.appendingPathComponent(MicroWineManager.prefixMarkerFilename))
        try Data("sharedsave".utf8).write(to: sharedSaveDir.appendingPathComponent("save01.dat"))

        // 1) Same .exe conflict detected even while gameA resolves to default when idle
        let inspA = mgr.inspectContainer(for: gameA, allGames: [gameA, gameB], activePrefixPaths: [])
        #expect(inspA.sameExeNameConflicts == ["Beta Game.exe"])
        #expect(inspA.resolvedExeBasename == "Game.exe")
        #expect(inspA.resolvedPrefixURL == mgr.defaultPrefixURL)
        #expect(inspA.bindingReason == .sharedDefault)

        // 2) Refuse cloning while default prefix is actively in use; refuse deleting non-empty destination
        let nonEmptyDest = mgr.isolatedPrefixURL(for: gameA)
        try fm.createDirectory(at: nonEmptyDest, withIntermediateDirectories: true)
        try Data("keepme".utf8).write(to: nonEmptyDest.appendingPathComponent("important.txt"))
        #expect(mgr.cloneDefaultPrefixIfPossible(to: nonEmptyDest, activePrefixPaths: []) == false)
        #expect(fm.fileExists(atPath: nonEmptyDest.appendingPathComponent("important.txt").path))

        let cleanDest = mgr.isolatedPrefixURL(for: gameB)
        #expect(mgr.cloneDefaultPrefixIfPossible(to: cleanDest, activePrefixPaths: [mgr.defaultPrefixURL.path]) == false)
        #expect(mgr.cloneDefaultPrefixIfPossible(to: cleanDest, activePrefixPaths: []) == true)

        // 3) Once isolated prefix exists on disk, gameB stays deterministically pinned even if prefixMode == .shared and nothing else is running
        let inspBPinned = mgr.inspectContainer(for: gameB, allGames: [gameA, gameB], activePrefixPaths: [])
        #expect(inspBPinned.resolvedPrefixURL == cleanDest)
        #expect(inspBPinned.bindingReason == .existingIsolatedPrefixPinned)
        #expect(inspBPinned.hasDualPrefixSaveBranch == true)

        // 4) Registry divergence automatically isolates even without an existing isolated prefix
        var gameC = GameEntry(title: "Win7 Game", rootPath: gameADir.path, engine: .windowsNative, preferredBackend: .microWine)
        gameC.wineConfig = WineGameConfig(windowsVersion: .win7, mouseWarpOverride: .force)
        let inspC = mgr.inspectContainer(for: gameC, allGames: [gameC], activePrefixPaths: [])
        #expect(inspC.resolvedPrefixURL == mgr.isolatedPrefixURL(for: gameC))
        #expect(inspC.bindingReason == .registryDivergenceIsolation)
    }

    @Test("Managed registry delta sync detects version/retina/mouseWarp changes")
    func testManagedRegistryDeltaSync() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("Stage2Reg-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }

        let saveMgr = SaveManager(baseDirectoryURL: root)
        let mgr = MicroWineManager(saveManager: saveMgr)
        let prefix = mgr.defaultPrefixURL
        try fm.createDirectory(at: prefix.appendingPathComponent("drive_c", isDirectory: true), withIntermediateDirectories: true)

        let markerJSON = """
        {
          "createdAt": "2026-12-20T00:00:00Z",
          "mouseWarpOverride": "disable",
          "retinaMode": false,
          "schemaVersion": \(MicroWineManager.currentPrefixSchemaVersion),
          "windowsVersion": "win10"
        }
        """
        try Data(markerJSON.utf8).write(to: prefix.appendingPathComponent(MicroWineManager.prefixMarkerFilename))

        let matchingCfg = WineGameConfig(windowsVersion: .win10, enableRetinaMode: false, mouseWarpOverride: .disable)
        #expect(mgr.needsManagedRegistrySync(at: prefix, config: matchingCfg) == false)

        let changedCfg = WineGameConfig(windowsVersion: .win7, enableRetinaMode: true, mouseWarpOverride: .force)
        #expect(mgr.needsManagedRegistrySync(at: prefix, config: changedCfg) == true)

        let delta = MicroWineManager.buildManagedRegistryDeltaFile(config: changedCfg)
        #expect(delta.contains("\"Version\"=\"win7\""))
        #expect(delta.contains("\"RetinaMode\"=\"y\""))
        #expect(delta.contains("\"MouseWarpOverride\"=\"force\""))
    }

    @Test("RuntimeLauncher emits verified per-engine args, env vars, and space-safe customArguments")
    func testRuntimeLauncherEngineOverrides() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("Stage2Launch-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let gameDir = root.appendingPathComponent("Game", isDirectory: true)
        try fm.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try Data("MZ".utf8).write(to: gameDir.appendingPathComponent("Game.exe"))
        let saveMgr = SaveManager(baseDirectoryURL: root.appendingPathComponent("Support", isDirectory: true))
        let launcher = RuntimeLauncher()
        let hw = HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.0", isRosettaInstalled: true)
        let fakeExe = URL(fileURLWithPath: "/usr/bin/true")

        // EasyRPG overrides + space-preserving customArguments
        let g2k = GameEntry(
            title: "2k",
            rootPath: gameDir.path,
            engine: .rpgMaker2k,
            customArguments: ["--title", "My Game Title"],
            engineOverrides: EngineLaunchOverrides(easyRPG: EasyRPGOverrides(pauseOnFocusLost: true, vsync: false, fpsLimit: 120))
        )
        let p2k = try launcher.buildLaunchPlan(for: g2k, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: g2k.id), configDirectoryURL: saveMgr.configDirectory(for: g2k.id), hardware: hw, saveManager: saveMgr)
        #expect(p2k.arguments.contains("--pause-focus-lost"))
        #expect(p2k.arguments.contains("--no-vsync"))
        #expect(p2k.arguments.contains("--fps-limit"))
        #expect(p2k.arguments.contains("120"))
        #expect(p2k.arguments.contains("My Game Title"))

        // mkxp-z overrides
        let gMkxp = GameEntry(
            title: "XP",
            rootPath: gameDir.path,
            engine: .rpgMakerRGSS,
            engineOverrides: EngineLaunchOverrides(mkxpZ: MkxpZOverrides(smoothScaling: false, vsync: false, fixedAspectRatio: false))
        )
        let pMkxp = try launcher.buildLaunchPlan(for: gMkxp, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: gMkxp.id), configDirectoryURL: saveMgr.configDirectory(for: gMkxp.id), hardware: hw, saveManager: saveMgr)
        let mkxpObj = try JSONSerialization.jsonObject(with: Data(contentsOf: pMkxp.generatedConfigURL!)) as? [String: Any]
        #expect(mkxpObj?["smoothScaling"] as? Int == 0)
        #expect(mkxpObj?["vsync"] as? Bool == false)
        #expect(mkxpObj?["fixedAspectRatio"] as? Bool == false)

        // ONScripter-Yuri
        let gONS = GameEntry(
            title: "ONS",
            rootPath: gameDir.path,
            engine: .onscripter,
            engineOverrides: EngineLaunchOverrides(onscripter: ONScripterOverrides(renderFontOutline: true, wheelDownAdvance: true, disableVideo: true))
        )
        let pONS = try launcher.buildLaunchPlan(for: gONS, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: gONS.id), configDirectoryURL: saveMgr.configDirectory(for: gONS.id), hardware: hw, saveManager: saveMgr)
        #expect(pONS.arguments.contains("--render-font-outline"))
        #expect(pONS.arguments.contains("--enable-wheeldown-advance"))
        #expect(pONS.arguments.contains("--no-video"))

        // Ruffle
        let gFlash = GameEntry(
            title: "Flash",
            rootPath: gameDir.path,
            engine: .flash,
            entryRelativePath: "game.swf",
            engineOverrides: EngineLaunchOverrides(ruffle: RuffleOverrides(quality: .best, scaleMode: .exactFit, powerPreference: .high))
        )
        let pFlash = try launcher.buildLaunchPlan(for: gFlash, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: gFlash.id), configDirectoryURL: saveMgr.configDirectory(for: gFlash.id), hardware: hw, saveManager: saveMgr)
        #expect(pFlash.arguments.contains("best"))
        #expect(pFlash.arguments.contains("exact-fit"))
        #expect(pFlash.arguments.contains("high"))

        // Ren'Py
        let gRenpy = GameEntry(
            title: "Renpy",
            rootPath: gameDir.path,
            engine: .renpy,
            engineOverrides: EngineLaunchOverrides(renpy: RenpyOverrides(renderer: .gles2))
        )
        let pRenpy = try launcher.buildLaunchPlan(for: gRenpy, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: gRenpy.id), configDirectoryURL: saveMgr.configDirectory(for: gRenpy.id), hardware: hw, saveManager: saveMgr)
        #expect(pRenpy.environment["RENPY_RENDERER"] == "gles2")

        // NW.js
        let gNW = GameEntry(
            title: "NW",
            rootPath: gameDir.path,
            engine: .rpgMakerMV,
            preferredBackend: .nwjs,
            engineOverrides: EngineLaunchOverrides(nwjs: NWJSOverrides(disableGPU: true))
        )
        let pNW = try launcher.buildLaunchPlan(for: gNW, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: gNW.id), configDirectoryURL: saveMgr.configDirectory(for: gNW.id), hardware: hw, saveManager: saveMgr)
        #expect(pNW.arguments.contains("--disable-gpu"))

        // Micro-Wine DXMT_CONFIG when DXMT installed and selected
        try fm.createDirectory(at: saveMgr.dxmtRootURL.appendingPathComponent("x86_64-windows", isDirectory: true), withIntermediateDirectories: true)
        try Data().write(to: saveMgr.dxmtRootURL.appendingPathComponent("x86_64-windows/d3d11.dll"))
        let gWine = GameEntry(
            title: "3D Game",
            rootPath: gameDir.path,
            engine: .windowsNative,
            preferredBackend: .microWine,
            wineConfig: WineGameConfig(graphicsBackend: .dxmt, dxmtConfigOverride: "d3d11.preferredMaxFrameRate=60")
        )
        let pWine = try launcher.buildLaunchPlan(for: gWine, runtimeURL: fakeExe, saveDirectoryURL: saveMgr.saveDirectory(for: gWine.id), configDirectoryURL: saveMgr.configDirectory(for: gWine.id), hardware: hw, saveManager: saveMgr)
        #expect(pWine.environment["DXMT_CONFIG"] == "d3d11.preferredMaxFrameRate=60")
    }

    @MainActor
    @Test("SettingsBackupCodec matches by UUID first, skips ambiguous duplicate titles on legacy backups, and round-trips runtimeDefaults")
    func testBackupUUIDMatchingAndDuplicateSafety() throws {
        let suiteA = "io.github.hakuplay.p2.a.\(UUID().uuidString)"
        let suiteB = "io.github.hakuplay.p2.b.\(UUID().uuidString)"
        let defA = UserDefaults(suiteName: suiteA)!
        let defB = UserDefaults(suiteName: suiteB)!
        defer {
            defA.removePersistentDomain(forName: suiteA)
            defB.removePersistentDomain(forName: suiteB)
        }

        let src = AppSettings(defaults: defA)
        src.runtimeDefaults.wineMouseWarpOverride = .force
        src.runtimeDefaults.easyRPGPauseOnFocusLost = true

        let idA = UUID()
        let idB = UUID()
        let gameA = GameEntry(
            id: idA,
            title: "Duplicate Title",
            rootPath: "/tmp/a",
            engine: .windowsNative,
            preferredBackend: .microWine,
            customArguments: ["--lang=jp"],
            enhancementModeOverride: .pixel,
            enhancementLimitOverride: .compact,
            engineOverrides: EngineLaunchOverrides(easyRPG: EasyRPGOverrides(fpsLimit: 75))
        )
        let gameB = GameEntry(id: idB, title: "Duplicate Title", rootPath: "/tmp/b", engine: .windowsNative, preferredBackend: .microWine)

        let data = try src.exportBackupData(edition: "Apple Silicon", appVersion: "0.9.1", translationSettings: nil, games: [gameA])
        let dst = AppSettings(defaults: defB)
        var trans = TranslationSettings()
        let (summary, updated) = try dst.importBackupData(data, translationSettings: &trans, existingGames: [gameA, gameB])
        #expect(dst.runtimeDefaults.wineMouseWarpOverride == .force)
        #expect(dst.runtimeDefaults.easyRPGPauseOnFocusLost == true)
        #expect(summary.matchedGameRecipeCount == 1)
        #expect(updated.count == 1)
        #expect(updated[0].id == idA)
        #expect(updated[0].customArguments == ["--lang=jp"])
        #expect(updated[0].enhancementModeOverride == .pixel)
        #expect(updated[0].engineOverrides?.easyRPG?.fpsLimit == 75)

        // Legacy ID-less backup must NOT guess between two games with the same title
        var legacyEnvelope = try SettingsBackupCodec.decodeBackup(from: data)
        if var r = legacyEnvelope.gameRecipes?.first {
            r.gameID = nil
            legacyEnvelope.gameRecipes = [r]
        }
        let legacyData = try SettingsBackupCodec.encodeBackup(envelope: legacyEnvelope)
        let (legacySummary, legacyUpdated) = try dst.importBackupData(legacyData, translationSettings: &trans, existingGames: [gameA, gameB])
        #expect(legacySummary.matchedGameRecipeCount == 0)
        #expect(legacyUpdated.isEmpty)
    }
}
