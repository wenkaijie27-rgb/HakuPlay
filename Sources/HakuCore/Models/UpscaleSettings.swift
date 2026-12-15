import CoreGraphics
import Foundation

public enum HDUpscaleStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case artworkAndText
    case retroPixel

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .auto:
            return L10n.t("智能自动（推荐）", "Smart Auto (Recommended)", lang)
        case .artworkAndText:
            return L10n.t("高清立绘与文字", "Crisp Artwork & Text", lang)
        case .retroPixel:
            return L10n.t("复古像素风格", "Retro Pixel Art", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .auto:
            return L10n.t(
                "根据游戏引擎与画面分辨率自动切换：视觉小说走抗锯齿立绘/文字超分，复古低分辨率像素游戏保留硬朗像素边缘。",
                "Automatically chooses crisp anti-aliased artwork/text upscaling for visual novels and clean grid-snapped scaling for low-res pixel RPGs.",
                lang
            )
        case .artworkAndText:
            return L10n.t(
                "强化角色立绘线条与对话框文字边缘，消除低分辨率双线性模糊。",
                "Reconstructs character artwork lines and sharpens dialogue text edges without ringing.",
                lang
            )
        case .retroPixel:
            return L10n.t(
                "保留纯粹像素格质感，杜绝像素画被涂抹变糊或出现闪烁锯齿。",
                "Preserves crisp pixel grid edges without blurring sprites or introducing shimmer.",
                lang
            )
        }
    }

    public func shortBadge(_ lang: AppLanguage) -> String {
        switch self {
        case .auto:
            return L10n.t("智能超清", "Auto HD", lang)
        case .artworkAndText:
            return L10n.t("立绘超清", "Crisp HD", lang)
        case .retroPixel:
            return L10n.t("像素超清", "Pixel HD", lang)
        }
    }
}

public enum UpscaleWindowPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case nativeSizeRetina
    case large1_5x
    case fullscreen

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .nativeSizeRetina:
            return L10n.t("原尺寸超清", "Original Size HD", lang)
        case .large1_5x:
            return L10n.t("大窗 1.5×", "Large 1.5×", lang)
        case .fullscreen:
            return L10n.t("全屏超清", "Fullscreen HD", lang)
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .nativeSizeRetina:
            return L10n.t(
                "保持游戏原本窗口大小，但用超清算法重建 Retina 2× 物理像素，文字显著更锐利。",
                "Keeps original logical window size while reconstructing full 2× Retina backing pixels.",
                lang
            )
        case .large1_5x:
            return L10n.t(
                "将超清窗口放大到 1.5 倍（最高 3× Retina 像素精度），舒适铺满屏幕。",
                "Resizes the HD viewport to 1.5× logical window size while rendering native Retina pixels.",
                lang
            )
        case .fullscreen:
            return L10n.t(
                "全屏沉浸放大（当倍率超过 2 倍时自动启用两级级联超分防止振铃伪影）。",
                "Fills the display cleanly (automatically cascades 2-pass upscaling beyond 2× to prevent artifacts).",
                lang
            )
        }
    }
}

public enum ResolvedUpscalePipeline: String, Sendable, Equatable {
    case metalFXSinglePass
    case metalFXTwoPassCascade
    case fsr1EASURCAS
    case sharpBilinearPixel
    case passthrough

    public func badgeLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .metalFXSinglePass:
            return "MetalFX"
        case .metalFXTwoPassCascade:
            return L10n.t("MetalFX 双级", "MetalFX 2-Pass", lang)
        case .fsr1EASURCAS:
            return "FSR1 HD"
        case .sharpBilinearPixel:
            return L10n.t("像素锐化", "Pixel HD", lang)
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
    public static func isPixelArtContent(
        style: HDUpscaleStyle,
        sourceWidth: Int,
        sourceHeight: Int,
        engineHint: GameEngine?
    ) -> Bool {
        switch style {
        case .retroPixel:
            return true
        case .artworkAndText:
            return false
        case .auto:
            if engineHint == .rpgMaker2k {
                return true
            }
            if sourceWidth > 0, sourceHeight > 0, sourceWidth <= 384, sourceHeight <= 288 {
                return true
            }
            return false
        }
    }

