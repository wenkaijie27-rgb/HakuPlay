import AppKit
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import HakuCore
@preconcurrency import ScreenCaptureKit

public struct CapturableWindowInfo: Identifiable, Hashable, Sendable {
    public let windowID: CGWindowID
    public let title: String
    public let appName: String
    public let ownerPID: pid_t
    public let frame: CGRect

    public var id: CGWindowID { windowID }

    public var displayLabel: String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanTitle.isEmpty || cleanTitle == appName {
            return "\(appName) (\(Int(frame.width))×\(Int(frame.height)))"
        }
        return "\(cleanTitle) · \(appName) (\(Int(frame.width))×\(Int(frame.height)))"
    }
}

public enum WindowCaptureError: LocalizedError, Sendable {
    case permissionDenied
    case windowNotFound

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Screen Recording permission is required to capture game frames for HD Upscaling."
        case .windowNotFound:
            return "Target game window could not be found or was closed."
        }
    }
}

private final class CaptureStreamDelegate: NSObject, SCStreamDelegate, SCStreamOutput, @unchecked Sendable {
    var onPixelBuffer: (@Sendable (CVPixelBuffer) -> Void)?
    var onFPSUpdate: (@Sendable (Double) -> Void)?
    var onError: (@Sendable (Error) -> Void)?

    private let fpsLock = NSLock()
    private var fpsWindowStart: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
    private var fpsFrameCount: Int = 0

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid else { return }

        // Event-driven 0% idle GPU optimization: ignore SCStream idle/blank/suspended/stopped repeats
        if let attachmentsArray = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[AnyHashable: Any]],
           let first = attachmentsArray.first,
           let statusRaw = first[SCStreamFrameInfo.status.rawValue] as? Int,
           let frameStatus = SCFrameStatus(rawValue: statusRaw),
           frameStatus != .complete && frameStatus != .started {
            return
        }

        guard let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        onPixelBuffer?(imageBuffer)

        if let onFPSUpdate {
            let emittedFPS: Double? = fpsLock.withLock {
                fpsFrameCount += 1
                let now = CFAbsoluteTimeGetCurrent()
                let elapsed = now - fpsWindowStart
                guard elapsed >= 1.0 else { return nil }
                let fps = Double(fpsFrameCount) / elapsed
                fpsFrameCount = 0
                fpsWindowStart = now
                return fps
            }
            if let emittedFPS {
                onFPSUpdate(emittedFPS)
            }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onError?(error)
    }
}

@MainActor
public final class WindowCaptureSession {
    private var activeStream: SCStream?
    private var streamDelegate: CaptureStreamDelegate?
    private let sampleQueue = DispatchQueue(label: "io.github.hakuplay.upscaler.capture", qos: .userInteractive)

    public init() {}

    public static func hasScreenPermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    public static func requestScreenPermission() {
        _ = CGRequestScreenCaptureAccess()
    }

    public static func localizedErrorMessage(_ error: Error, language: AppLanguage) -> String {
        let ns = error as NSError
        let low = error.localizedDescription.lowercased()
        if (error as? WindowCaptureError) == .permissionDenied
            || ns.code == -3801
            || low.contains("declined")
            || low.contains("tcc")
            || low.contains("permission")
            || low.contains("denied") {
            return L10n.t(
                "需要授予「屏幕录制」权限才能实时超清放大游戏画面。",
                "Screen Recording permission is required to capture and upscale game frames.",
                language
            )
        }
        if (error as? WindowCaptureError) == .windowNotFound
            || [-3804, -3807, -3808, -3815, -3817, -3821].contains(ns.code)
            || low.contains("failed to find any displays or windows")
            || low.contains("no capture source")
            || low.contains("window")
            || low.contains("stopped") {
            return L10n.t(
                "目标游戏窗口已关闭，可点击下方「刷新并连接窗口」切换其他游戏，或直接关闭本视口。",
                "The target game window was closed. Click Refresh & Attach to pick another window, or close this viewport.",
                language
            )
        }
        return L10n.t(
            "画质增强视口连接已断开（\(error.localizedDescription)），请点击下方刷新重连。",
            "Upscale viewport disconnected (\(error.localizedDescription)). Click Refresh & Attach to reconnect.",
            language
        )
    }

