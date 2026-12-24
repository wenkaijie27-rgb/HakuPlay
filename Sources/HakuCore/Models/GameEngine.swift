import Foundation

public enum EngineTier: String, Codable, Sendable, Hashable, CaseIterable {
    case tier1Native
    case tier2Modular
    case tier3Windows

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "tier3Planned" {
            self = .tier3Windows
        } else if let known = EngineTier(rawValue: raw) {
            self = known
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown EngineTier: \(raw)")
        }
    }

    public var displayName: String {
        switch self {
        case .tier1Native: return "Tier 1 · Native"
        case .tier2Modular: return "Tier 2 · Modular"
        case .tier3Windows: return "Tier 3 · Windows (Micro-Wine)"
        }
    }
}

public enum RuntimeBackend: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case wkWebView
    case nwjs
    case mkxpZ
    case easyRPG
    case kirikiriSDL2
    case onscripterYuri
    case renpySDK
    case ruffle
    case microWine

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "winePlanned" {
            self = .microWine
        } else if let known = RuntimeBackend(rawValue: raw) {
            self = known
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown RuntimeBackend: \(raw)")
        }
    }

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .wkWebView: return "Playfolio WebRuntime (WKWebView)"
        case .nwjs: return "NW.js"
        case .mkxpZ: return "mkxp-z"
        case .easyRPG: return "EasyRPG Player"
        case .kirikiriSDL2: return "KirikiriSDL2"
        case .onscripterYuri: return "ONScripter-Yuri"
        case .renpySDK: return "Ren'Py SDK"
        case .ruffle: return "Ruffle"
        case .microWine: return "Micro-Wine (CrossOver wine32on64)"
        }
    }

    public var shortBadgeName: String {
        switch self {
        case .wkWebView: return "WKWebView"
        case .nwjs: return "NW.js"
        case .mkxpZ: return "mkxp-z"
        case .easyRPG: return "EasyRPG"
        case .kirikiriSDL2: return "KirikiriSDL2"
        case .onscripterYuri: return "ONS-Yuri"
        case .renpySDK: return "Ren'Py"
        case .ruffle: return "Ruffle"
        case .microWine: return "Micro-Wine"
        }
    }

    public var tier: EngineTier {
        switch self {
        case .wkWebView, .easyRPG, .mkxpZ, .kirikiriSDL2, .onscripterYuri, .ruffle:
            return .tier1Native
        case .nwjs, .renpySDK:
            return .tier2Modular
        case .microWine:
            return .tier3Windows
        }
    }

    public var isBuiltIn: Bool {
        self == .wkWebView
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        switch self {
        case .wkWebView: return L10n.t("Playfolio WebRuntime (内置)", "Playfolio WebRuntime (WKWebView)", lang)
        case .nwjs: return L10n.t("NW.js (Tier 2 回退)", "NW.js (Tier 2 Fallback)", lang)
        case .mkxpZ: return "mkxp-z"
        case .easyRPG: return "EasyRPG Player"
        case .kirikiriSDL2: return "KirikiriSDL2"
        case .onscripterYuri: return "ONScripter-Yuri"
        case .renpySDK: return "Ren'Py SDK"
        case .ruffle: return "Ruffle"
        case .microWine: return L10n.t("Micro-Wine (CrossOver 兼容层)", "Micro-Wine (CrossOver wine32on64)", lang)
        }
    }

    public func localizedUserFacingName(_ lang: AppLanguage) -> String {
        switch self {
        case .wkWebView: return L10n.t("内置网页引擎", "Built-in Web Engine", lang)
        case .nwjs: return L10n.t("NW.js 运行时", "NW.js Runtime", lang)
        case .mkxpZ: return L10n.t("RGSS 原生引擎 (mkxp-z)", "RGSS Native Engine (mkxp-z)", lang)
        case .easyRPG: return L10n.t("EasyRPG 原生引擎", "EasyRPG Native Engine", lang)
        case .kirikiriSDL2: return L10n.t("KiriKiri 原生引擎", "KiriKiri Native Engine", lang)
        case .onscripterYuri: return L10n.t("ONScripter 原生引擎", "ONScripter Native Engine", lang)
        case .renpySDK: return L10n.t("Ren'Py 原生引擎", "Ren'Py Native Engine", lang)
        case .ruffle: return L10n.t("Flash 原生引擎 (Ruffle)", "Flash Native Engine (Ruffle)", lang)
        case .microWine: return L10n.t("Windows 兼容层 (Micro-Wine)", "Windows Compatibility Layer (Micro-Wine)", lang)
        }
    }
}

