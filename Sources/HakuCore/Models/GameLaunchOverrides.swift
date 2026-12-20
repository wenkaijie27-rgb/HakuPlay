import Foundation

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

    public init(pauseOnFocusLost: Bool? = nil, vsync: Bool? = nil, fpsLimit: Int? = nil) {
        self.pauseOnFocusLost = pauseOnFocusLost
        self.vsync = vsync
        self.fpsLimit = fpsLimit
    }

    public var isEmpty: Bool {
        pauseOnFocusLost == nil && vsync == nil && fpsLimit == nil
    }
}

public struct MkxpZOverrides: Codable, Sendable, Hashable {
    public var smoothScaling: Bool?
    public var vsync: Bool?
    public var fixedAspectRatio: Bool?

    public init(smoothScaling: Bool? = nil, vsync: Bool? = nil, fixedAspectRatio: Bool? = nil) {
        self.smoothScaling = smoothScaling
        self.vsync = vsync
        self.fixedAspectRatio = fixedAspectRatio
    }

    public var isEmpty: Bool {
        smoothScaling == nil && vsync == nil && fixedAspectRatio == nil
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

    public init(renderer: RenpyRenderer? = nil) {
        self.renderer = renderer
    }

    public var isEmpty: Bool {
        renderer == nil
    }
}

public struct NWJSOverrides: Codable, Sendable, Hashable {
    public var disableGPU: Bool?

    public init(disableGPU: Bool? = nil) {
        self.disableGPU = disableGPU
    }

    public var isEmpty: Bool {
        disableGPU == nil
    }
}

public struct EngineLaunchOverrides: Codable, Sendable, Hashable {
    public var easyRPG: EasyRPGOverrides?
    public var mkxpZ: MkxpZOverrides?
    public var onscripter: ONScripterOverrides?
    public var ruffle: RuffleOverrides?
    public var renpy: RenpyOverrides?
    public var nwjs: NWJSOverrides?

    public init(
        easyRPG: EasyRPGOverrides? = nil,
        mkxpZ: MkxpZOverrides? = nil,
        onscripter: ONScripterOverrides? = nil,
        ruffle: RuffleOverrides? = nil,
        renpy: RenpyOverrides? = nil,
        nwjs: NWJSOverrides? = nil
    ) {
        self.easyRPG = easyRPG
        self.mkxpZ = mkxpZ
        self.onscripter = onscripter
        self.ruffle = ruffle
        self.renpy = renpy
        self.nwjs = nwjs
    }

    public var isEmpty: Bool {
        (easyRPG?.isEmpty ?? true)
            && (mkxpZ?.isEmpty ?? true)
            && (onscripter?.isEmpty ?? true)
            && (ruffle?.isEmpty ?? true)
            && (renpy?.isEmpty ?? true)
            && (nwjs?.isEmpty ?? true)
    }
}

public struct GlobalRuntimeDefaults: Codable, Sendable, Hashable {
    public var wineGraphicsBackend: WineGraphicsBackend
    public var winePrefixMode: WinePrefixMode
    public var wineWindowsVersion: WineWindowsVersion
    public var wineEnableESync: Bool
    public var wineEnableRetinaMode: Bool
    public var wineMouseWarpOverride: WineMouseWarpOverride
    public var easyRPGPauseOnFocusLost: Bool
    public var easyRPGVSync: Bool
    public var mkxpZSmoothScaling: Bool
    public var mkxpZVSync: Bool
    public var mkxpZFixedAspectRatio: Bool

