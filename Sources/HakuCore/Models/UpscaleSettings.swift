import CoreGraphics
import Foundation
import Metal
import MetalFX

public struct MetalFXCapability: Sendable, Equatable {
    public let deviceName: String
    public let supportsMetalFXSpatial: Bool
    public let isLowPower: Bool
    public let hasUnifiedMemory: Bool
    public let recommendedMaxWorkingSetBytes: UInt64
    public let maxTextureDimension: Int

    public init(
        deviceName: String,
        supportsMetalFXSpatial: Bool,
        isLowPower: Bool = false,
        hasUnifiedMemory: Bool = true,
        recommendedMaxWorkingSetBytes: UInt64 = 0,
        maxTextureDimension: Int = 8192
    ) {
        self.deviceName = deviceName
        self.supportsMetalFXSpatial = supportsMetalFXSpatial
        self.isLowPower = isLowPower
        self.hasUnifiedMemory = hasUnifiedMemory
        self.recommendedMaxWorkingSetBytes = recommendedMaxWorkingSetBytes
        self.maxTextureDimension = maxTextureDimension
    }

    public static let current: MetalFXCapability = detect()

    public static func detect() -> MetalFXCapability {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return MetalFXCapability(
                deviceName: "Unavailable",
                supportsMetalFXSpatial: false,
                isLowPower: false,
                hasUnifiedMemory: false,
                recommendedMaxWorkingSetBytes: 0,
                maxTextureDimension: 0
            )
        }
        let maxTexDim: Int = {
            if device.supportsFamily(.apple3) || device.supportsFamily(.mac2) {
                return 16384
            }
            return 8192
        }()
        return MetalFXCapability(
            deviceName: device.name,
            supportsMetalFXSpatial: MTLFXSpatialScalerDescriptor.supportsDevice(device),
            isLowPower: device.isLowPower,
            hasUnifiedMemory: device.hasUnifiedMemory,
            recommendedMaxWorkingSetBytes: device.recommendedMaxWorkingSetSize,
            maxTextureDimension: maxTexDim
        )
    }
}

public enum HDUpscaleFactor: Int, Codable, CaseIterable, Identifiable, Sendable {
    // Zero is a request for drawable-based sizing, never a texture dimension.
    case adaptive = 0
    case off1x = 1
    case x2 = 2
    case x3 = 3
    case x4 = 4
    case x6 = 6

    public var id: Int { rawValue }

    public var isEnabled: Bool { self != .off1x }

    public var floatScale: Float { Float(rawValue) }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        self == .adaptive ? L10n.t("自动增强", "Automatic", lang) : isEnabled ? "\(rawValue)×" : L10n.t("关闭 (1× 原画)", "Off (1× original)", lang)
    }

    public func shortBadge(_ lang: AppLanguage) -> String {
        self == .adaptive ? L10n.t("自动增强", "Automatic", lang) : isEnabled ? "\(rawValue)×" : L10n.t("1× 原画", "1× original", lang)
    }

}

public enum HDUpscaleStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case artworkAndText
    case retroPixel

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? "artworkAndText"
        switch raw {
        case "retroPixel", "pixelNearest":
            self = .retroPixel
        default:
            // Maps legacy "auto" / "animeCAS" / unknown cleanly to artworkAndText
            self = .artworkAndText
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .artworkAndText:
            return L10n.t("插画与文字", "Artwork & Text", lang)
        case .retroPixel:
            return L10n.t("像素画", "Pixel Art", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .artworkAndText:
            return L10n.t(
                "平滑人物和背景的线条，让对白更清楚。",
                "Smooth outlines and sharpen dialogue text."
            , lang)
        case .retroPixel:
            return L10n.t(
                "保留方块轮廓，适合点阵角色和地图。",
                "Keep block edges crisp on sprites and tile maps.",
                lang
            )
        }
    }

    public func companionModeCode(factor: HDUpscaleFactor) -> UInt32 {
        guard factor.isEnabled else { return 0 }
        switch self {
        case .artworkAndText: return 1
        case .retroPixel: return 2
        }
    }
}

public enum ResolvedUpscalePipeline: String, Sendable, Equatable {
    case metalFXSinglePass
    case metalFXTwoPassCascade
    // Preserve the historical wire value for clients with persisted plans.
    case fsr1EASU = "fsr1EASURCAS"
    @available(*, deprecated, renamed: "fsr1EASU")
    public static var fsr1EASURCAS: Self { .fsr1EASU }
    case sharpBilinearPixel
    case passthrough

    public func badgeLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .metalFXSinglePass:
            return "MetalFX"
        case .metalFXTwoPassCascade:
            return L10n.t("MetalFX 双级", "MetalFX 2-Pass", lang)
        case .fsr1EASU:
            return L10n.t("FSR 1 兼容 · EASU", "FSR 1 compatible · EASU", lang)
        case .sharpBilinearPixel:
            return L10n.t("像素超清", "Pixel HD", lang)
        case .passthrough:
            return L10n.t("原生像素", "Native", lang)
        }
    }
}

