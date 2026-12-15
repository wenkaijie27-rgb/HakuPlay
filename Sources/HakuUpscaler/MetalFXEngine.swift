import CoreGraphics
import CoreVideo
import Foundation
import HakuCore
import Metal
import MetalFX
import MetalKit

public struct MetalFXCapability: Sendable, Equatable {
    public let deviceName: String
    public let supportsMetalFXSpatial: Bool

    public init(deviceName: String, supportsMetalFXSpatial: Bool) {
        self.deviceName = deviceName
        self.supportsMetalFXSpatial = supportsMetalFXSpatial
    }

    public static func detect() -> MetalFXCapability {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return MetalFXCapability(deviceName: "Unavailable", supportsMetalFXSpatial: false)
        }
        return MetalFXCapability(
            deviceName: device.name,
            supportsMetalFXSpatial: MTLFXSpatialScalerDescriptor.supportsDevice(device)
        )
    }
}

public struct UpscaleRenderMetrics: Sendable {
    public let sourceWidth: Int
    public let sourceHeight: Int
    public let outputWidth: Int
    public let outputHeight: Int
    public let pipeline: ResolvedUpscalePipeline
    public let backingScaleFactor: CGFloat
}

private struct DrawUniforms {
    var scale: SIMD2<Float>
    var texelSize: SIMD2<Float>
    var srcSize: SIMD2<Float>
    var dstSize: SIMD2<Float>
    var sharpness: Float
    var padding: Float = 0
}

private let kHakuUpscaleShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct DrawUniforms {
    float2 scale;
    float2 texelSize;
    float2 srcSize;
    float2 dstSize;
    float sharpness;
    float padding;
};

vertex VertexOut fullscreenVertex(uint vertexID [[vertex_id]],
                                  constant DrawUniforms& u [[buffer(0)]]) {
    const float2 pos[3] = {
        float2(-1.0, -1.0),
        float2( 3.0, -1.0),
        float2(-1.0,  3.0)
    };
    const float2 uv[3] = {
        float2(0.0, 1.0),
        float2(2.0, 1.0),
        float2(0.0, -1.0)
    };
    VertexOut out;
    out.position = float4(pos[vertexID] * u.scale, 0.0, 1.0);
    out.uv = uv[vertexID];
    return out;
}

