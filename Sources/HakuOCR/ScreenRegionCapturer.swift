import AppKit
import CoreGraphics
import Foundation
import HakuCore
@preconcurrency import ScreenCaptureKit

public enum ScreenCaptureError: LocalizedError, Sendable {
    case permissionDenied
    case noDisplayFound
    case windowNotFound
    case emptyCaptureRect

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Screen Recording permission is required. Enable \(PlayfolioBrand.name) in System Settings → Privacy & Security → Screen & System Audio Recording."
        case .noDisplayFound:
            return "Could not locate an active display matching the capture region."
        case .windowNotFound:
            return "The bound game window is no longer visible. Refresh the window list to rebind."
        case .emptyCaptureRect:
            return "Capture region is too small."
        }
    }

    public func localizedDescription(_ lang: AppLanguage) -> String {
        switch self {
        case .permissionDenied:
            return L10n.t(
                "需要「屏幕录制」权限才能读取游戏窗口。请前往 设置 → 更新与权限 开启。",
                "Screen Recording permission is required to capture the bound window. Enable it in Settings → Updates & Access.",
                lang
            )
        case .noDisplayFound:
            return L10n.t("未找到匹配当前区域的活跃显示器。", "Could not locate an active display matching the capture region.", lang)
        case .windowNotFound:
            return L10n.t("绑定的游戏窗口已关闭或隐藏，请刷新窗口列表重新选择。", "Bound game window is no longer visible. Refresh the window list.", lang)
        case .emptyCaptureRect:
            return L10n.t("识别区域过小。", "Capture region is too small.", lang)
        }
    }
}

public struct CaptureTargetWindow: Identifiable, Hashable, Sendable {
    public let id: CGWindowID
    public let ownerPID: pid_t
    public let ownerName: String
    public let title: String
    public let frame: CGRect
    public let isGameSession: Bool
    public let isPlayfolioWebWindow: Bool

    public init(
        id: CGWindowID,
        ownerPID: pid_t,
        ownerName: String,
        title: String,
        frame: CGRect,
        isGameSession: Bool,
        isPlayfolioWebWindow: Bool = false
    ) {
        self.id = id
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.title = title
        self.frame = frame
        self.isGameSession = isGameSession
        self.isPlayfolioWebWindow = isPlayfolioWebWindow
    }

    public var shortLabel: String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty {
            return isGameSession ? cleanTitle : "\(ownerName) — \(cleanTitle)"
        }
        return ownerName
    }

    public var displayLabel: String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty {
            return isGameSession ? "🎮 \(cleanTitle)" : "\(ownerName) — \(cleanTitle)"
        }
        return isGameSession ? "🎮 \(ownerName)" : ownerName
    }
}

/// Transparent capture scope for a bound window: either the entire window, or a user-drawn normalized rectangle (0...1, top-left origin).
public enum WindowCaptureRegion: Equatable, Hashable, Sendable {
    case fullWindow
    case custom(CGRect)

    public var normalizedRect: CGRect {
        switch self {
        case .fullWindow:
            return CGRect(x: 0.0, y: 0.0, width: 1.0, height: 1.0)
        case .custom(let rect):
            return rect
        }
    }

