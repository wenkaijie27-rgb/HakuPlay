import Foundation

public enum RuntimeSettingScope: String, Sendable, Equatable {
    case perGameProcess
    case containerPrefix
    case runtimeGlobal

    public func localizedBadge(_ lang: AppLanguage) -> String {
        switch self {
        case .perGameProcess: return L10n.t("按游戏独立 (进程级)", "Per-Game (Process)", lang)
        case .containerPrefix: return L10n.t("容器级 (同前缀共用)", "Container (Prefix)", lang)
        case .runtimeGlobal: return L10n.t("运行时全局默认", "Runtime Default", lang)
        }
    }

    public func localizedDetail(_ lang: AppLanguage) -> String {
        switch self {
        case .perGameProcess:
            return L10n.t("多游戏并发启动时各自独立生效，绝不互相干扰。", "Isolated per running process; concurrent games never interfere.", lang)
        case .containerPrefix:
            return L10n.t("使用「独立隔离容器」时按游戏独立；使用「共享容器」时与同前缀游戏共用注册表。", "Isolated with a per-game prefix; shared registry when multiple games share a prefix.", lang)
        case .runtimeGlobal:
            return L10n.t("作为所有游戏的默认继承基线；单款游戏可在「游戏配置」中覆盖。", "Default baseline inherited by games unless overridden per game.", lang)
        }
    }
}

public struct WebRuntimeOverrides: Codable, Sendable, Hashable {
    public var enableMissingImageGuard: Bool?
    public var enableAudioSiblingFallback: Bool?
    public var customUserScript: String?

    public init(
        enableMissingImageGuard: Bool? = nil,
        enableAudioSiblingFallback: Bool? = nil,
        customUserScript: String? = nil
    ) {
        self.enableMissingImageGuard = enableMissingImageGuard
        self.enableAudioSiblingFallback = enableAudioSiblingFallback
        self.customUserScript = customUserScript
    }