public struct UpscaleRoutingPlan: Equatable, Sendable {
    public let pipeline: ResolvedUpscalePipeline
    public let sourceWidth: Int
    public let sourceHeight: Int
    public let intermediateWidth: Int
    public let intermediateHeight: Int
    public let outputWidth: Int
    public let outputHeight: Int
    public let isPixelArt: Bool

    public init(
        pipeline: ResolvedUpscalePipeline,
        sourceWidth: Int,
        sourceHeight: Int,
        intermediateWidth: Int = 0,
        intermediateHeight: Int = 0,
        outputWidth: Int,
        outputHeight: Int,
        isPixelArt: Bool
    ) {
        self.pipeline = pipeline
        self.sourceWidth = sourceWidth
        self.sourceHeight = sourceHeight
        self.intermediateWidth = intermediateWidth
        self.intermediateHeight = intermediateHeight
        self.outputWidth = outputWidth
        self.outputHeight = outputHeight
        self.isPixelArt = isPixelArt
    }
}

public enum UpscalePlanner {
    public static let maxSafeOutputWidth = 5120
    public static let maxSafeOutputHeight = 3200

    public static func computeOutputDimensions(
        sourceWidth: Int,
        sourceHeight: Int,
        factor: HDUpscaleFactor,
        maxWidth: Int = maxSafeOutputWidth,
        maxHeight: Int = maxSafeOutputHeight
    ) -> (width: Int, height: Int) {
        let srcW = max(1, sourceWidth)
        let srcH = max(1, sourceHeight)
        guard factor.isEnabled, factor != .adaptive else {
            return (srcW, srcH)
        }

        let desiredW = Double(srcW) * Double(factor.rawValue)
        let desiredH = Double(srcH) * Double(factor.rawValue)
        let capScale = min(1.0, min(Double(maxWidth) / desiredW, Double(maxHeight) / desiredH))

        var outW = Int((desiredW * capScale).rounded())
        var outH = Int((desiredH * capScale).rounded())

        // Keep dimensions even and >= source dimensions
        outW = max(srcW, (outW / 2) * 2)
        outH = max(srcH, (outH / 2) * 2)
        return (min(maxWidth, outW), min(maxHeight, outH))
    }

    public static func plan(
        factor: HDUpscaleFactor,
        style: HDUpscaleStyle,
        sourceWidth: Int,
        sourceHeight: Int,
        supportsHardwareMetalFX: Bool
    ) -> UpscaleRoutingPlan {
        let srcW = max(1, sourceWidth)
        let srcH = max(1, sourceHeight)
        let (outW, outH) = computeOutputDimensions(sourceWidth: srcW, sourceHeight: srcH, factor: factor)

        guard factor.isEnabled else {
            return UpscaleRoutingPlan(
                pipeline: .passthrough,
                sourceWidth: srcW,
                sourceHeight: srcH,
                outputWidth: srcW,
                outputHeight: srcH,
                isPixelArt: false
            )
        }

        if style == .retroPixel {
            return UpscaleRoutingPlan(
                pipeline: .sharpBilinearPixel,
                sourceWidth: srcW,
                sourceHeight: srcH,
                outputWidth: outW,
                outputHeight: outH,
                isPixelArt: true
            )
        }

        let ratio = max(Double(outW) / Double(srcW), Double(outH) / Double(srcH))
        if ratio <= 1.02 {
            return UpscaleRoutingPlan(
                pipeline: .passthrough,
                sourceWidth: srcW,
                sourceHeight: srcH,
                outputWidth: outW,
                outputHeight: outH,
                isPixelArt: false
            )
        }

        if supportsHardwareMetalFX {
            if ratio > 2.05 {
                let midW = max(srcW + 2, min(outW, srcW * 2))
                let midH = max(srcH + 2, min(outH, srcH * 2))
                return UpscaleRoutingPlan(
                    pipeline: .metalFXTwoPassCascade,
                    sourceWidth: srcW,
                    sourceHeight: srcH,
                    intermediateWidth: midW,
                    intermediateHeight: midH,
                    outputWidth: outW,
                    outputHeight: outH,
                    isPixelArt: false
                )
            }
            return UpscaleRoutingPlan(
                pipeline: .metalFXSinglePass,
                sourceWidth: srcW,
                sourceHeight: srcH,
                outputWidth: outW,
                outputHeight: outH,
                isPixelArt: false
            )
        }

        return UpscaleRoutingPlan(
            pipeline: .fsr1EASU,
            sourceWidth: srcW,
            sourceHeight: srcH,
            outputWidth: outW,
            outputHeight: outH,
            isPixelArt: false
        )
    }

    public static func webFilterToken(factor: HDUpscaleFactor, style: HDUpscaleStyle) -> String {
        guard factor.isEnabled else { return "off" }
        switch style {
        case .retroPixel:
            return "pixel"
        case .artworkAndText:
            return "crisp"
        }
    }
}

