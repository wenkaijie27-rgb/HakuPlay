import Foundation
import Testing
@testable import HakuCore

@Suite("Micro-Wine Tier 3 & Performance Optimization Tests")
struct MicroWineAndPerfTests {
    private func makeTempDir(prefix: String = "HakuWineTest") throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Decodes legacy winePlanned/tier3Planned and omitted wineConfig cleanly")
    func backwardCompatibleDecoding() throws {
        let legacyJSON = Data("""
        {
          "id": "11111111-1111-1111-1111-111111111111",
          "title": "Legacy Wolf Game",
          "rootPath": "/tmp/wolf",
          "engine": "windowsNative",
          "preferredBackend": "winePlanned",
          "localePreset": "auto",
          "encodingPreference": "auto",
          "customArguments": [],
          "warnings": [],
          "isFavorite": false,
          "playTimeSeconds": 0,
          "addedAt": "2026-01-01T00:00:00Z"
        }
        """.utf8)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(GameEntry.self, from: legacyJSON)
        #expect(decoded.preferredBackend == .microWine)
        #expect(decoded.wineConfig == nil)

        let tierData = Data("\"tier3Planned\"".utf8)
        let decodedTier = try JSONDecoder().decode(EngineTier.self, from: tierData)
        #expect(decodedTier == .tier3Windows)
    }

    @Test("Selects Gcenx wine-staging macOS x64 asset for Micro-Wine on Apple Silicon and Intel")
    func selectsMicroWineStagingAsset() {
        let assets = [
            ReleaseAsset(name: "wine-devel-11.23-macos-x64.tar.xz", downloadURL: URL(string: "https://example.com/devel.tar.xz")!),
            ReleaseAsset(name: "wine-staging-11.23-macos-x64.tar.xz", downloadURL: URL(string: "https://example.com/staging.tar.xz")!),
            ReleaseAsset(name: "wine-staging-11.23-linux-x64.tar.xz", downloadURL: URL(string: "https://example.com/linux.tar.xz")!)
        ]

        let armPick = RuntimeInstallCatalog.selectBestAsset(from: assets, backend: .microWine, preferARM64: true)
        #expect(armPick?.name == "wine-staging-11.23-macos-x64.tar.xz")

        let intelPick = RuntimeInstallCatalog.selectBestAsset(from: assets, backend: .microWine, preferARM64: false)
        #expect(intelPick?.name == "wine-staging-11.23-macos-x64.tar.xz")
    }

    @Test("RuntimeRegistry resolves Wine Staging .app nested Contents/Resources/wine/bin/wine")
    func resolvesWineBundleExecutable() throws {
        let root = try makeTempDir(prefix: "HakuWineBundle")
        defer { try? FileManager.default.removeItem(at: root) }

        let runtimesRoot = root.appendingPathComponent("Runtimes", isDirectory: true)
        let wineBinDir = runtimesRoot
            .appendingPathComponent("microWine/Wine Staging.app/Contents/Resources/wine/bin", isDirectory: true)
        let macOSDir = runtimesRoot
            .appendingPathComponent("microWine/Wine Staging.app/Contents/MacOS", isDirectory: true)

        try FileManager.default.createDirectory(at: wineBinDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: macOSDir, withIntermediateDirectories: true)

        let fakeMacOSLauncher = macOSDir.appendingPathComponent("Wine Staging")
        try Data("#!/bin/sh\n".utf8).write(to: fakeMacOSLauncher)
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: fakeMacOSLauncher.path)

