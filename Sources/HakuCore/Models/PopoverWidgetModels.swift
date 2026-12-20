import CoreGraphics
import Foundation

public enum HakuPopoverWidgetSize: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case compact
    case medium
    case large

    public var id: String { rawValue }

    public func localizedShortLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .compact: L10n.t("小", "S", lang)
        case .medium: L10n.t("中", "M", lang)
        case .large: L10n.t("大", "L", lang)
        }
    }
}

/// 2D Control Center tile grid span (`cols` wide × `rows` tall).
public struct HakuPopoverWidgetSpan: Codable, Equatable, Hashable, Sendable {
    public var cols: Int
    public var rows: Int

    public init(cols: Int, rows: Int) {
        self.cols = min(6, max(1, cols))
        self.rows = min(5, max(1, rows))
    }

    public static func gridColumns(forContentWidth width: CGFloat) -> Int {
        if width < 325 { return 3 }
        if width < 460 { return 4 }
        if width < 550 { return 5 }
        return 6
    }

    public func clamped(
        minSpan: HakuPopoverWidgetSpan,
        maxSpan: HakuPopoverWidgetSpan,
        maxColumns: Int = 6
    ) -> HakuPopoverWidgetSpan {
        let effMaxCols = max(minSpan.cols, min(maxColumns, maxSpan.cols))
        let c = min(effMaxCols, max(minSpan.cols, cols))
        let r = min(maxSpan.rows, max(minSpan.rows, rows))
        return HakuPopoverWidgetSpan(cols: c, rows: r)
    }

    public var badgeText: String {
        "\(cols)×\(rows)"
    }
}

/// Controls & live telemetry widgets that can be pinned directly onto the macOS system Menu Bar.
public enum HakuMenuBarPinID: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case fps
    case memory
    case cpu
    case gpu
    case telemetryCombo
    case localOCR
    case hdUpscaler
    case quickMute

    public var id: String { rawValue }

    public var isTelemetryMetric: Bool {
        switch self {
        case .fps, .memory, .cpu, .gpu, .telemetryCombo:
            return true
        case .localOCR, .hdUpscaler, .quickMute:
            return false
        }
    }

    public var systemImage: String {
        switch self {
        case .fps: "speedometer"
        case .memory: "memorychip"
        case .cpu: "cpu"
        case .gpu: "display"
        case .telemetryCombo: "waveform.path.ecg"
        case .localOCR: "text.viewfinder"
        case .hdUpscaler: "sparkles.tv"
        case .quickMute: "speaker.wave.2.fill"
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .fps: L10n.t("实时帧率 FPS", "Live FPS", lang)
        case .memory: L10n.t("总内存", "Total RAM", lang)
        case .cpu: L10n.t("总 CPU %", "Total CPU", lang)
        case .gpu: L10n.t("GPU 占用", "GPU %", lang)
        case .telemetryCombo: L10n.t("总性能状态条", "Total Telemetry", lang)
        case .localOCR: "Local OCR"
        case .hdUpscaler: L10n.t("画面增强", "Enhancement", lang)
        case .quickMute: L10n.t("一键静音", "Quick Mute", lang)
        }
    }

    public func sampleMenuBarText(_ lang: AppLanguage) -> String {
        switch self {
        case .fps: "60 FPS"
        case .memory: "1.2G"
        case .cpu: "CPU 24%"
        case .gpu: "GPU 18%"
        case .telemetryCombo: L10n.t("3款 · 1.2G", "3 Live · 1.2G", lang)
        case .localOCR: "OCR"
        case .hdUpscaler: L10n.t("增强", "HD", lang)
        case .quickMute: L10n.t("静音", "Mute", lang)
        }
    }
}