    public init(
        wineGraphicsBackend: WineGraphicsBackend = .auto,
        winePrefixMode: WinePrefixMode = .shared,
        wineWindowsVersion: WineWindowsVersion = .win10,
        wineEnableESync: Bool = true,
        wineEnableRetinaMode: Bool = false,
        wineMouseWarpOverride: WineMouseWarpOverride = .disable,
        easyRPGPauseOnFocusLost: Bool = false,
        easyRPGVSync: Bool = true,
        mkxpZSmoothScaling: Bool = true,
        mkxpZVSync: Bool = true,
        mkxpZFixedAspectRatio: Bool = true
    ) {
        self.wineGraphicsBackend = wineGraphicsBackend
        self.winePrefixMode = winePrefixMode
        self.wineWindowsVersion = wineWindowsVersion
        self.wineEnableESync = wineEnableESync
        self.wineEnableRetinaMode = wineEnableRetinaMode
        self.wineMouseWarpOverride = wineMouseWarpOverride == .inherit ? .disable : wineMouseWarpOverride
        self.easyRPGPauseOnFocusLost = easyRPGPauseOnFocusLost
        self.easyRPGVSync = easyRPGVSync
        self.mkxpZSmoothScaling = mkxpZSmoothScaling
        self.mkxpZVSync = mkxpZVSync
        self.mkxpZFixedAspectRatio = mkxpZFixedAspectRatio
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wineGraphicsBackend = try c.decodeIfPresent(WineGraphicsBackend.self, forKey: .wineGraphicsBackend) ?? .auto
        winePrefixMode = try c.decodeIfPresent(WinePrefixMode.self, forKey: .winePrefixMode) ?? .shared
        wineWindowsVersion = try c.decodeIfPresent(WineWindowsVersion.self, forKey: .wineWindowsVersion) ?? .win10
        wineEnableESync = try c.decodeIfPresent(Bool.self, forKey: .wineEnableESync) ?? true
        wineEnableRetinaMode = try c.decodeIfPresent(Bool.self, forKey: .wineEnableRetinaMode) ?? false
        let rawWarp = try c.decodeIfPresent(WineMouseWarpOverride.self, forKey: .wineMouseWarpOverride) ?? .disable
        wineMouseWarpOverride = rawWarp == .inherit ? .disable : rawWarp
        easyRPGPauseOnFocusLost = try c.decodeIfPresent(Bool.self, forKey: .easyRPGPauseOnFocusLost) ?? false
        easyRPGVSync = try c.decodeIfPresent(Bool.self, forKey: .easyRPGVSync) ?? true
        mkxpZSmoothScaling = try c.decodeIfPresent(Bool.self, forKey: .mkxpZSmoothScaling) ?? true
        mkxpZVSync = try c.decodeIfPresent(Bool.self, forKey: .mkxpZVSync) ?? true
        mkxpZFixedAspectRatio = try c.decodeIfPresent(Bool.self, forKey: .mkxpZFixedAspectRatio) ?? true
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

public struct ResolvedGameLaunchConfig: Sendable, Equatable {
    public let enhancementMode: EnhancementMode
    public let enhancementModeSource: ConfigResolutionSource
    public let enhancementLimit: EnhancementLimit
    public let enhancementLimitSource: ConfigResolutionSource
    public let speed: Double
    public let volume: Double
    public let startMuted: Bool
    public let wineConfig: WineGameConfig
    public let effectiveMouseWarp: WineMouseWarpOverride
    public let mouseWarpSource: ConfigResolutionSource
    public let isDirectInputDisabled: Bool
    public let easyRPGPauseOnFocusLost: Bool
    public let easyRPGVSync: Bool
    public let easyRPGFPSLimit: Int?
    public let mkxpZSmoothScaling: Bool
    public let mkxpZVSync: Bool
    public let mkxpZFixedAspectRatio: Bool
    public let onscripterRenderFontOutline: Bool
    public let onscripterWheelDownAdvance: Bool
    public let onscripterDisableVideo: Bool
    public let ruffleQuality: RuffleQuality?
    public let ruffleScaleMode: RuffleScaleMode?
    public let rufflePowerPreference: RufflePowerPreference?
    public let renpyRenderer: RenpyRenderer?
    public let nwjsDisableGPU: Bool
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
        let easyRPG = game.engineOverrides?.easyRPG
        let clampedFPSLimit = easyRPG?.fpsLimit.map { min(240, max(15, $0)) }
        let mkxpZ = game.engineOverrides?.mkxpZ
        let ons = game.engineOverrides?.onscripter
        let ruffle = game.engineOverrides?.ruffle
        let renpy = game.engineOverrides?.renpy
        let nwjs = game.engineOverrides?.nwjs

        return ResolvedGameLaunchConfig(
            enhancementMode: mode,
            enhancementModeSource: modeSource,
            enhancementLimit: limit,
            enhancementLimitSource: limitSource,
            speed: min(5.0, max(0.5, game.defaultSpeed ?? globalSpeed)),
            volume: min(1.0, max(0.0, game.defaultVolume ?? globalVolume)),
            startMuted: game.startMuted ?? globalStartMuted,
            wineConfig: resolvedWine,
            effectiveMouseWarp: effectiveWarp,
            mouseWarpSource: warpSource,
            isDirectInputDisabled: dinputDisabled,
            easyRPGPauseOnFocusLost: easyRPG?.pauseOnFocusLost ?? runtimeDefaults.easyRPGPauseOnFocusLost,
            easyRPGVSync: easyRPG?.vsync ?? runtimeDefaults.easyRPGVSync,
            easyRPGFPSLimit: clampedFPSLimit,
            mkxpZSmoothScaling: mkxpZ?.smoothScaling ?? runtimeDefaults.mkxpZSmoothScaling,
            mkxpZVSync: mkxpZ?.vsync ?? runtimeDefaults.mkxpZVSync,
            mkxpZFixedAspectRatio: mkxpZ?.fixedAspectRatio ?? runtimeDefaults.mkxpZFixedAspectRatio,
            onscripterRenderFontOutline: ons?.renderFontOutline ?? false,
            onscripterWheelDownAdvance: ons?.wheelDownAdvance ?? false,
            onscripterDisableVideo: ons?.disableVideo ?? false,
            ruffleQuality: ruffle?.quality,
            ruffleScaleMode: ruffle?.scaleMode,
            rufflePowerPreference: ruffle?.powerPreference,
            renpyRenderer: renpy?.renderer,
            nwjsDisableGPU: nwjs?.disableGPU ?? false
        )
    }
}