    public var isEmpty: Bool {
        enableMissingImageGuard == nil
            && enableAudioSiblingFallback == nil
            && (customUserScript?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
}

public struct KirikiriSDL2Overrides: Codable, Sendable, Hashable {
    public var renderer: String?
    public var highDPI: Bool?

    public init(renderer: String? = nil, highDPI: Bool? = nil) {
        self.renderer = renderer
        self.highDPI = highDPI
    }

    public var isEmpty: Bool {
        (renderer?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) && highDPI == nil
    }
}

public enum WineMouseWarpOverride: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case inherit
    case disable
    case force

    public var id: String { rawValue }

    public var registryValue: String? {
        switch self {
        case .inherit: return nil
        case .disable: return "disable"
        case .force: return "force"
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .inherit: return L10n.t("继承全局默认", "Inherit Global Default", lang)
        case .disable: return L10n.t("禁止回中 (disable · 推荐)", "Disable (disable · Recommended)", lang)
        case .force: return L10n.t("强制锁窗 (force · 3D/视角锁定)", "Force Warp (force · 3D/Mouse Lock)", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .inherit:
            return L10n.t("跟随全局运行组件默认设定。", "Follow the global runtime default setting.", lang)
        case .disable:
            return L10n.t("避免 2D 游戏/菜单光标被强行拉回窗口中心。", "Prevents DirectInput from snapping the cursor back to center in 2D/menu games.", lang)
        case .force:
            return L10n.t("适合第一人称或锁定视角作品；部分菜单可能难以移动光标。", "Useful for 3D camera lock; may trap cursors in classic menus.", lang)
        }
    }
}

public struct EasyRPGOverrides: Codable, Sendable, Hashable {
    public var pauseOnFocusLost: Bool?
    public var vsync: Bool?
    public var fpsLimit: Int?
    public var disableAudio: Bool?
    public var disableRTP: Bool?

    public init(
        pauseOnFocusLost: Bool? = nil,
        vsync: Bool? = nil,
        fpsLimit: Int? = nil,
        disableAudio: Bool? = nil,
        disableRTP: Bool? = nil
    ) {
        self.pauseOnFocusLost = pauseOnFocusLost
        self.vsync = vsync
        self.fpsLimit = fpsLimit
        self.disableAudio = disableAudio
        self.disableRTP = disableRTP
    }

    public var isEmpty: Bool {
        pauseOnFocusLost == nil && vsync == nil && fpsLimit == nil && disableAudio == nil && disableRTP == nil
    }
}

public struct MkxpZOverrides: Codable, Sendable, Hashable {
    public var smoothScaling: Bool?
    public var vsync: Bool?
    public var fixedAspectRatio: Bool?
    public var frameSkip: Bool?
    public var solidFonts: Bool?

    public init(
        smoothScaling: Bool? = nil,
        vsync: Bool? = nil,
        fixedAspectRatio: Bool? = nil,
        frameSkip: Bool? = nil,
        solidFonts: Bool? = nil
    ) {
        self.smoothScaling = smoothScaling
        self.vsync = vsync
        self.fixedAspectRatio = fixedAspectRatio
        self.frameSkip = frameSkip
        self.solidFonts = solidFonts
    }

    public var isEmpty: Bool {
        smoothScaling == nil && vsync == nil && fixedAspectRatio == nil && frameSkip == nil && solidFonts == nil
    }
}

public struct ONScripterOverrides: Codable, Sendable, Hashable {
    public var renderFontOutline: Bool?
    public var wheelDownAdvance: Bool?
    public var disableVideo: Bool?

    public init(renderFontOutline: Bool? = nil, wheelDownAdvance: Bool? = nil, disableVideo: Bool? = nil) {
        self.renderFontOutline = renderFontOutline
        self.wheelDownAdvance = wheelDownAdvance
        self.disableVideo = disableVideo
    }

    public var isEmpty: Bool {
        renderFontOutline == nil && wheelDownAdvance == nil && disableVideo == nil
    }
}

public enum RuffleQuality: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case low
    case medium
    case high
    case best

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .low: return L10n.t("低 (Low)", "Low", lang)
        case .medium: return L10n.t("中 (Medium)", "Medium", lang)
        case .high: return L10n.t("高 (High)", "High", lang)
        case .best: return L10n.t("最佳 (Best)", "Best", lang)
        }
    }
}

public enum RuffleScaleMode: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case showAll = "show-all"
    case exactFit = "exact-fit"
    case noBorder = "no-border"
    case noScale = "no-scale"

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .showAll: return L10n.t("保持比例完整显示 (show-all)", "Keep Aspect (show-all)", lang)
        case .exactFit: return L10n.t("铺满窗口拉伸 (exact-fit)", "Stretch to Fill (exact-fit)", lang)
        case .noBorder: return L10n.t("保持比例裁剪溢出 (no-border)", "Fill & Crop (no-border)", lang)
        case .noScale: return L10n.t("原始像素不缩放 (no-scale)", "No Scale (no-scale)", lang)
        }
    }
}

public enum RufflePowerPreference: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case high
    case low

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .high: return L10n.t("高性能 GPU (high)", "High Performance GPU (high)", lang)
        case .low: return L10n.t("省电 GPU (low)", "Low Power GPU (low)", lang)
        }
    }
}

public struct RuffleOverrides: Codable, Sendable, Hashable {
    public var quality: RuffleQuality?
    public var scaleMode: RuffleScaleMode?
    public var powerPreference: RufflePowerPreference?

    public init(quality: RuffleQuality? = nil, scaleMode: RuffleScaleMode? = nil, powerPreference: RufflePowerPreference? = nil) {
        self.quality = quality
        self.scaleMode = scaleMode
        self.powerPreference = powerPreference
    }

    public var isEmpty: Bool {
        quality == nil && scaleMode == nil && powerPreference == nil
    }
}

public enum RenpyRenderer: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case gl2
    case gles2

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .gl2: return L10n.t("OpenGL 2 (gl2 · 默认)", "OpenGL 2 (gl2 · Default)", lang)
        case .gles2: return L10n.t("ANGLE / GLES2 兼容 (gles2)", "ANGLE / GLES2 Fallback (gles2)", lang)
        }
    }
}

