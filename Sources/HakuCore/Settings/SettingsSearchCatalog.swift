import Foundation

public enum SettingsSearchItemID: String, CaseIterable, Identifiable, Sendable {
    // General & Lifecycle
    case appLanguage
    case keepResidentInMenuBar
    case autoCheckAppUpdates
    case autoDownloadAppUpdates
    case persistentSigning
    case signingP12Transfer
    case screenRecordingPermission
    case accessibilityPermission
    case settingsBackup
    case restoreAllDefaults
    // Appearance & Popover Studio
    case appearanceMode
    case buttonHoverStyle
    case telemetryOnlyWhenGaming
    case popoverStudioJump
    // Gameplay Boost & Display
    case defaultGameSpeed
    case defaultGameVolume
    case defaultStartMuted
    case enhancementMode
    case enhancementLimit
    case autoSnapshotBeforeTrainer
    case sessionLayoutJump
    // Runtime Defaults
    case wineGraphicsBackend
    case winePrefixMode
    case wineWindowsVersion
    case wineMouseWarpOverride
    case wineEnableESync
    case wineEnableRetinaMode
    case easyRPGPauseOnFocusLost
    case easyRPGVSync
    case mkxpZSmoothScaling
    case mkxpZVSync
    case mkxpZFixedAspectRatio
    // Translation & OCR
    case onlineTranslationEngine
    case liveTranslationFallback
    case translationPageJump
    // Advanced & Developer Tools
    case showAdvancedDeveloperTools
    case webMissingImageGuard
    case webAudioSiblingFallback
    case easyRPGDisableAudio
    case mkxpZFrameSkip
    case mkxpZSolidFonts
    case kirikiriHighDPI
    case onscripterFontOutline
    case nwjsIsolateProfile
    case nwjsDisableGPU
    case diagnosticsFolder
    case diagnosticLogRetention
    case aiPromptStudio
    case aiFixPatchImport
    case localMCPServer

    public var id: String { rawValue }

    public var scrollAnchorID: String {
        switch self {
        case .appLanguage: "section-language"
        case .keepResidentInMenuBar: "section-resident"
        case .autoCheckAppUpdates, .autoDownloadAppUpdates, .persistentSigning, .signingP12Transfer: "section-updates"
        case .screenRecordingPermission, .accessibilityPermission: "section-permissions"
        case .settingsBackup, .restoreAllDefaults: "section-backup"
        case .appearanceMode, .buttonHoverStyle: "section-appearance"
        case .telemetryOnlyWhenGaming, .popoverStudioJump: "section-popover-studio"
        case .defaultGameSpeed, .defaultGameVolume, .defaultStartMuted: "section-speed-audio"
        case .enhancementMode, .enhancementLimit: "section-enhancement"
        case .autoSnapshotBeforeTrainer: "section-snapshot-safety"
        case .sessionLayoutJump: "section-session-layout"
        case .wineGraphicsBackend, .winePrefixMode, .wineWindowsVersion, .wineMouseWarpOverride,
             .wineEnableESync, .wineEnableRetinaMode: "engine-microWine"
        case .easyRPGPauseOnFocusLost, .easyRPGVSync: "engine-easyRPG"
        case .mkxpZSmoothScaling, .mkxpZVSync, .mkxpZFixedAspectRatio: "engine-mkxpZ"
        case .onlineTranslationEngine, .liveTranslationFallback, .translationPageJump: "section-translation"
        case .showAdvancedDeveloperTools: "section-advanced-toggle"
        case .webMissingImageGuard, .webAudioSiblingFallback: "engine-wkWebView"
        case .easyRPGDisableAudio: "engine-easyRPG"
        case .mkxpZFrameSkip, .mkxpZSolidFonts: "engine-mkxpZ"
        case .kirikiriHighDPI: "engine-kirikiriSDL2"
        case .onscripterFontOutline: "engine-onscripterYuri"
        case .nwjsIsolateProfile, .nwjsDisableGPU: "engine-nwjs"
        case .diagnosticsFolder, .diagnosticLogRetention: "section-diagnostics-logs"
        case .aiPromptStudio, .aiFixPatchImport: "section-ai-studio"
        case .localMCPServer: "section-local-mcp"
        }
    }
}

