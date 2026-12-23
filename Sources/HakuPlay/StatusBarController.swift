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
private final class PinnedStatusClickOverlay: NSView {
    var pinID: HakuMenuBarPinID
    var onLeftClick: ((HakuMenuBarPinID) -> Void)?
    var onRightClick: ((HakuMenuBarPinID, NSView) -> Void)?

    init(frame: NSRect, pinID: HakuMenuBarPinID) {
        self.pinID = pinID
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            onRightClick?(pinID, self)
        } else {
            onLeftClick?(pinID)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?(pinID, self)
    }
}

@MainActor
final class StatusBarController: NSObject {
    private let appState: AppState
    private let statusItem: NSStatusItem
    private var pinnedStatusItems: [HakuMenuBarPinID: NSStatusItem] = [:]
    private var visiblePinOrder: [HakuMenuBarPinID] = []
    private var contextMenuTargetPin: HakuMenuBarPinID?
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
        syncPinnedMenuBarItems()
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
            tooltip = t("\(PlayfolioBrand.name) — \(runningCount) 个游戏正在运行", "\(PlayfolioBrand.name) — \(runningCount) active game session(s)")
        } else {
            symbolName = "gamecontroller.fill"
            title = ""
            tooltip = t("\(PlayfolioBrand.name) — 后台常驻游戏启动器与 Local OCR (⇧⌘T)", "\(PlayfolioBrand.name) — Resident Game Launcher & Local OCR (⇧⌘T)")
        }

        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: PlayfolioBrand.name)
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
        syncAppearance()
    }

    func syncAppearance() {
        popupPanel?.appearance = appState.settings.appAppearanceMode.nsAppearance
        appState.parallaxStore.hoverStyle = appState.settings.buttonHoverStyle
    }

    func syncPinnedMenuBarItems() {
        let hasRunningGames = appState.activeSessions.contains(where: \.isRunning)
        let desiredPins = appState.settings.pinnedMenuBarItems.filter { pin in
            !pin.isTelemetryMetric || !appState.settings.showTelemetryInMenuBarOnlyWhenGaming || hasRunningGames
        }

        if desiredPins != visiblePinOrder {
            // Rebuild NSStatusItems in reversed insertion order if order or membership changed so menu bar ordering stays predictable
            for (_, item) in pinnedStatusItems {
                NSStatusBar.system.removeStatusItem(item)
            }
            pinnedStatusItems.removeAll()
            visiblePinOrder = desiredPins

            for pin in desiredPins.reversed() {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                item.autosaveName = "HakuPlay.Pin.\(pin.rawValue)"
                if let button = item.button {
                    let overlay = PinnedStatusClickOverlay(frame: button.bounds, pinID: pin)
                    overlay.autoresizingMask = [.width, .height]
                    overlay.onLeftClick = { [weak self] clickedPin in
                        self?.handlePinnedItemLeftClick(clickedPin)
                    }
                    overlay.onRightClick = { [weak self] clickedPin, view in
                        self?.showPinnedItemContextMenu(clickedPin, anchorView: view)
                    }
                    button.addSubview(overlay)
                }
                pinnedStatusItems[pin] = item
            }
        }

        let targetSession = appState.selectedControlSession
        let targetTel = targetSession.flatMap { appState.telemetryMonitor.telemetryBySession[$0.id] }
            ?? appState.telemetryMonitor.primaryTelemetry
        let aggTelemetry = appState.telemetryMonitor.aggregateTelemetry
        for pin in desiredPins {
            if let item = pinnedStatusItems[pin], let button = item.button {
                configurePinnedButton(
                    button,
                    for: pin,
                    targetSession: targetSession,
                    telemetry: targetTel,
                    aggregate: aggTelemetry,
                    hasRunningGames: hasRunningGames
                )
            }
        }
    }

    private func configurePinnedButton(
        _ button: NSStatusBarButton,
        for pin: HakuMenuBarPinID,
        targetSession: RunningSession?,
        telemetry: GameSessionTelemetry?,
        aggregate: AggregateGameTelemetry?,
        hasRunningGames: Bool
    ) {
        let monospacedFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let titleAttrs: [NSAttributedString.Key: Any] = [.font: monospacedFont]

        func setMonoText(_ text: String, symbolName: String? = nil, tooltip: String) {
            if let symbolName, let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: pin.localizedTitle(appState.settings.appLanguage)) {
                img.isTemplate = true
                button.image = img
                button.imagePosition = text.isEmpty ? .imageOnly : .imageLeading
            } else {
                button.image = nil
                button.imagePosition = .noImage
            }
            button.attributedTitle = NSAttributedString(string: text, attributes: titleAttrs)
            button.toolTip = tooltip
        }

        let breakdownTooltip: String = {
            let running = appState.activeSessions.filter(\.isRunning)
            guard running.count >= 2 else { return "" }
            return running.map { s in
                if let st = appState.telemetryMonitor.telemetryBySession[s.id] {
                    return "• \(s.game.displayTitle): \(st.formattedFPS) FPS · \(st.compactMemory) · \(st.formattedCPU)"
                }
                return "• \(s.game.displayTitle)"
            }.joined(separator: "\n")
        }()

        switch pin {
        case .fps:
            let val = telemetry.map { "\($0.formattedFPS) FPS" } ?? (hasRunningGames ? "— FPS" : "0 FPS")
            let targetName = targetSession?.game.displayTitle ?? ""
            let tip = targetName.isEmpty
                ? t("实时游戏帧率 · 点击打开控制中心 · 右键取消固定", "Live Game FPS · Click for Control Center · Right-click to unpin")
                : t("「\(targetName)」实时帧率 · 右键可切换目标或取消固定", "\(targetName) Live FPS · Right-click to switch target or unpin")
            setMonoText(val, symbolName: nil, tooltip: tip)
        case .memory:
            if let agg = aggregate, agg.activeGameCount >= 2 {
                setMonoText(agg.compactTotalMemory, symbolName: "memorychip", tooltip: t("全部运行中游戏合计内存:\n\(breakdownTooltip)", "Total RAM across active games:\n\(breakdownTooltip)"))
            } else {
                let val = telemetry?.compactMemory ?? "— MB"
                setMonoText(val, symbolName: "memorychip", tooltip: t("游戏进程树物理内存 · 右键取消固定", "Game Process RAM · Right-click to unpin"))
            }
        case .cpu:
            if let agg = aggregate, agg.activeGameCount >= 2 {
                setMonoText("CPU \(agg.formattedTotalCPU)", symbolName: nil, tooltip: t("全部运行中游戏合计 CPU:\n\(breakdownTooltip)", "Total CPU across active games:\n\(breakdownTooltip)"))
            } else {
                let val = telemetry.map { "CPU \($0.formattedCPU)" } ?? "CPU —"
                setMonoText(val, symbolName: nil, tooltip: t("游戏进程树 CPU 利用率 · 右键取消固定", "Game CPU Utilization · Right-click to unpin"))
            }
        case .gpu:
            let val = (aggregate?.formattedGPU ?? telemetry?.formattedGPU).map { "GPU \($0)" } ?? "GPU —"
            setMonoText(val, symbolName: nil, tooltip: t("Apple GPU 实时负载 · 右键取消固定", "Apple GPU Load · Right-click to unpin"))
        case .telemetryCombo:
            if let agg = aggregate, agg.activeGameCount >= 2 {
                let text = "\(agg.activeGameCount)\(t("款", "x")) · \(agg.compactTotalMemory) · CPU \(agg.formattedTotalCPU)"
                setMonoText(text, symbolName: nil, tooltip: t("多游戏总览:\n\(breakdownTooltip)\n右键可切换控制目标", "Multi-game Load:\n\(breakdownTooltip)\nRight-click to switch target"))
            } else {
                let text: String = if let tel = telemetry {
                    "\(tel.formattedFPS) FPS · \(tel.compactMemory) · \(tel.formattedCPU)"
                } else {
                    "— FPS · —"
                }
                setMonoText(text, symbolName: nil, tooltip: t("实时性能总览 · 点击展开图表 · 右键取消固定", "Live Telemetry · Click for Charts · Right-click to unpin"))
            }
        case .localOCR:
            let active = appState.isOCROverlayVisible
            setMonoText(active ? "•" : "", symbolName: "text.viewfinder", tooltip: t("切换 Local OCR 悬浮翻译 (⇧⌘T) · 右键取消固定", "Toggle Local OCR Overlay (⇧⌘T) · Right-click to unpin"))
        case .hdUpscaler:
            if let target = targetSession {
                let active = target.isUpscalingActive
                let badge = target.displayBadge(appState.lang, telemetry: appState.telemetryMonitor.telemetryBySession[target.id])
                setMonoText(badge, symbolName: active ? "sparkles" : "sparkles.tv", tooltip: t("一键切换「\(target.game.displayTitle)」画面增强 · 右键选择模式或切换目标", "Toggle native HD upscaling for \(target.game.displayTitle) · Right-click to change mode"))
            } else {
                setMonoText("", symbolName: "sparkles.tv", tooltip: t("无运行中游戏 · 启游后可在此快速开启超分", "No active game · Launch a game to toggle native upscaling"))
            }
        case .quickMute:
            let muted = targetSession?.isMuted ?? appState.settings.defaultStartMuted
            let targetTip = targetSession != nil
                ? t("一键静音/恢复「\(targetSession!.game.displayTitle)」 · 右键可切换目标或全部静音", "Toggle mute for \(targetSession!.game.displayTitle) · Right-click for all games")
                : t("默认静音设置 · 右键取消固定", "Default mute preset · Right-click to unpin")
            setMonoText("", symbolName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill", tooltip: targetTip)
        }
    }

    private func handlePinnedItemLeftClick(_ pin: HakuMenuBarPinID) {
        switch pin {
        case .localOCR:
            hidePopupImmediately()
            appState.toggleOCROverlay()
        case .hdUpscaler:
            if let target = appState.selectedControlSession, target.allowsEnhancement {
                let next: HDUpscaleFactor = target.toggledFactor
                appState.updateSessionControl(target, upscaleFactor: next)
            } else {
                togglePopup()
            }
        case .quickMute:
            if let running = appState.selectedControlSession, running.supportsLiveAudio {
                appState.updateSessionControl(running, muted: !running.isMuted)
            } else {
                appState.applyLiveWebBoost(muted: !appState.settings.defaultStartMuted)
            }
        case .fps, .memory, .cpu, .gpu, .telemetryCombo:
            togglePopup()
        }
    }

    private func showPinnedItemContextMenu(_ pin: HakuMenuBarPinID, anchorView: NSView) {
        contextMenuTargetPin = pin
        let menu = NSMenu()
        let runningSessions = appState.activeSessions.filter(\.isRunning)
        let currentTargetID = appState.selectedControlSession?.id

        if runningSessions.count >= 2 {
            let header = NSMenuItem(title: t("切换操作/监控目标游戏", "Target Game Session"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for s in runningSessions {
                let item = NSMenuItem(
                    title: s.game.displayTitle,
                    action: #selector(menuSelectTargetSession(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = s.id
                item.state = (s.id == currentTargetID) ? .on : .off
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }

        if pin == .quickMute && !runningSessions.isEmpty {
            let allMuted = runningSessions.filter(\.supportsLiveAudio).allSatisfy(\.isMuted)
            let muteAllItem = NSMenuItem(
                title: allMuted ? t("全部游戏恢复声音", "Unmute All Running Games") : t("全部游戏一键静音", "Mute All Running Games"),
                action: #selector(menuToggleMuteAll),
                keyEquivalent: ""
            )
            muteAllItem.target = self
            menu.addItem(muteAllItem)
            menu.addItem(.separator())
        }

        if pin == .hdUpscaler, let target = appState.selectedControlSession, target.allowsEnhancement {
            for mode in EnhancementMode.allCases {
                let item = NSMenuItem(title: mode.title(appState.lang),
                                      action: #selector(menuSelectUpscaleFactor(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = target.id
                item.tag = mode.rawValue
                item.state = (!target.legacyEnhancement && target.enhancement == mode) ? .on : .off
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }

        let unpinItem = NSMenuItem(
            title: t("从菜单栏取消固定「\(pin.localizedTitle(appState.settings.appLanguage))」", "Unpin \"\(pin.localizedTitle(appState.settings.appLanguage))\""),
            action: #selector(menuUnpinTargetItem),
            keyEquivalent: ""
        )
        unpinItem.target = self
        menu.addItem(unpinItem)

        let onlyGamingItem = NSMenuItem(
            title: t("仅在游戏运行时显示性能指标", "Only Show Telemetry While Gaming"),
            action: #selector(menuToggleOnlyShowWhileGaming),
            keyEquivalent: ""
        )
        onlyGamingItem.target = self
        onlyGamingItem.state = appState.settings.showTelemetryInMenuBarOnlyWhenGaming ? .on : .off
        menu.addItem(onlyGamingItem)

        menu.addItem(.separator())

        let studioItem = NSMenuItem(
            title: t("定制菜单栏与弹窗布局...", "Customize Menu Bar & Popover..."),
            action: #selector(menuOpenPopoverStudio),
            keyEquivalent: ""
        )
        studioItem.target = self
        menu.addItem(studioItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: anchorView)
    }

    @objc private func menuUnpinTargetItem() {
        guard let pin = contextMenuTargetPin else { return }
        contextMenuTargetPin = nil
        appState.settings.unpinFromMenuBar(pin)
        appState.notifyMenuBarPinsChanged()
    }

    @objc private func menuSelectTargetSession(_ sender: NSMenuItem) {
        if let sid = sender.representedObject as? UUID {
            appState.selectControlSession(sid)
        }
    }

    @objc private func menuToggleMuteAll() {
        appState.toggleMuteAllRunningSessions()
    }

    @objc private func menuSelectUpscaleFactor(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let target = appState.activeSessions.first(where: { $0.id == id && $0.isRunning }),
              let mode = EnhancementMode(rawValue: sender.tag) else { return }
        appState.updateSessionControl(target, upscaleFactor: mode.factor, upscaleStyle: mode.style)
    }

    @objc private func menuToggleOnlyShowWhileGaming() {
        appState.settings.showTelemetryInMenuBarOnlyWhenGaming.toggle()
        appState.notifyMenuBarPinsChanged()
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
        guard abs(panel.frame.width - nextFrame.width) > 0.5 || abs(panel.frame.height - nextFrame.height) > 0.5 else {
            return
        }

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

        syncAppearance()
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
        let openItem = NSMenuItem(title: t("打开 \(PlayfolioBrand.name) 主窗口", "Open \(PlayfolioBrand.name)"), action: #selector(menuOpenLibrary), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let ocrItem = NSMenuItem(title: t("切换 Local OCR 浮窗", "Toggle Local OCR"), action: #selector(menuToggleOCR), keyEquivalent: "t")
        ocrItem.keyEquivalentModifierMask = [.command, .shift]
        ocrItem.target = self
        menu.addItem(ocrItem)

        let discoverItem = NSMenuItem(title: t("发现免费游戏 / URL 导入", "Discover Games / URL Import"), action: #selector(menuOpenDiscover), keyEquivalent: "")
        discoverItem.target = self
        menu.addItem(discoverItem)

        let runtimesItem = NSMenuItem(title: t("运行时管理", "Runtime Manager"), action: #selector(menuOpenRuntimes), keyEquivalent: "")
        runtimesItem.target = self
        menu.addItem(runtimesItem)

        menu.addItem(.separator())

        let updateTitle: String = {
            if case .available(let release) = appState.appUpdateManager.state {
                return t("检查应用更新...（有新版 v\(release.version.formatted)）", "Check for Updates... (v\(release.version.formatted) available)")
            }
            return t("检查应用更新...", "Check for Updates...")
        }()
        let checkUpdateItem = NSMenuItem(title: updateTitle, action: #selector(menuCheckAppUpdates), keyEquivalent: "u")
        checkUpdateItem.keyEquivalentModifierMask = [.command, .option]
        checkUpdateItem.target = self
        menu.addItem(checkUpdateItem)

        let customizeItem = NSMenuItem(title: t("自定义菜单栏弹窗...", "Customize Popover..."), action: #selector(menuOpenPopoverStudio), keyEquivalent: "")
        customizeItem.target = self
        menu.addItem(customizeItem)

        let settingsItem = NSMenuItem(title: t("设置...", "Settings..."), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let onboardingItem = NSMenuItem(title: t("欢迎引导向导...", "Welcome Guide..."), action: #selector(menuOpenOnboarding), keyEquivalent: "")
        onboardingItem.target = self
        menu.addItem(onboardingItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: t("退出 \(PlayfolioBrand.name)", "Quit \(PlayfolioBrand.name)"), action: #selector(menuQuitApp), keyEquivalent: "q")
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

    @objc private func menuCheckAppUpdates() {
        appState.checkForAppUpdatesInteractive()
    }

    @objc private func menuOpenPopoverStudio() {
        appState.openSettings(.menuBarPopover)
    }

    @objc private func menuOpenSettings() {
        appState.openSettings(.general)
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
            // A SwiftUI popover can receive clicks in its own child window.
            var ancestor = event.window
            while let window = ancestor {
                if window === panel { return event }
                ancestor = window.parent
            }
            if event.window === self.statusItem.button?.window {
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