public enum GameEngine: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case rpgMakerMV
    case rpgMakerMZ
    case rpgMakerRGSS
    case rpgMaker2k
    case kirikiri
    case onscripter
    case tyrano
    case renpy
    case flash
    case html5
    case windowsNative

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rpgMakerMV: return "RPG Maker MV"
        case .rpgMakerMZ: return "RPG Maker MZ"
        case .rpgMakerRGSS: return "RPG Maker XP / VX / Ace"
        case .rpgMaker2k: return "RPG Maker 2000 / 2003"
        case .kirikiri: return "KiriKiri2 / KiriKiriZ"
        case .onscripter: return "ONScripter / NScripter"
        case .tyrano: return "TyranoScript"
        case .renpy: return "Ren'Py"
        case .flash: return "Adobe Flash"
        case .html5: return "HTML5 / Construct"
        case .windowsNative: return "Windows Native (.exe)"
        }
    }

    public var shortBadge: String {
        switch self {
        case .rpgMakerMV: return "MV"
        case .rpgMakerMZ: return "MZ"
        case .rpgMakerRGSS: return "RGSS"
        case .rpgMaker2k: return "2k/2k3"
        case .kirikiri: return "KRKR"
        case .onscripter: return "ONS"
        case .tyrano: return "Tyrano"
        case .renpy: return "Ren'Py"
        case .flash: return "Flash"
        case .html5: return "HTML5"
        case .windowsNative: return "Win32"
        }
    }

    public var tier: EngineTier {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ, .rpgMakerRGSS, .rpgMaker2k, .kirikiri, .onscripter, .tyrano, .flash, .html5:
            return .tier1Native
        case .renpy:
            return .tier2Modular
        case .windowsNative:
            return .tier3Windows
        }
    }

    public var symbolName: String {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ, .rpgMakerRGSS, .rpgMaker2k:
            return "gamecontroller.fill"
        case .kirikiri, .onscripter, .tyrano, .renpy:
            return "book.closed.fill"
        case .flash:
            return "bolt.fill"
        case .html5:
            return "globe"
        case .windowsNative:
            return "pc"
        }
    }

    public var defaultBackend: RuntimeBackend {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ, .tyrano, .html5:
            return .wkWebView
        case .rpgMakerRGSS:
            return .mkxpZ
        case .rpgMaker2k:
            return .easyRPG
        case .kirikiri:
            return .kirikiriSDL2
        case .onscripter:
            return .onscripterYuri
        case .renpy:
            return .renpySDK
        case .flash:
            return .ruffle
        case .windowsNative:
            return .microWine
        }
    }

    public var supportedBackends: [RuntimeBackend] {
        switch self {
        case .rpgMakerMV, .rpgMakerMZ:
            return [.wkWebView, .nwjs, .microWine]
        case .tyrano, .html5:
            return [.wkWebView, .nwjs]
        case .rpgMakerRGSS:
            return [.mkxpZ, .microWine]
        case .rpgMaker2k:
            return [.easyRPG, .microWine]
        case .kirikiri:
            return [.kirikiriSDL2, .microWine]
        case .onscripter:
            return [.onscripterYuri, .microWine]
        case .renpy:
            return [.renpySDK]
        case .flash:
            return [.ruffle]
        case .windowsNative:
            return [.microWine]
        }
    }
}

