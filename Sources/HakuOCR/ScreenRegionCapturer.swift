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
                "需要「屏幕录制」权限才能无感读取游戏窗口。请前往 设置 → 更新与权限 开启。",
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

    public init(
        id: CGWindowID,
        ownerPID: pid_t,
        ownerName: String,
        title: String,
        frame: CGRect,
        isGameSession: Bool
    ) {
        self.id = id
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.title = title
        self.frame = frame
        self.isGameSession = isGameSession
    }

    public var displayLabel: String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty {
            return isGameSession ? "🎮 \(cleanTitle)" : "\(ownerName) — \(cleanTitle)"
        }
        return isGameSession ? "🎮 \(ownerName)" : ownerName
    }
}

public enum CaptureRegionPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case dialogueBottom
    case lowerHalf
    case fullWindow
    case upperHalf

    public var id: String { rawValue }

    /// Normalized rectangle in top-left image coordinate space (0...1).
    public var normalizedRect: CGRect {
        switch self {
        case .dialogueBottom:
            return CGRect(x: 0.03, y: 0.62, width: 0.94, height: 0.36)
        case .lowerHalf:
            return CGRect(x: 0.02, y: 0.48, width: 0.96, height: 0.50)
        case .fullWindow:
            return CGRect(x: 0.01, y: 0.06, width: 0.98, height: 0.93)
        case .upperHalf:
            return CGRect(x: 0.02, y: 0.06, width: 0.96, height: 0.48)
        }
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .dialogueBottom: return L10n.t("对白区 (底栏)", "Dialogue (Bottom)", lang)
        case .lowerHalf: return L10n.t("下半屏", "Lower Half", lang)
        case .fullWindow: return L10n.t("全画面", "Full Window", lang)
        case .upperHalf: return L10n.t("上半屏", "Upper Half", lang)
        }
    }

    public func shortLabel(_ lang: AppLanguage) -> String {
        switch self {
        case .dialogueBottom: return L10n.t("对白区", "Dialogue", lang)
        case .lowerHalf: return L10n.t("下半屏", "Lower", lang)
        case .fullWindow: return L10n.t("全画面", "Full", lang)
        case .upperHalf: return L10n.t("上半屏", "Upper", lang)
        }
    }

    /// Converts a normalized top-left rectangle into clamped pixel coordinates for CGImage cropping.
    public static func cropPixelRect(imageWidth: Int, imageHeight: Int, normalizedRect: CGRect) -> CGRect {
        guard imageWidth > 0, imageHeight > 0 else { return .zero }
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
            // Exclude Playfolio's own main/settings windows unless it is an embedded game window.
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
                isGameSession: isGame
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

    /// Captures the bound window independently via ScreenCaptureKit and applies normalized proportional cropping.
    public func captureWindow(
        windowID: CGWindowID,
        region: CaptureRegionPreset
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
        let cropRect = CaptureRegionPreset.cropPixelRect(
            imageWidth: fullImage.width,
            imageHeight: fullImage.height,
            normalizedRect: region.normalizedRect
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
