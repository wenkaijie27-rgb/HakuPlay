import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class StatusPopupPanel: ResizablePopupPanel {}

@MainActor
private final class StatusDropOverlayView: NSView {
    var onLeftClick: (() -> Void)?
    var onRightClick: (() -> Void)?
    var onDroppedURLs: (([URL]) -> Void)?
    var onDragStateChanged: ((Bool) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            onRightClick?()
        } else {
            onLeftClick?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let urls = extractURLs(from: sender)
        guard !urls.isEmpty else { return [] }
        onDragStateChanged?(true)
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        extractURLs(from: sender).isEmpty ? [] : .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onDragStateChanged?(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onDragStateChanged?(false)
        let urls = extractURLs(from: sender)
        guard !urls.isEmpty else { return false }
        onDroppedURLs?(urls)
        return true
    }

    private func extractURLs(from info: NSDraggingInfo) -> [URL] {
        (info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]) ?? []
    }
}

@MainActor
final class StatusBarController: NSObject {
    private let appState: AppState
    private let statusItem: NSStatusItem
    private var popupPanel: StatusPopupPanel?
    private var hostingView: NSHostingView<StatusPopoverView>?
    private var dropOverlay: StatusDropOverlayView?
    private var isPopupVisible = false
    private var lastHiddenAt: CFAbsoluteTime = 0
    private var isDraggingOverStatusItem = false

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var localKeyMonitor: Any?

    init(appState: AppState) {
        self.appState = appState
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureStatusButton()
        configurePopupPanel()
        updateBadge()
    }

    private func t(_ zh: String, _ en: String) -> String {
        L10n.t(zh, en, appState.settings.appLanguage)
    }

