import Foundation

public enum DiagnosticSeverity: String, Sendable, Hashable {
    case error
    case warning
}

public enum DiagnosticQuickAction: Sendable, Hashable, Identifiable {
    case switchBackendAndRelaunch(RuntimeBackend)
    case upgradeMicroWineToCX
    case switchLocaleAndRelaunch(LocalePreset)
    case switchWineGraphicsAndRelaunch(WineGraphicsBackend)
    case openGameSettings
    case openRuntimeManager
    case viewFullLogs
    case revealGameFolder

    public var id: String {
        switch self {
        case .switchBackendAndRelaunch(let b): return "switch-\(b.rawValue)"
        case .upgradeMicroWineToCX: return "upgrade-micro-wine-cx"
        case .switchLocaleAndRelaunch(let l): return "locale-\(l.rawValue)"
        case .switchWineGraphicsAndRelaunch(let g): return "wine-gfx-\(g.rawValue)"
        case .openGameSettings: return "open-game-settings"
        case .openRuntimeManager: return "open-runtime-manager"
        case .viewFullLogs: return "view-full-logs"
        case .revealGameFolder: return "reveal-game-folder"
        }
    }

    public var title: String {
        switch self {
        case .switchBackendAndRelaunch(let backend):
            return "Switch to \(backend.shortBadgeName) & Relaunch"
        case .upgradeMicroWineToCX:
            return "Upgrade Micro-Wine (CrossOver wine32on64)"
        case .switchLocaleAndRelaunch(let locale):
            switch locale {
            case .jaJP: return "Relaunch in Japanese Locale"
            case .zhCN: return "Relaunch in Chinese Locale"
            case .enUS: return "Relaunch in English Locale"
            case .auto: return "Relaunch in Auto Locale"
            }
        case .switchWineGraphicsAndRelaunch(let gfx):
            return "Switch to \(gfx == .wined3d ? "WineD3D" : "DXMT") & Relaunch"
        case .openGameSettings:
            return "Game Settings..."
        case .openRuntimeManager:
            return "Open Runtime Manager"
        case .viewFullLogs:
            return "View Full Logs"
        case .revealGameFolder:
            return "Reveal Game Folder"
        }
    }

    public var symbolName: String {
        switch self {
        case .switchBackendAndRelaunch: return "arrow.triangle.2.circlepath.circle.fill"
        case .upgradeMicroWineToCX: return "arrow.down.circle.fill"
        case .switchLocaleAndRelaunch: return "globe"
        case .switchWineGraphicsAndRelaunch: return "display"
        case .openGameSettings: return "slider.horizontal.3"
        case .openRuntimeManager: return "cpu"
        case .viewFullLogs: return "doc.text.magnifyingglass"
        case .revealGameFolder: return "folder"
        }
    }

    public var isPrimary: Bool {
        switch self {
        case .switchBackendAndRelaunch, .upgradeMicroWineToCX, .switchLocaleAndRelaunch, .switchWineGraphicsAndRelaunch:
            return true
        case .openGameSettings, .openRuntimeManager, .viewFullLogs, .revealGameFolder:
            return false
        }
    }
}

public struct LaunchDiagnosticReport: Identifiable, Sendable, Hashable {
    public let id: UUID
    public let game: GameEntry
    public let backend: RuntimeBackend
    public let exitCode: Int32?
    public let severity: DiagnosticSeverity
    public let title: String
    public let explanation: String
    public let evidenceExcerpt: String
    public let suggestions: [String]
    public let quickActions: [DiagnosticQuickAction]
    public let sessionID: UUID?

    public init(
        id: UUID = UUID(),
        game: GameEntry,
        backend: RuntimeBackend,
        exitCode: Int32?,
        severity: DiagnosticSeverity,
        title: String,
        explanation: String,
        evidenceExcerpt: String,
        suggestions: [String],
        quickActions: [DiagnosticQuickAction],
        sessionID: UUID? = nil
    ) {
        self.id = id
        self.game = game
        self.backend = backend
        self.exitCode = exitCode
        self.severity = severity
        self.title = title
        self.explanation = explanation
        self.evidenceExcerpt = evidenceExcerpt
        self.suggestions = suggestions
        self.quickActions = quickActions
        self.sessionID = sessionID
    }
}

