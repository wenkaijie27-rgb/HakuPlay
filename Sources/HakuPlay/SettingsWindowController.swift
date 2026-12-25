import AppKit
import HakuCore
import SwiftUI

/// Dedicated native macOS 27.3 Settings window hosting `NavigationSplitView` + grouped `Form` panes.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let appState: AppState
    private var hasPositionedOnce = false

    init(appState: AppState) {
        self.appState = appState
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 660),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = Self.resolvedTitle(for: appState)
        window.toolbarStyle = .unified
        window.titlebarAppearsTransparent = false
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 780, height: 540)
        window.setFrameAutosaveName("PlayfolioSettingsWindow")
        window.contentViewController = NSHostingController(
            rootView: SettingsView()
                .environment(appState)
        )
        super.init(window: window)
        window.delegate = self
        syncAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(tab: SettingsTab? = nil, scrollTo anchor: String? = nil) {
        guard let window else { return }
        if let tab {
            appState.selectedSettingsTab = tab
            if tab == .menuBarPopover {
                appState.syncPopoverStudioFromSettings(force: true)
            }
        }
        if let anchor {
            appState.pendingSettingsScrollTarget = anchor
        }
        syncLanguage()
        syncAppearance()
        appState.refreshCheckpoints()
        appState.permissionsManager.refresh()

        if !hasPositionedOnce && !window.isVisible {
            positionOnActiveScreen(window)
            hasPositionedOnce = true
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        appState.isSettingsWindowVisible = true
    }

    func syncAppearance() {
        window?.appearance = appState.settings.appAppearanceMode.nsAppearance
    }

    func syncLanguage() {
        window?.title = Self.resolvedTitle(for: appState)
    }

    private static func resolvedTitle(for appState: AppState) -> String {
        let lang = appState.settings.appLanguage
        let searching = !appState.settingsSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return searching
            ? L10n.t("搜索结果", "Search Results", lang)
            : appState.selectedSettingsTab.localizedTitle(lang)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        appState.isSettingsWindowVisible = true
    }

    func windowWillClose(_ notification: Notification) {
        appState.isSettingsWindowVisible = false
    }

    private func positionOnActiveScreen(_ window: NSWindow) {
        let targetScreen = NSApp.keyWindow?.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = targetScreen?.visibleFrame else {
            window.center()
            return
        }
        var frame = window.frame
        frame.origin.x = visible.midX - frame.width / 2
        frame.origin.y = visible.midY - frame.height / 2
        frame.origin.x = max(visible.minX + 16, min(frame.origin.x, visible.maxX - frame.width - 16))
        frame.origin.y = max(visible.minY + 16, min(frame.origin.y, visible.maxY - frame.height - 16))
        window.setFrame(frame, display: true)
    }
}
