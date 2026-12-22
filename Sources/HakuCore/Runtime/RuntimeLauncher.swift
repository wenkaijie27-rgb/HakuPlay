import Foundation

public struct LaunchPlan: Sendable, Hashable {
    public let backend: RuntimeBackend
    public let executableURL: URL?
    public let arguments: [String]
    public let workingDirectoryURL: URL
    public let environment: [String: String]
    public let usesEmbeddedWebRuntime: Bool
    public let generatedConfigURL: URL?
    public let notes: [String]

    public init(
        backend: RuntimeBackend,
        executableURL: URL? = nil,
        arguments: [String] = [],
        workingDirectoryURL: URL,
        environment: [String: String] = [:],
        usesEmbeddedWebRuntime: Bool = false,
        generatedConfigURL: URL? = nil,
        notes: [String] = []
    ) {
        self.backend = backend
        self.executableURL = executableURL
        self.arguments = arguments
        self.workingDirectoryURL = workingDirectoryURL
        self.environment = environment
        self.usesEmbeddedWebRuntime = usesEmbeddedWebRuntime
        self.generatedConfigURL = generatedConfigURL
        self.notes = notes
    }
}

public enum LaunchError: LocalizedError, Sendable {
    case runtimeNotInstalled(RuntimeBackend)
    case rosettaRequired
    case missingWindowsExecutable(String)
    case gameFolderMissing(String)

    public var errorDescription: String? {
        switch self {
        case .runtimeNotInstalled(let backend):
            return "\(backend.displayName) is not installed. Configure or install it in Runtime Manager."
        case .rosettaRequired:
            return "Micro-Wine requires Rosetta 2 on Apple Silicon. Run `softwareupdate --install-rosetta` in Terminal to install it."
        case .missingWindowsExecutable(let title):
            return "Could not find a launchable Windows .exe inside \(title). Configure the entry executable in Game Settings."
        case .gameFolderMissing(let path):
            return "Game directory no longer exists: \(path)"
        }
    }
}

public struct RuntimeLauncher: Sendable {
    public init() {}

