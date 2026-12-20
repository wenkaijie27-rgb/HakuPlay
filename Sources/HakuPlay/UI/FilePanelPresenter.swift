import AppKit

/// Presents `NSOpenPanel` and `NSSavePanel` as single-instance sheet-modals when a suitable
/// host window is visible, preventing lingering panels or Accessibility overlap across
/// sequential open/save operations.
@MainActor
enum FilePanelPresenter {
    private static weak var activePanel: NSSavePanel?

    static func presentOpen(
        _ panel: NSOpenPanel,
        preferredWindow: NSWindow? = nil,
        completion: @escaping @MainActor (NSApplication.ModalResponse, [URL]) -> Void
    ) {
        dismissActivePanelIfNeeded()
        let hostWindow = resolveHostWindow(preferred: preferredWindow)
        activePanel = panel
        NSApp.activate(ignoringOtherApps: true)

        let finish: @MainActor (NSApplication.ModalResponse) -> Void = { response in
            let urls = response == .OK ? panel.urls : []
            panel.orderOut(nil)
            if activePanel === panel {
                activePanel = nil
            }
            completion(response, urls)
        }

        if let hostWindow {
            panel.beginSheetModal(for: hostWindow) { response in
                Task { @MainActor in
                    finish(response)
                }
            }
        } else {
            panel.begin { response in
                Task { @MainActor in
                    finish(response)
                }
            }
        }
    }

    static func presentSave(
        _ panel: NSSavePanel,
        preferredWindow: NSWindow? = nil,
        completion: @escaping @MainActor (NSApplication.ModalResponse, URL?) -> Void
    ) {
        dismissActivePanelIfNeeded()
        let hostWindow = resolveHostWindow(preferred: preferredWindow)
        activePanel = panel
        NSApp.activate(ignoringOtherApps: true)

        let finish: @MainActor (NSApplication.ModalResponse) -> Void = { response in
            let url = response == .OK ? panel.url : nil
            panel.orderOut(nil)
            if activePanel === panel {
                activePanel = nil
            }
            completion(response, url)
        }

        if let hostWindow {
            panel.beginSheetModal(for: hostWindow) { response in
                Task { @MainActor in
                    finish(response)
                }
            }
        } else {
            panel.begin { response in
                Task { @MainActor in
                    finish(response)
                }
            }
        }
    }

    private static func dismissActivePanelIfNeeded() {
        guard let existing = activePanel else { return }
        activePanel = nil
        existing.cancel(nil)
        existing.orderOut(nil)
    }

    private static func resolveHostWindow(preferred: NSWindow?) -> NSWindow? {
        if let preferred, isEligibleHost(preferred) {
            return topmostSheet(of: preferred)
        }
        if let key = NSApp.keyWindow, isEligibleHost(key) {
            return topmostSheet(of: key)
        }
        if let main = NSApp.mainWindow, isEligibleHost(main) {
            return topmostSheet(of: main)
        }
        if let fallback = NSApp.windows.first(where: { isEligibleHost($0) }) {
            return topmostSheet(of: fallback)
        }
        return nil
    }

    private static func isEligibleHost(_ window: NSWindow) -> Bool {
        guard window.isVisible, !(window is NSSavePanel) else { return false }
        return window.sheetParent != nil || (!(window is NSPanel) && window.level == .normal)
    }

    private static func topmostSheet(of window: NSWindow) -> NSWindow {
        var current = window
        while let sheet = current.attachedSheet, sheet.isVisible, !(sheet is NSSavePanel) {
            current = sheet
        }
        return current
    }
}