public struct SettingsSearchDescriptor: Identifiable, Sendable, Equatable {
    public let id: SettingsSearchItemID
    public let categoryZh: String
    public let categoryEn: String
    public let titleZh: String
    public let titleEn: String
    public let subtitleZh: String
    public let subtitleEn: String
    public let keywords: [String]
    public let isAdvanced: Bool
    /// Matches `SettingsTab.rawValue` or `"translationOCR"`
    public let targetSection: String

    public func localizedCategory(_ lang: AppLanguage) -> String { L10n.t(categoryZh, categoryEn, lang) }
    public func localizedTitle(_ lang: AppLanguage) -> String { L10n.t(titleZh, titleEn, lang) }
    public func localizedSubtitle(_ lang: AppLanguage) -> String { L10n.t(subtitleZh, subtitleEn, lang) }
}

public enum SettingsSearchCatalog {
    public static let allItems: [SettingsSearchDescriptor] = [
        // General & Lifecycle
        SettingsSearchDescriptor(
            id: .appLanguage,
            categoryZh: "通用", categoryEn: "General",
            titleZh: "界面语言", titleEn: "Interface Language",
            subtitleZh: "实时切换简体中文 / English，无需重启",
            subtitleEn: "Switch Simplified Chinese / English live without restarting",
            keywords: ["language", "zh", "en", "chinese", "english", "语言", "中文", "英文", "双语"],
            isAdvanced: false, targetSection: "general"
        ),
        SettingsSearchDescriptor(
            id: .keepResidentInMenuBar,
            categoryZh: "通用", categoryEn: "General",
            titleZh: "关闭主窗口后保持菜单栏常驻", titleEn: "Keep Resident in Menu Bar",
            subtitleZh: "关闭窗口继续托管游戏与 ⇧⌘T 全局热键",
            subtitleEn: "Keep running games and ⇧⌘T hotkey active when window closes",
            keywords: ["resident", "menu bar", "background", "close", "常驻", "菜单栏", "后台", "关闭"],
            isAdvanced: false, targetSection: "general"
        ),
        SettingsSearchDescriptor(
            id: .autoCheckAppUpdates,
            categoryZh: "更新与权限", categoryEn: "Updates & Access",
            titleZh: "启动时自动检查新版本", titleEn: "Auto-Check for Updates",
            subtitleZh: "每 12 小时静默检查 GitHub Releases（含 ETag 缓存）",
            subtitleEn: "Silently check GitHub Releases every 12 hours with ETag cache",
            keywords: ["update", "github", "release", "check", "etag", "更新", "检查", "版本", "自动检查更新", "检查更新", "自动更新", "检查新版", "版本更新", "关闭自动更新"],
            isAdvanced: false, targetSection: "updatesAndPermissions"
        ),
        SettingsSearchDescriptor(
            id: .autoDownloadAppUpdates,
            categoryZh: "更新与权限", categoryEn: "Updates & Access",
            titleZh: "发现新版后自动下载并持久重签", titleEn: "Auto-Download & Re-sign Updates",
            subtitleZh: "后台预备新版并保留本机签名权限",
            subtitleEn: "Stage updates in background and preserve local persistent signature",
            keywords: ["auto update", "download", "resign", "自动更新", "下载", "重签", "自动下载", "自动下载更新", "无缝更新"],
            isAdvanced: false, targetSection: "updatesAndPermissions"
        ),
        SettingsSearchDescriptor(
            id: .persistentSigning,
            categoryZh: "更新与权限", categoryEn: "Updates & Access",
            titleZh: "本地持久代码签名", titleEn: "Persistent Local Signing",
            subtitleZh: "避免更新后重新授权屏幕录制与辅助功能权限",
            subtitleEn: "Keep Screen Recording & Accessibility granted across updates",
            keywords: ["sign", "codesign", "tcc", "permission", "certificate", "签名", "持久", "权限", "证书", "授权"],
            isAdvanced: false, targetSection: "updatesAndPermissions"
        ),
        SettingsSearchDescriptor(
            id: .signingP12Transfer,
            categoryZh: "更新与权限", categoryEn: "Updates & Access",
            titleZh: "签名证书跨机迁移 (.p12)", titleEn: "Signing Identity Transfer (.p12)",
            subtitleZh: "导出或导入加密 .p12 证书让多台 Mac 共享同一签名身份",
            subtitleEn: "Export or import encrypted .p12 cert to share signing identity across Macs",
            keywords: ["p12", "pkcs12", "export", "import", "certificate", "mac", "证书", "导出", "导入", "换机", "双机", "证书迁移", "签名证书"],
            isAdvanced: false, targetSection: "updatesAndPermissions"
        ),
        SettingsSearchDescriptor(
            id: .screenRecordingPermission,
            categoryZh: "更新与权限", categoryEn: "Updates & Access",
            titleZh: "屏幕录制权限", titleEn: "Screen Recording Permission",
            subtitleZh: "仅用于可选的侧边实时翻译窗 (⇧⌘T)",
            subtitleEn: "Only needed for optional side-by-side Live Translator (⇧⌘T)",
            keywords: ["screen", "recording", "ocr", "tcc", "permission", "屏幕录制", "录屏", "权限"],
            isAdvanced: false, targetSection: "updatesAndPermissions"
        ),
        SettingsSearchDescriptor(
            id: .accessibilityPermission,
            categoryZh: "更新与权限", categoryEn: "Updates & Access",
            titleZh: "辅助功能权限", titleEn: "Accessibility Permission",
            subtitleZh: "仅用于后台全局热键 (⇧⌘T)",
            subtitleEn: "Only needed for background global hotkey (⇧⌘T)",
            keywords: ["accessibility", "hotkey", "tcc", "permission", "辅助功能", "热键", "权限"],
            isAdvanced: false, targetSection: "updatesAndPermissions"
        ),
        SettingsSearchDescriptor(
            id: .settingsBackup,
            categoryZh: "备份与恢复", categoryEn: "Backup & Reset",
            titleZh: "配置备份导出 / 恢复与自动检查点", titleEn: "Backup Export / Import & Checkpoints",
            subtitleZh: "导出 JSON 迁移设置或一键还原最近 10 份自动检查点",
            subtitleEn: "Export JSON backup or restore one of the last 10 automatic checkpoints",
            keywords: ["backup", "export", "import", "restore", "checkpoint", "json", "undo", "备份", "导出", "恢复", "检查点", "迁移"],
            isAdvanced: false, targetSection: "backupReset"
        ),
        SettingsSearchDescriptor(
            id: .restoreAllDefaults,
            categoryZh: "备份与恢复", categoryEn: "Backup & Reset",
            titleZh: "一键恢复默认设置", titleEn: "Reset All Settings to Defaults",
            subtitleZh: "仅重置 App 设置（保留游戏库与存档），且支持 ⌘Z 撤回",
            subtitleEn: "Resets app preferences only (keeps games & saves) and remains undoable with ⌘Z",
            keywords: ["reset", "default", "factory", "undo", "恢复默认", "重置", "撤回", "撤销", "一键恢复", "重置设置"],
            isAdvanced: false, targetSection: "backupReset"
        ),
        // Appearance & Popover
        SettingsSearchDescriptor(
            id: .appearanceMode,
            categoryZh: "通用", categoryEn: "General",
            titleZh: "外观模式", titleEn: "Appearance Mode",
            subtitleZh: "跟随系统 / 浅色 / 深色",
            subtitleEn: "Follow System / Light / Dark",
            keywords: ["theme", "dark", "light", "system", "appearance", "外观", "深色", "浅色", "主题", "玻璃"],
            isAdvanced: false, targetSection: "general"
        ),
        SettingsSearchDescriptor(
            id: .buttonHoverStyle,
            categoryZh: "通用", categoryEn: "General",
            titleZh: "按钮悬停动效", titleEn: "Button Hover Style",
            subtitleZh: "Apple TV 3D 视差 / 液态玻璃高亮 / 无动效",
            subtitleEn: "Apple TV 3D Parallax / Liquid Glass Highlight / None",
            keywords: ["hover", "parallax", "3d", "apple tv", "animation", "动效", "视差", "悬停"],
            isAdvanced: false, targetSection: "general"
        ),
        SettingsSearchDescriptor(
            id: .telemetryOnlyWhenGaming,
            categoryZh: "菜单栏与弹窗", categoryEn: "Menu Bar & Popover",
            titleZh: "性能指标仅在游戏运行时显示于菜单栏", titleEn: "Show Menu Bar Telemetry Only When Gaming",
            subtitleZh: "平时保持顶部菜单栏简洁，启动游戏后自动浮现 FPS/RAM 等",
            subtitleEn: "Keep menu bar clean when idle and show telemetry while playing",
            keywords: ["telemetry", "fps", "ram", "cpu", "gpu", "pin", "status", "性能", "菜单栏", "指标", "遥测"],
            isAdvanced: false, targetSection: "menuBarPopover"
        ),
        SettingsSearchDescriptor(
            id: .popoverStudioJump,
            categoryZh: "菜单栏与弹窗", categoryEn: "Menu Bar & Popover",
            titleZh: "菜单栏弹窗实时定制工作室", titleEn: "Menu Bar Popover Studio",
            subtitleZh: "拖拽排序卡片、调整网格宽高并固定指标到顶部菜单栏",
            subtitleEn: "Drag & drop widgets, resize grid, and pin metrics to the menu bar",
            keywords: ["popover", "widget", "studio", "drag", "layout", "弹窗", "组件", "布局", "拖拽"],
            isAdvanced: false, targetSection: "menuBarPopover"
        ),
        // Gameplay Boost & Display
        SettingsSearchDescriptor(
            id: .defaultGameSpeed,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "新游戏默认运行倍速", titleEn: "Default Launch Speed",
            subtitleZh: "0.5x – 5.0x，仅作为新游戏初始值",
            subtitleEn: "0.5x – 5.0x initial speed for newly launched games",
            keywords: ["speed", "speedhack", "fast", "multiplier", "倍速", "加速", "变速", "速度", "默认倍速"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        SettingsSearchDescriptor(
            id: .defaultGameVolume,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "新游戏默认音量", titleEn: "Default Launch Volume",
            subtitleZh: "0% – 100%，每个运行中游戏各自独立控制",
            subtitleEn: "0% – 100%, each running game remains independently controlled",
            keywords: ["volume", "audio", "sound", "音量", "声音", "音频", "默认音量"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        SettingsSearchDescriptor(
            id: .defaultStartMuted,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "新游戏启动即静音", titleEn: "Start Games Muted",
            subtitleZh: "默认静音启动新游戏",
            subtitleEn: "Launch new games muted by default",
            keywords: ["mute", "silent", "audio", "静音", "无声"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        SettingsSearchDescriptor(
            id: .enhancementMode,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "默认画面增强模式", titleEn: "Default Image Enhancement Mode",
            subtitleZh: "原画 / 自动增强 (MetalFX/FSR) / 像素画",
            subtitleEn: "Original / Auto Enhance (MetalFX/FSR) / Pixel Art",
            keywords: ["upscale", "metalfx", "fsr", "pixel", "crisp", "original", "超清", "超分", "画质", "增强", "原画", "像素", "画面增强"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        SettingsSearchDescriptor(
            id: .enhancementLimit,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "自动增强处理宽度上限", titleEn: "Enhancement Processing Limit",
            subtitleZh: "限制 GPU 处理开销，不影响窗口自由缩放",
            subtitleEn: "Caps GPU processing cost without limiting window resize",
            keywords: ["limit", "resolution", "1280", "1920", "2560", "上限", "分辨率", "性能"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        SettingsSearchDescriptor(
            id: .autoSnapshotBeforeTrainer,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "修改器写入前自动创建存档快照", titleEn: "Auto-Snapshot Before Trainer Edits",
            subtitleZh: "每次会话首次修改前自动备份隔离存档目录",
            subtitleEn: "Automatically backs up isolated save files before first Trainer write",
            keywords: ["snapshot", "trainer", "save", "backup", "快照", "存档", "修改器", "备份"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        SettingsSearchDescriptor(
            id: .sessionLayoutJump,
            categoryZh: "游玩与画质", categoryEn: "Gameplay & Display",
            titleZh: "游戏控制栏布局编辑器", titleEn: "Game Control Bar Layout",
            subtitleZh: "自定义底部运行状态条与弹层显示哪些指标与按钮",
            subtitleEn: "Customize metrics and controls shown in session bar and popup",
            keywords: ["session", "bar", "control", "layout", "控制条", "状态栏", "布局"],
            isAdvanced: false, targetSection: "gameplayDisplay"
        ),
        // Runtime Defaults (single source of truth: Engine Defaults tab)
        SettingsSearchDescriptor(
            id: .wineGraphicsBackend,
            categoryZh: "引擎高级默认 · Micro-Wine", categoryEn: "Engine Defaults · Micro-Wine",
            titleZh: "Micro-Wine 默认图形后端", titleEn: "Micro-Wine Default Graphics Backend",
            subtitleZh: "Auto / DXMT (D3D11→Metal) / WineD3D",
            subtitleEn: "Auto / DXMT (D3D11→Metal) / WineD3D",
            keywords: ["wine", "dxmt", "wined3d", "metal", "d3d11", "graphics", "图形", "后端", "兼容层"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .winePrefixMode,
            categoryZh: "引擎高级默认 · Micro-Wine", categoryEn: "Engine Defaults · Micro-Wine",
            titleZh: "Micro-Wine 默认容器模式", titleEn: "Micro-Wine Default Container Mode",
            subtitleZh: "共享容器 / 每游戏独立隔离容器",
            subtitleEn: "Shared Prefix / Per-Game Isolated Prefix",
            keywords: ["wine", "prefix", "container", "isolated", "shared", "容器", "前缀", "隔离", "共享"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .wineWindowsVersion,
            categoryZh: "引擎高级默认 · Micro-Wine", categoryEn: "Engine Defaults · Micro-Wine",
            titleZh: "Micro-Wine 默认 Windows 版本", titleEn: "Micro-Wine Default Windows Version",
            subtitleZh: "Windows 10 / 7 / XP",
            subtitleEn: "Windows 10 / 7 / XP",
            keywords: ["wine", "windows", "win10", "win7", "winxp", "版本"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .wineMouseWarpOverride,
            categoryZh: "引擎高级默认 · Micro-Wine", categoryEn: "Engine Defaults · Micro-Wine",
            titleZh: "Micro-Wine 默认指针回中 (MouseWarp)", titleEn: "Micro-Wine Default Mouse Warp",
            subtitleZh: "禁用回中 / 强制锁窗",
            subtitleEn: "Disable / Force Warp",
            keywords: ["wine", "mouse", "warp", "dinput", "cursor", "鼠标", "指针", "回中"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .wineEnableESync,
            categoryZh: "引擎高级默认 · Micro-Wine", categoryEn: "Engine Defaults · Micro-Wine",
            titleZh: "Micro-Wine 默认 ESync", titleEn: "Micro-Wine Default ESync",
            subtitleZh: "提升多线程同步性能",
            subtitleEn: "Improves multithreaded synchronization performance",
            keywords: ["wine", "esync", "sync", "performance", "同步", "性能"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .wineEnableRetinaMode,
            categoryZh: "引擎高级默认 · Micro-Wine", categoryEn: "Engine Defaults · Micro-Wine",
            titleZh: "Micro-Wine 默认 Retina HiDPI", titleEn: "Micro-Wine Default Retina HiDPI",
            subtitleZh: "在 HiDPI 屏幕启用原生高分模式",
            subtitleEn: "Enable native high-DPI mode on Retina displays",
            keywords: ["wine", "retina", "hidpi", "dpi", "缩放", "高分"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .easyRPGPauseOnFocusLost,
            categoryZh: "引擎高级默认 · EasyRPG", categoryEn: "Engine Defaults · EasyRPG",
            titleZh: "EasyRPG 失焦自动暂停", titleEn: "EasyRPG Pause When Unfocused",
            subtitleZh: "切到其他窗口时自动暂停 RPG Maker 2000/2003",
            subtitleEn: "Pause RPG Maker 2000/2003 games when unfocused",
            keywords: ["easyrpg", "pause", "focus", "2000", "2003", "暂停", "失焦"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .easyRPGVSync,
            categoryZh: "引擎高级默认 · EasyRPG", categoryEn: "Engine Defaults · EasyRPG",
            titleZh: "EasyRPG VSync 垂直同步", titleEn: "EasyRPG VSync",
            subtitleZh: "避免画面撕裂",
            subtitleEn: "Prevent frame tearing in EasyRPG",
            keywords: ["easyrpg", "vsync", "sync", "tearing", "垂直同步"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .mkxpZSmoothScaling,
            categoryZh: "引擎高级默认 · mkxp-z", categoryEn: "Engine Defaults · mkxp-z",
            titleZh: "mkxp-z 平滑采样", titleEn: "mkxp-z Smooth Scaling",
            subtitleZh: "RGSS1/2/3 双线性平滑缩放",
            subtitleEn: "Bilinear smooth scaling for RGSS1/2/3",
            keywords: ["mkxp", "rgss", "smooth", "scaling", "采样", "缩放", "平滑"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .mkxpZVSync,
            categoryZh: "引擎高级默认 · mkxp-z", categoryEn: "Engine Defaults · mkxp-z",
            titleZh: "mkxp-z VSync 垂直同步", titleEn: "mkxp-z VSync",
            subtitleZh: "RGSS1/2/3 垂直同步",
            subtitleEn: "Vertical sync for RGSS1/2/3",
            keywords: ["mkxp", "rgss", "vsync", "垂直同步"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .mkxpZFixedAspectRatio,
            categoryZh: "引擎高级默认 · mkxp-z", categoryEn: "Engine Defaults · mkxp-z",
            titleZh: "mkxp-z 锁定纵横比", titleEn: "mkxp-z Fixed Aspect Ratio",
            subtitleZh: "缩放窗口时保持原始比例不拉伸",
            subtitleEn: "Preserve original aspect ratio when resizing",
            keywords: ["mkxp", "rgss", "aspect", "ratio", "比例", "拉伸"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        // Translation & OCR
        SettingsSearchDescriptor(
            id: .onlineTranslationEngine,
            categoryZh: "在线翻译", categoryEn: "Online Translation",
            titleZh: "在线实时翻译引擎", titleEn: "Online Live Translation Engine",
            subtitleZh: "Apple 原生翻译（系统语言包）/ Google 在线（0 MB）/ 自定义接口",
            subtitleEn: "Apple Native (system packs) / Google Online (0 MB) / Custom API",
            keywords: ["apple", "google", "translation", "ocr", "online", "live", "翻译", "在线翻译", "实时翻译", "谷歌翻译", "苹果翻译"],
            isAdvanced: false, targetSection: "translationOCR"
        ),
        SettingsSearchDescriptor(
            id: .liveTranslationFallback,
            categoryZh: "在线翻译", categoryEn: "Online Translation",
            titleZh: "OCR 识别后自动实时翻译", titleEn: "Auto-Translate After OCR Scan",
            subtitleZh: "使用 Apple 原生 / Google 在线或自定义接口实时翻译游戏画面文字",
            subtitleEn: "Translates captured game dialogue via Apple Native, Google, or Custom API",
            keywords: ["translation", "ai", "llm", "ocr", "mtool", "api", "翻译", "实时", "模型", "自动翻译"],
            isAdvanced: false, targetSection: "translationOCR"
        ),
        SettingsSearchDescriptor(
            id: .translationPageJump,
            categoryZh: "在线翻译", categoryEn: "Online Translation",
            titleZh: "在线翻译引擎与接口设置", titleEn: "Online Translation & API Settings",
            subtitleZh: "配置 Apple 系统语言包、Google Key 与可选自定义接口；词典与实时翻译窗位于主窗口「AI 与翻译工作台」",
            subtitleEn: "Configure Apple packs, Google key & optional custom API. MTool dictionaries live in AI & Translation Studio",
            keywords: ["endpoint", "openai", "ollama", "ocr", "mtool", "dict", "接口", "词典"],
            isAdvanced: false, targetSection: "translationOCR"
        ),
        // Advanced & Developer Tools
        SettingsSearchDescriptor(
            id: .showAdvancedDeveloperTools,
            categoryZh: "开发者与日志", categoryEn: "Developer & Logs",
            titleZh: "在游戏配置中显示自定义环境变量与注入脚本", titleEn: "Show Custom Env & UserJS in Game Config",
            subtitleZh: "仅在单游戏「游戏配置」弹窗中展开底层环境变量与 UserJS 编辑框",
            subtitleEn: "Reveals custom environment variables and UserJS fields inside Game Configuration",
            keywords: ["advanced", "developer", "debug", "env", "userjs", "script", "高级", "开发者", "调试", "环境变量", "脚本"],
            isAdvanced: true, targetSection: "diagnosticsAI"
        ),
        SettingsSearchDescriptor(
            id: .webMissingImageGuard,
            categoryZh: "高级引擎 · WebRuntime", categoryEn: "Advanced · WebRuntime",
            titleZh: "缺失图片透明守卫", titleEn: "WebRuntime Missing-Image Guard",
            subtitleZh: "img/ 图片缺失时返回 1×1 透明 PNG 防止崩启动",
            subtitleEn: "Substitutes 1×1 transparent PNG for missing img/ references",
            keywords: ["web", "wkwebview", "guard", "image", "png", "守卫", "缺失", "图片"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .webAudioSiblingFallback,
            categoryZh: "高级引擎 · WebRuntime", categoryEn: "Advanced · WebRuntime",
            titleZh: "音频格式双向回退 (.ogg ↔ .m4a)", titleEn: "WebRuntime Audio Sibling Fallback",
            subtitleZh: "音频扩展名缺失时自动寻找同目录兼容格式",
            subtitleEn: "Serves sibling .ogg/.m4a/.mp3/.wav audio automatically",
            keywords: ["web", "audio", "ogg", "m4a", "fallback", "音频", "回退", "音频回退"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .easyRPGDisableAudio,
            categoryZh: "高级引擎 · EasyRPG", categoryEn: "Advanced · EasyRPG",
            titleZh: "EasyRPG 静音排障 (--no-audio)", titleEn: "EasyRPG Disable Audio",
            subtitleZh: "排查音频驱动崩溃时临时关闭声音",
            subtitleEn: "Disable audio for crash troubleshooting",
            keywords: ["easyrpg", "audio", "no-audio", "音频", "静音", "排障"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .mkxpZFrameSkip,
            categoryZh: "高级引擎 · mkxp-z", categoryEn: "Advanced · mkxp-z",
            titleZh: "mkxp-z 允许跳帧 (frameSkip)", titleEn: "mkxp-z Frame Skip",
            subtitleZh: "低性能设备优先保证游戏逻辑速度",
            subtitleEn: "Skips rendering frames under heavy load",
            keywords: ["mkxp", "rgss", "frameskip", "skip", "跳帧"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .mkxpZSolidFonts,
            categoryZh: "高级引擎 · mkxp-z", categoryEn: "Advanced · mkxp-z",
            titleZh: "mkxp-z 实心字体渲染 (solidFonts)", titleEn: "mkxp-z Solid Fonts",
            subtitleZh: "关闭字体半透明抗锯齿提升像素字体锐度",
            subtitleEn: "Disables alpha smoothing for sharper bitmap fonts",
            keywords: ["mkxp", "rgss", "font", "solid", "字体"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .kirikiriHighDPI,
            categoryZh: "高级引擎 · KirikiriSDL2", categoryEn: "Advanced · KirikiriSDL2",
            titleZh: "KirikiriSDL2 Retina HiDPI", titleEn: "KirikiriSDL2 High-DPI",
            subtitleZh: "控制 SDL_VIDEO_HIGHDPI_DISABLED 缩放行为",
            subtitleEn: "Controls SDL HiDPI scaling behavior",
            keywords: ["kirikiri", "krkr", "sdl", "hidpi", "retina", "高分"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .onscripterFontOutline,
            categoryZh: "高级引擎 · ONScripter", categoryEn: "Advanced · ONScripter",
            titleZh: "ONScripter 字体描边", titleEn: "ONScripter Font Outline",
            subtitleZh: "改善浅色背景上的对白可读性",
            subtitleEn: "Improves text readability over bright scenes",
            keywords: ["onscripter", "ons", "font", "outline", "描边", "字体"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .nwjsIsolateProfile,
            categoryZh: "高级引擎 · NW.js", categoryEn: "Advanced · NW.js",
            titleZh: "NW.js 独立 Profile (--user-data-dir)", titleEn: "NW.js Per-Game Profile Isolation",
            subtitleZh: "双开两款 NW.js 游戏不抢占 Profile 锁",
            subtitleEn: "Prevents profile lock conflicts when multi-launching NW.js",
            keywords: ["nwjs", "nw", "profile", "user-data-dir", "隔离", "双开"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .nwjsDisableGPU,
            categoryZh: "高级引擎 · NW.js", categoryEn: "Advanced · NW.js",
            titleZh: "NW.js 禁用硬件 GPU (--disable-gpu)", titleEn: "NW.js Disable GPU",
            subtitleZh: "黑屏/花屏排障选项",
            subtitleEn: "Troubleshooting option for black screen or artifacts",
            keywords: ["nwjs", "nw", "gpu", "disable", "黑屏", "显卡"],
            isAdvanced: true, targetSection: "advancedRuntimes"
        ),
        SettingsSearchDescriptor(
            id: .diagnosticsFolder,
            categoryZh: "开发者与日志", categoryEn: "Developer & Logs",
            titleZh: "诊断日志目录（按游戏分类存放）", titleEn: "Diagnostics Log Folder (Per-Game)",
            subtitleZh: "按游戏子目录保存带时间戳日志，支持自动清理与手动删除",
            subtitleEn: "Stores timestamped logs per game with auto-pruning and manual cleanup",
            keywords: ["diagnostics", "log", "crash", "manifest", "errors", "黑匣子", "诊断", "日志", "崩溃"],
            isAdvanced: true, targetSection: "diagnosticsAI"
        ),
        SettingsSearchDescriptor(
            id: .diagnosticLogRetention,
            categoryZh: "开发者与日志", categoryEn: "Developer & Logs",
            titleZh: "日志自动清理与保留策略", titleEn: "Log Retention & Auto-Cleanup Policy",
            subtitleZh: "设置每款游戏保留条数（默认 10）、过期天数（默认 14 天）与单文件上限（默认 5 MB）",
            subtitleEn: "Configure per-game log count (10), retention days (14), and max file size (5 MB)",
            keywords: ["log", "retention", "clean", "prune", "expire", "size", "delete", "日志", "清理", "自动删除", "保留", "上限", "过期"],
            isAdvanced: true, targetSection: "diagnosticsAI"
        ),
        SettingsSearchDescriptor(
            id: .aiPromptStudio,
            categoryZh: "开发者与日志", categoryEn: "Developer & Logs",
            titleZh: "AI 排障助手（主窗口）", titleEn: "AI Troubleshooter (Main Window)",
            subtitleZh: "按游戏选择日志、勾选问题现象并自由描述，一键复制 Prompt 给大模型",
            subtitleEn: "Pick a game & run log, check symptoms, describe the issue, and copy a curated prompt",
            keywords: ["ai", "prompt", "llm", "chatgpt", "gemini", "claude", "codex", "antigravity", "提示词", "排障", "大模型", "黑屏", "卡顿", "闪退"],
            isAdvanced: false, targetSection: "diagnosticsAI"
        ),
        SettingsSearchDescriptor(
            id: .aiFixPatchImport,
            categoryZh: "开发者与日志", categoryEn: "Developer & Logs",
            titleZh: "导入 AI 修复方案 (playfolio-fix.json)", titleEn: "Import AI Fix Patch (playfolio-fix.json)",
            subtitleZh: "位于主窗口「AI 与翻译工作台 → AI 排障助手」，自动拦截危险字段并可 ⌘Z 撤回",
            subtitleEn: "Located in AI & Translation Studio → AI Troubleshooter; blocks unsafe keys & supports ⌘Z",
            keywords: ["playfolio-fix", "fix", "patch", "json", "diff", "修复", "方案", "导入", "补丁"],
            isAdvanced: false, targetSection: "diagnosticsAI"
        ),
        SettingsSearchDescriptor(
            id: .localMCPServer,
            categoryZh: "开发者与日志", categoryEn: "Developer & Logs",
            titleZh: "本地只读 MCP 调试服务（可选 · 默认关闭）", titleEn: "Local Read-Only MCP Server (Opt-In)",
            subtitleZh: "仅监听 127.0.0.1（Bearer 鉴权），只读诊断 + 提案审批队列",
            subtitleEn: "Binds 127.0.0.1 with Bearer auth; read-only tools + proposal approval queue",
            keywords: ["mcp", "agent", "llm", "debug", "server", "localhost", "cli", "接口", "大模型", "调试"],
            isAdvanced: true, targetSection: "diagnosticsAI"
        )
    ]

    public static func search(_ query: String, includeAdvanced: Bool) -> [SettingsSearchDescriptor] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let pool = allItems.filter { includeAdvanced || !$0.isAdvanced }
        guard !trimmed.isEmpty else { return [] }
        let tokens = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return pool.filter { item in
            let haystack = [
                item.categoryZh, item.categoryEn,
                item.titleZh, item.titleEn,
                item.subtitleZh, item.subtitleEn,
                item.keywords.joined(separator: " ")
            ].joined(separator: " ").lowercased()
            return tokens.allSatisfy { haystack.contains($0) }
        }
    }
}