public enum HakuPopoverWidgetID: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case localOCR
    case openLibrary
    case importFolder
    case importArchive
    case discoverGames
    case upscalerToggle
    case activeSessions
    case telemetryOverview
    case fpsMeter
    case memoryMeter
    case cpuMeter
    case gpuMeter
    case gameBoostBar
    case quickLaunch
    case runtimeHealth
    case quickDropZone

    public var id: String { rawValue }

    public var menuBarPinID: HakuMenuBarPinID? {
        switch self {
        case .localOCR: .localOCR
        case .upscalerToggle: .hdUpscaler
        case .gameBoostBar: .quickMute
        case .telemetryOverview: .telemetryCombo
        case .fpsMeter: .fps
        case .memoryMeter: .memory
        case .cpuMeter: .cpu
        case .gpuMeter: .gpu
        case .openLibrary, .importFolder, .importArchive, .discoverGames, .activeSessions, .quickLaunch, .runtimeHealth, .quickDropZone:
            nil
        }
    }

    public var systemImage: String {
        switch self {
        case .localOCR: "text.viewfinder"
        case .openLibrary: "square.grid.2x2.fill"
        case .importFolder: "folder.badge.plus"
        case .importArchive: "archivebox.fill"
        case .discoverGames: "safari.fill"
        case .upscalerToggle: "sparkles.tv.fill"
        case .activeSessions: "play.circle.fill"
        case .telemetryOverview: "waveform.path.ecg"
        case .fpsMeter: "speedometer"
        case .memoryMeter: "memorychip"
        case .cpuMeter: "cpu"
        case .gpuMeter: "display"
        case .gameBoostBar: "gauge.with.needle.fill"
        case .quickLaunch: "gamecontroller.fill"
        case .runtimeHealth: "wrench.and.screwdriver.fill"
        case .quickDropZone: "arrow.down.doc.fill"
        }
    }

    /// Only single-action clickable button tiles should receive Apple TV 3D parallax tilt.
    public var isActionTile: Bool {
        switch self {
        case .localOCR, .openLibrary, .importFolder, .importArchive, .discoverGames, .upscalerToggle:
            return true
        case .activeSessions, .telemetryOverview, .fpsMeter, .memoryMeter, .cpuMeter, .gpuMeter, .gameBoostBar, .quickLaunch, .runtimeHealth, .quickDropZone:
            return false
        }
    }

    public var snapsToFullWidthAtMaxCols: Bool {
        !isActionTile
    }

    public var minSpan: HakuPopoverWidgetSpan {
        switch self {
        case .localOCR, .openLibrary, .importFolder, .importArchive, .discoverGames, .upscalerToggle,
             .fpsMeter, .memoryMeter, .cpuMeter, .gpuMeter:
            return HakuPopoverWidgetSpan(cols: 1, rows: 1)
        case .runtimeHealth:
            return HakuPopoverWidgetSpan(cols: 2, rows: 1)
        case .activeSessions, .gameBoostBar, .telemetryOverview:
            return HakuPopoverWidgetSpan(cols: 3, rows: 1)
        case .quickLaunch, .quickDropZone:
            return HakuPopoverWidgetSpan(cols: 3, rows: 2)
        }
    }

    public var maxSpan: HakuPopoverWidgetSpan {
        switch self {
        case .localOCR, .openLibrary, .importFolder, .importArchive, .discoverGames, .upscalerToggle,
             .fpsMeter, .memoryMeter, .cpuMeter, .gpuMeter:
            return HakuPopoverWidgetSpan(cols: 3, rows: 2)
        case .runtimeHealth:
            return HakuPopoverWidgetSpan(cols: 6, rows: 1)
        case .gameBoostBar:
            return HakuPopoverWidgetSpan(cols: 6, rows: 2)
        case .activeSessions, .telemetryOverview, .quickDropZone:
            return HakuPopoverWidgetSpan(cols: 6, rows: 3)
        case .quickLaunch:
            return HakuPopoverWidgetSpan(cols: 6, rows: 4)
        }
    }

    public var defaultSpan: HakuPopoverWidgetSpan {
        switch self {
        case .localOCR:
            return HakuPopoverWidgetSpan(cols: 2, rows: 1)
        case .openLibrary, .importFolder, .discoverGames, .upscalerToggle,
             .fpsMeter, .memoryMeter, .cpuMeter, .gpuMeter:
            return HakuPopoverWidgetSpan(cols: 1, rows: 1)
        case .importArchive:
            return HakuPopoverWidgetSpan(cols: 2, rows: 1)
        case .gameBoostBar, .runtimeHealth, .telemetryOverview:
            return HakuPopoverWidgetSpan(cols: 6, rows: 1)
        case .activeSessions, .quickLaunch, .quickDropZone:
            return HakuPopoverWidgetSpan(cols: 6, rows: 2)
        }
    }

    public func compactTileTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .localOCR: "OCR"
        case .openLibrary: L10n.t("游戏库", "Library", lang)
        case .importFolder: L10n.t("导入目录", "Folder", lang)
        case .importArchive: L10n.t("导入压缩包", "Archive", lang)
        case .discoverGames: L10n.t("发现", "Discover", lang)
        case .upscalerToggle: L10n.t("增强", "HD", lang)
        case .activeSessions: L10n.t("运行中", "Active", lang)
        case .telemetryOverview: L10n.t("性能监控", "Telemetry", lang)
        case .fpsMeter: "FPS"
        case .memoryMeter: L10n.t("内存", "RAM", lang)
        case .cpuMeter: "CPU"
        case .gpuMeter: "GPU"
        case .gameBoostBar: L10n.t("倍速/音量", "Boost", lang)
        case .quickLaunch: L10n.t("快速启动", "Launch", lang)
        case .runtimeHealth: L10n.t("运行时", "Runtimes", lang)
        case .quickDropZone: L10n.t("拖放", "Drop", lang)
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .localOCR: L10n.t("Local OCR 悬浮翻译", "Local OCR Overlay", lang)
        case .openLibrary: L10n.t("打开游戏库", "Open Library", lang)
        case .importFolder: L10n.t("导入游戏目录", "Import Folder", lang)
        case .importArchive: L10n.t("导入压缩包", "Import Archive", lang)
        case .discoverGames: L10n.t("发现与 URL 导入", "Discover Games", lang)
        case .upscalerToggle: L10n.t("画面增强开关", "Image Enhancement", lang)
        case .activeSessions: L10n.t("运行中会话控制", "Active Sessions", lang)
        case .telemetryOverview: L10n.t("多游戏资源总览", "Game Resource Overview", lang)
        case .fpsMeter: L10n.t("单游戏实时帧率 (FPS)", "Per-Game Live FPS", lang)
        case .memoryMeter: L10n.t("游戏总内存 (RAM)", "Total Game RAM", lang)
        case .cpuMeter: L10n.t("游戏总 CPU (%)", "Total Game CPU %", lang)
        case .gpuMeter: L10n.t("显卡负载 (GPU%)", "GPU Load Meter", lang)
        case .gameBoostBar: L10n.t("单游戏快捷控制条", "Per-Game Boost Bar", lang)
        case .quickLaunch: L10n.t("快速启动游戏", "Quick Launch Games", lang)
        case .runtimeHealth: L10n.t("运行时状态条", "Runtime Health Bar", lang)
        case .quickDropZone: L10n.t("文件拖放导入区", "Quick Drop Zone", lang)
        }
    }

    public func localizedSubtitle(_ lang: AppLanguage) -> String {
        switch self {
        case .localOCR: L10n.t("⇧⌘T 唤出悬浮翻译取景框 · 可拖到顶部菜单栏固定", "Toggle floating Vision OCR (⇧⌘T) · Pinnable to Menu Bar", lang)
        case .openLibrary: L10n.t("一键唤醒 \(PlayfolioBrand.name) 主库与分类面板", "Open the main \(PlayfolioBrand.name) library window", lang)
        case .importFolder: L10n.t("选择游戏目录、.exe 或 .swf 并自动指纹识别", "Pick game folders, .exe, or .swf with auto-fingerprinting", lang)
        case .importArchive: L10n.t("自动识别 Shift-JIS / GBK 编码并解压 .zip/.7z/.rar", "Extract .zip/.7z/.rar with Shift-JIS / GBK decoding", lang)
        case .discoverGames: L10n.t("打开 BYOS 游戏源浏览或直链 URL 一键下载", "Browse optional free indie feeds & direct URL importer", lang)
        case .upscalerToggle: L10n.t("免录屏权限，直接开关当前目标游戏的画面增强 · 可固定", "Zero-permission native render-layer HD toggle for target game · Pinnable", lang)
        case .activeSessions: L10n.t("查看全部并发游戏并快速切回、超清或停止", "Monitor all concurrent games, switch targets, or stop processes", lang)
        case .telemetryOverview: L10n.t("单款显示 FPS/内存/CPU/GPU；多款同时运行自动汇总总内存、总 CPU 与 GPU 负载", "Single game FPS/RAM/CPU/GPU; auto-aggregates Total RAM, CPU & GPU when multi-running", lang)
        case .fpsMeter: L10n.t("多款游戏运行时点击卡片即可循环切换监控目标 · 可固定", "Live per-game FPS; click card to cycle target game · Pinnable", lang)
        case .memoryMeter: L10n.t("统计所有运行中游戏及 Wine 子进程合计物理内存 · 可固定", "Total physical RAM across all active games & Wine trees · Pinnable", lang)
        case .cpuMeter: L10n.t("汇总全部运行中游戏进程树 CPU 占用率 · 可固定", "Aggregate CPU usage across all running game trees · Pinnable", lang)
        case .gpuMeter: L10n.t("通过 Apple IOKit IOAccelerator 采样实时 GPU 负载 · 可固定", "IOKit IOAccelerator GPU load · Pinnable to Menu Bar", lang)
        case .gameBoostBar: L10n.t("多游戏时支持下拉切换目标，独立调节倍速、静音与画面增强", "Switch target game in dropdown to control speed, mute & native HD", lang)
        case .quickLaunch: L10n.t("直接从菜单栏点击启动收藏或最近玩过的游戏", "Launch favorite and recent games with one click", lang)
        case .runtimeHealth: L10n.t("显示已安装 Tier 1/2/3 模块数量与更新提醒", "Shows installed runtime count and update badge", lang)
        case .quickDropZone: L10n.t("直接把游戏文件夹或压缩包拖入弹窗即可导入", "Drag game folders or archives directly into the popover", lang)
        }
    }
}