public enum TextEncodingPreference: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case shiftJIS
    case gbk
    case utf8

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto"
        case .shiftJIS: return "Shift-JIS (Japanese)"
        case .gbk: return "GBK / GB18030 (Chinese)"
        case .utf8: return "UTF-8"
        }
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动识别", "Auto", lang)
        case .shiftJIS: return L10n.t("Shift-JIS (日文)", "Shift-JIS (Japanese)", lang)
        case .gbk: return L10n.t("GBK / GB18030 (简体中文)", "GBK / GB18030 (Chinese)", lang)
        case .utf8: return "UTF-8"
        }
    }
}

public enum LocalePreset: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case jaJP
    case zhCN
    case enUS

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "System Auto"
        case .jaJP: return "ja_JP.UTF-8 (Japanese)"
        case .zhCN: return "zh_CN.UTF-8 (Chinese)"
        case .enUS: return "en_US.UTF-8 (English)"
        }
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("跟随系统自动切换", "System Auto", lang)
        case .jaJP: return L10n.t("ja_JP.UTF-8 (日区)", "ja_JP.UTF-8 (Japanese)", lang)
        case .zhCN: return L10n.t("zh_CN.UTF-8 (简中区)", "zh_CN.UTF-8 (Chinese)", lang)
        case .enUS: return L10n.t("en_US.UTF-8 (美区)", "en_US.UTF-8 (English)", lang)
        }
    }

    public var lcAllValue: String? {
        switch self {
        case .auto: return nil
        case .jaJP: return "ja_JP.UTF-8"
        case .zhCN: return "zh_CN.UTF-8"
        case .enUS: return "en_US.UTF-8"
        }
    }
}

public enum WineGraphicsBackend: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case auto
    case dxmt
    case wined3d

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto (DXMT if installed)"
        case .dxmt: return "DXMT (Direct3D 10/11 → Metal)"
        case .wined3d: return "WineD3D (OpenGL / DirectDraw)"
        }
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动选择（已装 DXMT 则优先使用）", "Auto (DXMT if installed)", lang)
        case .dxmt: return L10n.t("DXMT (Direct3D 10/11 → Metal 加速)", "DXMT (Direct3D 10/11 → Metal)", lang)
        case .wined3d: return L10n.t("WineD3D (经典 2D / OpenGL 兼容)", "WineD3D (OpenGL / DirectDraw)", lang)
        }
    }
}

public enum WinePrefixMode: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case shared
    case isolated

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .shared: return "Shared Container (Lightweight)"
        case .isolated: return "Isolated Per-Game Prefix"
        }
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        switch self {
        case .shared: return L10n.t("共享容器前缀（轻量省空间）", "Shared Container (Lightweight)", lang)
        case .isolated: return L10n.t("每款游戏独立隔离容器", "Isolated Per-Game Prefix", lang)
        }
    }
}

public enum WineWindowsVersion: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case win10
    case win7
    case winxp

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .win10: return "Windows 10"
        case .win7: return "Windows 7"
        case .winxp: return "Windows XP"
        }
    }

    public func localizedDisplayName(_ lang: AppLanguage) -> String {
        displayName
    }
}

public enum DXMTMetalFXSwapchainMode: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case off
    case x1_5 = "1.5"
    case x2_0 = "2.0"

    public var id: String { rawValue }

    public var factor: Double? {
        switch self {
        case .off: return nil
        case .x1_5: return 1.5
        case .x2_0: return 2.0
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .off:
            return L10n.t("关闭（默认 · 使用外层窗口增强）", "Off (Default · Use outer enhancement)", lang)
        case .x1_5:
            return L10n.t("1.5×（D3D11 原生 MetalFX 交换链）", "1.5× (Native D3D11 MetalFX swapchain)", lang)
        case .x2_0:
            return L10n.t("2.0×（D3D11 原生 MetalFX 交换链）", "2.0× (Native D3D11 MetalFX swapchain)", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .off:
            return L10n.t("不启用 DXMT 内部交换链超分，由 Playfolio 按窗口按需增强。", "Leave DXMT swapchain upscaling off; Playfolio handles window-adaptive enhancement.", lang)
        case .x1_5, .x2_0:
            return L10n.t("仅对支持 DXMT (D3D10/11) 且硬件支持 MetalFX 的游戏生效；启用后将自动暂停外层窗口增强以避免双重缩放（需重启生效）。", "Applies to D3D10/11 DXMT games on MetalFX-capable GPUs; automatically pauses outer window enhancement to prevent double scaling (relaunch required).", lang)
        }
    }
}