    /// Mirrors mkxp-z's macOS `filesystemImplApple.mm::getDefaultGameRoot()` so `mkxp.json` is written
    /// where the app bundle actually looks on launch (`<app>/Contents/Game` if present, else parent of `.app`).
    public static func resolveMkxpDefaultRoot(for runtimeURL: URL, fm: FileManager = .default) -> URL {
        var cursor = runtimeURL.standardizedFileURL
        for _ in 0..<5 {
            if cursor.pathExtension.lowercased() == "app" {
                let contentsGame = cursor.appendingPathComponent("Contents/Game", isDirectory: true)
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: contentsGame.path, isDirectory: &isDir), isDir.boolValue {
                    return contentsGame
                }
                return cursor.deletingLastPathComponent()
            }
            let parent = cursor.deletingLastPathComponent()
            if parent.path == cursor.path { break }
            cursor = parent
        }
        return runtimeURL.standardizedFileURL.deletingLastPathComponent()
    }

    /// Prepares an isolated per-game mkxp-z `.app` launcher directory using APFS copy-on-write cloning
    /// so concurrent RGSS games NEVER race over the shared `mkxp.json` inside `Runtimes/mkxpZ/`.
    private func prepareIsolatedMkxpLauncher(
        runtimeURL: URL,
        configDirectoryURL: URL,
        configData: Data,
        fm: FileManager
    ) throws -> (executableURL: URL, activeConfigURL: URL) {
        let stdRuntime = runtimeURL.standardizedFileURL
        var appBundleURL: URL?
        var relativeExecParts: [String] = []
        var cursor = stdRuntime
        for _ in 0..<6 {
            if cursor.pathExtension.lowercased() == "app" {
                appBundleURL = cursor
                break
            }
            relativeExecParts.insert(cursor.lastPathComponent, at: 0)
            let parent = cursor.deletingLastPathComponent()
            if parent.path == cursor.path { break }
            cursor = parent
        }

        let launcherRoot = configDirectoryURL.appendingPathComponent("mkxp_launcher", isDirectory: true)
        try fm.createDirectory(at: launcherRoot, withIntermediateDirectories: true)
        let localConfigURL = launcherRoot.appendingPathComponent("mkxp.json")
        try configData.write(to: localConfigURL, options: .atomic)

        guard let sourceApp = appBundleURL, !relativeExecParts.isEmpty else {
            return (stdRuntime, localConfigURL)
        }

        let isolatedApp = launcherRoot.appendingPathComponent(sourceApp.lastPathComponent, isDirectory: true)
        let markerURL = launcherRoot.appendingPathComponent(".source_stamp")
        let srcAttrs = try? fm.attributesOfItem(atPath: stdRuntime.path)
        let srcSize = (srcAttrs?[.size] as? NSNumber)?.int64Value ?? 0
        let srcMTime = (srcAttrs?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let stamp = "\(sourceApp.path)|\(srcSize)|\(Int64(srcMTime))"
        let existingStamp = try? String(contentsOf: markerURL, encoding: .utf8)

        if !fm.fileExists(atPath: isolatedApp.path) || existingStamp != stamp {
            if fm.fileExists(atPath: isolatedApp.path) {
                try? fm.removeItem(at: isolatedApp)
            }
            try fm.copyItem(at: sourceApp, to: isolatedApp)
            try? stamp.write(to: markerURL, atomically: true, encoding: .utf8)
        }

        // Symlink sibling `scripts` / `stdlib` directories if present next to the source `.app`.
        let sourceParent = sourceApp.deletingLastPathComponent()
        for siblingName in ["scripts", "stdlib"] {
            let srcSibling = sourceParent.appendingPathComponent(siblingName)
            let dstSibling = launcherRoot.appendingPathComponent(siblingName)
            if fm.fileExists(atPath: srcSibling.path), !fm.fileExists(atPath: dstSibling.path) {
                try? fm.createSymbolicLink(at: dstSibling, withDestinationURL: srcSibling)
            }
        }

        var activeConfigURL = localConfigURL
        let isolatedContentsGame = isolatedApp.appendingPathComponent("Contents/Game", isDirectory: true)
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: isolatedContentsGame.path, isDirectory: &isDir), isDir.boolValue {
            let nestedCfg = isolatedContentsGame.appendingPathComponent("mkxp.json")
            try configData.write(to: nestedCfg, options: .atomic)
            activeConfigURL = nestedCfg
        }

        var execURL = isolatedApp
        for part in relativeExecParts {
            execURL = execURL.appendingPathComponent(part)
        }
        return (execURL, activeConfigURL)
    }

    public func previewLaunchSummary(
        for game: GameEntry,
        runtimeURL: URL?,
        saveDirectoryURL: URL,
        configDirectoryURL: URL,
        runtimeDefaults: GlobalRuntimeDefaults,
        lang: AppLanguage
    ) -> ResolvedLaunchPreview {
        let resolved = GameLaunchConfigResolver.resolve(
            game: game,
            globalEnhancementMode: .original,
            globalEnhancementLimit: .window,
            globalSpeed: 1.0,
            globalVolume: 1.0,
            globalStartMuted: false,
            runtimeDefaults: runtimeDefaults
        )
        let backend = game.preferredBackend
        var envOverrides: [String: String] = resolved.customEnvironment
        var notes: [String] = []
        var argSummary: [String] = []

        let scope: RuntimeSettingScope
        let isolationNote: String

        switch backend {
        case .wkWebView:
            scope = .perGameProcess
            isolationNote = L10n.t("内置独立 WKWebView 实例与独立隔离存档目录。", "Isolated embedded WKWebView instance & save directory.", lang)
            argSummary.append("missingImageGuard=\(resolved.webEnableMissingImageGuard)")
            argSummary.append("audioSiblingFallback=\(resolved.webEnableAudioSiblingFallback)")
            if resolved.webCustomUserScript != nil { argSummary.append("customUserScript=on") }
        case .microWine:
            scope = resolved.wineConfig.prefixMode == .isolated ? .perGameProcess : .containerPrefix
            isolationNote = resolved.wineConfig.prefixMode == .isolated
                ? L10n.t("使用独立隔离 Wine 容器 (game-<UUID>)，与其他游戏完全隔离。", "Uses an isolated Wine prefix (game-<UUID>).", lang)
                : L10n.t("使用共享 Wine 容器；并发运行不同注册表设置的游戏时建议改用独立容器。", "Uses shared Wine prefix; switch to isolated prefix for conflicting games.", lang)
            argSummary.append("gfx=\(resolved.wineConfig.graphicsBackend.rawValue)")
            argSummary.append("winver=\(resolved.wineConfig.windowsVersion.rawValue)")
            argSummary.append("esync=\(resolved.wineConfig.enableESync)")
            argSummary.append("retina=\(resolved.wineConfig.enableRetinaMode)")
            argSummary.append("warp=\(resolved.effectiveMouseWarp.rawValue)")
            if !resolved.wineConfig.dllOverrides.isEmpty { envOverrides["WINEDLLOVERRIDES"] = resolved.wineConfig.dllOverrides }
            if !resolved.wineConfig.dxmtConfigOverride.isEmpty { envOverrides["DXMT_CONFIG"] = resolved.wineConfig.dxmtConfigOverride }
        case .mkxpZ:
            scope = .perGameProcess
            isolationNote = L10n.t("每款游戏使用独立 APFS CoW 启动器与专属 mkxp.json，双开零竞态。", "Per-game isolated APFS CoW launcher & mkxp.json; zero race when multi-launching.", lang)
            argSummary += ["smooth=\(resolved.mkxpZSmoothScaling)", "vsync=\(resolved.mkxpZVSync)", "aspect=\(resolved.mkxpZFixedAspectRatio)", "frameSkip=\(resolved.mkxpZFrameSkip)", "solidFonts=\(resolved.mkxpZSolidFonts)"]
        case .easyRPG:
            scope = .perGameProcess
            isolationNote = L10n.t("纯进程级 CLI 参数与独立存档目录，天然并发隔离。", "Process-level CLI arguments & isolated saves.", lang)
            if resolved.easyRPGPauseOnFocusLost { argSummary.append("--pause-focus-lost") }
            argSummary.append(resolved.easyRPGVSync ? "--vsync" : "--no-vsync")
            if let fps = resolved.easyRPGFPSLimit { argSummary += ["--fps-limit", "\(fps)"] }
            if resolved.easyRPGDisableAudio { argSummary.append("--no-audio") }
            if resolved.easyRPGDisableRTP { argSummary.append("--disable-rtp") }
        case .kirikiriSDL2:
            scope = .perGameProcess
            isolationNote = L10n.t("纯进程级环境变量隔离，天然支持并发多开。", "Process-level SDL environment isolation.", lang)
            if !resolved.kirikiriRenderer.isEmpty { envOverrides["SDL_RENDER_DRIVER"] = resolved.kirikiriRenderer }
            if !resolved.kirikiriHighDPI { envOverrides["SDL_VIDEO_HIGHDPI_DISABLED"] = "1" }
        case .onscripterYuri:
            scope = .perGameProcess
            isolationNote = L10n.t("纯进程级 CLI 参数与独立存档目录，天然并发隔离。", "Process-level CLI arguments & isolated saves.", lang)
            if resolved.onscripterRenderFontOutline { argSummary.append("--render-font-outline") }
            if resolved.onscripterWheelDownAdvance { argSummary.append("--enable-wheeldown-advance") }
            if resolved.onscripterDisableVideo { argSummary.append("--no-video") }
        case .ruffle:
            scope = .perGameProcess
            isolationNote = L10n.t("纯进程级 CLI 参数，天然并发隔离。", "Process-level CLI arguments.", lang)
            argSummary.append("--no-gui")
            if let q = resolved.ruffleQuality { argSummary += ["--quality", q.rawValue] }
            if let s = resolved.ruffleScaleMode { argSummary += ["--scale", s.rawValue] }
            if let p = resolved.rufflePowerPreference { argSummary += ["--power", p.rawValue] }
        case .renpySDK:
            scope = .perGameProcess
            isolationNote = L10n.t("纯进程级环境变量隔离，天然支持并发多开。", "Process-level environment isolation.", lang)
            if let r = resolved.renpyRenderer { envOverrides["RENPY_RENDERER"] = r.rawValue }
            if !resolved.renpyGLVSync { envOverrides["RENPY_GL_VSYNC"] = "0" }
            if resolved.renpyPerformanceTest { envOverrides["RENPY_PERFORMANCE_TEST"] = "1" }
        case .nwjs:
            scope = .perGameProcess
            isolationNote = resolved.nwjsIsolateUserDataDir
                ? L10n.t("自动分配每游戏独立 --user-data-dir，双开不再抢占 Profile 锁。", "Isolated per-game --user-data-dir prevents Chromium profile locks.", lang)
                : L10n.t("未启用 Profile 隔离；双开两款 NW.js 游戏可能冲突。", "Profile isolation disabled; concurrent NW.js games may lock.", lang)
            if resolved.nwjsDisableGPU { argSummary.append("--disable-gpu") }
            else if resolved.nwjsIgnoreGPUBlocklist { argSummary.append("--ignore-gpu-blocklist") }
            if resolved.nwjsIsolateUserDataDir { argSummary.append("--user-data-dir=<game_config>/nwjs_profile") }
        }
        argSummary.append(contentsOf: game.customArguments)
        if !resolved.customEnvironment.isEmpty {
            notes.append(L10n.t("已注入 \(resolved.customEnvironment.count) 项自定义环境变量。", "Applied \(resolved.customEnvironment.count) custom environment variable(s).", lang))
        }
        if let lc = game.localePreset.lcAllValue {
            envOverrides["LC_ALL"] = lc
        }
        let exeLabel = runtimeURL?.lastPathComponent ?? backend.shortBadgeName
        let cmd = ([exeLabel] + argSummary).joined(separator: " ")
        return ResolvedLaunchPreview(
            backend: backend,
            scope: scope,
            commandLineSummary: cmd,
            envOverrides: SensitiveDataRedactor.redactEnvironment(envOverrides),
            isolationNote: isolationNote,
            concurrencyNotes: notes
        )
    }

    public func buildLaunchPlan(
        for game: GameEntry,
        runtimeURL: URL?,
        saveDirectoryURL: URL,
        configDirectoryURL: URL,
        hardware: HardwareProfile = .current(),
        saveManager: SaveManager = SaveManager(),
        sessionID: UUID? = nil,
        controlSHMPath: String? = nil,
        companionDylibURL: URL? = nil,
        winePrefixOverrideURL: URL? = nil,
        runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()
    ) throws -> LaunchPlan {
        let rawPlan = try buildRawLaunchPlan(
            for: game,
            runtimeURL: runtimeURL,
            saveDirectoryURL: saveDirectoryURL,
            configDirectoryURL: configDirectoryURL,
            hardware: hardware,
            saveManager: saveManager,
            winePrefixOverrideURL: winePrefixOverrideURL,
            runtimeDefaults: runtimeDefaults
        )
        guard !rawPlan.usesEmbeddedWebRuntime else {
            return rawPlan
        }
        var env = rawPlan.environment
        if let sessionID {
            env["HAKU_SESSION_ID"] = sessionID.uuidString
        }
        var notes = rawPlan.notes
        if SessionControlChannel.supportsCompanionInjection(backend: rawPlan.backend),
           let controlSHMPath, !controlSHMPath.isEmpty,
           let companionDylibURL, FileManager.default.fileExists(atPath: companionDylibURL.path) {
            env["HAKU_SESSION_SHM"] = controlSHMPath
            let dylibPath = companionDylibURL.path
            if let existing = env["DYLD_INSERT_LIBRARIES"], !existing.isEmpty {
                env["DYLD_INSERT_LIBRARIES"] = existing.split(separator: ":").contains(Substring(dylibPath))
                    ? existing
                    : "\(dylibPath):\(existing)"
            } else {
                env["DYLD_INSERT_LIBRARIES"] = dylibPath
            }
            notes.append("\(PlayfolioBrand.name) Companion attached (per-game speed, CoreAudio volume/mute & native FPS hook).")
        }
        return LaunchPlan(
            backend: rawPlan.backend,
            executableURL: rawPlan.executableURL,
            arguments: rawPlan.arguments,
            workingDirectoryURL: rawPlan.workingDirectoryURL,
            environment: env,
            usesEmbeddedWebRuntime: rawPlan.usesEmbeddedWebRuntime,
            generatedConfigURL: rawPlan.generatedConfigURL,
            notes: notes
        )
    }

    private func buildRawLaunchPlan(
        for game: GameEntry,
        runtimeURL: URL?,
        saveDirectoryURL: URL,
        configDirectoryURL: URL,
        hardware: HardwareProfile,
        saveManager: SaveManager,
        winePrefixOverrideURL: URL?,
        runtimeDefaults: GlobalRuntimeDefaults
    ) throws -> LaunchPlan {
        let fm = FileManager.default
        let rootURL = game.rootURL
        guard fm.fileExists(atPath: rootURL.path) else {
            throw LaunchError.gameFolderMissing(rootURL.path)
        }

        let resolvedConfig = GameLaunchConfigResolver.resolve(
            game: game,
            globalEnhancementMode: .original,
            globalEnhancementLimit: .window,
            globalSpeed: 1.0,
            globalVolume: 1.0,
            globalStartMuted: false,
            runtimeDefaults: runtimeDefaults
        )

        var env = ProcessInfo.processInfo.environment
        for (key, value) in resolvedConfig.customEnvironment {
            env[key] = value
        }
        if let lcAll = game.localePreset.lcAllValue {
            env["LC_ALL"] = lcAll
            env["LANG"] = lcAll
        }

        let backend = game.preferredBackend
        switch backend {
        case .wkWebView:
            return LaunchPlan(
                backend: .wkWebView,
                executableURL: nil,
                arguments: [],
                workingDirectoryURL: rootURL,
                environment: env,
                usesEmbeddedWebRuntime: true,
                notes: ["Embedded WKWebView runtime with sync Node fs/path/nw shims."]
            )

        case .microWine:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.microWine) }
            if hardware.isAppleSilicon && !hardware.isRosettaInstalled {
                throw LaunchError.rosettaRequired
            }

            let windowsExecExts: Set<String> = ["exe", "bat", "cmd", "msi"]
            let targetExeURL: URL
            if let entry = game.entryRelativePath, !entry.isEmpty {
                let candidate = rootURL.appendingPathComponent(entry)
                if fm.fileExists(atPath: candidate.path),
                   windowsExecExts.contains(candidate.pathExtension.lowercased()) {
                    targetExeURL = candidate
                } else if let picked = EngineFingerprinter.pickPrimaryWindowsExecutable(in: rootURL, fm: fm) {
                    targetExeURL = picked
                } else {
                    throw LaunchError.missingWindowsExecutable(game.title)
                }
            } else if let picked = EngineFingerprinter.pickPrimaryWindowsExecutable(in: rootURL, fm: fm) {
                targetExeURL = picked
            } else {
                throw LaunchError.missingWindowsExecutable(game.title)
            }

            let wineExecPrefixMgr = MicroWineManager(saveManager: saveManager, hardware: hardware)
            let prefixURL = winePrefixOverrideURL ?? wineExecPrefixMgr.prefixURL(for: game)
            let built = wineExecPrefixMgr.buildLaunchEnvironmentAndArgs(
                for: game,
                wineExecutable: runtimeURL,
                targetExeURL: targetExeURL,
                prefixURL: prefixURL,
                saveDirectoryURL: saveDirectoryURL,
                configOverride: resolvedConfig.wineConfig
            )
            return LaunchPlan(
                backend: .microWine,
                executableURL: runtimeURL,
                arguments: built.arguments,
                workingDirectoryURL: targetExeURL.deletingLastPathComponent(),
                environment: built.environment,
                notes: built.notes
            )

        case .easyRPG:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.easyRPG) }
            var args = ["--window", "--project-path", rootURL.path, "--save-path", saveDirectoryURL.path]
            switch game.encodingPreference {
            case .shiftJIS: args += ["--encoding", "932"]
            case .gbk: args += ["--encoding", "936"]
            case .utf8: args += ["--encoding", "65001"]
            case .auto: break
            }
            if resolvedConfig.easyRPGPauseOnFocusLost {
                args.append("--pause-focus-lost")
            }
            if game.engineOverrides?.easyRPG?.vsync != nil || runtimeDefaults.easyRPGVSync != true {
                args.append(resolvedConfig.easyRPGVSync ? "--vsync" : "--no-vsync")
            }
            if let fpsLimit = resolvedConfig.easyRPGFPSLimit {
                args += ["--fps-limit", "\(fpsLimit)"]
            }
            if resolvedConfig.easyRPGDisableAudio {
                args.append("--no-audio")
            }
            if resolvedConfig.easyRPGDisableRTP {
                args.append("--disable-rtp")
            }
            args.append(contentsOf: game.customArguments)
            return LaunchPlan(
                backend: .easyRPG,
                executableURL: runtimeURL,
                arguments: args,
                workingDirectoryURL: rootURL,
                environment: env
            )

        case .mkxpZ:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.mkxpZ) }
            try fm.createDirectory(at: configDirectoryURL, withIntermediateDirectories: true)

            // Sync a pure-ASCII symlink proxy directory outside ~/Downloads so mkxp-z:
            // 1) never hits its hardcoded `~/Downloads` block, and
            // 2) never lets uchardet misclassify short CJK path bytes in mkxp.json.
            let proxyDir = configDirectoryURL.appendingPathComponent("game_proxy", isDirectory: true)
            try fm.createDirectory(at: proxyDir, withIntermediateDirectories: true)
            if let existing = try? fm.contentsOfDirectory(at: proxyDir, includingPropertiesForKeys: nil, options: []) {
                for item in existing {
                    try? fm.removeItem(at: item)
                }
            }
            if let sourceItems = try? fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for item in sourceItems {
                    let linkURL = proxyDir.appendingPathComponent(item.lastPathComponent)
                    try? fm.createSymbolicLink(at: linkURL, withDestinationURL: item)
                }
            }

            let rgssVersion: Int = {
                if fm.fileExists(atPath: rootURL.appendingPathComponent("Game.rgss3a").path)
                    || fm.fileExists(atPath: rootURL.appendingPathComponent("Data/Scripts.rvdata2").path) {
                    return 3
                }
                if fm.fileExists(atPath: rootURL.appendingPathComponent("Game.rgss2a").path)
                    || fm.fileExists(atPath: rootURL.appendingPathComponent("Data/Scripts.rvdata").path) {
                    return 2
                }
                if fm.fileExists(atPath: rootURL.appendingPathComponent("Game.rgssad").path)
                    || fm.fileExists(atPath: rootURL.appendingPathComponent("Data/Scripts.rxdata").path) {
                    return 1
                }
                return 0
            }()

            let configObj: [String: Any] = [
                "gameFolder": proxyDir.path,
                "rgssVersion": rgssVersion,
                "dataPathOrg": "HakuPlay",
                "dataPathApp": game.id.uuidString,
                "smoothScaling": resolvedConfig.mkxpZSmoothScaling ? 1 : 0,
                "vsync": resolvedConfig.mkxpZVSync,
                "fixedAspectRatio": resolvedConfig.mkxpZFixedAspectRatio,
                "frameSkip": resolvedConfig.mkxpZFrameSkip,
                "solidFonts": resolvedConfig.mkxpZSolidFonts,
                "allowSymlinks": true,
                "pathCache": false
            ]
            let configData = try JSONSerialization.data(
                withJSONObject: configObj,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            )
            let isolated = try prepareIsolatedMkxpLauncher(
                runtimeURL: runtimeURL,
                configDirectoryURL: configDirectoryURL,
                configData: configData,
                fm: fm
            )

            return LaunchPlan(
                backend: .mkxpZ,
                executableURL: isolated.executableURL,
                arguments: game.customArguments,
                workingDirectoryURL: proxyDir,
                environment: env,
                generatedConfigURL: isolated.activeConfigURL,
                notes: ["Isolated per-game mkxp-z launcher & \(isolated.activeConfigURL.path) (RGSS v\(rgssVersion), zero shared mkxp.json race)."]
            )

        case .kirikiriSDL2:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.kirikiriSDL2) }
            if !resolvedConfig.kirikiriRenderer.isEmpty {
                env["SDL_RENDER_DRIVER"] = resolvedConfig.kirikiriRenderer
            }
            if !resolvedConfig.kirikiriHighDPI {
                env["SDL_VIDEO_HIGHDPI_DISABLED"] = "1"
            }
            var args: [String] = []
            if let entry = game.entryRelativePath, !entry.isEmpty {
                args.append(rootURL.appendingPathComponent(entry).path)
            } else {
                args.append(rootURL.path)
            }
            args.append(contentsOf: game.customArguments)
            return LaunchPlan(
                backend: .kirikiriSDL2,
                executableURL: runtimeURL,
                arguments: args,
                workingDirectoryURL: rootURL,
                environment: env
            )

        case .onscripterYuri:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.onscripterYuri) }
            var args = ["--root", rootURL.path, "--save-dir", saveDirectoryURL.path, "--window"]
            switch game.encodingPreference {
            case .shiftJIS: args.append("--enc:sjis")
            case .gbk: args.append("--enc:gbk")
            case .utf8: args.append("--enc:utf8")
            case .auto: break
            }
            if resolvedConfig.onscripterRenderFontOutline {
                args.append("--render-font-outline")
            }
            if resolvedConfig.onscripterWheelDownAdvance {
                args.append("--enable-wheeldown-advance")
            }
            if resolvedConfig.onscripterDisableVideo {
                args.append("--no-video")
            }
            args.append(contentsOf: game.customArguments)
            return LaunchPlan(
                backend: .onscripterYuri,
                executableURL: runtimeURL,
                arguments: args,
                workingDirectoryURL: rootURL,
                environment: env
            )

        case .ruffle:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.ruffle) }
            let swfURL: URL = {
                if let entry = game.entryRelativePath, !entry.isEmpty {
                    return rootURL.appendingPathComponent(entry)
                }
                return rootURL
            }()
            var args = ["--no-gui"]
            if let quality = resolvedConfig.ruffleQuality {
                args += ["--quality", quality.rawValue]
            }
            if let scale = resolvedConfig.ruffleScaleMode {
                args += ["--scale", scale.rawValue]
            }
            if let power = resolvedConfig.rufflePowerPreference {
                args += ["--power", power.rawValue]
            }
            args.append(swfURL.path)
            args.append(contentsOf: game.customArguments)
            return LaunchPlan(
                backend: .ruffle,
                executableURL: runtimeURL,
                arguments: args,
                workingDirectoryURL: rootURL,
                environment: env
            )

        case .renpySDK:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.renpySDK) }
            var args: [String] = []
            var workingDir = rootURL
            let sdkRoot = runtimeURL.deletingLastPathComponent()
            let renpyPy = sdkRoot.appendingPathComponent("renpy.py")
            if runtimeURL.lastPathComponent.hasSuffix(".sh") {
                args = [rootURL.path, "run"]
                workingDir = sdkRoot
            } else if fm.fileExists(atPath: renpyPy.path) {
                args = [renpyPy.path, rootURL.path, "run"]
                workingDir = sdkRoot
            } else {
                args = [rootURL.path, "run"]
            }
            if let renderer = resolvedConfig.renpyRenderer {
                env["RENPY_RENDERER"] = renderer.rawValue
            }
            if game.engineOverrides?.renpy?.glVSync != nil || !resolvedConfig.renpyGLVSync {
                env["RENPY_GL_VSYNC"] = resolvedConfig.renpyGLVSync ? "1" : "0"
            }
            if resolvedConfig.renpyPerformanceTest {
                env["RENPY_PERFORMANCE_TEST"] = "1"
            }
            args.append(contentsOf: game.customArguments)
            return LaunchPlan(
                backend: .renpySDK,
                executableURL: runtimeURL,
                arguments: args,
                workingDirectoryURL: workingDir,
                environment: env
            )

        case .nwjs:
            guard let runtimeURL else { throw LaunchError.runtimeNotInstalled(.nwjs) }
            var targetDir = rootURL
            let wwwPkg = rootURL.appendingPathComponent("www/package.json")
            let rootPkg = rootURL.appendingPathComponent("package.json")
            if !fm.fileExists(atPath: rootPkg.path) && fm.fileExists(atPath: wwwPkg.path) {
                targetDir = rootURL.appendingPathComponent("www", isDirectory: true)
            }
            var args: [String] = []
            if resolvedConfig.nwjsDisableGPU {
                args.append("--disable-gpu")
            } else if resolvedConfig.nwjsIgnoreGPUBlocklist {
                args.append("--ignore-gpu-blocklist")
            }
            if resolvedConfig.nwjsIsolateUserDataDir,
               !game.customArguments.contains(where: { $0.hasPrefix("--user-data-dir") }) {
                let profileDir = configDirectoryURL.appendingPathComponent("nwjs_profile", isDirectory: true)
                try fm.createDirectory(at: profileDir, withIntermediateDirectories: true)
                args.append("--user-data-dir=\(profileDir.path)")
            }
            args.append(targetDir.path)
            args.append(contentsOf: game.customArguments)
            return LaunchPlan(
                backend: .nwjs,
                executableURL: runtimeURL,
                arguments: args,
                workingDirectoryURL: targetDir,
                environment: env
            )
        }
    }
}