fragment float4 passthroughFragment(VertexOut in [[stage_in]],
                                    texture2d<float> tex [[texture(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) {
        return float4(0.03, 0.03, 0.04, 1.0);
    }
    return float4(tex.sample(s, in.uv).rgb, 1.0);
}

// Sub-pixel grid-snapped Sharp-Bilinear for pixel art RPGs (0 blur at integer scale, anti-shimmer at fractional scale)
fragment float4 sharpBilinearFragment(VertexOut in [[stage_in]],
                                      texture2d<float> tex [[texture(0)]],
                                      constant DrawUniforms& u [[buffer(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) {
        return float4(0.03, 0.03, 0.04, 1.0);
    }
    float2 srcSize = max(u.srcSize, float2(1.0));
    float2 pix = in.uv * srcSize;
    float2 p = pix - 0.5;
    float2 base = floor(p);
    float2 frac = p - base;
    float2 texelWidthInPixels = max(fwidth(pix), float2(1e-4));
    float2 sharpFrac = clamp((frac - 0.5) / texelWidthInPixels + 0.5, 0.0, 1.0);
    float2 sampleUV = (base + 0.5 + sharpFrac) / srcSize;
    return float4(tex.sample(s, sampleUV).rgb, 1.0);
}

// Fast perceptual luma for edge detection
static inline float hakuLuma(float3 c) {
    return c.g * 0.5 + (c.r + c.b) * 0.25;
}

static inline void hakuFsrEasuSet(thread float2& dir,
                                  thread float& len,
                                  float2 pp,
                                  bool biS, bool biT, bool biU, bool biV,
                                  float lA, float lB, float lC, float lD, float lE) {
    float w = 0.0;
    if (biS) w = (1.0 - pp.x) * (1.0 - pp.y);
    if (biT) w =        pp.x  * (1.0 - pp.y);
    if (biU) w = (1.0 - pp.x) *        pp.y;
    if (biV) w =        pp.x  *        pp.y;

    float dc = lD - lC;
    float cb = lC - lB;
    float lenX = max(abs(dc), abs(cb));
    lenX = (lenX > 1e-5) ? (1.0 / lenX) : 0.0;
    float dirX = lD - lB;
    dir.x += dirX * w;
    lenX = clamp(abs(dirX) * lenX, 0.0, 1.0);
    len += lenX * lenX * w;

    float ec = lE - lC;
    float ca = lC - lA;
    float lenY = max(abs(ec), abs(ca));
    lenY = (lenY > 1e-5) ? (1.0 / lenY) : 0.0;
    float dirY = lE - lA;
    dir.y += dirY * w;
    lenY = clamp(abs(dirY) * lenY, 0.0, 1.0);
    len += lenY * lenY * w;
}

static inline void hakuFsrEasuTap(thread float3& aC,
                                  thread float& aW,
                                  float2 off,
                                  float2 dir,
                                  float2 len,
                                  float lob,
                                  float clp,
                                  float3 c) {
    float2 v;
    v.x = (off.x * dir.x) + (off.y * dir.y);
    v.y = (off.x * (-dir.y)) + (off.y * dir.x);
    v *= len;
    float d2 = min(dot(v, v), clp);
    float wB = (2.0 / 5.0) * d2 - 1.0;
    float wA = lob * d2 - 1.0;
    wB *= wB;
    wA *= wA;
    wB = (25.0 / 16.0) * wB - (25.0 / 16.0 - 1.0);
    float w = wB * wA;
    aC += c * w;
    aW += w;
}

// Pure-Metal AMD FidelityFX FSR 1.0 EASU (12-tap edge-directed anisotropic Lanczos2 reconstruction for Intel Macs)
fragment float4 fsr1EASUFragment(VertexOut in [[stage_in]],
                                 texture2d<float> tex [[texture(0)]],
                                 constant DrawUniforms& u [[buffer(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) {
        return float4(0.03, 0.03, 0.04, 1.0);
    }

    float2 srcSize = max(u.srcSize, float2(1.0));
    float2 invSrc = 1.0 / srcSize;
    float2 pp = in.uv * srcSize - 0.5;
    float2 fp = floor(pp);
    pp -= fp;

    auto tap = [&](float dx, float dy) -> float3 {
        float2 uv = (fp + float2(dx + 0.5, dy + 0.5)) * invSrc;
        return tex.sample(s, uv).rgb;
    };

    float3 b = tap(0.0, -1.0);
    float3 c = tap(1.0, -1.0);
    float3 e = tap(-1.0, 0.0);
    float3 f = tap(0.0,  0.0);
    float3 g = tap(1.0,  0.0);
    float3 h = tap(2.0,  0.0);
    float3 i = tap(-1.0, 1.0);
    float3 j = tap(0.0,  1.0);
    float3 k = tap(1.0,  1.0);
    float3 l = tap(2.0,  1.0);
    float3 n = tap(0.0,  2.0);
    float3 o = tap(1.0,  2.0);

    float lb = hakuLuma(b), lc = hakuLuma(c);
    float le = hakuLuma(e), lf = hakuLuma(f), lg = hakuLuma(g), lh = hakuLuma(h);
    float li = hakuLuma(i), lj = hakuLuma(j), lk = hakuLuma(k), ll = hakuLuma(l);
    float ln = hakuLuma(n), lo = hakuLuma(o);

    float2 dir = float2(0.0);
    float len = 0.0;
    hakuFsrEasuSet(dir, len, pp, true, false, false, false, lb, le, lf, lg, lj);
    hakuFsrEasuSet(dir, len, pp, false, true, false, false, lc, lf, lg, lh, lk);
    hakuFsrEasuSet(dir, len, pp, false, false, true, false, lf, li, lj, lk, ln);
    hakuFsrEasuSet(dir, len, pp, false, false, false, true, lg, lj, lk, ll, lo);

    float dirR = dot(dir, dir);
    bool zeroDir = dirR < 1e-5;
    dir = zeroDir ? float2(1.0, 0.0) : dir * rsqrt(dirR);

    len = len * 0.5;
    len *= len;
    float stretch = 1.0 / max(abs(dir.x), abs(dir.y));
    float2 len2 = float2(1.0 + (stretch - 1.0) * len, 1.0 - 0.5 * len);
    float lob = 0.5 + ((1.0 / 4.0 - 0.04) - 0.5) * len;
    float clp = 1.0 / lob;

    float3 aC = float3(0.0);
    float aW = 0.0;
    hakuFsrEasuTap(aC, aW, float2( 0.0, -1.0) - pp, dir, len2, lob, clp, b);
    hakuFsrEasuTap(aC, aW, float2( 1.0, -1.0) - pp, dir, len2, lob, clp, c);
    hakuFsrEasuTap(aC, aW, float2(-1.0,  0.0) - pp, dir, len2, lob, clp, e);
    hakuFsrEasuTap(aC, aW, float2( 0.0,  0.0) - pp, dir, len2, lob, clp, f);
    hakuFsrEasuTap(aC, aW, float2( 1.0,  0.0) - pp, dir, len2, lob, clp, g);
    hakuFsrEasuTap(aC, aW, float2( 2.0,  0.0) - pp, dir, len2, lob, clp, h);
    hakuFsrEasuTap(aC, aW, float2(-1.0,  1.0) - pp, dir, len2, lob, clp, i);
    hakuFsrEasuTap(aC, aW, float2( 0.0,  1.0) - pp, dir, len2, lob, clp, j);
    hakuFsrEasuTap(aC, aW, float2( 1.0,  1.0) - pp, dir, len2, lob, clp, k);
    hakuFsrEasuTap(aC, aW, float2( 2.0,  1.0) - pp, dir, len2, lob, clp, l);
    hakuFsrEasuTap(aC, aW, float2( 0.0,  2.0) - pp, dir, len2, lob, clp, n);
    hakuFsrEasuTap(aC, aW, float2( 1.0,  2.0) - pp, dir, len2, lob, clp, o);

    float3 min4 = min(min(f, g), min(j, k));
    float3 max4 = max(max(f, g), max(j, k));
    float3 pix = clamp(aC / max(aW, 1e-4), min4, max4);
    return float4(saturate(pix), 1.0);
}

// 5-tap Robust Contrast Adaptive Sharpening (RCAS) for final CJK dialogue text & illustration polish
fragment float4 rcasSharpenFragment(VertexOut in [[stage_in]],
                                    texture2d<float> tex [[texture(0)]],
                                    constant DrawUniforms& u [[buffer(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    if (in.uv.x < 0.0 || in.uv.x > 1.0 || in.uv.y < 0.0 || in.uv.y > 1.0) {
        return float4(0.03, 0.03, 0.04, 1.0);
    }
    float2 dx = float2(u.texelSize.x, 0.0);
    float2 dy = float2(0.0, u.texelSize.y);

    float3 c = tex.sample(s, in.uv).rgb;
    float3 n = tex.sample(s, in.uv - dy).rgb;
    float3 sCol = tex.sample(s, in.uv + dy).rgb;
    float3 w = tex.sample(s, in.uv - dx).rgb;
    float3 e = tex.sample(s, in.uv + dx).rgb;

    float3 minRGB = min(min(min(n, sCol), min(w, e)), c);
    float3 maxRGB = max(max(max(n, sCol), max(w, e)), c);

    float3 hitMin = minRGB / max(4.0 * maxRGB, float3(1e-4));
    float3 hitMax = (1.0 - maxRGB) / max(4.0 * minRGB - 4.0, float3(-1e-4));
    float3 lobeRGB = max(-hitMin, -hitMax);
    float lobe = max(-0.24 * saturate(u.sharpness), min(max(lobeRGB.r, max(lobeRGB.g, lobeRGB.b)), 0.0));

    float3 result = (c + (n + sCol + w + e) * lobe) / max(1.0 + 4.0 * lobe, 1e-4);
    return float4(saturate(result), 1.0);
}
"""

public final class MetalFXRenderer: NSObject, MTKViewDelegate, @unchecked Sendable {
    public let device: MTLDevice
    public let capability: MetalFXCapability
    public weak var attachedView: MTKView?

    private let commandQueue: MTLCommandQueue
    private var textureCache: CVMetalTextureCache?
    private let passthroughPipeline: MTLRenderPipelineState
    private let sharpBilinearPipeline: MTLRenderPipelineState
    private let fsr1EASUPipeline: MTLRenderPipelineState
    private let rcasPipeline: MTLRenderPipelineState

    private let stateLock = NSLock()
    private var latestPixelBuffer: CVPixelBuffer?
    private var style: HDUpscaleStyle = .auto
    private var engineHint: GameEngine?
    private var bypassComparison: Bool = false
    private var contentRectNormalized = CGRect(x: 0, y: 0, width: 1, height: 1)
    private var redrawPending = false

    // MetalFX primary & cascade intermediate resources
    private var primaryScaler: MTLFXSpatialScaler?
    private var primaryInTex: MTLTexture?
    private var primaryOutTex: MTLTexture?
    private var pInW: Int = 0
    private var pInH: Int = 0
    private var pOutW: Int = 0
    private var pOutH: Int = 0

    private var cascadeScaler: MTLFXSpatialScaler?
    private var cascadeOutTex: MTLTexture?
    private var cInW: Int = 0
    private var cInH: Int = 0
    private var cOutW: Int = 0
    private var cOutH: Int = 0

    // Offscreen target for FSR1 EASU before RCAS
    private var easuRenderTex: MTLTexture?
    private var easuW: Int = 0
    private var easuH: Int = 0

    public var onMetricsUpdated: (@Sendable (UpscaleRenderMetrics) -> Void)?
    private var lastMetricsReportTime: CFAbsoluteTime = 0

    public init?(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device,
              let queue = device.makeCommandQueue() else {
            return nil
        }
        self.device = device
        self.commandQueue = queue
        self.capability = MetalFXCapability(
            deviceName: device.name,
            supportsMetalFXSpatial: MTLFXSpatialScalerDescriptor.supportsDevice(device)
        )

        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        self.textureCache = cache

        guard let library = try? device.makeLibrary(source: kHakuUpscaleShaderSource, options: nil),
              let vertexFn = library.makeFunction(name: "fullscreenVertex"),
              let passFn = library.makeFunction(name: "passthroughFragment"),
              let sharpFn = library.makeFunction(name: "sharpBilinearFragment"),
              let easuFn = library.makeFunction(name: "fsr1EASUFragment"),
              let rcasFn = library.makeFunction(name: "rcasSharpenFragment"),
              let passPipe = try? Self.buildPipeline(device: device, vertex: vertexFn, fragment: passFn),
              let sharpPipe = try? Self.buildPipeline(device: device, vertex: vertexFn, fragment: sharpFn),
              let easuPipe = try? Self.buildPipeline(device: device, vertex: vertexFn, fragment: easuFn),
              let rcasPipe = try? Self.buildPipeline(device: device, vertex: vertexFn, fragment: rcasFn) else {
            return nil
        }

        self.passthroughPipeline = passPipe
        self.sharpBilinearPipeline = sharpPipe
        self.fsr1EASUPipeline = easuPipe
        self.rcasPipeline = rcasPipe
        super.init()
    }

    private static func buildPipeline(
        device: MTLDevice,
        vertex: MTLFunction,
        fragment: MTLFunction
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vertex
        desc.fragmentFunction = fragment
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        return try device.makeRenderPipelineState(descriptor: desc)
    }

    public func updateSettings(style: HDUpscaleStyle, engineHint: GameEngine? = nil, bypassComparison: Bool? = nil) {
        stateLock.withLock {
            self.style = style
            if let engineHint {
                self.engineHint = engineHint
            }
            if let bypassComparison {
                self.bypassComparison = bypassComparison
            }
        }
        requestRedraw()
    }

    public func updateSourceFrame(_ pixelBuffer: CVPixelBuffer) {
        stateLock.withLock {
            self.latestPixelBuffer = pixelBuffer
        }
        requestRedraw()
    }

    public func clearFrame() {
        stateLock.withLock {
            self.latestPixelBuffer = nil
        }
        requestRedraw()
    }

    public func requestRedraw() {
        let shouldSchedule = stateLock.withLock { () -> Bool in
            if redrawPending { return false }
            redrawPending = true
            return true
        }
        guard shouldSchedule else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.stateLock.withLock {
                self.redrawPending = false
            }
            if let view = self.attachedView {
                view.needsDisplay = true
                view.setNeedsDisplay(view.bounds)
                view.layer?.setNeedsDisplay()
            }
        }
    }

    public func normalizedContentRect() -> CGRect {
        stateLock.withLock { contentRectNormalized }
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        view.setNeedsDisplay(view.bounds)
    }

    public func draw(in view: MTKView) {
        let (pixelBuffer, currentStyle, currentEngine, isBypass) = stateLock.withLock {
            (self.latestPixelBuffer, self.style, self.engineHint, self.bypassComparison)
        }
        guard let pixelBuffer,
              let cache = textureCache,
              let drawable = view.currentDrawable,
              let passDesc = view.currentRenderPassDescriptor else {
            return
        }

        let srcW = CVPixelBufferGetWidth(pixelBuffer)
        let srcH = CVPixelBufferGetHeight(pixelBuffer)
        guard srcW > 0, srcH > 0 else { return }

        var cvTex: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            cache,
            pixelBuffer,
            nil,
            .bgra8Unorm,
            srcW,
            srcH,
            0,
            &cvTex
        )
        guard status == kCVReturnSuccess,
              let cvTex,
              let sourceTexture = CVMetalTextureGetTexture(cvTex),
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return
        }

        let drawW = max(1, Int(view.drawableSize.width.rounded()))
        let drawH = max(1, Int(view.drawableSize.height.rounded()))

        let plan = UpscalePlanner.plan(
            style: currentStyle,
            sourceWidth: srcW,
            sourceHeight: srcH,
            drawableWidth: drawW,
            drawableHeight: drawH,
            supportsHardwareMetalFX: capability.supportsMetalFXSpatial,
            engineHint: currentEngine
        )

        var textureToDisplay: MTLTexture = sourceTexture
        var finalPipelineState: MTLRenderPipelineState = passthroughPipeline
        var activePipeline: ResolvedUpscalePipeline = isBypass ? .passthrough : plan.pipeline
        var activeSharpness: Float = 0.0

        if isBypass {
            textureToDisplay = sourceTexture
            finalPipelineState = passthroughPipeline
        } else {
            switch plan.pipeline {
            case .metalFXSinglePass:
                if let (scaler, inTex, outTex) = ensurePrimaryScaler(inW: srcW, inH: srcH, outW: plan.outputWidth, outH: plan.outputHeight) {
                    copyTexture(sourceTexture, to: inTex, width: srcW, height: srcH, on: commandBuffer)
                    scaler.colorTexture = inTex
                    scaler.outputTexture = outTex
                    scaler.inputContentWidth = srcW
                    scaler.inputContentHeight = srcH
                    scaler.encode(commandBuffer: commandBuffer)
                    textureToDisplay = outTex
                    finalPipelineState = rcasPipeline
                    activeSharpness = 0.62
                } else {
                    activePipeline = .fsr1EASURCAS
                    if let easuTex = renderFSR1EASU(sourceTexture: sourceTexture, srcW: srcW, srcH: srcH, outW: plan.outputWidth, outH: plan.outputHeight, on: commandBuffer) {
                        textureToDisplay = easuTex
                        finalPipelineState = rcasPipeline
                        activeSharpness = 0.78
                    }
                }

            case .metalFXTwoPassCascade:
                let midW = plan.intermediateWidth
                let midH = plan.intermediateHeight
                if let (scaler1, inTex, midTex) = ensurePrimaryScaler(inW: srcW, inH: srcH, outW: midW, outH: midH),
                   let (scaler2, outTex) = ensureCascadeScaler(inW: midW, inH: midH, outW: plan.outputWidth, outH: plan.outputHeight) {
                    copyTexture(sourceTexture, to: inTex, width: srcW, height: srcH, on: commandBuffer)
                    scaler1.colorTexture = inTex
                    scaler1.outputTexture = midTex
                    scaler1.inputContentWidth = srcW
                    scaler1.inputContentHeight = srcH
                    scaler1.encode(commandBuffer: commandBuffer)

                    scaler2.colorTexture = midTex
                    scaler2.outputTexture = outTex
                    scaler2.inputContentWidth = midW
                    scaler2.inputContentHeight = midH
                    scaler2.encode(commandBuffer: commandBuffer)

                    textureToDisplay = outTex
                    finalPipelineState = rcasPipeline
                    activeSharpness = 0.58
                } else {
                    activePipeline = .fsr1EASURCAS
                    if let easuTex = renderFSR1EASU(sourceTexture: sourceTexture, srcW: srcW, srcH: srcH, outW: plan.outputWidth, outH: plan.outputHeight, on: commandBuffer) {
                        textureToDisplay = easuTex
                        finalPipelineState = rcasPipeline
                        activeSharpness = 0.78
                    }
                }

            case .fsr1EASURCAS:
                if let easuTex = renderFSR1EASU(sourceTexture: sourceTexture, srcW: srcW, srcH: srcH, outW: plan.outputWidth, outH: plan.outputHeight, on: commandBuffer) {
                    textureToDisplay = easuTex
                    finalPipelineState = rcasPipeline
                    activeSharpness = 0.78
                } else {
                    finalPipelineState = rcasPipeline
                    activeSharpness = 0.75
                }

            case .sharpBilinearPixel:
                textureToDisplay = sourceTexture
                finalPipelineState = sharpBilinearPipeline

            case .passthrough:
                textureToDisplay = sourceTexture
                finalPipelineState = passthroughPipeline
            }
        }

        let floatDrawW = max(1.0, Float(drawW))
        let floatDrawH = max(1.0, Float(drawH))
        let texAspect = Float(srcW) / Float(srcH)
        let viewAspect = floatDrawW / floatDrawH

        var scaleVec = SIMD2<Float>(1.0, 1.0)
        if viewAspect > texAspect {
            scaleVec.x = texAspect / viewAspect
        } else {
            scaleVec.y = viewAspect / texAspect
        }

        let normW = CGFloat(scaleVec.x)
        let normH = CGFloat(scaleVec.y)
        let normRect = CGRect(x: (1.0 - normW) * 0.5, y: (1.0 - normH) * 0.5, width: normW, height: normH)
        stateLock.withLock {
            self.contentRectNormalized = normRect
        }

        var uniforms = DrawUniforms(
            scale: scaleVec,
            texelSize: SIMD2<Float>(1.0 / Float(max(1, textureToDisplay.width)), 1.0 / Float(max(1, textureToDisplay.height))),
            srcSize: SIMD2<Float>(Float(srcW), Float(srcH)),
            dstSize: SIMD2<Float>(Float(plan.outputWidth), Float(plan.outputHeight)),
            sharpness: activeSharpness
        )

        passDesc.colorAttachments[0].clearColor = MTLClearColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 1.0)
        passDesc.colorAttachments[0].loadAction = .clear
        passDesc.colorAttachments[0].storeAction = .store

        if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) {
            encoder.setRenderPipelineState(finalPipelineState)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<DrawUniforms>.stride, index: 0)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<DrawUniforms>.stride, index: 0)
            encoder.setFragmentTexture(textureToDisplay, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }

        commandBuffer.present(drawable)
        commandBuffer.commit()

        let now = CFAbsoluteTimeGetCurrent()
        if now - lastMetricsReportTime >= 0.35 {
            lastMetricsReportTime = now
            let scaleFactor = view.window?.backingScaleFactor ?? 2.0
            let metrics = UpscaleRenderMetrics(
                sourceWidth: srcW,
                sourceHeight: srcH,
                outputWidth: isBypass ? srcW : plan.outputWidth,
                outputHeight: isBypass ? srcH : plan.outputHeight,
                pipeline: activePipeline,
                backingScaleFactor: scaleFactor
            )
            onMetricsUpdated?(metrics)
        }
    }

    private func copyTexture(_ source: MTLTexture, to dest: MTLTexture, width: Int, height: Int, on commandBuffer: MTLCommandBuffer) {
        guard let blit = commandBuffer.makeBlitCommandEncoder() else { return }
        blit.copy(
            from: source,
            sourceSlice: 0,
            sourceLevel: 0,
            sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
            sourceSize: MTLSize(width: width, height: height, depth: 1),
            to: dest,
            destinationSlice: 0,
            destinationLevel: 0,
            destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0)
        )
        blit.endEncoding()
    }

    private func renderFSR1EASU(
        sourceTexture: MTLTexture,
        srcW: Int,
        srcH: Int,
        outW: Int,
        outH: Int,
        on commandBuffer: MTLCommandBuffer
    ) -> MTLTexture? {
        guard let outTex = ensureEASUOutputTexture(width: outW, height: outH) else { return nil }
        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = outTex
        rpd.colorAttachments[0].loadAction = .dontCare
        rpd.colorAttachments[0].storeAction = .store

        var uniforms = DrawUniforms(
            scale: SIMD2<Float>(1.0, 1.0),
            texelSize: SIMD2<Float>(1.0 / Float(max(1, srcW)), 1.0 / Float(max(1, srcH))),
            srcSize: SIMD2<Float>(Float(srcW), Float(srcH)),
            dstSize: SIMD2<Float>(Float(outW), Float(outH)),
            sharpness: 0.0
        )

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: rpd) else { return nil }
        encoder.setRenderPipelineState(fsr1EASUPipeline)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<DrawUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<DrawUniforms>.stride, index: 0)
        encoder.setFragmentTexture(sourceTexture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        return outTex
    }

    private func ensureEASUOutputTexture(width: Int, height: Int) -> MTLTexture? {
        if let easuRenderTex, easuW == width, easuH == height {
            return easuRenderTex
        }
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .private
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        self.easuRenderTex = tex
        self.easuW = width
        self.easuH = height
        return tex
    }

    private func ensurePrimaryScaler(
        inW: Int,
        inH: Int,
        outW: Int,
        outH: Int
    ) -> (MTLFXSpatialScaler, MTLTexture, MTLTexture)? {
        if let primaryScaler, let primaryInTex, let primaryOutTex,
           pInW == inW, pInH == inH, pOutW == outW, pOutH == outH {
            return (primaryScaler, primaryInTex, primaryOutTex)
        }

        let desc = MTLFXSpatialScalerDescriptor()
        desc.colorTextureFormat = .bgra8Unorm
        desc.outputTextureFormat = .bgra8Unorm
        desc.inputWidth = inW
        desc.inputHeight = inH
        desc.outputWidth = outW
        desc.outputHeight = outH
        desc.colorProcessingMode = .perceptual

        guard let scaler = desc.makeSpatialScaler(device: device) else {
            return nil
        }

        let inDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: inW, height: inH, mipmapped: false)
        inDesc.usage = scaler.colorTextureUsage.union(.shaderRead)
        inDesc.storageMode = .private

        let outDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: outW, height: outH, mipmapped: false)
        outDesc.usage = scaler.outputTextureUsage.union([.shaderRead, .renderTarget])
        outDesc.storageMode = .private

        guard let inTex = device.makeTexture(descriptor: inDesc),
              let outTex = device.makeTexture(descriptor: outDesc) else {
            return nil
        }

        self.primaryScaler = scaler
        self.primaryInTex = inTex
        self.primaryOutTex = outTex
        self.pInW = inW
        self.pInH = inH
        self.pOutW = outW
        self.pOutH = outH
        return (scaler, inTex, outTex)
    }

    private func ensureCascadeScaler(
        inW: Int,
        inH: Int,
        outW: Int,
        outH: Int
    ) -> (MTLFXSpatialScaler, MTLTexture)? {
        if let cascadeScaler, let cascadeOutTex,
           cInW == inW, cInH == inH, cOutW == outW, cOutH == outH {
            return (cascadeScaler, cascadeOutTex)
        }

        let desc = MTLFXSpatialScalerDescriptor()
        desc.colorTextureFormat = .bgra8Unorm
        desc.outputTextureFormat = .bgra8Unorm
        desc.inputWidth = inW
        desc.inputHeight = inH
        desc.outputWidth = outW
        desc.outputHeight = outH
        desc.colorProcessingMode = .perceptual

        guard let scaler = desc.makeSpatialScaler(device: device) else {
            return nil
        }

        let outDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: outW, height: outH, mipmapped: false)
        outDesc.usage = scaler.outputTextureUsage.union([.shaderRead, .renderTarget])
        outDesc.storageMode = .private

        guard let outTex = device.makeTexture(descriptor: outDesc) else {
            return nil
        }

        self.cascadeScaler = scaler
        self.cascadeOutTex = outTex
        self.cInW = inW
        self.cInH = inH
        self.cOutW = outW
        self.cOutH = outH
        return (scaler, outTex)
    }
}