    public static func listCapturableWindows(excludingWindowNumber: Int? = nil) async throws -> [CapturableWindowInfo] {
        guard CGPreflightScreenCaptureAccess() else {
            _ = CGRequestScreenCaptureAccess()
            throw WindowCaptureError.permissionDenied
        }

        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        var results: [CapturableWindowInfo] = []

        for win in content.windows {
            if let excludingWindowNumber, Int(win.windowID) == excludingWindowNumber {
                continue
            }
            guard win.isOnScreen else { continue }
            guard win.frame.width >= 160, win.frame.height >= 120 else { continue }

            let appName = win.owningApplication?.applicationName ?? "App"
            let title = win.title ?? ""
            if ["Window Server", "Dock", "Control Center", "SystemUIServer", "Notification Center"].contains(appName) {
                continue
            }
            if title == "HakuPlay" || title.contains("HakuPlay Local OCR") || title.contains("超清画质放大视口") || title.contains("Upscale Viewport") || title.contains("超分辨率") || title.contains("Upscaler") {
                continue
            }

            results.append(CapturableWindowInfo(
                windowID: win.windowID,
                title: title,
                appName: appName,
                ownerPID: win.owningApplication?.processID ?? 0,
                frame: win.frame
            ))
        }

        return results.sorted { lhs, rhs in
            let lIsGame = isProbableGameWindow(lhs)
            let rIsGame = isProbableGameWindow(rhs)
            if lIsGame != rIsGame {
                return lIsGame && !rIsGame
            }
            return lhs.frame.width * lhs.frame.height > rhs.frame.width * rhs.frame.height
        }
    }

    public static func currentWindowIDs() async -> Set<CGWindowID> {
        guard CGPreflightScreenCaptureAccess(),
              let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true) else {
            return []
        }
        return Set(content.windows.map(\.windowID))
    }

    public static func findNewlySpawnedGameWindow(
        excludingBefore beforeIDs: Set<CGWindowID>,
        excludingWindowNumber: Int? = nil,
        preferredTitle: String? = nil
    ) async -> CapturableWindowInfo? {
        guard let list = try? await listCapturableWindows(excludingWindowNumber: excludingWindowNumber) else {
            return nil
        }
        let fresh = list.filter { !beforeIDs.contains($0.windowID) && $0.frame.width >= 240 && $0.frame.height >= 180 }
        if let preferredTitle, !preferredTitle.isEmpty,
           let matchedTitle = fresh.first(where: { $0.title.localizedCaseInsensitiveContains(preferredTitle) || $0.appName.localizedCaseInsensitiveContains(preferredTitle) }) {
            return matchedTitle
        }
        if let probGame = fresh.first(where: { isProbableGameWindow($0) }) {
            return probGame
        }
        return fresh.first
    }

    private static func isProbableGameWindow(_ win: CapturableWindowInfo) -> Bool {
        let lowTitle = win.title.lowercased()
        let lowApp = win.appName.lowercased()
        let tokens = ["webruntime", "wine", "preloader", "easyrpg", "mkxp", "krkr", "kirikiri", "onsyuri", "onscripter", "ruffle", "renpy", "ren'py", "nwjs", ".exe"]
        return tokens.contains { lowTitle.contains($0) || lowApp.contains($0) }
    }

    public func startCapture(
        windowID: CGWindowID,
        onFrame: @escaping @Sendable (CVPixelBuffer) -> Void,
        onFPSUpdate: (@Sendable (Double) -> Void)? = nil,
        onError: @escaping @Sendable (Error) -> Void
    ) async throws -> CapturableWindowInfo {
        await stopCapture()

        guard CGPreflightScreenCaptureAccess() else {
            _ = CGRequestScreenCaptureAccess()
            throw WindowCaptureError.permissionDenied
        }

        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let target = content.windows.first(where: { $0.windowID == windowID }) else {
            throw WindowCaptureError.windowNotFound
        }

        let filter = SCContentFilter(desktopIndependentWindow: target)
        let cfg = SCStreamConfiguration()
        cfg.pixelFormat = kCVPixelFormatType_32BGRA
        cfg.scalesToFit = false
        cfg.showsCursor = false
        cfg.queueDepth = 3
        cfg.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        cfg.width = max(1, Int(target.frame.width))
        cfg.height = max(1, Int(target.frame.height))

        let delegate = CaptureStreamDelegate()
        delegate.onPixelBuffer = onFrame
        delegate.onFPSUpdate = onFPSUpdate
        delegate.onError = onError

        let stream = SCStream(filter: filter, configuration: cfg, delegate: delegate)
        try stream.addStreamOutput(delegate, type: .screen, sampleHandlerQueue: sampleQueue)
        try await stream.startCapture()

        self.activeStream = stream
        self.streamDelegate = delegate

        return CapturableWindowInfo(
            windowID: target.windowID,
            title: target.title ?? "",
            appName: target.owningApplication?.applicationName ?? "Game",
            ownerPID: target.owningApplication?.processID ?? 0,
            frame: target.frame
        )
    }

    public func stopCapture() async {
        guard let stream = activeStream else { return }
        activeStream = nil
        streamDelegate = nil
        try? await stream.stopCapture()
    }
}