private final class PipeLogBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: String = ""
    private var scheduled = false

    func append(_ chunk: String) -> Bool {
        lock.withLock {
            pending.append(chunk)
            if !scheduled {
                scheduled = true
                return true
            }
            return false
        }
    }

    func drain() -> String {
        lock.withLock {
            scheduled = false
            let copy = pending
            pending.removeAll(keepingCapacity: true)
            return copy
        }
    }
}

@MainActor
@Observable
public final class RunningSession: Identifiable {
    public let id: UUID
    public let game: GameEntry
    public let backend: RuntimeBackend
    public let startedAt: Date
    public private(set) var isRunning: Bool = true
    public private(set) var wasTerminatedByUser: Bool = false
    public private(set) var exitCode: Int32?
    public private(set) var logs: String = ""

    public var controlChannel: SessionControlChannel?
    public var activeWinePrefixPath: String?
    public var dxmtSwapchainUpscalingFactor: Double? = nil
    public var isDXMTSwapchainUpscalingActive: Bool { (dxmtSwapchainUpscalingFactor ?? 0) > 1.0 }
    public var speedMultiplier: Double = 1.0
    public var volume: Double = 1.0
    public var isMuted: Bool = false
    public private(set) var lastEnabledFactor: HDUpscaleFactor = .adaptive
    public var webPresentation: PresentationInfo?
    public var enhancementLimit: EnhancementLimit = .window {
        didSet { if oldValue != enhancementLimit { upscaleChangedAt = Date() } }
    }
    public private(set) var upscaleChangedAt = Date.distantPast
    public var upscaleFactor: HDUpscaleFactor = .off1x {
        didSet {
            if upscaleFactor.isEnabled { lastEnabledFactor = upscaleFactor }
            if oldValue != upscaleFactor { upscaleChangedAt = Date() }
        }
    }
    public var upscaleStyle: HDUpscaleStyle = .artworkAndText {
        didSet { if oldValue != upscaleStyle { upscaleChangedAt = Date() } }
    }
    public var toggledFactor: HDUpscaleFactor { isUpscalingActive ? .off1x : lastEnabledFactor }
    public var isUpscalingActive: Bool { upscaleFactor.isEnabled }
    public var supportsLiveSpeed: Bool = false
    public var supportsLiveAudio: Bool = false