public struct RenpyOverrides: Codable, Sendable, Hashable {
    public var renderer: RenpyRenderer?
    public var glVSync: Bool?
    public var performanceTest: Bool?

    public init(
        renderer: RenpyRenderer? = nil,
        glVSync: Bool? = nil,
        performanceTest: Bool? = nil
    ) {
        self.renderer = renderer
        self.glVSync = glVSync
        self.performanceTest = performanceTest
    }

    public var isEmpty: Bool {
        renderer == nil && glVSync == nil && performanceTest == nil
    }
}

public struct NWJSOverrides: Codable, Sendable, Hashable {
    public var disableGPU: Bool?
    public var isolateUserDataDir: Bool?
    public var ignoreGPUBlocklist: Bool?

    public init(
        disableGPU: Bool? = nil,
        isolateUserDataDir: Bool? = nil,
        ignoreGPUBlocklist: Bool? = nil
    ) {
        self.disableGPU = disableGPU
        self.isolateUserDataDir = isolateUserDataDir
        self.ignoreGPUBlocklist = ignoreGPUBlocklist
    }

    public var isEmpty: Bool {
        disableGPU == nil && isolateUserDataDir == nil && ignoreGPUBlocklist == nil
    }
}

public struct EngineLaunchOverrides: Codable, Sendable, Hashable {
    public var webRuntime: WebRuntimeOverrides?
    public var easyRPG: EasyRPGOverrides?
    public var mkxpZ: MkxpZOverrides?
    public var kirikiriSDL2: KirikiriSDL2Overrides?
    public var onscripter: ONScripterOverrides?
    public var ruffle: RuffleOverrides?
    public var renpy: RenpyOverrides?
    public var nwjs: NWJSOverrides?

    public init(
        webRuntime: WebRuntimeOverrides? = nil,
        easyRPG: EasyRPGOverrides? = nil,
        mkxpZ: MkxpZOverrides? = nil,
        kirikiriSDL2: KirikiriSDL2Overrides? = nil,
        onscripter: ONScripterOverrides? = nil,
        ruffle: RuffleOverrides? = nil,
        renpy: RenpyOverrides? = nil,
        nwjs: NWJSOverrides? = nil
    ) {
        self.webRuntime = webRuntime
        self.easyRPG = easyRPG
        self.mkxpZ = mkxpZ
        self.kirikiriSDL2 = kirikiriSDL2
        self.onscripter = onscripter
        self.ruffle = ruffle
        self.renpy = renpy
        self.nwjs = nwjs
    }

    public var isEmpty: Bool {
        (webRuntime?.isEmpty ?? true)
            && (easyRPG?.isEmpty ?? true)
            && (mkxpZ?.isEmpty ?? true)
            && (kirikiriSDL2?.isEmpty ?? true)
            && (onscripter?.isEmpty ?? true)
            && (ruffle?.isEmpty ?? true)
            && (renpy?.isEmpty ?? true)
            && (nwjs?.isEmpty ?? true)
    }
}

public struct GlobalRuntimeDefaults: Codable, Sendable, Hashable {
    public var webEnableMissingImageGuard: Bool
    public var webEnableAudioSiblingFallback: Bool
    public var wineGraphicsBackend: WineGraphicsBackend
    public var winePrefixMode: WinePrefixMode
    public var wineWindowsVersion: WineWindowsVersion
    public var wineEnableESync: Bool
    public var wineEnableRetinaMode: Bool
    public var wineMouseWarpOverride: WineMouseWarpOverride
    public var easyRPGPauseOnFocusLost: Bool
    public var easyRPGVSync: Bool
    public var easyRPGDisableAudio: Bool
    public var mkxpZSmoothScaling: Bool
    public var mkxpZVSync: Bool
    public var mkxpZFixedAspectRatio: Bool
    public var mkxpZFrameSkip: Bool
    public var mkxpZSolidFonts: Bool
    public var kirikiriRenderer: String
    public var kirikiriHighDPI: Bool
    public var onscripterRenderFontOutline: Bool
    public var onscripterWheelDownAdvance: Bool
    public var onscripterDisableVideo: Bool
    public var ruffleQuality: RuffleQuality?
    public var ruffleScaleMode: RuffleScaleMode?
    public var rufflePowerPreference: RufflePowerPreference?
    public var renpyRenderer: RenpyRenderer?
    public var renpyGLVSync: Bool
    public var nwjsDisableGPU: Bool
    public var nwjsIsolateUserDataDir: Bool
    public var nwjsIgnoreGPUBlocklist: Bool