public enum HakuPopoverLayoutPreset: String, CaseIterable, Identifiable, Sendable {
    case fullLauncher
    case telemetryHUD
    case compactHUD
    case quickDrop
    case minimalLibrary

    public var id: String { rawValue }

    public var widgets: [HakuPopoverWidgetID] {
        switch self {
        case .fullLauncher:
            [.localOCR, .openLibrary, .upscalerToggle, .activeSessions, .telemetryOverview, .gameBoostBar, .quickLaunch, .runtimeHealth]
        case .telemetryHUD:
            [.localOCR, .upscalerToggle, .fpsMeter, .memoryMeter, .telemetryOverview, .activeSessions, .gameBoostBar]
        case .compactHUD:
            [.localOCR, .upscalerToggle, .gameBoostBar, .activeSessions]
        case .quickDrop:
            [.localOCR, .importFolder, .importArchive, .quickDropZone, .quickLaunch]
        case .minimalLibrary:
            [.localOCR, .openLibrary, .discoverGames, .quickLaunch]
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .fullLauncher: L10n.t("全能控制台 (默认)", "Full Control Center (Default)", lang)
        case .telemetryHUD: L10n.t("性能监控 HUD", "Telemetry HUD", lang)
        case .compactHUD: L10n.t("游戏伴侣紧凑 HUD", "Compact Companion HUD", lang)
        case .quickDrop: L10n.t("拖拽极速导入", "Quick Import & Drop", lang)
        case .minimalLibrary: L10n.t("极简游戏启动器", "Minimal Launcher", lang)
        }
    }
}