    func updateBadge() {
        guard let button = statusItem.button else { return }
        let runningCount = appState.activeSessions.filter(\.isRunning).count

        let symbolName: String
        let title: String
        let tooltip: String

        if isDraggingOverStatusItem {
            symbolName = "arrow.down.doc.fill"
            title = t(" 拖入", " Drop")
            tooltip = t("松开即可导入游戏目录、.exe、压缩包或 .swf", "Release to import game folder, .exe, archive, or .swf")
        } else if runningCount > 0 {
            symbolName = "play.circle.fill"
            title = " \(runningCount)"
            tooltip = t("HakuPlay — \(runningCount) 个游戏正在运行", "HakuPlay — \(runningCount) active game session(s)")
        } else {
            symbolName = "gamecontroller.fill"
            title = ""
            tooltip = t("HakuPlay — 后台常驻游戏启动器与 Local OCR (⇧⌘T)", "HakuPlay — Resident Game Launcher & Local OCR (⇧⌘T)")
        }

        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "HakuPlay")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        button.title = title
        button.toolTip = tooltip
    }

    private func configureStatusButton() {
        guard let button = statusItem.button else { return }

        let overlay = StatusDropOverlayView(frame: button.bounds)
        overlay.autoresizingMask = [.width, .height]
        overlay.onLeftClick = { [weak self] in
            self?.togglePopup()
        }
        overlay.onRightClick = { [weak self] in
            self?.showContextMenu()
        }
        overlay.onDragStateChanged = { [weak self] active in
            self?.isDraggingOverStatusItem = active
            self?.updateBadge()
        }
        overlay.onDroppedURLs = { [weak self] urls in
            guard let self else { return }
            self.hidePopupImmediately()
            Task { @MainActor in
                for url in urls {
                    await self.appState.importURL(url)
                }
                self.appState.showMainWindow()
            }
        }
        button.addSubview(overlay)
        self.dropOverlay = overlay
    }

    private func configurePopupPanel() {
        let initialSize = appState.settings.effectivePopoverSize()
        let panel = StatusPopupPanel(
            contentRect: NSRect(x: 0, y: 0, width: initialSize.width, height: initialSize.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.configureResizableDefaults(
            min: NSSize(width: 290, height: 320),
            max: NSSize(width: 640, height: 720)
        )
        panel.onUserResized = { [weak self] newSize in
            guard let self else { return }
            self.appState.settings.popoverCustomWidth = Double(newSize.width.rounded())
            self.appState.settings.popoverCustomHeight = Double(newSize.height.rounded())
            self.appState.syncPopoverStudioFromSettings(force: true)
        }
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false

        let hosting = NSHostingView(rootView: makePopoverView())
        hosting.frame = panel.contentView?.bounds ?? .zero
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        self.hostingView = hosting
        self.popupPanel = panel
    }

    private func makePopoverView() -> StatusPopoverView {
        StatusPopoverView(
            appState: appState,
            isEditMode: false,
            studioState: nil,
            closePopover: { [weak self] in self?.hidePopup() },
            closePopoverImmediately: { [weak self] in self?.hidePopupImmediately() }
        )
    }

    func applyLayoutFromSettings() {
        if let hostingView {
            hostingView.rootView = makePopoverView()
        }
        guard isPopupVisible,
              let panel = popupPanel,
              !panel.isActivelyResizing,
              let button = statusItem.button,
              let buttonWindow = button.window else { return }

        let targetSize = appState.settings.effectivePopoverSize()
        let buttonRectInScreen = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var originX = buttonRectInScreen.midX - (targetSize.width / 2)
        originX = max(screenFrame.minX + 8, min(originX, screenFrame.maxX - targetSize.width - 8))
        let clampedHeight = min(targetSize.height, max(320, buttonRectInScreen.minY - screenFrame.minY - 12))
        let finalY = max(screenFrame.minY + 6, buttonRectInScreen.minY - clampedHeight - 6)
        let nextFrame = NSRect(x: originX, y: finalY, width: targetSize.width, height: clampedHeight)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            panel.animator().setFrame(nextFrame, display: true)
        }
    }

    private func togglePopup() {
        if isPopupVisible {
            hidePopup()
            return
        }
        if CFAbsoluteTimeGetCurrent() - lastHiddenAt < 0.25 {
            return
        }
        showPopup()
    }

    func showPopup() {
        guard let panel = popupPanel, let button = statusItem.button, let buttonWindow = button.window else { return }

        if let hostingView {
            hostingView.rootView = makePopoverView()
        }

        let targetSize = appState.settings.effectivePopoverSize()
        let buttonRectInScreen = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var originX = buttonRectInScreen.midX - (targetSize.width / 2)
        originX = max(screenFrame.minX + 8, min(originX, screenFrame.maxX - targetSize.width - 8))
        let clampedHeight = min(targetSize.height, max(320, buttonRectInScreen.minY - screenFrame.minY - 12))
        let finalY = max(screenFrame.minY + 6, buttonRectInScreen.minY - clampedHeight - 6)
        let startFrame = NSRect(x: originX, y: finalY + 6, width: targetSize.width, height: clampedHeight)
        let finalFrame = NSRect(x: originX, y: finalY, width: targetSize.width, height: clampedHeight)

        panel.setFrame(startFrame, display: true)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        isPopupVisible = true
        installDismissMonitors()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            panel.animator().setFrame(finalFrame, display: true)
            panel.animator().alphaValue = 1
        }
    }

    func hidePopupImmediately() {
        guard let panel = popupPanel else { return }
        isPopupVisible = false
        lastHiddenAt = CFAbsoluteTimeGetCurrent()
        removeDismissMonitors()
        panel.alphaValue = 0
        panel.orderOut(nil)
    }

    func hidePopup() {
        guard isPopupVisible, let panel = popupPanel else { return }
        isPopupVisible = false
        lastHiddenAt = CFAbsoluteTimeGetCurrent()
        removeDismissMonitors()

        var endFrame = panel.frame
        endFrame.origin.y += 6

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(endFrame, display: true)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                if self?.isPopupVisible == false {
                    self?.popupPanel?.orderOut(nil)
                    self?.popupPanel?.alphaValue = 1
                }
            }
        })
    }

    private func showContextMenu() {
        hidePopupImmediately()
        guard let button = statusItem.button else { return }

        let menu = NSMenu()
        let openItem = NSMenuItem(title: t("打开 HakuPlay 主窗口", "Open HakuPlay"), action: #selector(menuOpenLibrary), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let ocrItem = NSMenuItem(title: t("切换 Local OCR 浮窗 (⇧⌘T)", "Toggle Local OCR (⇧⌘T)"), action: #selector(menuToggleOCR), keyEquivalent: "")
        ocrItem.target = self
        menu.addItem(ocrItem)

        let discoverItem = NSMenuItem(title: t("发现免费游戏 / URL 导入", "Discover Games / URL Import"), action: #selector(menuOpenDiscover), keyEquivalent: "")
        discoverItem.target = self
        menu.addItem(discoverItem)

        let runtimesItem = NSMenuItem(title: t("运行时管理 (Runtime Manager)", "Runtime Manager"), action: #selector(menuOpenRuntimes), keyEquivalent: "")
        runtimesItem.target = self
        menu.addItem(runtimesItem)

        menu.addItem(.separator())

        let customizeItem = NSMenuItem(title: t("自定义菜单栏弹窗...", "Customize Popover..."), action: #selector(menuOpenPopoverStudio), keyEquivalent: "")
        customizeItem.target = self
        menu.addItem(customizeItem)

        let settingsItem = NSMenuItem(title: t("HakuPlay 设置...", "Settings..."), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let onboardingItem = NSMenuItem(title: t("首次启动引导向导...", "Welcome Guide..."), action: #selector(menuOpenOnboarding), keyEquivalent: "")
        onboardingItem.target = self
        menu.addItem(onboardingItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: t("退出 HakuPlay", "Quit HakuPlay"), action: #selector(menuQuitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: button)
    }

    @objc private func menuOpenLibrary() {
        appState.showMainWindow(section: .allGames)
    }

    @objc private func menuToggleOCR() {
        appState.toggleOCROverlay()
    }

    @objc private func menuOpenDiscover() {
        appState.showMainWindow(section: .discover)
    }

    @objc private func menuOpenRuntimes() {
        appState.showMainWindow(section: .runtimes)
    }

    @objc private func menuOpenPopoverStudio() {
        appState.selectedSettingsTab = .popoverStudio
        appState.showMainWindow(section: .settings)
    }

    @objc private func menuOpenSettings() {
        appState.selectedSettingsTab = .general
        appState.showMainWindow(section: .settings)
    }

    @objc private func menuOpenOnboarding() {
        appState.showingOnboarding = true
        appState.showMainWindow()
    }

    @objc private func menuQuitApp() {
        NSApp.terminate(nil)
    }

    private func installDismissMonitors() {
        removeDismissMonitors()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isPopupVisible else { return }
                let mouseLoc = NSEvent.mouseLocation
                if let btnFrame = self.statusItem.button?.window?.frame.insetBy(dx: -2, dy: -2),
                   btnFrame.contains(mouseLoc) {
                    return
                }
                if let panel = self.popupPanel, panel.frame.contains(mouseLoc) {
                    return
                }
                self.hidePopup()
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.isPopupVisible, let panel = self.popupPanel else { return event }
            if event.window === panel || event.window === self.statusItem.button?.window {
                return event
            }
            self.hidePopup()
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self, self.isPopupVisible else { return event }
            if event.keyCode == 53 { // Esc
                self.hidePopup()
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let m = globalMouseMonitor {
            NSEvent.removeMonitor(m)
            globalMouseMonitor = nil
        }
        if let m = localMouseMonitor {
            NSEvent.removeMonitor(m)
            localMouseMonitor = nil
        }
        if let m = localKeyMonitor {
            NSEvent.removeMonitor(m)
            localKeyMonitor = nil
        }
    }
}