    public init(
        webEnableMissingImageGuard: Bool = true,
        webEnableAudioSiblingFallback: Bool = true,
        wineGraphicsBackend: WineGraphicsBackend = .auto,
        winePrefixMode: WinePrefixMode = .shared,
        wineWindowsVersion: WineWindowsVersion = .win10,
        wineEnableESync: Bool = true,
        wineEnableRetinaMode: Bool = false,
        wineMouseWarpOverride: WineMouseWarpOverride = .disable,
        easyRPGPauseOnFocusLost: Bool = false,
        easyRPGVSync: Bool = true,
        easyRPGDisableAudio: Bool = false,
        mkxpZSmoothScaling: Bool = true,
        mkxpZVSync: Bool = true,
        mkxpZFixedAspectRatio: Bool = true,
        mkxpZFrameSkip: Bool = false,
        mkxpZSolidFonts: Bool = false,
        kirikiriRenderer: String = "",
        kirikiriHighDPI: Bool = true,
        onscripterRenderFontOutline: Bool = false,
        onscripterWheelDownAdvance: Bool = false,
        onscripterDisableVideo: Bool = false,
        ruffleQuality: RuffleQuality? = nil,
        ruffleScaleMode: RuffleScaleMode? = nil,
        rufflePowerPreference: RufflePowerPreference? = nil,
        renpyRenderer: RenpyRenderer? = nil,
        renpyGLVSync: Bool = true,
        nwjsDisableGPU: Bool = false,
        nwjsIsolateUserDataDir: Bool = true,
        nwjsIgnoreGPUBlocklist: Bool = true
    ) {
        self.webEnableMissingImageGuard = webEnableMissingImageGuard
        self.webEnableAudioSiblingFallback = webEnableAudioSiblingFallback
        self.wineGraphicsBackend = wineGraphicsBackend
        self.winePrefixMode = winePrefixMode
        self.wineWindowsVersion = wineWindowsVersion
        self.wineEnableESync = wineEnableESync
        self.wineEnableRetinaMode = wineEnableRetinaMode
        self.wineMouseWarpOverride = wineMouseWarpOverride == .inherit ? .disable : wineMouseWarpOverride
        self.easyRPGPauseOnFocusLost = easyRPGPauseOnFocusLost
        self.easyRPGVSync = easyRPGVSync
        self.easyRPGDisableAudio = easyRPGDisableAudio
        self.mkxpZSmoothScaling = mkxpZSmoothScaling
        self.mkxpZVSync = mkxpZVSync
        self.mkxpZFixedAspectRatio = mkxpZFixedAspectRatio
        self.mkxpZFrameSkip = mkxpZFrameSkip
        self.mkxpZSolidFonts = mkxpZSolidFonts
        self.kirikiriRenderer = kirikiriRenderer
        self.kirikiriHighDPI = kirikiriHighDPI
        self.onscripterRenderFontOutline = onscripterRenderFontOutline
        self.onscripterWheelDownAdvance = onscripterWheelDownAdvance
        self.onscripterDisableVideo = onscripterDisableVideo
        self.ruffleQuality = ruffleQuality
        self.ruffleScaleMode = ruffleScaleMode
        self.rufflePowerPreference = rufflePowerPreference
        self.renpyRenderer = renpyRenderer
        self.renpyGLVSync = renpyGLVSync
        self.nwjsDisableGPU = nwjsDisableGPU
        self.nwjsIsolateUserDataDir = nwjsIsolateUserDataDir
        self.nwjsIgnoreGPUBlocklist = nwjsIgnoreGPUBlocklist
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        webEnableMissingImageGuard = try c.decodeIfPresent(Bool.self, forKey: .webEnableMissingImageGuard) ?? true
        webEnableAudioSiblingFallback = try c.decodeIfPresent(Bool.self, forKey: .webEnableAudioSiblingFallback) ?? true
        wineGraphicsBackend = try c.decodeIfPresent(WineGraphicsBackend.self, forKey: .wineGraphicsBackend) ?? .auto
        winePrefixMode = try c.decodeIfPresent(WinePrefixMode.self, forKey: .winePrefixMode) ?? .shared
        wineWindowsVersion = try c.decodeIfPresent(WineWindowsVersion.self, forKey: .wineWindowsVersion) ?? .win10
        wineEnableESync = try c.decodeIfPresent(Bool.self, forKey: .wineEnableESync) ?? true
        wineEnableRetinaMode = try c.decodeIfPresent(Bool.self, forKey: .wineEnableRetinaMode) ?? false
        let rawWarp = try c.decodeIfPresent(WineMouseWarpOverride.self, forKey: .wineMouseWarpOverride) ?? .disable
        wineMouseWarpOverride = rawWarp == .inherit ? .disable : rawWarp
        easyRPGPauseOnFocusLost = try c.decodeIfPresent(Bool.self, forKey: .easyRPGPauseOnFocusLost) ?? false
        easyRPGVSync = try c.decodeIfPresent(Bool.self, forKey: .easyRPGVSync) ?? true
        easyRPGDisableAudio = try c.decodeIfPresent(Bool.self, forKey: .easyRPGDisableAudio) ?? false
        mkxpZSmoothScaling = try c.decodeIfPresent(Bool.self, forKey: .mkxpZSmoothScaling) ?? true
        mkxpZVSync = try c.decodeIfPresent(Bool.self, forKey: .mkxpZVSync) ?? true
        mkxpZFixedAspectRatio = try c.decodeIfPresent(Bool.self, forKey: .mkxpZFixedAspectRatio) ?? true
        mkxpZFrameSkip = try c.decodeIfPresent(Bool.self, forKey: .mkxpZFrameSkip) ?? false
        mkxpZSolidFonts = try c.decodeIfPresent(Bool.self, forKey: .mkxpZSolidFonts) ?? false
        kirikiriRenderer = try c.decodeIfPresent(String.self, forKey: .kirikiriRenderer) ?? ""
        kirikiriHighDPI = try c.decodeIfPresent(Bool.self, forKey: .kirikiriHighDPI) ?? true
        onscripterRenderFontOutline = try c.decodeIfPresent(Bool.self, forKey: .onscripterRenderFontOutline) ?? false
        onscripterWheelDownAdvance = try c.decodeIfPresent(Bool.self, forKey: .onscripterWheelDownAdvance) ?? false
        onscripterDisableVideo = try c.decodeIfPresent(Bool.self, forKey: .onscripterDisableVideo) ?? false
        ruffleQuality = try c.decodeIfPresent(RuffleQuality.self, forKey: .ruffleQuality)
        ruffleScaleMode = try c.decodeIfPresent(RuffleScaleMode.self, forKey: .ruffleScaleMode)
        rufflePowerPreference = try c.decodeIfPresent(RufflePowerPreference.self, forKey: .rufflePowerPreference)
        renpyRenderer = try c.decodeIfPresent(RenpyRenderer.self, forKey: .renpyRenderer)
        renpyGLVSync = try c.decodeIfPresent(Bool.self, forKey: .renpyGLVSync) ?? true
        nwjsDisableGPU = try c.decodeIfPresent(Bool.self, forKey: .nwjsDisableGPU) ?? false
        nwjsIsolateUserDataDir = try c.decodeIfPresent(Bool.self, forKey: .nwjsIsolateUserDataDir) ?? true
        nwjsIgnoreGPUBlocklist = try c.decodeIfPresent(Bool.self, forKey: .nwjsIgnoreGPUBlocklist) ?? true
    }
}