public struct WineGameConfig: Codable, Sendable, Hashable {
    public var graphicsBackend: WineGraphicsBackend
    public var prefixMode: WinePrefixMode
    public var windowsVersion: WineWindowsVersion
    public var enableESync: Bool
    public var useNativeWindow: Bool
    public var enableRetinaMode: Bool
    public var enableMetalHUD: Bool
    public var virtualDesktop: String?
    public var dllOverrides: String
    public var mouseWarpOverride: WineMouseWarpOverride
    public var dxmtConfigOverride: String
    public var dxmtMetalFXSwapchain: DXMTMetalFXSwapchainMode

    public init(
        graphicsBackend: WineGraphicsBackend = .auto,
        prefixMode: WinePrefixMode = .shared,
        windowsVersion: WineWindowsVersion = .win10,
        enableESync: Bool = true,
        useNativeWindow: Bool = false,
        enableRetinaMode: Bool = false,
        enableMetalHUD: Bool = false,
        virtualDesktop: String? = nil,
        dllOverrides: String = "",
        mouseWarpOverride: WineMouseWarpOverride = .inherit,
        dxmtConfigOverride: String = "",
        dxmtMetalFXSwapchain: DXMTMetalFXSwapchainMode = .off
    ) {
        self.graphicsBackend = graphicsBackend
        self.prefixMode = prefixMode
        self.windowsVersion = windowsVersion
        self.enableESync = enableESync
        self.useNativeWindow = useNativeWindow
        self.enableRetinaMode = enableRetinaMode
        self.enableMetalHUD = enableMetalHUD
        self.virtualDesktop = virtualDesktop
        self.dllOverrides = dllOverrides
        self.mouseWarpOverride = mouseWarpOverride
        self.dxmtConfigOverride = dxmtConfigOverride
        self.dxmtMetalFXSwapchain = dxmtMetalFXSwapchain
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        graphicsBackend = try c.decodeIfPresent(WineGraphicsBackend.self, forKey: .graphicsBackend) ?? .auto
        prefixMode = try c.decodeIfPresent(WinePrefixMode.self, forKey: .prefixMode) ?? .shared
        windowsVersion = try c.decodeIfPresent(WineWindowsVersion.self, forKey: .windowsVersion) ?? .win10
        enableESync = try c.decodeIfPresent(Bool.self, forKey: .enableESync) ?? true
        useNativeWindow = try c.decodeIfPresent(Bool.self, forKey: .useNativeWindow) ?? false
        enableRetinaMode = try c.decodeIfPresent(Bool.self, forKey: .enableRetinaMode) ?? false
        enableMetalHUD = try c.decodeIfPresent(Bool.self, forKey: .enableMetalHUD) ?? false
        virtualDesktop = try c.decodeIfPresent(String.self, forKey: .virtualDesktop)
        dllOverrides = try c.decodeIfPresent(String.self, forKey: .dllOverrides) ?? ""
        mouseWarpOverride = try c.decodeIfPresent(WineMouseWarpOverride.self, forKey: .mouseWarpOverride) ?? .inherit
        dxmtConfigOverride = try c.decodeIfPresent(String.self, forKey: .dxmtConfigOverride) ?? ""
        dxmtMetalFXSwapchain = try c.decodeIfPresent(DXMTMetalFXSwapchainMode.self, forKey: .dxmtMetalFXSwapchain) ?? .off
    }

    public func hasRegistryDivergence(comparedTo defaults: GlobalRuntimeDefaults) -> Bool {
        if windowsVersion != defaults.wineWindowsVersion { return true }
        if enableRetinaMode != defaults.wineEnableRetinaMode { return true }
        let globalWarp = defaults.wineMouseWarpOverride == .inherit ? .disable : defaults.wineMouseWarpOverride
        if mouseWarpOverride != .inherit && mouseWarpOverride != globalWarp { return true }
        return false
    }
}

