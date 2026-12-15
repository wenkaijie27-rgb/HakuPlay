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

public enum HakuPopoverWidgetID: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case localOCR
    case openLibrary
    case importFolder
    case importArchive
    case discoverGames
    case activeSessions
    case gameBoostBar
    case quickLaunch
    case runtimeHealth
    case quickDropZone

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .localOCR: "text.viewfinder"
        case .openLibrary: "square.grid.2x2.fill"
        case .importFolder: "folder.badge.plus"
        case .importArchive: "archivebox.fill"
        case .discoverGames: "safari.fill"
        case .activeSessions: "play.circle.fill"
        case .gameBoostBar: "gauge.with.needle.fill"
        case .quickLaunch: "gamecontroller.fill"
        case .runtimeHealth: "cpu"
        case .quickDropZone: "arrow.down.doc.fill"
        }
    }

    public var isActionTile: Bool {
        switch self {
        case .localOCR, .openLibrary, .importFolder, .importArchive, .discoverGames:
            return true
        case .activeSessions, .gameBoostBar, .quickLaunch, .runtimeHealth, .quickDropZone:
            return false
        }
    }

    public var snapsToFullWidthAtMaxCols: Bool {
        !isActionTile
    }

    public var minSpan: HakuPopoverWidgetSpan {
        switch self {
        case .localOCR, .openLibrary, .importFolder, .importArchive, .discoverGames:
            return HakuPopoverWidgetSpan(cols: 1, rows: 1)
        case .runtimeHealth:
            return HakuPopoverWidgetSpan(cols: 2, rows: 1)
        case .activeSessions, .gameBoostBar:
            return HakuPopoverWidgetSpan(cols: 3, rows: 1)
        case .quickLaunch, .quickDropZone:
            return HakuPopoverWidgetSpan(cols: 3, rows: 2)
        }
    }

    public var maxSpan: HakuPopoverWidgetSpan {
        switch self {
        case .localOCR, .openLibrary, .importFolder, .importArchive, .discoverGames:
            return HakuPopoverWidgetSpan(cols: 3, rows: 2)
        case .runtimeHealth:
            return HakuPopoverWidgetSpan(cols: 6, rows: 1)
        case .gameBoostBar:
            return HakuPopoverWidgetSpan(cols: 6, rows: 2)
        case .activeSessions, .quickDropZone:
            return HakuPopoverWidgetSpan(cols: 6, rows: 3)
        case .quickLaunch:
            return HakuPopoverWidgetSpan(cols: 6, rows: 4)
        }
    }

    public var defaultSpan: HakuPopoverWidgetSpan {
        switch self {
        case .localOCR:
            return HakuPopoverWidgetSpan(cols: 2, rows: 1)
        case .openLibrary, .importFolder, .discoverGames:
            return HakuPopoverWidgetSpan(cols: 1, rows: 1)
        case .importArchive:
            return HakuPopoverWidgetSpan(cols: 2, rows: 1)
        case .gameBoostBar, .runtimeHealth:
            return HakuPopoverWidgetSpan(cols: 6, rows: 1)
        case .activeSessions, .quickLaunch, .quickDropZone:
            return HakuPopoverWidgetSpan(cols: 6, rows: 2)
        }
    }

    public func compactTileTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .localOCR: L10n.t("OCR", "OCR", lang)
        case .openLibrary: L10n.t("游戏库", "Library", lang)
        case .importFolder: L10n.t("导入目录", "Folder", lang)
        case .importArchive: L10n.t("导入压缩包", "Archive", lang)
        case .discoverGames: L10n.t("发现", "Discover", lang)
        case .activeSessions: L10n.t("运行中", "Active", lang)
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
        case .activeSessions: L10n.t("运行中会话控制", "Active Sessions", lang)
        case .gameBoostBar: L10n.t("倍速与静音控制栏", "Speed & Mute Boost Bar", lang)
        case .quickLaunch: L10n.t("快速启动游戏", "Quick Launch Games", lang)
        case .runtimeHealth: L10n.t("运行时状态条", "Runtime Health Bar", lang)
        case .quickDropZone: L10n.t("文件拖放导入区", "Quick Drop Zone", lang)
        }
    }

    public func localizedSubtitle(_ lang: AppLanguage) -> String {
        switch self {
        case .localOCR: L10n.t("⇧⌘T 唤出游戏悬浮翻译取景框，支持 1×1 到宽幅拉伸", "Toggle floating Apple Vision OCR (⇧⌘T) from 1×1 to wide hero", lang)
        case .openLibrary: L10n.t("一键唤醒 HakuPlay 主库与分类面板", "Open the main HakuPlay library window", lang)
        case .importFolder: L10n.t("选择游戏目录、.exe 或 .swf 并自动指纹识别", "Pick game folders, .exe, or .swf with auto-fingerprinting", lang)
        case .importArchive: L10n.t("自动识别 Shift-JIS / GBK 编码并解压 .zip/.7z/.rar", "Extract .zip/.7z/.rar with Shift-JIS / GBK decoding", lang)
        case .discoverGames: L10n.t("打开 BYOS 游戏源浏览或直链 URL 一键下载", "Browse optional free indie feeds & direct URL importer", lang)
        case .activeSessions: L10n.t("查看当前运行中的游戏并快速停止或查看日志", "Monitor running games, view logs, or stop processes", lang)
        case .gameBoostBar: L10n.t("在菜单栏直接切换 1.0x/1.2x/1.5x/2.0x 倍速与一键静音", "Toggle 1.0x/1.2x/1.5x/2.0x speed presets & mute live", lang)
        case .quickLaunch: L10n.t("直接从菜单栏点击启动收藏或最近玩过的游戏", "Launch favorite and recent games with one click", lang)
        case .runtimeHealth: L10n.t("显示已安装 Tier 1/2/3 模块数量与更新提醒", "Shows installed runtime count and update badge", lang)
        case .quickDropZone: L10n.t("直接把游戏文件夹或压缩包拖入弹窗即可导入", "Drag game folders or archives directly into the popover", lang)
        }
    }
}

public enum HakuPopoverLayoutPreset: String, CaseIterable, Identifiable, Sendable {
    case fullLauncher
    case compactHUD
    case quickDrop
    case minimalLibrary

    public var id: String { rawValue }

    public var widgets: [HakuPopoverWidgetID] {
        switch self {
        case .fullLauncher:
            [.localOCR, .openLibrary, .importFolder, .activeSessions, .gameBoostBar, .quickLaunch, .runtimeHealth]
        case .compactHUD:
            [.localOCR, .openLibrary, .gameBoostBar, .activeSessions]
        case .quickDrop:
            [.localOCR, .importFolder, .importArchive, .quickDropZone, .quickLaunch]
        case .minimalLibrary:
            [.localOCR, .openLibrary, .discoverGames, .quickLaunch]
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .fullLauncher: L10n.t("全能控制台 (默认)", "Full Control Center (Default)", lang)
        case .compactHUD: L10n.t("游戏伴侣紧凑 HUD", "Compact Companion HUD", lang)
        case .quickDrop: L10n.t("拖拽极速导入", "Quick Import & Drop", lang)
        case .minimalLibrary: L10n.t("极简游戏启动器", "Minimal Launcher", lang)
        }
    }
}