public enum ConfigResolutionSource: String, Sendable, Equatable {
    case productDefault
    case runtimeDefault
    case gameOverride

    public func localizedBadge(_ lang: AppLanguage) -> String {
        switch self {
        case .productDefault: return L10n.t("产品默认", "Default", lang)
        case .runtimeDefault: return L10n.t("继承全局", "Inherited", lang)
        case .gameOverride: return L10n.t("本游戏覆盖", "Game Override", lang)
        }
    }
}

public struct ResolvedLaunchPreview: Sendable, Equatable {
    public let backend: RuntimeBackend
    public let scope: RuntimeSettingScope
    public let commandLineSummary: String
    public let envOverrides: [String: String]
    public let isolationNote: String
    public let concurrencyNotes: [String]

    public init(
        backend: RuntimeBackend,
        scope: RuntimeSettingScope,
        commandLineSummary: String,
        envOverrides: [String: String],
        isolationNote: String,
        concurrencyNotes: [String]
    ) {
        self.backend = backend
        self.scope = scope
        self.commandLineSummary = commandLineSummary
        self.envOverrides = envOverrides
        self.isolationNote = isolationNote
        self.concurrencyNotes = concurrencyNotes
    }
}

public struct ResolvedGameLaunchConfig: Sendable, Equatable {
    public let enhancementMode: EnhancementMode
    public let enhancementModeSource: ConfigResolutionSource
    public let enhancementLimit: EnhancementLimit
    public let enhancementLimitSource: ConfigResolutionSource
    public let speed: Double
    public let volume: Double
    public let startMuted: Bool
    public let webEnableMissingImageGuard: Bool
    public let webEnableAudioSiblingFallback: Bool
    public let webCustomUserScript: String?
    public let wineConfig: WineGameConfig
    public let effectiveMouseWarp: WineMouseWarpOverride
    public let mouseWarpSource: ConfigResolutionSource
    public let isDirectInputDisabled: Bool
    public let easyRPGPauseOnFocusLost: Bool
    public let easyRPGVSync: Bool
    public let easyRPGFPSLimit: Int?
    public let easyRPGDisableAudio: Bool
    public let easyRPGDisableRTP: Bool
    public let mkxpZSmoothScaling: Bool
    public let mkxpZVSync: Bool
    public let mkxpZFixedAspectRatio: Bool
    public let mkxpZFrameSkip: Bool
    public let mkxpZSolidFonts: Bool
    public let kirikiriRenderer: String
    public let kirikiriHighDPI: Bool
    public let onscripterRenderFontOutline: Bool
    public let onscripterWheelDownAdvance: Bool
    public let onscripterDisableVideo: Bool
    public let ruffleQuality: RuffleQuality?
    public let ruffleScaleMode: RuffleScaleMode?
    public let rufflePowerPreference: RufflePowerPreference?
    public let renpyRenderer: RenpyRenderer?
    public let renpyGLVSync: Bool
    public let renpyPerformanceTest: Bool
    public let nwjsDisableGPU: Bool
    public let nwjsIsolateUserDataDir: Bool
    public let nwjsIgnoreGPUBlocklist: Bool
    public let customEnvironment: [String: String]
}