public struct GameEntry: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public var title: String
    public var rootPath: String
    public var engine: GameEngine
    public var subEngineDetail: String?
    public var preferredBackend: RuntimeBackend
    public var entryRelativePath: String?
    public var iconRelativePath: String?
    public var localePreset: LocalePreset
    public var encodingPreference: TextEncodingPreference
    public var customArguments: [String]
    public var customEnvironment: [String: String]?
    public var mtoolDictionaryPath: String?
    public var warnings: [String]
    public var wineConfig: WineGameConfig?
    public var usesNativeWineWindow: Bool {
        preferredBackend == .microWine && wineConfig?.useNativeWindow == true
    }
    public var defaultSpeed: Double?
    public var defaultVolume: Double?
    public var startMuted: Bool?
    public var enhancementModeOverride: EnhancementMode?
    public var enhancementLimitOverride: EnhancementLimit?
    public var engineOverrides: EngineLaunchOverrides?
    public var isFavorite: Bool
    public var playTimeSeconds: TimeInterval
    public var lastPlayedAt: Date?
    public var addedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        rootPath: String,
        engine: GameEngine,
        subEngineDetail: String? = nil,
        preferredBackend: RuntimeBackend? = nil,
        entryRelativePath: String? = nil,
        iconRelativePath: String? = nil,
        localePreset: LocalePreset = .auto,
        encodingPreference: TextEncodingPreference = .auto,
        customArguments: [String] = [],
        customEnvironment: [String: String]? = nil,
        mtoolDictionaryPath: String? = nil,
        warnings: [String] = [],
        wineConfig: WineGameConfig? = nil,
        defaultSpeed: Double? = nil,
        defaultVolume: Double? = nil,
        startMuted: Bool? = nil,
        enhancementModeOverride: EnhancementMode? = nil,
        enhancementLimitOverride: EnhancementLimit? = nil,
        engineOverrides: EngineLaunchOverrides? = nil,
        isFavorite: Bool = false,
        playTimeSeconds: TimeInterval = 0,
        lastPlayedAt: Date? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.rootPath = rootPath
        self.engine = engine
        self.subEngineDetail = subEngineDetail
        self.preferredBackend = preferredBackend ?? engine.defaultBackend
        self.entryRelativePath = entryRelativePath
        self.iconRelativePath = iconRelativePath
        self.localePreset = localePreset
        self.encodingPreference = encodingPreference
        self.customArguments = customArguments
        self.customEnvironment = customEnvironment
        self.mtoolDictionaryPath = mtoolDictionaryPath
        self.warnings = warnings
        self.wineConfig = wineConfig
        self.defaultSpeed = defaultSpeed
        self.defaultVolume = defaultVolume
        self.startMuted = startMuted
        self.enhancementModeOverride = enhancementModeOverride
        self.enhancementLimitOverride = enhancementLimitOverride
        self.engineOverrides = engineOverrides
        self.isFavorite = isFavorite
        self.playTimeSeconds = playTimeSeconds
        self.lastPlayedAt = lastPlayedAt
        self.addedAt = addedAt
    }

    public var rootURL: URL {
        URL(fileURLWithPath: rootPath)
    }

    public var effectiveDefaultSpeed: Double {
        min(5.0, max(0.5, defaultSpeed ?? 1.0))
    }

    public var effectiveDefaultVolume: Double {
        min(1.0, max(0.0, defaultVolume ?? 1.0))
    }

    public var effectiveStartMuted: Bool {
        startMuted ?? false
    }

    public var iconURL: URL? {
        guard let iconRelativePath, !iconRelativePath.isEmpty else { return nil }
        return rootURL.appendingPathComponent(iconRelativePath)
    }

    /// Returns only warnings relevant to the currently selected backend, hiding legacy fallback hints once resolved.
    public var activeWarnings: [String] {
        warnings.filter { warning in
            let lower = warning.lowercased()
            if preferredBackend == .microWine {
                let resolvedByMicroWine = [
                    "switch backend to micro-wine",
                    "auto-routed to micro-wine",
                    "runs via tier 3 micro-wine",
                    "kirikirisdl2 cannot load",
                    "mkxp-z hits a win32api error"
                ]
                if resolvedByMicroWine.contains(where: { lower.contains($0) }) {
                    return false
                }
            }
            if preferredBackend == .nwjs, lower.contains("recommended backend: nw.js") {
                return false
            }
            return true
        }
    }
}

