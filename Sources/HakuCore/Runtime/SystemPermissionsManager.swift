import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class SystemPermissionsManager {
    public private(set) var hasScreenRecording: Bool = false
    public private(set) var hasAccessibility: Bool = false
    public private(set) var lastCheckedAt: Date = Date()

    public init() {
        refresh()
    }

    public func refresh() {
        hasScreenRecording = CGPreflightScreenCaptureAccess()
        hasAccessibility = AXIsProcessTrusted()
        lastCheckedAt = Date()
    }

    public func requestScreenRecording() {
        _ = CGRequestScreenCaptureAccess()
        refresh()
        if !hasScreenRecording {
            openScreenRecordingSettings()
        }
    }

    public func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    public func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