    public var processIdentifier: pid_t? { process?.processIdentifier }

    private var process: Process?
    private var outputPipe: Pipe?
    private var onExit: (@MainActor (TimeInterval) -> Void)?
    public var onProcessStarted: (@MainActor (pid_t) -> Void)?
    public var onLogsAppended: (@MainActor (String) -> Void)?
    public var onRawLogChunk: (@MainActor (String) -> Void)?
    private let pipeBuffer = PipeLogBuffer()

    public init(id: UUID = UUID(), game: GameEntry, backend: RuntimeBackend, startedAt: Date = Date()) {
        self.id = id
        self.game = game
        self.backend = backend
        self.startedAt = startedAt
    }

    public func startProcess(plan: LaunchPlan, onExit: @escaping @MainActor (TimeInterval) -> Void) throws {
        guard let exe = plan.executableURL else {
            throw LaunchError.runtimeNotInstalled(plan.backend)
        }
        self.onExit = onExit
        let proc = Process()
        proc.executableURL = exe
        proc.arguments = plan.arguments
        proc.currentDirectoryURL = plan.workingDirectoryURL
        proc.environment = plan.environment

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        self.outputPipe = pipe
        self.process = proc

        appendLog("$ \(exe.path) \(plan.arguments.joined(separator: " "))\n")

        let buffer = self.pipeBuffer
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let chunk = String(decoding: data, as: UTF8.self)
            if buffer.append(chunk) {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(100))
                    let flushed = buffer.drain()
                    if !flushed.isEmpty {
                        self?.appendLog(flushed)
                    }
                }
            }
        }

        proc.terminationHandler = { [weak self] terminated in
            let status = terminated.terminationStatus
            let remaining = buffer.drain()
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.outputPipe?.fileHandleForReading.readabilityHandler = nil
                if !remaining.isEmpty {
                    self.appendLog(remaining)
                }
                self.isRunning = false
                self.exitCode = status
                self.controlChannel?.closeAndCleanup()
                self.controlChannel = nil
                if self.wasTerminatedByUser {
                    self.appendLog("\n[Stopped by user (status \(status))]\n")
                } else {
                    self.appendLog("\n[Process exited with status \(status)]\n")
                }
                let elapsed = Date().timeIntervalSince(self.startedAt)
                self.onExit?(elapsed)
            }
        }

        try proc.run()
        onProcessStarted?(proc.processIdentifier)
    }

    public func markEmbeddedClosed() {
        guard isRunning else { return }
        isRunning = false
        exitCode = 0
        controlChannel?.closeAndCleanup()
        controlChannel = nil
        onExit?(Date().timeIntervalSince(startedAt))
    }

    public func terminate() {
        wasTerminatedByUser = true
        if let childPID = controlChannel?.readTelemetry().gamePID,
           childPID > 0,
           childPID != process?.processIdentifier {
            Darwin.kill(childPID, SIGTERM)
        }
        process?.terminate()
    }

    public func appendLog(_ text: String) {
        onRawLogChunk?(text)
        logs.append(text)
        if logs.utf8.count > 80_000 {
            logs = String(logs.suffix(60_000))
        }
        onLogsAppended?(logs)
    }
}