public struct RuntimeDescriptor: Identifiable, Sendable, Hashable {
    public let id: RuntimeBackend
    public let name: String
    public let description: String
    public let license: String
    public let homepageURL: String
    public let releasesURL: String
    public let supportedEngines: [GameEngine]
    public let isBuiltIn: Bool
    public let appleSiliconNative: Bool
    public let intelSupported: Bool
    public let executableNames: [String]
    public let knownAppBundlePaths: [String]

    public init(
        id: RuntimeBackend,
        name: String,
        description: String,
        license: String,
        homepageURL: String,
        releasesURL: String,
        supportedEngines: [GameEngine],
        isBuiltIn: Bool,
        appleSiliconNative: Bool,
        intelSupported: Bool,
        executableNames: [String],
        knownAppBundlePaths: [String]
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.license = license
        self.homepageURL = homepageURL
        self.releasesURL = releasesURL
        self.supportedEngines = supportedEngines
        self.isBuiltIn = isBuiltIn
        self.appleSiliconNative = appleSiliconNative
        self.intelSupported = intelSupported
        self.executableNames = executableNames
        self.knownAppBundlePaths = knownAppBundlePaths
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch id {
        case .wkWebView:
            return L10n.t(
                "内置 WebKit 运行时，提供同步 Node fs/path/nw 垫片、MTool 词典热替换、修改器与倍速控制。无需额外下载即可运行 RPG Maker MV/MZ、TyranoScript 与 HTML5 游戏。",
                description,
                lang
            )
        case .easyRPG:
            return L10n.t(
                "基于 C++ 原生重写的 RPG Maker 2000 / 2003 开源解释器，支持高清缩放、手柄与干净的存档隔离。",
                description,
                lang
            )
        case .mkxpZ:
            return L10n.t(
                "硬件加速的原生 Ruby RGSS1/2/3 运行时，兼容 Apple Silicon 与 Intel 运行 RPG Maker XP / VX / VX Ace。",
                description,
                lang
            )
        case .kirikiriSDL2:
            return L10n.t(
                "跨平台 SDL2 版 KiriKiri2/Z 原生解析器，流畅运行不含 Windows 专有 DLL 插件的 .xp3 视觉小说。",
                description,
                lang
            )
        case .onscripterYuri:
            return L10n.t(
                "增强型 SDL2 ONScripter 分支，原生支持 UTF-8 / Shift-JIS / GBK 编码与 macOS Retina 高分屏显示。",
                description,
                lang
            )
        case .ruffle:
            return L10n.t(
                "使用 Rust 编写的安全开源 Flash (.swf) 模拟器，基于 Metal 原生硬件加速。",
                description,
                lang
            )
        case .renpySDK:
            return L10n.t(
                "官方模块化 Ren'Py 视觉小说运行环境，完整兼容 Python 2/3 作品。",
                description,
                lang
            )
        case .nwjs:
            return L10n.t(
                "可选 Chromium + Node.js 桌面运行时，供依赖原生 Node 模块（child_process、ffi-napi 等）的 MV/MZ 游戏回退使用。",
                description,
                lang
            )
        case .microWine:
            return L10n.t(
                "自包含 CrossOver 23.7.1 兼容层（wine32on64 + 全部 macOS 动态库），自动配置中日字体与 DXMT Metal，运行含 Win32 DLL 的 Galgame 与独立 exe 游戏。",
                description,
                lang
            )
        }
    }
}
