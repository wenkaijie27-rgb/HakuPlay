import HakuCore
import AppKit
import CoreGraphics
import Foundation
@preconcurrency import ScreenCaptureKit

public enum ScreenCaptureError: LocalizedError, Sendable {
    case permissionDenied
    case noDisplayFound
    case emptyCaptureRect

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Screen Recording permission is required. Enable \(PlayfolioBrand.name) in System Settings → Privacy & Security → Screen & System Audio Recording."
        case .noDisplayFound:
            return "Could not locate an active display matching the capture region."
        case .emptyCaptureRect:
            return "Capture region is too small."
        }
    }
}

public struct ScreenRegionCapturer: Sendable {
    public init() {}

    public func hasPermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    @discardableResult
    public func requestPermission() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    public func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Captures an AppKit screen-coordinate rectangle (bottom-left origin) using ScreenCaptureKit.
    public func capture(appKitScreenRect rect: CGRect, excludingWindowNumber: Int? = nil) async throws -> CGImage {
        guard rect.width >= 8, rect.height >= 8 else {
            throw ScreenCaptureError.emptyCaptureRect
        }
        guard CGPreflightScreenCaptureAccess() else {
            _ = CGRequestScreenCaptureAccess()
            throw ScreenCaptureError.permissionDenied
        }

        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)

        let primaryScreenHeight = await MainActor.run {
            NSScreen.screens.first?.frame.height ?? 0
        }
        let quartzRect = CGRect(
            x: rect.minX,
            y: primaryScreenHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )

        let center = CGPoint(x: quartzRect.midX, y: quartzRect.midY)
        guard let display = content.displays.first(where: { $0.frame.contains(center) }) ?? content.displays.first else {
            throw ScreenCaptureError.noDisplayFound
        }

        let excludedWindows: [SCWindow] = {
            guard let excludingWindowNumber else { return [] }
            return content.windows.filter { Int($0.windowID) == excludingWindowNumber }
        }()

        let filter = SCContentFilter(display: display, excludingWindows: excludedWindows)
        let config = SCStreamConfiguration()

        let relativeSourceRect = CGRect(
            x: max(0, quartzRect.minX - display.frame.minX),
            y: max(0, quartzRect.minY - display.frame.minY),
            width: min(quartzRect.width, display.frame.width),
            height: min(quartzRect.height, display.frame.height)
        )
        config.sourceRect = relativeSourceRect

        let scale = await MainActor.run {
            NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: rect.midX, y: rect.midY)) })?.backingScaleFactor ?? 2.0
        }
        config.width = max(1, Int(relativeSourceRect.width * scale))
        config.height = max(1, Int(relativeSourceRect.height * scale))
        config.showsCursor = false

        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}