    /// Converts a capture region into clamped pixel coordinates for CGImage cropping.
    public static func cropPixelRect(imageWidth: Int, imageHeight: Int, region: WindowCaptureRegion) -> CGRect {
        guard imageWidth > 0, imageHeight > 0 else { return .zero }
        switch region {
        case .fullWindow:
            return CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight)
        case .custom(let normalizedRect):
            let clampedX = max(0.0, min(1.0, normalizedRect.origin.x))
            let clampedY = max(0.0, min(1.0, normalizedRect.origin.y))
            let maxW = max(0.0, 1.0 - clampedX)
            let maxH = max(0.0, 1.0 - clampedY)
            let clampedW = max(0.0, min(maxW, normalizedRect.size.width))
            let clampedH = max(0.0, min(maxH, normalizedRect.size.height))

            let x = floor(clampedX * Double(imageWidth))
            let y = floor(clampedY * Double(imageHeight))
            let w = max(1.0, min(Double(imageWidth) - x, round(clampedW * Double(imageWidth))))
            let h = max(1.0, min(Double(imageHeight) - y, round(clampedH * Double(imageHeight))))
            return CGRect(x: x, y: y, width: w, height: h)
        }
    }

    /// Converts an AppKit bottom-left drag rectangle inside the game window into top-left normalized (0...1) coordinates.
    public static func normalizedRect(fromAppKitDragRect dragRect: CGRect, insideWindowSize windowSize: CGSize) -> CGRect? {
        guard windowSize.width >= 1, windowSize.height >= 1 else { return nil }
        let std = dragRect.standardized
        let clipped = std.intersection(CGRect(origin: .zero, size: windowSize))
        guard !clipped.isNull, clipped.width >= 24, clipped.height >= 16 else { return nil }

        let nx = max(0.0, min(1.0, clipped.minX / windowSize.width))
        let ny = max(0.0, min(1.0, (windowSize.height - clipped.maxY) / windowSize.height))
        let nw = max(0.0, min(1.0 - nx, clipped.width / windowSize.width))
        let nh = max(0.0, min(1.0 - ny, clipped.height / windowSize.height))
        return CGRect(x: nx, y: ny, width: nw, height: nh)
    }

    /// Converts a top-left normalized (0...1) rectangle into AppKit bottom-left coordinates inside a window of `windowSize`.
    public static func appKitRect(fromNormalized rect: CGRect, insideWindowSize windowSize: CGSize) -> CGRect {
        let x = rect.minX * windowSize.width
        let w = rect.width * windowSize.width
        let h = rect.height * windowSize.height
        let y = (1.0 - rect.maxY) * windowSize.height
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// Excludes Playfolio's own WebRuntime titlebar and HUD toolbar from default full-window OCR captures.
    public static func excludingTopChrome(topChromePoints: CGFloat, windowHeightPoints: CGFloat) -> WindowCaptureRegion {
        guard windowHeightPoints > 1, topChromePoints > 0 else { return .fullWindow }
        let topNorm = min(0.35, max(0.0, topChromePoints / windowHeightPoints))
        guard topNorm > 0.001 else { return .fullWindow }
        return .custom(CGRect(x: 0.0, y: topNorm, width: 1.0, height: 1.0 - topNorm))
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

    /// Brings the bound target window/application to the front immediately.
    public static func focusWindow(ownerPID: pid_t, windowID: CGWindowID) {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        Task { @MainActor in
            if ownerPID == ownPID {
                if let target = NSApp.windows.first(where: { $0.windowNumber == Int(windowID) }) {
                    if target.isMiniaturized { target.deminiaturize(nil) }
                    target.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                }
            } else {
                NSRunningApplication(processIdentifier: ownerPID)?.activate(options: [.activateAllWindows])
            }
        }
    }

    /// Lists visible capturable windows, prioritizing Playfolio's active game windows.
    public func listCapturableWindows(
        runningGamePIDs: Set<pid_t>,
        runningWebWindowNumbers: Set<Int>,
        excludingWindowNumber: Int?
    ) async throws -> [CaptureTargetWindow] {
        guard CGPreflightScreenCaptureAccess() else {
            throw ScreenCaptureError.permissionDenied
        }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)

        var targets: [CaptureTargetWindow] = []
        targets.reserveCapacity(content.windows.count)

        for win in content.windows {
            guard win.isOnScreen,
                  win.windowLayer == 0,
                  win.frame.width >= 160,
                  win.frame.height >= 120 else {
                continue
            }
            if let excludingWindowNumber, Int(win.windowID) == excludingWindowNumber {
                continue
            }
            let pid = win.owningApplication?.processID ?? 0
            let isWebGame = runningWebWindowNumbers.contains(Int(win.windowID))
            if pid == ownPID && !isWebGame {
                continue
            }
            let appName = win.owningApplication?.applicationName ?? "Window"
            let isGame = isWebGame || runningGamePIDs.contains(pid)
            targets.append(CaptureTargetWindow(
                id: win.windowID,
                ownerPID: pid,
                ownerName: appName,
                title: win.title ?? "",
                frame: win.frame,
                isGameSession: isGame,
                isPlayfolioWebWindow: isWebGame
            ))
        }

        targets.sort { lhs, rhs in
            if lhs.isGameSession != rhs.isGameSession {
                return lhs.isGameSession && !rhs.isGameSession
            }
            return lhs.displayLabel.localizedStandardCompare(rhs.displayLabel) == .orderedAscending
        }
        return targets
    }

    /// Captures the bound window independently via ScreenCaptureKit and applies optional user-selected proportional cropping.
    public func captureWindow(
        windowID: CGWindowID,
        region: WindowCaptureRegion
    ) async throws -> CGImage {
        guard CGPreflightScreenCaptureAccess() else {
            throw ScreenCaptureError.permissionDenied
        }

        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let scWindow = content.windows.first(where: { $0.windowID == windowID }) else {
            throw ScreenCaptureError.windowNotFound
        }

        let filter = SCContentFilter(desktopIndependentWindow: scWindow)
        let config = SCStreamConfiguration()
        let scale = await MainActor.run {
            let center = CGPoint(x: scWindow.frame.midX, y: scWindow.frame.midY)
            let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
            let appKitCenter = CGPoint(x: center.x, y: primaryHeight - center.y)
            return NSScreen.screens.first(where: { $0.frame.contains(appKitCenter) })?.backingScaleFactor ?? 2.0
        }
        let targetW = max(1, Int(scWindow.frame.width * scale))
        let targetH = max(1, Int(scWindow.frame.height * scale))
        config.width = min(targetW, 3840)
        config.height = min(targetH, 2400)
        config.showsCursor = false
        config.scalesToFit = true

        let fullImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        if case .fullWindow = region {
            return fullImage
        }
        let cropRect = WindowCaptureRegion.cropPixelRect(
            imageWidth: fullImage.width,
            imageHeight: fullImage.height,
            region: region
        )
        guard cropRect.width >= 8, cropRect.height >= 8 else {
            throw ScreenCaptureError.emptyCaptureRect
        }
        return fullImage.cropping(to: cropRect) ?? fullImage
    }

    /// Lightweight Quartz lookup (~0.1ms) returning a window's current frame in AppKit screen coordinates.
    public nonisolated static func currentAppKitWindowFrame(windowID: CGWindowID) -> CGRect? {
        guard let infoList = CGWindowListCopyWindowInfo([.optionIncludingWindow], windowID) as? [[String: Any]],
              let entry = infoList.first,
              let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
              let quartzRect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else {
            return nil
        }
        let primaryScreenHeight: CGFloat
        if Thread.isMainThread {
            primaryScreenHeight = MainActor.assumeIsolated { NSScreen.screens.first?.frame.height ?? 0 }
        } else {
            primaryScreenHeight = DispatchQueue.main.sync {
                NSScreen.screens.first?.frame.height ?? 0
            }
        }
        return CGRect(
            x: quartzRect.minX,
            y: primaryScreenHeight - quartzRect.maxY,
            width: quartzRect.width,
            height: quartzRect.height
        )
    }

    /// Captures an AppKit screen-coordinate rectangle (bottom-left origin) using ScreenCaptureKit.
    public func capture(appKitScreenRect rect: CGRect, excludingWindowNumber: Int? = nil) async throws -> CGImage {
        guard rect.width >= 8, rect.height >= 8 else {
            throw ScreenCaptureError.emptyCaptureRect
        }
        guard CGPreflightScreenCaptureAccess() else {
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