public enum GameLaunchConfigResolver {
    public nonisolated static func parseDLLOverrides(_ raw: String) -> [(module: String, mode: String)] {
        var result: [(module: String, mode: String)] = []
        let segments = raw.split(separator: ";", omittingEmptySubsequences: true)
        for seg in segments {
            let trimmed = seg.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let namesPart = String(parts[0])
            let modePart = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() : ""
            for mod in namesPart.split(separator: ",", omittingEmptySubsequences: true) {
                let normalizedName = mod.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !normalizedName.isEmpty {
                    result.append((module: normalizedName, mode: modePart))
                }
            }
        }
        return result
    }

    private nonisolated static let reservedEnvKeys: Set<String> = [
        "DYLD_INSERT_LIBRARIES",
        "DYLD_LIBRARY_PATH",
        "HAKU_SESSION_ID",
        "HAKU_SESSION_SHM",
        "LD_PRELOAD"
    ]

    public nonisolated static func sanitizedCustomEnvironment(_ raw: [String: String]?) -> [String: String] {
        guard let raw, !raw.isEmpty else { return [:] }
        var out: [String: String] = [:]
        for (rawKey, value) in raw {
            let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty,
                  !key.contains("="),
                  !key.contains(" "),
                  !reservedEnvKeys.contains(key.uppercased()) else {
                continue
            }
            out[key] = value
        }
        return out
    }