public enum LaunchDiagnosticsAnalyzer {
    /// Strips high-volume MoltenVK Vulkan extension enumeration spam and shell prompt echoes.
    public static func filterLogNoise(_ rawLogs: String) -> [String] {
        let lines = rawLogs.components(separatedBy: .newlines)
        var filtered: [String] = []
        filtered.reserveCapacity(min(lines.count, 64))

        var insideVulkanList = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if trimmed.hasPrefix("$ ") { continue }
            if trimmed.hasPrefix("[Process exited with status") { continue }
            if trimmed.hasPrefix("[mvk-info]") {
                insideVulkanList = trimmed.contains("Vulkan extensions") || trimmed.contains("GPU device:") || trimmed.contains("Created VkInstance")
                continue
            }
            if trimmed.hasPrefix("VK_") || trimmed.hasPrefix("model:") || trimmed.hasPrefix("type:")
                || trimmed.hasPrefix("vendorID:") || trimmed.hasPrefix("deviceID:")
                || trimmed.hasPrefix("pipelineCacheUUID:") || trimmed.hasPrefix("GPU memory")
                || trimmed.hasPrefix("Metal Shading Language") || trimmed.hasPrefix("supports the following GPU")
                || trimmed.hasPrefix("GPU Family") || trimmed.hasPrefix("Read-Write Texture") {
                continue
            }
            if insideVulkanList && line.hasPrefix("\t") {
                continue
            }
            insideVulkanList = false
            if trimmed.hasPrefix("002c:err:wineboot:process_run_key") {
                continue
            }
            filtered.append(trimmed)
        }
        return filtered
    }

    public static func analyze(
        game: GameEntry,
        backend: RuntimeBackend,
        exitCode: Int32?,
        logs: String,
        wineExecutableURL: URL? = nil,
        sessionID: UUID? = nil
    ) -> LaunchDiagnosticReport? {
        let lower = logs.lowercased()
        let meaningfulLines = filterLogNoise(logs)
        let excerpt = meaningfulLines.suffix(8).joined(separator: "\n")

        // Rule 1: mkxp-z Windows DLL / Win32API call (`dlopen(.../kernel32)` etc.)
        if backend == .mkxpZ && (
            (lower.contains("dlopen(") && (
                lower.contains("kernel32") || lower.contains("user32") || lower.contains("winmm")
                    || lower.contains("gdi32") || lower.contains("shell32") || lower.contains(".dll")
            ))
            || lower.contains("win32api")
            || lower.contains("failed loading ")
        ) {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "游戏脚本调用了 Windows 系统 DLL，mkxp-z 无法运行",
                explanation: "该 RPG Maker 游戏在启动脚本中直接调用了 Windows 专属 API（如 kernel32 / Win32API / 自定义 .dll 扩展）。原生 macOS 版 mkxp-z 无法加载 Windows DLL，需要改用 Micro-Wine 兼容层运行原版 Game.exe。",
                evidenceExcerpt: excerpt.isEmpty ? "RuntimeError: Win32API / Windows DLL dlopen failed" : excerpt,
                suggestions: [
                    "点击下方按钮切换至 Micro-Wine 并直接以 Windows 兼容模式启动（已保留原游戏存档）。",
                    "如果尚未下载 Micro-Wine，可在 Runtime Manager 中一键安装 CrossOver wine32on64 内核。"
                ],
                quickActions: [.switchBackendAndRelaunch(.microWine), .viewFullLogs, .openGameSettings],
                sessionID: sessionID
            )
        }

        // Rule 2: Wine 11 WoW64 32-bit SEH stack-limit crash (`wow64cpu.dll` / KiriKiri2 / Borland)
        if lower.contains("wow64cpu.dll") || lower.contains("exception frame is not in stack limits") || lower.contains("code=eefface") {
            let flavorNote = wineExecutableURL.map { MicroWineManager().hasWine32on64(executableURL: $0) } == true
                ? "当前 Wine 触发了 32 位 SEH 栈帧异常。"
                : "当前安装的 Micro-Wine 为 Wine 11 WoW64 实验架构，在 Rosetta 2 下运行 32 位 KiriKiri2 / Borland 引擎程序时会因 wow64cpu.dll 栈限检查崩溃。"
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "32 位 Windows 兼容内核触发 SEH 崩溃（需 CrossOver wine32on64）",
                explanation: "\(flavorNote) 安装或升级至独立完整的 CrossOver 23.7.1 Wine（内置真 macOS wine32on64 32 位转译层）即可绕过 wow64cpu.dll 异常。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    "点击下方「Upgrade Micro-Wine (CrossOver wine32on64)」安装/重装完整版 CrossOver Wine 兼容内核。",
                    "如为 3D/D3D11 游戏，可再将图形后端切换为 WineD3D 排查兼容性。"
                ],
                quickActions: [.upgradeMicroWineToCX, .switchWineGraphicsAndRelaunch(.wined3d), .viewFullLogs],
                sessionID: sessionID
            )
        }

        // Rule 3: mkxp-z Downloads block, Config::read exception, or PathCache crash
        if backend == .mkxpZ && (
            lower.contains("cannot run from the downloads directory")
                || lower.contains("config::read")
                || lower.contains("physfs_enumerate")
                || lower.contains("could not read game.ini")
        ) {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "mkxp-z 无法读取游戏目录或配置（已建议使用 Micro-Wine）",
                explanation: "mkxp-z 对目录路径编码、Downloads 路径检查或文件缓存敏感，导致初始化阶段异常退出。可以改用 Micro-Wine 运行原版 Game.exe。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    "点击下方「Switch to Micro-Wine & Relaunch」使用 Windows 容器运行。",
                    "也可以检查游戏目录内的 Game.ini 与 Data.rgss* 封包是否完整。"
                ],
                quickActions: [.switchBackendAndRelaunch(.microWine), .revealGameFolder, .viewFullLogs],
                sessionID: sessionID
            )
        }

        // Rule 4 (Live & Exit): macOS dynamic linker missing .dylib / @rpath dependency (must run BEFORE Missing RTP)
        if lower.contains("dyld[") || lower.contains("library not loaded:") || (lower.contains("@rpath/") && lower.contains(".dylib")) {
            let actions: [DiagnosticQuickAction] = backend == .microWine
                ? [.upgradeMicroWineToCX, .openRuntimeManager, .viewFullLogs]
                : [.openRuntimeManager, .viewFullLogs]
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "运行时组件缺少动态库依赖（dyld 加载失败）",
                explanation: "已安装的运行时组件内部缺少必须的 macOS `.dylib` 动态库（例如部分非完整封装的 Wine 缺少 `libinotify.0.dylib`），导致系统动态链接器直接终止启动，并非游戏本身缺少文件。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    backend == .microWine ? "点击下方按钮重装自包含全部动态库的 CrossOver 23.7.1（wine32on64）完整包。" : "前往 Runtime Manager 重新安装该引擎组件。",
                    "新版 \(PlayfolioBrand.name) 安装器已在提交前内置 `wineserver --version` 自检，可彻底拦截残缺包体。"
                ],
                quickActions: actions,
                sessionID: sessionID
            )
        }

        // Only evaluate broader/generic rules once the process has actually exited with a non-zero code
        guard let exitCode, exitCode != 0 else {
            return nil
        }

        // Rule 5: KirikiriSDL2 failed (Windows DLL plugins / custom encrypted .xp3)
        if backend == .kirikiriSDL2 {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "KirikiriSDL2 无法启动该 KiriKiri 游戏（多为 Windows 插件或加密封包）",
                explanation: "原生开源 KirikiriSDL2 不支持 Windows 平台 .dll 扩展插件（如 agg.dll、layerExSave.dll、加密解码 DLL 等）。这类 KiriKiri2/Z 游戏需要通过 Micro-Wine 运行。",
                evidenceExcerpt: excerpt.isEmpty ? "krkrsdl2 exited with status \(exitCode) without console output." : excerpt,
                suggestions: [
                    "切换后端至 Micro-Wine（CrossOver wine32on64），直接执行游戏目录内的 Windows 启动程序。",
                    "若切换后依旧报错，请确保 Runtime Manager 中的 Micro-Wine 已更新至 CrossOver wine32on64。"
                ],
                quickActions: [.switchBackendAndRelaunch(.microWine), .openRuntimeManager, .revealGameFolder],
                sessionID: sessionID
            )
        }

        // Rule 6: Direct3D / DXMT / MoltenVK error
        if lower.contains("err:d3d") || lower.contains("dxmt") || lower.contains("vk_error") || lower.contains("failed to create d3d") {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "Direct3D / DXMT 图形后端初始化失败",
                explanation: "当前游戏的图形渲染管线与 DXMT (D3D10/11 → Metal) 发生兼容冲突，建议改用 WineD3D（OpenGL / DirectDraw）或启用虚拟桌面。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    "点击下方按钮切换至 WineD3D 并重新启动。",
                    "可在 Game Settings 中填写 Virtual Desktop（例如 1280x720）。"
                ],
                quickActions: [.switchWineGraphicsAndRelaunch(.wined3d), .openGameSettings, .viewFullLogs],
                sessionID: sessionID
            )
        }

        // Rule 7: Missing RTP or missing asset file (explicitly ignore dyld errors)
        if !lower.contains("dyld[") && !lower.contains("library not loaded")
            && (lower.contains("unable to find file") || lower.contains("no such file") || (lower.contains("rtp") && lower.contains("not found"))) {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "缺少游戏资源文件或 RPG Maker 运行库（RTP）",
                explanation: "游戏运行时提示找不到指定的资源、脚本或公共 RTP 运行库（例如 RGSS3 RTP / RPG Maker 2000 RTP），请确认压缩包是否解压完整或目录内文件未损坏。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    "打开游戏目录检查 Data / Graphics / Audio / .rgss3a 等核心文件是否完整。",
                    "若游戏依赖系统安装的 Windows 版 RTP，可切至 Micro-Wine 并安装对应 RTP。"
                ],
                quickActions: [.revealGameFolder, .switchBackendAndRelaunch(.microWine), .openGameSettings],
                sessionID: sessionID
            )
        }

        // Rule 7: Encoding / locale / font error
        if lower.contains("encoding::") || lower.contains("invalid byte sequence") || lower.contains("mojibake") {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "游戏文本编码或系统区域不匹配",
                explanation: "游戏启动时遇到了字符编码转换失败，常见于日文 Shift-JIS 或简体中文 GBK 路径/脚本被当前区域环境误解析。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    "对于日文原版游戏请尝试切换至 Japanese Locale（ja_JP.UTF-8）；",
                    "对于中文汉化版游戏请切换至 Chinese Locale（zh_CN.UTF-8）。"
                ],
                quickActions: [.switchLocaleAndRelaunch(.zhCN), .switchLocaleAndRelaunch(.jaJP), .openGameSettings],
                sessionID: sessionID
            )
        }

        // Rule 8: Rosetta 2 / Gatekeeper / macOS dynamic library load error
        if lower.contains("bad cpu type") || lower.contains("rosetta") || lower.contains("operation not permitted") || lower.contains("library not loaded") || lower.contains("code signature") {
            return LaunchDiagnosticReport(
                game: game,
                backend: backend,
                exitCode: exitCode,
                severity: .error,
                title: "系统兼容环境（Rosetta 2 / 签名 / 权限）受阻",
                explanation: "macOS 阻止了组件二进制加载，或当前机器缺少 Rosetta 2 转译组件（仅 Apple Silicon 运行 x86_64/Wine 时需要）。",
                evidenceExcerpt: excerpt,
                suggestions: [
                    "前往 Runtime Manager 检查 Rosetta 2 状态并尝试 Reinstall 对应组件。",
                    "如终端提示缺 Rosetta 2，可运行 `softwareupdate --install-rosetta`。"
                ],
                quickActions: [.openRuntimeManager, .viewFullLogs, .revealGameFolder],
                sessionID: sessionID
            )
        }

        // Rule 9: Generic fallback with extracted log evidence
        var actions: [DiagnosticQuickAction] = []
        if backend != .microWine && game.engine.supportedBackends.contains(.microWine) {
            actions.append(.switchBackendAndRelaunch(.microWine))
        }
        actions.append(contentsOf: [.openGameSettings, .viewFullLogs, .revealGameFolder])

        return LaunchDiagnosticReport(
            game: game,
            backend: backend,
            exitCode: exitCode,
            severity: .error,
            title: "\(game.title) 启动异常退出（退出码 \(exitCode)）",
            explanation: "引擎 \(backend.displayName) 在运行期间异常终止（退出码 \(exitCode)）。下面截取了最核心的错误日志上下文，你也可以切换运行引擎或打开完整日志进一步排查。",
            evidenceExcerpt: excerpt.isEmpty ? "No stderr/stdout error lines were emitted (exit code \(exitCode))." : excerpt,
            suggestions: [
                backend != .microWine ? "尝试点击下方「Switch to Micro-Wine & Relaunch」使用 Windows 容器兼容运行。" : "尝试在 Game Settings 中调整 Graphics Backend（WineD3D / DXMT）或 Locale（中文 / 日文）。",
                "检查游戏目录内的 .exe / 存档写入权限是否正常。"
            ],
            quickActions: actions,
            sessionID: sessionID
        )
    }
}