    public static func fittedOutputPixels(
        sourceWidth: Int,
        sourceHeight: Int,
        drawableWidth: Int,
        drawableHeight: Int,
        maxWidth: Int = 3840,
        maxHeight: Int = 2160
    ) -> (width: Int, height: Int) {
        let srcW = max(1, sourceWidth)
        let srcH = max(1, sourceHeight)
        let availW = max(1, min(maxWidth, drawableWidth))
        let availH = max(1, min(maxHeight, drawableHeight))

        let scale = min(Double(availW) / Double(srcW), Double(availH) / Double(srcH))
        let fittedW = max(1, min(maxWidth, Int((Double(srcW) * scale).rounded())))
        let fittedH = max(1, min(maxHeight, Int((Double(srcH) * scale).rounded())))
        return (fittedW, fittedH)
    }

    public static func plan(
        style: HDUpscaleStyle,
        sourceWidth: Int,
        sourceHeight: Int,
        drawableWidth: Int,
        drawableHeight: Int,
        supportsHardwareMetalFX: Bool,
        engineHint: GameEngine? = nil
    ) -> UpscaleRoutingPlan {
        let srcW = max(1, sourceWidth)
        let srcH = max(1, sourceHeight)
        let (outW, outH) = fittedOutputPixels(
            sourceWidth: srcW,
            sourceHeight: srcH,
            drawableWidth: drawableWidth,
            drawableHeight: drawableHeight
        )
        let pixelArt = isPixelArtContent(
            style: style,
            sourceWidth: srcW,
            sourceHeight: srcH,
            engineHint: engineHint
        )

        if pixelArt {
            return UpscaleRoutingPlan(
                pipeline: .sharpBilinearPixel,
                sourceWidth: srcW,
                sourceHeight: srcH,
                outputWidth: max(srcW, outW),
                outputHeight: max(srcH, outH),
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
                let midW = max(srcW + 1, min(outW, srcW * 2))
                let midH = max(srcH + 1, min(outH, srcH * 2))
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
            pipeline: .fsr1EASURCAS,
            sourceWidth: srcW,
            sourceHeight: srcH,
            outputWidth: outW,
            outputHeight: outH,
            isPixelArt: false
        )
    }

    public static func webFilterToken(enabled: Bool, style: HDUpscaleStyle, engine: GameEngine) -> String {
        guard enabled else { return "off" }
        switch style {
        case .retroPixel:
            return "pixel"
        case .artworkAndText:
            return "crisp"
        case .auto:
            if engine == .rpgMaker2k {
                return "pixel"
            }
            return "crisp"
        }
    }

    public static func targetWindowContentSize(
        sourceLogicalSize: CGSize,
        preset: UpscaleWindowPreset,
        visibleScreenFrame: CGRect,
        toolbarHeight: CGFloat
    ) -> CGSize {
        let srcW = max(320.0, sourceLogicalSize.width)
        let srcH = max(240.0, sourceLogicalSize.height)
        let maxW = max(680.0, visibleScreenFrame.width * 0.94)
        let maxH = max(460.0, visibleScreenFrame.height * 0.94)

        let desiredScale: CGFloat
        switch preset {
        case .nativeSizeRetina:
            desiredScale = 1.0
        case .large1_5x:
            desiredScale = 1.5
        case .fullscreen:
            let fitScale = min(maxW / srcW, max(200.0, maxH - toolbarHeight) / srcH)
            return CGSize(
                width: (srcW * fitScale).rounded(),
                height: (srcH * fitScale + toolbarHeight).rounded()
            )
        }

        let desiredContentW = srcW * desiredScale
        let desiredContentH = srcH * desiredScale
        let clampScale = min(1.0, min(maxW / desiredContentW, max(200.0, maxH - toolbarHeight) / desiredContentH))
        return CGSize(
            width: max(680.0, (desiredContentW * clampScale).rounded()),
            height: max(460.0, (desiredContentH * clampScale + toolbarHeight).rounded())
        )
    }
}