        let fakeWineBin = wineBinDir.appendingPathComponent("wine")
        try Data("#!/bin/sh\n".utf8).write(to: fakeWineBin)
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: fakeWineBin.path)

        let resolved = RuntimeRegistry(runtimesRootURL: runtimesRoot).resolve(.microWine)
        #expect(resolved.isAvailable == true)
        #expect(resolved.executableURL?.standardizedFileURL == fakeWineBin.standardizedFileURL)
    }

    @Test("MicroWineManager configures ja_JP locale, DXMT overrides, virtual desktop, and CJK fonts registry")
    func buildsWineEnvArgsAndCJKRegistry() throws {
        let base = try makeTempDir(prefix: "HakuWineEnv")
        defer { try? FileManager.default.removeItem(at: base) }

        let saveMgr = SaveManager(baseDirectoryURL: base)
        let hw = HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.2", isRosettaInstalled: true)
        let wineMgr = MicroWineManager(saveManager: saveMgr, hardware: hw)

        // Create fake wine binary + fake DXMT installation
        let wineExe = base.appendingPathComponent("wine/bin/wine")
        try FileManager.default.createDirectory(at: wineExe.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n".utf8).write(to: wineExe)

        let dxmtWin64 = saveMgr.dxmtRootURL.appendingPathComponent("x86_64-windows", isDirectory: true)
        try FileManager.default.createDirectory(at: dxmtWin64, withIntermediateDirectories: true)
        try Data([0x4D, 0x5A]).write(to: dxmtWin64.appendingPathComponent("d3d11.dll"))

        let gameDir = base.appendingPathComponent("MyVN", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        let targetExe = gameDir.appendingPathComponent("Game.exe")
        try Data([0x4D, 0x5A]).write(to: targetExe)

        let config = WineGameConfig(
            graphicsBackend: .auto,
            prefixMode: .isolated,
            windowsVersion: .win10,
            enableESync: true,
            enableRetinaMode: true,
            virtualDesktop: "1280x720",
            dllOverrides: "dinput8=n,b"
        )
        let game = GameEntry(
            title: "Test VN",
            rootPath: gameDir.path,
            engine: .windowsNative,
            subEngineDetail: "Artemis Engine",
            preferredBackend: .microWine,
            entryRelativePath: "Game.exe",
            wineConfig: config
        )

        let prefixURL = wineMgr.prefixURL(for: game)
        #expect(prefixURL.lastPathComponent == "game-\(game.id.uuidString)")

        let built = wineMgr.buildLaunchEnvironmentAndArgs(
            for: game,
            wineExecutable: wineExe,
            targetExeURL: targetExe,
            prefixURL: prefixURL,
            saveDirectoryURL: try saveMgr.saveDirectory(for: game.id)
        )

        #expect(built.environment["WINEPREFIX"] == prefixURL.path)
        #expect(built.environment["WINEARCH"] == "win64")
        #expect(built.environment["WINEESYNC"] == "1")
        #expect(built.environment["LC_ALL"] == "ja_JP.UTF-8")
        #expect(built.environment["WINEDLLOVERRIDES"]?.contains("winemenubuilder.exe=d") == true)
        // Auto mode skips DXMT for classic 2D VN engines like Artemis, but enables it for 3D/Unity or explicit .dxmt
        #expect(built.environment["WINEDLLOVERRIDES"]?.contains("d3d11,d3d10core,dxgi=n,b") == false)

        var unityGame = game
        unityGame.subEngineDetail = "Unity (Windows x86/x64)"
        let unityBuilt = wineMgr.buildLaunchEnvironmentAndArgs(
            for: unityGame,
            wineExecutable: wineExe,
            targetExeURL: targetExe,
            prefixURL: prefixURL,
            saveDirectoryURL: try saveMgr.saveDirectory(for: game.id)
        )
        #expect(unityBuilt.environment["WINEDLLOVERRIDES"]?.contains("d3d11,d3d10core,dxgi=n,b") == true)
        #expect(built.environment["WINEDLLOVERRIDES"]?.contains("dinput8=n,b") == true)
        #expect(built.arguments == ["explorer", "/desktop=Playfolio,1280x720", targetExe.path])

        let reg = MicroWineManager.buildPrefixRegistryFile(config: config)
        #expect(reg.contains("\"RetinaMode\"=\"y\""))
        #expect(reg.contains("\"MS PGothic\"=\"Hiragino Sans\""))
        #expect(reg.contains("\"SimSun\"=\"Arial Unicode MS\""))
        #expect(reg.contains("\"SimHei\"=\"Heiti SC\""))
    }

    @Test("EngineFingerprinter ranks primary Windows .exe, supports standalone .exe import, and detects Yu-Ris / CatSystem2")
    func windowsEngineDetectionAndExeRanking() throws {
        let root = try makeTempDir(prefix: "HakuExeRank")
        defer { try? FileManager.default.removeItem(at: root) }

        // Folder with unins000.exe, config.exe, and Game.exe -> Game.exe wins
        let yurisDir = root.appendingPathComponent("YurisTitle", isDirectory: true)
        try FileManager.default.createDirectory(at: yurisDir, withIntermediateDirectories: true)
        try Data([0x59, 0x50, 0x46]).write(to: yurisDir.appendingPathComponent("pac01.ypf"))
        try Data([0x4D, 0x5A]).write(to: yurisDir.appendingPathComponent("unins000.exe"))
        try Data([0x4D, 0x5A]).write(to: yurisDir.appendingPathComponent("config.exe"))
        try Data([0x4D, 0x5A]).write(to: yurisDir.appendingPathComponent("Game.exe"))

        let yurisResult = try EngineFingerprinter().detect(at: yurisDir)
        #expect(yurisResult.engine == .windowsNative)
        #expect(yurisResult.subEngineDetail == "Yu-Ris Engine")
        #expect(yurisResult.entryRelativePath == "Game.exe")
        #expect(yurisResult.recommendedBackend == .microWine)
        #expect(yurisResult.suggestedEncoding == .shiftJIS)

        // CatSystem2
        let cs2Dir = root.appendingPathComponent("CS2Title", isDirectory: true)
        try FileManager.default.createDirectory(at: cs2Dir, withIntermediateDirectories: true)
        try Data([0x4D, 0x5A]).write(to: cs2Dir.appendingPathComponent("cs2.exe"))
        let cs2Result = try EngineFingerprinter().detect(at: cs2Dir)
        #expect(cs2Result.subEngineDetail == "CatSystem2")
        #expect(cs2Result.entryRelativePath == "cs2.exe")

        // Direct .exe file import
        let directExe = yurisDir.appendingPathComponent("Game.exe")
        let directRes = try EngineFingerprinter().detect(at: directExe)
        #expect(directRes.recommendedBackend == .microWine)
        #expect(directRes.entryRelativePath == "Game.exe")
    }

    @Test("RuntimeLauncher builds valid Micro-Wine LaunchPlan and guards missing runtime/exe")
    func launcherBuildsMicroWinePlan() throws {
        let base = try makeTempDir(prefix: "HakuWineLaunch")
        defer { try? FileManager.default.removeItem(at: base) }

        let gameDir = base.appendingPathComponent("ArtemisGame", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try Data([0x70, 0x66]).write(to: gameDir.appendingPathComponent("root.pfs"))

        let game = GameEntry(title: "Artemis", rootPath: gameDir.path, engine: .windowsNative, preferredBackend: .microWine)
        let saveMgr = SaveManager(baseDirectoryURL: base)
        let hw = HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.2", isRosettaInstalled: true)
        let launcher = RuntimeLauncher()
        let fakeWine = URL(fileURLWithPath: "/usr/bin/true")

        // Missing executable error when no .exe exists in gameDir
        #expect(throws: LaunchError.self) {
            _ = try launcher.buildLaunchPlan(
                for: game,
                runtimeURL: fakeWine,
                saveDirectoryURL: try saveMgr.saveDirectory(for: game.id),
                configDirectoryURL: try saveMgr.configDirectory(for: game.id),
                hardware: hw,
                saveManager: saveMgr
            )
        }

        // Now add Start.exe and succeed
        try Data([0x4D, 0x5A]).write(to: gameDir.appendingPathComponent("Start.exe"))
        let plan = try launcher.buildLaunchPlan(
            for: game,
            runtimeURL: fakeWine,
            saveDirectoryURL: try saveMgr.saveDirectory(for: game.id),
            configDirectoryURL: try saveMgr.configDirectory(for: game.id),
            hardware: hw,
            saveManager: saveMgr
        )
        #expect(plan.backend == .microWine)
        #expect(plan.executableURL == fakeWine)
        #expect(plan.arguments.contains { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path == gameDir.appendingPathComponent("Start.exe").resolvingSymlinksInPath().path })
    }

    @Test("mkxp-z resolves macOS bundle default root, isolates per-game mkxp.json launcher, and RGSS supports Micro-Wine")
    func mkxpDefaultRootAndRGSSFallback() throws {
        let base = try makeTempDir(prefix: "HakuMkxpRoot")
        defer { try? FileManager.default.removeItem(at: base) }

        let mkxpDir = base.appendingPathComponent("Runtimes/mkxpZ", isDirectory: true)
        let bundleExe = mkxpDir.appendingPathComponent("mkxp-z.aarch64.app/Contents/MacOS/bundle_mkxp-z")
        try FileManager.default.createDirectory(at: bundleExe.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([0xCF, 0xFA, 0xED, 0xFE]).write(to: bundleExe)

        #expect(RuntimeLauncher.resolveMkxpDefaultRoot(for: bundleExe).standardizedFileURL == mkxpDir.standardizedFileURL)

        let gameDir = base.appendingPathComponent("ArenaGame", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir.appendingPathComponent("System"), withIntermediateDirectories: true)
        // GBK Game.ini with fullwidth colon 0xA3 0xBA ('：')
        let gbkHeader = Data("[Game]\r\nTitle=God of Arena".utf8) + Data([0xA3, 0xBA]) + Data("last man stand V1.8\r\n".utf8)
        try gbkHeader.write(to: gameDir.appendingPathComponent("Game.ini"))
        try Data([0x52, 0x47, 0x53, 0x53]).write(to: gameDir.appendingPathComponent("Game.rgss3a"))
        try Data([0x4D, 0x5A]).write(to: gameDir.appendingPathComponent("System/CAMouse.dll"))

        let detected = try EngineFingerprinter().detect(at: gameDir)
        #expect(detected.titleCaseOrRaw == "God of Arena：last man stand V1.8")
        #expect(!detected.warnings.isEmpty)
        #expect(GameEngine.rpgMakerRGSS.supportedBackends.contains(.microWine))

        let saveMgr = SaveManager(baseDirectoryURL: base)
        let cfgDir = try saveMgr.configDirectory(for: detected.suggestedTitle.hashValue == 0 ? UUID() : UUID())
        let game = GameEntry(title: detected.suggestedTitle, rootPath: gameDir.path, engine: .rpgMakerRGSS, entryRelativePath: "Game.ini")
        let plan = try RuntimeLauncher().buildLaunchPlan(
            for: game,
            runtimeURL: bundleExe,
            saveDirectoryURL: try saveMgr.saveDirectory(for: game.id),
            configDirectoryURL: cfgDir,
            hardware: HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.2", isRosettaInstalled: true),
            saveManager: saveMgr
        )
        let sharedCfg = mkxpDir.appendingPathComponent("mkxp.json")
        #expect(!FileManager.default.fileExists(atPath: sharedCfg.path))
        let isolatedCfg = cfgDir.appendingPathComponent("mkxp_launcher/mkxp.json")
        #expect(FileManager.default.fileExists(atPath: isolatedCfg.path))
        let rawJSON = try Data(contentsOf: isolatedCfg)
        let rawText = String(decoding: rawJSON, as: UTF8.self)
        #expect(!rawText.contains("\\/"))
        let obj = try JSONSerialization.jsonObject(with: rawJSON) as? [String: Any]
        let expectedProxy = cfgDir.appendingPathComponent("game_proxy")
        #expect(obj?["gameFolder"] as? String == expectedProxy.path)
        #expect(obj?["rgssVersion"] as? Int == 3)
        #expect(obj?["pathCache"] as? Bool == false)
        #expect(FileManager.default.fileExists(atPath: expectedProxy.appendingPathComponent("Game.ini").path))
        #expect(plan.generatedConfigURL?.standardizedFileURL == isolatedCfg.standardizedFileURL)
    }

    @Test("KiriKiri DLL games auto-route to Micro-Wine, non-exe entries resolve .exe, and auto-locale picks zh_CN vs ja_JP")
    func kirikiriAutoRoutesToMicroWineAndResolvesChineseLocale() throws {
        let base = try makeTempDir(prefix: "HakuKrkrWine")
        defer { try? FileManager.default.removeItem(at: base) }

        let gameDir = base.appendingPathComponent("传说陨落", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir.appendingPathComponent("plugin"), withIntermediateDirectories: true)
        try Data([0x58, 0x50, 0x33]).write(to: gameDir.appendingPathComponent("Data.xp3"))
        try Data([0x4D, 0x5A]).write(to: gameDir.appendingPathComponent("plugin/agg.dll"))
        try Data([0x4D, 0x5A]).write(to: gameDir.appendingPathComponent("开始游戏.exe"))

        let res = try EngineFingerprinter().detect(at: gameDir)
        #expect(res.engine == .kirikiri)
        #expect(res.recommendedBackend == .microWine)
        #expect(res.entryRelativePath == "开始游戏.exe")

        // Even if an older library entry stored entryRelativePath = "Data.xp3" with Micro-Wine, launcher finds 开始游戏.exe
        let legacyEntry = GameEntry(
            title: "传说陨落",
            rootPath: gameDir.path,
            engine: .kirikiri,
            preferredBackend: .microWine,
            entryRelativePath: "Data.xp3"
        )
        let saveMgr = SaveManager(baseDirectoryURL: base)
        let hw = HardwareProfile(architecture: "arm64", chipBrand: "Apple Silicon", physicalMemoryGB: 16, osVersionString: "27.2", isRosettaInstalled: true)
        let plan = try RuntimeLauncher().buildLaunchPlan(
            for: legacyEntry,
            runtimeURL: URL(fileURLWithPath: "/usr/bin/true"),
            saveDirectoryURL: try saveMgr.saveDirectory(for: legacyEntry.id),
            configDirectoryURL: try saveMgr.configDirectory(for: legacyEntry.id),
            hardware: hw,
            saveManager: saveMgr
        )
        #expect(plan.arguments.contains { $0.hasSuffix("开始游戏.exe") })
        #expect(plan.environment["LC_ALL"] == "zh_CN.UTF-8")

        let jpExe = URL(fileURLWithPath: "/tmp/ゲーム/Game.exe")
        let jpGame = GameEntry(title: "星屑の冒険者", rootPath: "/tmp/ゲーム", engine: .windowsNative)
        #expect(MicroWineManager.resolveAutoLocale(for: jpGame, targetExeURL: jpExe) == "ja_JP.UTF-8")
    }

    @Test("Selects Wine-Crossover-23.7.1-1.tar.xz, resolves non-.app depth-4 bundle, and flags broken wswine.bundle")
    func selectsWineCrossoverResolvesAndChecksHealth() throws {
        let assets = [
            ReleaseAsset(name: "wine-staging-11.23-macos-x64.tar.xz", downloadURL: URL(string: "https://example.com/staging.tar.xz")!),
            ReleaseAsset(name: "Wine-Crossover-23.7.1-1.tar.xz", downloadURL: URL(string: "https://example.com/Wine-Crossover-23.7.1-1.tar.xz")!)
        ]
        let armChoice = RuntimeInstallCatalog.selectBestAsset(from: assets, backend: .microWine, preferARM64: true)
        #expect(armChoice?.name == "Wine-Crossover-23.7.1-1.tar.xz")

        // Non-.app depth-4 CrossOver bundle layout
        let root = try makeTempDir(prefix: "HakuCXBundle")
        defer { try? FileManager.default.removeItem(at: root) }
        let runtimesRoot = root.appendingPathComponent("Runtimes", isDirectory: true)
        let cxBinDir = runtimesRoot.appendingPathComponent("microWine/Wine-Crossover-23.7.1-1/Contents/Resources/wine/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: cxBinDir, withIntermediateDirectories: true)
        let cxWine = cxBinDir.appendingPathComponent("wine")
        let cx32 = cxBinDir.appendingPathComponent("wine32on64")
        try Data("#!/bin/sh\n".utf8).write(to: cxWine)
        try Data("#!/bin/sh\n".utf8).write(to: cx32)
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: cxWine.path)
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: cx32.path)

        let resolvedCX = RuntimeRegistry(runtimesRootURL: runtimesRoot).resolve(.microWine)
        #expect(resolvedCX.executableURL?.standardizedFileURL == cxWine.standardizedFileURL)
        let mgr = MicroWineManager()
        #expect(mgr.checkWineDylibHealth(executableURL: resolvedCX.executableURL) == true)
        #expect(mgr.hasWine32on64(executableURL: resolvedCX.executableURL) == true)

        // Broken wswine.bundle lacking libinotify.0.dylib is flagged unhealthy
        let brokenBin = root.appendingPathComponent("broken/wswine.bundle/bin/wine")
        try FileManager.default.createDirectory(at: brokenBin.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n".utf8).write(to: brokenBin)
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: UInt16(0o755))], ofItemAtPath: brokenBin.path)
        #expect(mgr.checkWineDylibHealth(executableURL: brokenBin) == false)
        #expect(mgr.hasWine32on64(executableURL: brokenBin) == false)
    }

    @Test("EngineFingerprinter routes RGSS with Windows DLLs + exe to Micro-Wine")
    func routesRGSSWithDLLsToMicroWine() throws {
        let base = try makeTempDir(prefix: "HakuRGSSRoute")
        defer { try? FileManager.default.removeItem(at: base) }

        let gameDir = base.appendingPathComponent("Arena", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir.appendingPathComponent("System"), withIntermediateDirectories: true)
        try "[Game]\r\nTitle=Arena\r\n".write(to: gameDir.appendingPathComponent("Game.ini"), atomically: true, encoding: .utf8)
        try Data([0x52, 0x47, 0x53, 0x53]).write(to: gameDir.appendingPathComponent("Game.rgss3a"))
        try Data([0x4D, 0x5A]).write(to: gameDir.appendingPathComponent("System/CAMouse.dll"))
        try Data([0x4D, 0x5A]).write(to: gameDir.appendingPathComponent("Game.exe"))

        let res = try EngineFingerprinter().detect(at: gameDir)
        #expect(res.engine == .rpgMakerRGSS)
        #expect(res.recommendedBackend == .microWine)
        #expect(res.entryRelativePath == "Game.exe")
    }

    @Test("LaunchDiagnosticsAnalyzer identifies mkxp-z Win32API, Wine wow64cpu SEH, KirikiriSDL2 plugin failures and filters Vulkan spam")
    func diagnosticsAnalyzerRulesAndFiltering() {
        let rgssGame = GameEntry(title: "God of Arena", rootPath: "/tmp/arena", engine: .rpgMakerRGSS, preferredBackend: .mkxpZ)
        let mkxpLog = """
        RGSS version 3 (RPG Maker VX Ace)
        000:共通スクリプト:776:in `initialize': Failed loading /tmp/kernel32: dlopen(/tmp/kernel32, 0x0006): (no such file) (RuntimeError)
        """
        let mkxpReport = LaunchDiagnosticsAnalyzer.analyze(game: rgssGame, backend: .mkxpZ, exitCode: nil, logs: mkxpLog)
        #expect(mkxpReport != nil)
        #expect(mkxpReport?.quickActions.contains(.switchBackendAndRelaunch(.microWine)) == true)

        let krkrGame = GameEntry(title: "传说陨落", rootPath: "/tmp/krkr", engine: .kirikiri, preferredBackend: .microWine)
        let wow64Log = """
        [mvk-info] MoltenVK version 1.4.0, supporting Vulkan version 1.4.323.
        \tThe following 145 Vulkan extensions are supported:
        \tVK_KHR_16bit_storage v1
        00f0:trace:seh:dispatch_exception code=c0000005 addr=7B9F1135 (wow64cpu.dll+00001135)
        00f0:err:seh:NtRaiseException Exception frame is not in stack limits => unable to dispatch exception.
        """
        let wow64Report = LaunchDiagnosticsAnalyzer.analyze(game: krkrGame, backend: .microWine, exitCode: 5, logs: wow64Log)
        #expect(wow64Report != nil)
        #expect(wow64Report?.quickActions.contains(.upgradeMicroWineToCX) == true)
        #expect(wow64Report?.evidenceExcerpt.contains("VK_KHR_16bit_storage") == false)
        #expect(wow64Report?.evidenceExcerpt.contains("NtRaiseException") == true)

        let krkrSDLReport = LaunchDiagnosticsAnalyzer.analyze(game: krkrGame, backend: .kirikiriSDL2, exitCode: 1, logs: "$ krkrsdl2\n")
        #expect(krkrSDLReport?.quickActions.contains(.switchBackendAndRelaunch(.microWine)) == true)

        // Verify dyld missing dylib takes priority over "no such file" (never mislabeled as Missing RTP)
        let dyldLog = """
        dyld[7965]: Library not loaded: @rpath/libinotify.0.dylib
        Referenced from: /tmp/Runtimes/microWine/wswine.bundle/bin/wineserver
        Reason: tried: '/tmp/libinotify.0.dylib' (no such file)
        """
        let dyldReport = LaunchDiagnosticsAnalyzer.analyze(game: krkrGame, backend: .microWine, exitCode: nil, logs: dyldLog)
        #expect(dyldReport != nil)
        #expect(dyldReport?.title.contains("dyld") == true)
        #expect(dyldReport?.quickActions.contains(.upgradeMicroWineToCX) == true)
    }
}

private extension FingerprintResult {
    var titleCaseOrRaw: String { suggestedTitle }
}