extension RunningSession {
    /// Prefer a report for the current selection to a prediction for the default GPU.
    public func usesFSRControls(telemetry: GameSessionTelemetry?, capability: MetalFXCapability = .current) -> Bool {
        guard backend != .wkWebView, upscaleStyle == .artworkAndText else { return false }
        if isUpscalingActive, let tel = telemetry, tel.sessionID == id, tel.sampledAt >= upscaleChangedAt {
            if tel.nativeUpscaleBackend == .metalFSR1 { return true }
            if tel.nativeUpscaleBackend == .metalFX { return false }
        }
        return capability.deviceName != "Unavailable" && !capability.supportsMetalFXSpatial
    }
}

/// User intent is independent of the renderer and its intermediate texture size.
/// Fixed factors remain decodable only for a pre-F.1 preference.
public enum EnhancementMode: Int, Codable, CaseIterable, Identifiable, Sendable {
    case original, automatic, pixel
    public var id: Int { rawValue }
    public init(_ factor: HDUpscaleFactor, _ style: HDUpscaleStyle) {
        self = !factor.isEnabled ? .original : style == .retroPixel ? .pixel : .automatic
    }
    public var factor: HDUpscaleFactor { self == .original ? .off1x : .adaptive }
    public var style: HDUpscaleStyle { self == .pixel ? .retroPixel : .artworkAndText }
    public var symbol: String {
        switch self {
        case .original: "display"
        case .automatic: "sparkles"
        case .pixel: "square.grid.3x3.fill"
        }
    }
    public func title(_ lang: AppLanguage, short: Bool = false) -> String {
        switch self {
        case .original: L10n.t("原画", "Original", lang)
        case .automatic: short ? L10n.t("自动", "Auto", lang) : L10n.t("自动增强", "Automatic", lang)
        case .pixel: L10n.t("像素画", "Pixel art", lang)
        }
    }
    public func detail(_ lang: AppLanguage) -> String {
        switch self {
        case .original: L10n.t("只做等比缩放，放大时画面会变柔和。", "Resize proportionally without enhancement.", lang)
        case .automatic: L10n.t("随窗口放大，适合插画和对白。", "Follow the window for artwork and dialogue.", lang)
        case .pixel: L10n.t("保留方块轮廓，适合点阵角色与地图。", "Keep block edges on sprites and tile maps.", lang)
        }
    }
}

public enum EnhancementLimit: Int, CaseIterable, Codable, Sendable {
    case window = 0, compact = 1280, medium = 1920, large = 2560
    public func title(_ lang: AppLanguage) -> String {
        self == .window ? L10n.t("跟随窗口", "Match window", lang)
            : L10n.t("宽度最多 \(rawValue) px", "Up to \(rawValue) px wide", lang)
    }
}

extension RunningSession {
    public var enhancement: EnhancementMode { EnhancementMode(upscaleFactor, upscaleStyle) }
    public var legacyEnhancement: Bool { upscaleFactor.isEnabled && upscaleFactor != .adaptive }
    public var allowsEnhancement: Bool {
        !game.usesNativeWineWindow
            && !isDXMTSwapchainUpscalingActive
            && (backend == .wkWebView || SessionControlChannel.supportsCompanionInjection(backend: backend))
    }
    public func displayBadge(_ lang: AppLanguage, telemetry: GameSessionTelemetry?) -> String {
        guard allowsEnhancement else { return L10n.t("不可用", "N/A", lang) }
        if legacyEnhancement { return L10n.t("旧版", "Legacy", lang) }
        if isUpscalingActive {
            let info = backend == .wkWebView ? webPresentation : telemetry?.presentation
            guard let info, info.mode == enhancement.rawValue, info.limit == enhancementLimit.rawValue,
                  backend == .wkWebView || (telemetry?.sessionID == id && (telemetry?.sampledAt ?? .distantPast) >= upscaleChangedAt),
                  info.state == .active else { return L10n.t("待机", "Idle", lang) }
        }
        return enhancement.title(lang, short: true)
    }
}

public struct PresentationInfo: Equatable, Sendable {
    public enum State: Int, Sendable { case waiting, active, noGrowth, finalOnly, unavailable, original }
    public let state: State
    public let mode, limit, sourceWidth, sourceHeight, workWidth, workHeight, displayWidth, displayHeight, stages: Int
    public init(state: State, mode: Int, limit: Int = 0, sourceWidth: Int, sourceHeight: Int,
                workWidth: Int, workHeight: Int, displayWidth: Int, displayHeight: Int, stages: Int = 0) {
        self.state = state
        self.mode = mode
        self.limit = limit
        self.sourceWidth = sourceWidth
        self.sourceHeight = sourceHeight
        self.workWidth = workWidth
        self.workHeight = workHeight
        self.displayWidth = displayWidth
        self.displayHeight = displayHeight
        self.stages = stages
    }
}