    public nonisolated static func isDirectInputDisabled(game: GameEntry, dllOverrides: String) -> Bool {
        let parsed = parseDLLOverrides(dllOverrides)
        let explicitDInput = parsed.filter { $0.module == "dinput" || $0.module == "dinput8" }
        if !explicitDInput.isEmpty {
            return explicitDInput.allSatisfy { $0.mode == "d" || $0.mode == "disabled" || $0.mode.isEmpty }
        }
        return game.engine == .kirikiri
    }

    public nonisolated static func resolve(
        game: GameEntry,
        globalEnhancementMode: EnhancementMode,
        globalEnhancementLimit: EnhancementLimit,
        globalSpeed: Double,
        globalVolume: Double,
        globalStartMuted: Bool,
        runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()
    ) -> ResolvedGameLaunchConfig {
        let mode: EnhancementMode
        let modeSource: ConfigResolutionSource
        if let overrideMode = game.enhancementModeOverride {
            mode = overrideMode
            modeSource = .gameOverride
        } else {
            mode = globalEnhancementMode
            modeSource = .runtimeDefault
        }

        let limit: EnhancementLimit
        let limitSource: ConfigResolutionSource
        if let overrideLimit = game.enhancementLimitOverride {
            limit = overrideLimit
            limitSource = .gameOverride
        } else {
            limit = globalEnhancementLimit
            limitSource = .runtimeDefault
        }

        let baseWine = game.wineConfig ?? WineGameConfig(
            graphicsBackend: runtimeDefaults.wineGraphicsBackend,
            prefixMode: runtimeDefaults.winePrefixMode,
            windowsVersion: runtimeDefaults.wineWindowsVersion,
            enableESync: runtimeDefaults.wineEnableESync,
            useNativeWindow: false,
            enableRetinaMode: runtimeDefaults.wineEnableRetinaMode,
            enableMetalHUD: false,
            virtualDesktop: nil,
            dllOverrides: "",
            mouseWarpOverride: .inherit,
            dxmtConfigOverride: ""
        )

        let globalWarp = runtimeDefaults.wineMouseWarpOverride == .inherit ? .disable : runtimeDefaults.wineMouseWarpOverride
        let effectiveWarp: WineMouseWarpOverride
        let warpSource: ConfigResolutionSource
        if baseWine.mouseWarpOverride == .inherit {
            effectiveWarp = globalWarp
            warpSource = .runtimeDefault
        } else {
            effectiveWarp = baseWine.mouseWarpOverride
            warpSource = .gameOverride
        }

        var resolvedWine = baseWine
        resolvedWine.mouseWarpOverride = effectiveWarp

        let dinputDisabled = isDirectInputDisabled(game: game, dllOverrides: resolvedWine.dllOverrides)
        let web = game.engineOverrides?.webRuntime
        let easyRPG = game.engineOverrides?.easyRPG
        let clampedFPSLimit = easyRPG?.fpsLimit.map { min(240, max(15, $0)) }
        let mkxpZ = game.engineOverrides?.mkxpZ
        let krkr = game.engineOverrides?.kirikiriSDL2
        let ons = game.engineOverrides?.onscripter
        let ruffle = game.engineOverrides?.ruffle
        let renpy = game.engineOverrides?.renpy
        let nwjs = game.engineOverrides?.nwjs
        let cleanedUserJS = web?.customUserScript?.trimmingCharacters(in: .whitespacesAndNewlines)

        return ResolvedGameLaunchConfig(
            enhancementMode: mode,
            enhancementModeSource: modeSource,
            enhancementLimit: limit,
            enhancementLimitSource: limitSource,
            speed: min(5.0, max(0.5, game.defaultSpeed ?? globalSpeed)),
            volume: min(1.0, max(0.0, game.defaultVolume ?? globalVolume)),
            startMuted: game.startMuted ?? globalStartMuted,
            webEnableMissingImageGuard: web?.enableMissingImageGuard ?? runtimeDefaults.webEnableMissingImageGuard,
            webEnableAudioSiblingFallback: web?.enableAudioSiblingFallback ?? runtimeDefaults.webEnableAudioSiblingFallback,
            webCustomUserScript: (cleanedUserJS?.isEmpty == false) ? cleanedUserJS : nil,
            wineConfig: resolvedWine,
            effectiveMouseWarp: effectiveWarp,
            mouseWarpSource: warpSource,
            isDirectInputDisabled: dinputDisabled,
            easyRPGPauseOnFocusLost: easyRPG?.pauseOnFocusLost ?? runtimeDefaults.easyRPGPauseOnFocusLost,
            easyRPGVSync: easyRPG?.vsync ?? runtimeDefaults.easyRPGVSync,
            easyRPGFPSLimit: clampedFPSLimit,
            easyRPGDisableAudio: easyRPG?.disableAudio ?? runtimeDefaults.easyRPGDisableAudio,
            easyRPGDisableRTP: easyRPG?.disableRTP ?? false,
            mkxpZSmoothScaling: mkxpZ?.smoothScaling ?? runtimeDefaults.mkxpZSmoothScaling,
            mkxpZVSync: mkxpZ?.vsync ?? runtimeDefaults.mkxpZVSync,
            mkxpZFixedAspectRatio: mkxpZ?.fixedAspectRatio ?? runtimeDefaults.mkxpZFixedAspectRatio,
            mkxpZFrameSkip: mkxpZ?.frameSkip ?? runtimeDefaults.mkxpZFrameSkip,
            mkxpZSolidFonts: mkxpZ?.solidFonts ?? runtimeDefaults.mkxpZSolidFonts,
            kirikiriRenderer: (krkr?.renderer?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? krkr!.renderer!.trimmingCharacters(in: .whitespacesAndNewlines)
                : runtimeDefaults.kirikiriRenderer.trimmingCharacters(in: .whitespacesAndNewlines),
            kirikiriHighDPI: krkr?.highDPI ?? runtimeDefaults.kirikiriHighDPI,
            onscripterRenderFontOutline: ons?.renderFontOutline ?? runtimeDefaults.onscripterRenderFontOutline,
            onscripterWheelDownAdvance: ons?.wheelDownAdvance ?? runtimeDefaults.onscripterWheelDownAdvance,
            onscripterDisableVideo: ons?.disableVideo ?? runtimeDefaults.onscripterDisableVideo,
            ruffleQuality: ruffle?.quality ?? runtimeDefaults.ruffleQuality,
            ruffleScaleMode: ruffle?.scaleMode ?? runtimeDefaults.ruffleScaleMode,
            rufflePowerPreference: ruffle?.powerPreference ?? runtimeDefaults.rufflePowerPreference,
            renpyRenderer: renpy?.renderer ?? runtimeDefaults.renpyRenderer,
            renpyGLVSync: renpy?.glVSync ?? runtimeDefaults.renpyGLVSync,
            renpyPerformanceTest: renpy?.performanceTest ?? false,
            nwjsDisableGPU: nwjs?.disableGPU ?? runtimeDefaults.nwjsDisableGPU,
            nwjsIsolateUserDataDir: nwjs?.isolateUserDataDir ?? runtimeDefaults.nwjsIsolateUserDataDir,
            nwjsIgnoreGPUBlocklist: nwjs?.ignoreGPUBlocklist ?? runtimeDefaults.nwjsIgnoreGPUBlocklist,
            customEnvironment: sanitizedCustomEnvironment(game.customEnvironment)
        )
    }
}
