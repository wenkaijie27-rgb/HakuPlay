import AppKit
import CoreGraphics
import HakuCore
import SwiftUI
@preconcurrency import Translation

public enum OCROverlayAppleTaskMode: Sendable {
    case prepareOnly
    case translate(String, startTime: CFAbsoluteTime)
}

@MainActor
@Observable
public final class OCROverlayState {
    public var preset: OCRLanguagePreset = .auto
    public var engine: OnlineTranslationEngine = .appleNative
    public var targetLanguage: TranslationLanguageCode = .zhHans
    public var liveTranslationEnabled: Bool = true
    public var captureRegion: WindowCaptureRegion = .fullWindow
    public var dockToGame: Bool = true
    public var availableWindows: [CaptureTargetWindow] = []
    public var selectedWindowID: CGWindowID?
    public var needsApplePackPrompt: Bool = false
    public var isPreparingApplePack: Bool = false
    public var appleTaskConfiguration: TranslationSession.Configuration?
    public var appleTaskMode: OCROverlayAppleTaskMode?
    public var recognizedText: String = ""
    public var translatedText: String = ""
    public var translationError: String = ""
    public var translationHint: String = ""
    public var isTranslating: Bool = false
    public var statusText: String = ""
    public var lastOCRBadge: String = ""
    public var lastTranslationBadge: String = ""
    public var isScanning: Bool = false
    public var autoWatch: Bool = false
    public var hasScreenPermission: Bool = true
    public var language: AppLanguage = .system

    public var selectedWindow: CaptureTargetWindow? {
        guard let id = selectedWindowID else { return nil }
        return availableWindows.first(where: { $0.id == id })
    }

    public var hasCustomRegion: Bool {
        if case .custom = captureRegion { return true }
        return false
    }
}

/// Borderless single-surface Liquid Glass panel with smooth edge/corner drag resizing.
@MainActor
private final class GlassTranslatorPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    let minPanelSize = NSSize(width: 336, height: 280)
    let maxPanelSize = NSSize(width: 680, height: 860)
    private var isResizing = false
    private var activeCursorPushed = false

    private enum ResizeEdge {
        case none, left, right, bottom, top, bottomLeft, bottomRight, topLeft, topRight

        var cursor: NSCursor {
            switch self {
            case .none: .arrow
            case .left, .right: .resizeLeftRight
            case .top, .bottom: .resizeUpDown
            case .bottomLeft, .bottomRight, .topLeft, .topRight: .crosshair
            }
        }
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved:
            if !isResizing {
                let edge = detectEdge(atWindowPoint: event.locationInWindow)
                updateCursor(for: edge)
            }
            super.sendEvent(event)
        case .mouseExited:
            if !isResizing {
                updateCursor(for: .none)
            }
            super.sendEvent(event)
        case .leftMouseDown:
            let edge = detectEdge(atWindowPoint: event.locationInWindow)
            if edge != .none {
                trackResizeDrag(edge: edge)
                return
            }
            super.sendEvent(event)
        default:
            super.sendEvent(event)
        }
    }

    private func detectEdge(atWindowPoint pt: NSPoint) -> ResizeEdge {
        guard let bounds = contentView?.bounds, bounds.width > 60, bounds.height > 60 else {
            return .none
        }
        let edgeInset: CGFloat = 6.0
        let cornerInset: CGFloat = 14.0

        let nearLeft = pt.x >= -1 && pt.x <= edgeInset
        let nearRight = pt.x >= bounds.width - edgeInset && pt.x <= bounds.width + 1
        let nearBottom = pt.y >= -1 && pt.y <= edgeInset
        let nearTop = pt.y >= bounds.height - edgeInset && pt.y <= bounds.height + 1

        if pt.x >= bounds.width - cornerInset && pt.y <= cornerInset { return .bottomRight }
        if pt.x <= cornerInset && pt.y <= cornerInset { return .bottomLeft }
        if pt.x >= bounds.width - cornerInset && pt.y >= bounds.height - cornerInset { return .topRight }
        if pt.x <= cornerInset && pt.y >= bounds.height - cornerInset { return .topLeft }
        if nearLeft { return .left }
        if nearRight { return .right }
        if nearBottom { return .bottom }
        if nearTop { return .top }
        return .none
    }

    private func updateCursor(for edge: ResizeEdge) {
        if edge == .none {
            if activeCursorPushed {
                NSCursor.pop()
                activeCursorPushed = false
            }
        } else {
            if activeCursorPushed {
                NSCursor.pop()
            }
            edge.cursor.push()
            activeCursorPushed = true
        }
    }

    private func trackResizeDrag(edge: ResizeEdge) {
        isResizing = true
        updateCursor(for: edge)
        let startMouse = NSEvent.mouseLocation
        let startFrame = self.frame
        var latestFrame = startFrame
        var didResize = false

        while let nextEvent = NSApp.nextEvent(
            matching: [.leftMouseDragged, .leftMouseUp],
            until: .distantFuture,
            inMode: .eventTracking,
            dequeue: true
        ) {
            if nextEvent.type == .leftMouseUp { break }
            let curMouse = NSEvent.mouseLocation
            let dx = curMouse.x - startMouse.x
            let dy = curMouse.y - startMouse.y
            var newFrame = startFrame

            switch edge {
            case .left:
                let w = max(minPanelSize.width, min(maxPanelSize.width, startFrame.width - dx))
                newFrame.origin.x = startFrame.maxX - w
                newFrame.size.width = w
            case .right:
                newFrame.size.width = max(minPanelSize.width, min(maxPanelSize.width, startFrame.width + dx))
            case .bottom:
                let h = max(minPanelSize.height, min(maxPanelSize.height, startFrame.height - dy))
                newFrame.origin.y = startFrame.maxY - h
                newFrame.size.height = h
            case .top:
                newFrame.size.height = max(minPanelSize.height, min(maxPanelSize.height, startFrame.height + dy))
            case .bottomLeft:
                let w = max(minPanelSize.width, min(maxPanelSize.width, startFrame.width - dx))
                let h = max(minPanelSize.height, min(maxPanelSize.height, startFrame.height - dy))
                newFrame.origin.x = startFrame.maxX - w
                newFrame.origin.y = startFrame.maxY - h
                newFrame.size = NSSize(width: w, height: h)
            case .bottomRight:
                let w = max(minPanelSize.width, min(maxPanelSize.width, startFrame.width + dx))
                let h = max(minPanelSize.height, min(maxPanelSize.height, startFrame.height - dy))
                newFrame.origin.y = startFrame.maxY - h
                newFrame.size = NSSize(width: w, height: h)
            case .topLeft:
                let w = max(minPanelSize.width, min(maxPanelSize.width, startFrame.width - dx))
                let h = max(minPanelSize.height, min(maxPanelSize.height, startFrame.height + dy))
                newFrame.origin.x = startFrame.maxX - w
                newFrame.size = NSSize(width: w, height: h)
            case .topRight:
                let w = max(minPanelSize.width, min(maxPanelSize.width, startFrame.width + dx))
                let h = max(minPanelSize.height, min(maxPanelSize.height, startFrame.height + dy))
                newFrame.size = NSSize(width: w, height: h)
            case .none:
                break
            }

            latestFrame = newFrame
            didResize = true
            setFrame(newFrame, display: true)
        }

        if didResize {
            setFrame(latestFrame, display: true)
        }
        isResizing = false
        updateCursor(for: .none)
    }
}

@MainActor
public final class OCROverlayWindowController: NSWindowController, NSWindowDelegate {
    public let state = OCROverlayState()
    public var onVisibilityChanged: ((Bool) -> Void)?
    public var onSettingsMutated: ((TranslationSettings) -> Void)?

    private let ocrEngine = LocalOCREngine()
    private let capturer = ScreenRegionCapturer()
    private let regionSelector = WindowRegionSelectorController()
    private let mtoolDictionary: MToolDictionary
    private let activeGameWindowHintsProvider: () -> (pids: Set<pid_t>, webWindowNumbers: Set<Int>)
    private var translator: UnifiedOnlineTranslator
    private var translationSettings: TranslationSettings

    private var watchTask: Task<Void, Never>?
    private var dockFollowTask: Task<Void, Never>?
    private var workspaceObservers: [NSObjectProtocol] = []

    private var isSessionOpen = false
    private var boundOwnerPID: pid_t?
    private weak var attachedParentWindow: NSWindow?
    private var lastRecognizedText: String = ""
    private var lastFrameFingerprint: UInt64 = 0
    private var pendingStableFingerprint: UInt64 = 0
    private var lastDockedGameFrame: CGRect = .zero
    private var activeScanGeneration: UInt64 = 0

    public init(
        mtoolDictionary: MToolDictionary,
        translationSettings: TranslationSettings,
        language: AppLanguage = .system,
        activeGameWindowHintsProvider: @escaping () -> (pids: Set<pid_t>, webWindowNumbers: Set<Int>) = { ([], []) }
    ) {
        self.mtoolDictionary = mtoolDictionary
        self.translationSettings = translationSettings
        self.activeGameWindowHintsProvider = activeGameWindowHintsProvider
        self.translator = UnifiedOnlineTranslator(settings: translationSettings)

        let initialRect = NSRect(x: 240, y: 180, width: 412, height: 420)
        let panel = GlassTranslatorPanel(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = L10n.t("\(PlayfolioBrand.name) 实时翻译", "\(PlayfolioBrand.name) Live Translator", language)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.hasShadow = true
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.isReleasedWhenClosed = false
        panel.minSize = panel.minPanelSize
        panel.maxSize = panel.maxPanelSize

        super.init(window: panel)
        panel.delegate = self

        state.language = language
        state.engine = translationSettings.engine
        state.targetLanguage = translationSettings.targetLanguageCode
        state.liveTranslationEnabled = translationSettings.enableLiveOCRTranslation
        state.preset = Self.preset(for: translationSettings.sourceLanguage)
        state.statusText = Self.defaultIdleStatus(language)
        state.hasScreenPermission = capturer.hasPermission()

        let rootView = SideBySideTranslatorView(
            state: state,
            onRefreshWindows: { [weak self] in
                Task { await self?.refreshTargetWindows(autoSelectGame: false, focusSelected: false) }
            },
            onSelectWindow: { [weak self] windowID in
                self?.selectTargetWindow(windowID, focusTarget: true)
            },
            onStartRegionSelection: { [weak self] in
                self?.beginInteractiveRegionSelection()
            },
            onFlashRegionHighlight: { [weak self] in
                self?.flashCurrentRegionHighlight()
            },
            onResetFullWindow: { [weak self] in
                self?.resetToFullWindow()
            },
            onToggleDock: { [weak self] enabled in
                self?.setDockToGame(enabled)
            },
            onRefreshScan: { [weak self] in
                Task { await self?.scanOnce(force: true, bypassCooldown: true) }
            },
            onToggleAutoWatch: { [weak self] enabled in
                self?.setAutoWatch(enabled)
            },
            onChangePreset: { [weak self] newPreset in
                self?.applyPreset(newPreset)
            },
            onChangeEngine: { [weak self] newEngine in
                self?.applyEngine(newEngine)
            },
            onChangeTarget: { [weak self] newTarget in
                self?.applyTargetLanguage(newTarget)
            },
            onToggleLiveTranslation: { [weak self] enabled in
                self?.applyLiveTranslation(enabled)
            },
            onRequestApplePack: { [weak self] in
                self?.triggerApplePackInstall()
            },
            onApplePackPrepared: { [weak self] in
                guard let self else { return }
                self.state.isPreparingApplePack = false
                self.state.needsApplePackPrompt = false
                self.state.appleTaskMode = nil
                self.state.appleTaskConfiguration = nil
                Task {
                    await self.translator.invalidateAppleSessions()
                    await self.scanOnce(force: true, bypassCooldown: true)
                }
            },
            onAppleTranslationCompleted: { [weak self] translatedText, elapsedMs in
                guard let self else { return }
                self.state.isTranslating = false
                self.state.translationError = ""
                self.state.translationHint = ""
                self.state.translatedText = translatedText
                self.state.needsApplePackPrompt = false
                self.state.appleTaskMode = nil
                self.state.appleTaskConfiguration = nil
                let badge = OnlineTranslationEngine.appleNative.localizedShortBadge(self.state.language)
                self.state.lastTranslationBadge = "\(badge) · \(elapsedMs) ms"
                self.state.statusText = L10n.t("已完成翻译", "Translated", self.state.language)
            },
            onAppleTranslationFailed: { [weak self] errMsg in
                guard let self else { return }
                self.state.isTranslating = false
                self.state.isPreparingApplePack = false
                self.state.translatedText = ""
                self.state.translationError = errMsg
                self.state.appleTaskMode = nil
                self.state.appleTaskConfiguration = nil
                self.state.needsApplePackPrompt = true
                self.state.statusText = errMsg
            },
            onCopyText: { [weak self] text, label in
                self?.copyToClipboard(text, label: label)
            },
            onRequestPermission: { [weak self] in
                self?.requestPermission()
            },
            onClose: { [weak self] in
                self?.hide()
            }
        )

        let hostingController = NSHostingController(rootView: rootView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        hostingController.view.autoresizingMask = [.width, .height]

        // Single native macOS 26/27 Liquid Glass surface (zero double border, zero orphaned titlebar chrome).
        let glassView = NSGlassEffectView(frame: NSRect(origin: .zero, size: initialRect.size))
        glassView.style = .regular
        glassView.cornerRadius = 20
        glassView.autoresizingMask = [.width, .height]
        hostingController.view.frame = glassView.bounds
        glassView.contentView = hostingController.view
        panel.contentView = glassView

        registerWorkspaceObservers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func updateAppearance(_ appearance: NSAppearance?) {
        window?.appearance = appearance
    }

    private func registerWorkspaceObservers() {
        let nc = NSWorkspace.shared.notificationCenter
        let ownPID = ProcessInfo.processInfo.processIdentifier

        workspaceObservers.append(
            nc.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let activatedPID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                Task { @MainActor [weak self] in
                    guard let self, self.isSessionOpen, let boundPID = self.boundOwnerPID, boundPID != ownPID else {
                        return
                    }
                    if activatedPID == boundPID {
                        self.showBoundPanelTemporarily()
                    } else if activatedPID != ownPID {
                        self.pauseAndHideForInactiveTarget()
                    }
                }
            }
        )

        workspaceObservers.append(
            nc.addObserver(forName: NSWorkspace.didHideApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let hiddenPID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                Task { @MainActor [weak self] in
                    guard let self, self.isSessionOpen, let boundPID = self.boundOwnerPID, hiddenPID == boundPID else {
                        return
                    }
                    self.pauseAndHideForInactiveTarget()
                }
            }
        )

        workspaceObservers.append(
            nc.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let termPID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                Task { @MainActor [weak self] in
                    guard let self, let boundPID = self.boundOwnerPID, termPID == boundPID else {
                        return
                    }
                    self.boundOwnerPID = nil
                    self.state.selectedWindowID = nil
                    self.hide()
                }
            }
        )
    }

    private func showBoundPanelTemporarily() {
        guard let panel = window, isSessionOpen else { return }
        if let wid = state.selectedWindowID, state.dockToGame {
            dockBesideBoundWindow(windowID: wid, force: true)
            startDockFollowLoop()
        }
        panel.orderFrontRegardless()
        if state.autoWatch {
            startAutoWatchLoop()
        }
    }

    private func pauseAndHideForInactiveTarget() {
        stopDockFollowLoop()
        watchTask?.cancel()
        watchTask = nil
        window?.orderOut(nil)
    }

    private static func preset(for source: TranslationLanguageCode) -> OCRLanguagePreset {
        switch source {
        case .auto: return .auto
        case .japanese: return .japanese
        case .english: return .english
        case .korean: return .korean
        case .zhHans: return .simplifiedChinese
        case .zhHant: return .traditionalChinese
        }
    }

    public func updateLanguage(_ lang: AppLanguage) {
        let prevDefaultZh = Self.defaultIdleStatus(.zhHans)
        let prevDefaultEn = Self.defaultIdleStatus(.en)
        state.language = lang
        window?.title = L10n.t("\(PlayfolioBrand.name) 实时翻译", "\(PlayfolioBrand.name) Live Translator", lang)
        if state.statusText.isEmpty || state.statusText == prevDefaultZh || state.statusText == prevDefaultEn {
            state.statusText = Self.defaultIdleStatus(lang)
        }
    }

    private static func defaultIdleStatus(_ lang: AppLanguage) -> String {
        L10n.t(
            "选择窗口后自动切焦并共进退，默认识别全窗口。",
            "Select a window to focus and follow together. Defaults to full window.",
            lang
        )
    }

    public func updateTranslationSettings(_ newSettings: TranslationSettings) {
        self.translationSettings = newSettings
        state.engine = newSettings.engine
        state.targetLanguage = newSettings.targetLanguageCode
        state.liveTranslationEnabled = newSettings.enableLiveOCRTranslation
        if newSettings.engine != .appleNative {
            state.needsApplePackPrompt = false
        }
        Task {
            await translator.updateSettings(newSettings)
        }
    }

    private func detachParentWindow() {
        if let parent = attachedParentWindow, let panel = window {
            parent.removeChildWindow(panel)
        }
        attachedParentWindow = nil
    }

    private func attachWindowBinding(for target: CaptureTargetWindow, focusTarget: Bool) {
        boundOwnerPID = target.ownerPID
        detachParentWindow()

        let ownPID = ProcessInfo.processInfo.processIdentifier
        if target.ownerPID == ownPID,
           let parent = NSApp.windows.first(where: { $0.windowNumber == Int(target.id) }),
           let panel = window {
            if state.dockToGame {
                dockBesideBoundWindow(windowID: target.id, force: true)
            }
            parent.addChildWindow(panel, ordered: .above)
            attachedParentWindow = parent
            stopDockFollowLoop() // Native parent/child movement at 120fps — zero polling needed!
            if focusTarget {
                if parent.isMiniaturized { parent.deminiaturize(nil) }
                parent.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
        } else {
            if state.dockToGame {
                dockBesideBoundWindow(windowID: target.id, force: true)
                startDockFollowLoop()
            }
            if focusTarget {
                ScreenRegionCapturer.focusWindow(ownerPID: target.ownerPID, windowID: target.id)
            }
        }
    }

    private func selectTargetWindow(_ windowID: CGWindowID, focusTarget: Bool) {
        state.selectedWindowID = windowID
        state.captureRegion = .fullWindow
        clearResultsForNewTarget()

        if let target = state.availableWindows.first(where: { $0.id == windowID }) {
            attachWindowBinding(for: target, focusTarget: focusTarget)
            state.statusText = L10n.t("已绑定：\(target.displayLabel)", "Bound: \(target.displayLabel)", state.language)
        }
        Task { await scanOnce(force: true, bypassCooldown: true) }
    }

    private func clearResultsForNewTarget() {
        activeScanGeneration &+= 1
        lastRecognizedText = ""
        lastFrameFingerprint = 0
        pendingStableFingerprint = 0
        lastDockedGameFrame = .zero
        state.recognizedText = ""
        state.translatedText = ""
        state.translationError = ""
        state.translationHint = ""
        state.lastOCRBadge = ""
        state.lastTranslationBadge = ""
        state.isTranslating = false
    }

    private func beginInteractiveRegionSelection() {
        guard let windowID = state.selectedWindowID,
              let targetFrame = ScreenRegionCapturer.currentAppKitWindowFrame(windowID: windowID) else {
            state.statusText = L10n.t("请先选择一个可见的游戏窗口。", "Select a visible game window first.", state.language)
            return
        }
        if let target = state.selectedWindow {
            ScreenRegionCapturer.focusWindow(ownerPID: target.ownerPID, windowID: target.id)
        }
        let wasAutoWatching = state.autoWatch
        watchTask?.cancel()
        watchTask = nil

        regionSelector.selectRegion(overWindowFrame: targetFrame, language: state.language) { [weak self] normalized in
            guard let self else { return }
            if let normalized {
                self.state.captureRegion = .custom(normalized)
                self.regionSelector.flashHighlight(normalizedRect: normalized, overWindowFrame: targetFrame)
                self.lastFrameFingerprint = 0
                self.lastRecognizedText = ""
                self.state.statusText = L10n.t("已设定识别区域（随窗口缩放同步）", "Region set (tracks resize automatically)", self.state.language)
                Task { await self.scanOnce(force: true, bypassCooldown: true) }
            }
            if wasAutoWatching && self.isSessionOpen {
                self.startAutoWatchLoop()
            }
        }
    }

    private func flashCurrentRegionHighlight() {
        guard case .custom(let norm) = state.captureRegion,
              let windowID = state.selectedWindowID,
              let targetFrame = ScreenRegionCapturer.currentAppKitWindowFrame(windowID: windowID) else {
            return
        }
        regionSelector.flashHighlight(normalizedRect: norm, overWindowFrame: targetFrame)
    }

    private func resetToFullWindow() {
        state.captureRegion = .fullWindow
        lastFrameFingerprint = 0
        lastRecognizedText = ""
        state.statusText = L10n.t("已恢复全窗口识别", "Reset to full window", state.language)
        if state.selectedWindowID != nil {
            Task { await scanOnce(force: true, bypassCooldown: true) }
        }
    }

    private func setDockToGame(_ enabled: Bool) {
        state.dockToGame = enabled
        lastDockedGameFrame = .zero
        if enabled {
            if let wid = state.selectedWindowID {
                dockBesideBoundWindow(windowID: wid, force: true)
            }
            if attachedParentWindow == nil && isSessionOpen {
                startDockFollowLoop()
            }
        } else {
            stopDockFollowLoop()
        }
    }

    private func applyPreset(_ newPreset: OCRLanguagePreset) {
        state.preset = newPreset
        translationSettings.sourceLanguage = newPreset.translationSourceLanguage
        lastRecognizedText = ""
        lastFrameFingerprint = 0
        Task { await translator.updateSettings(translationSettings) }
        onSettingsMutated?(translationSettings)
    }

    private func applyEngine(_ newEngine: OnlineTranslationEngine) {
        state.engine = newEngine
        translationSettings.engine = newEngine
        if newEngine != .appleNative {
            state.needsApplePackPrompt = false
        }
        Task {
            await translator.updateSettings(translationSettings)
            if !state.recognizedText.isEmpty {
                await translateCurrentText(state.recognizedText, ocrElapsedMs: 0, bypassCooldown: true)
            }
        }
        onSettingsMutated?(translationSettings)
    }

    private func applyTargetLanguage(_ newTarget: TranslationLanguageCode) {
        state.targetLanguage = newTarget
        translationSettings.targetLanguageCode = newTarget
        translationSettings.targetLanguage = newTarget.englishPromptName
        Task {
            await translator.updateSettings(translationSettings)
            if !state.recognizedText.isEmpty {
                await translateCurrentText(state.recognizedText, ocrElapsedMs: 0, bypassCooldown: true)
            }
        }
        onSettingsMutated?(translationSettings)
    }

    private func applyLiveTranslation(_ enabled: Bool) {
        state.liveTranslationEnabled = enabled
        translationSettings.enableLiveOCRTranslation = enabled
        Task { await translator.updateSettings(translationSettings) }
        onSettingsMutated?(translationSettings)
    }

    private func triggerApplePackInstall() {
        let concreteSrc = resolvedConcreteSource(for: state.recognizedText)
        guard let src = concreteSrc.localeLanguage,
              let dst = state.targetLanguage.localeLanguage else { return }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        state.isPreparingApplePack = true
        state.translationError = ""
        state.statusText = L10n.t("正在调用系统语言包下载...", "Requesting macOS language pack...", state.language)
        var config = TranslationSession.Configuration(source: src, target: dst)
        config.invalidate()
        state.appleTaskMode = .prepareOnly
        state.appleTaskConfiguration = config
    }

    private func resolvedConcreteSource(for text: String) -> TranslationLanguageCode {
        let src = state.preset.translationSourceLanguage
        if src != .auto {
            return src
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .japanese : AppleNativeTranslator.detectSourceLanguage(for: trimmed)
    }

    public func toggleVisibility(relativeTo anchorWindow: NSWindow? = nil) {
        if isSessionOpen {
            hide()
        } else {
            isSessionOpen = true
            state.hasScreenPermission = capturer.hasPermission()
            if let window {
                positionWindowOnActiveScreen(window, anchorWindow: anchorWindow)
                window.orderFrontRegardless()
            }
            onVisibilityChanged?(true)
            Task {
                await refreshTargetWindows(autoSelectGame: true, focusSelected: false)
            }
        }
    }

    public func hide() {
        isSessionOpen = false
        regionSelector.cancelSelection()
        setAutoWatch(false)
        stopDockFollowLoop()
        detachParentWindow()
        window?.orderOut(nil)
        onVisibilityChanged?(false)
    }

    public func windowWillClose(_ notification: Notification) {
        isSessionOpen = false
        regionSelector.cancelSelection()
        setAutoWatch(false)
        stopDockFollowLoop()
        detachParentWindow()
        onVisibilityChanged?(false)
    }

    public func refreshTargetWindows(autoSelectGame: Bool, focusSelected: Bool) async {
        guard capturer.hasPermission() else {
            state.hasScreenPermission = false
            state.availableWindows = []
            state.selectedWindowID = nil
            state.statusText = ScreenCaptureError.permissionDenied.localizedDescription(state.language)
            return
        }
        state.hasScreenPermission = true

        let hints = activeGameWindowHintsProvider()
        do {
            let list = try await capturer.listCapturableWindows(
                runningGamePIDs: hints.pids,
                runningWebWindowNumbers: hints.webWindowNumbers,
                excludingWindowNumber: window?.windowNumber
            )
            state.availableWindows = list
            if let existing = state.selectedWindowID,
               let matched = list.first(where: { $0.id == existing }) {
                attachWindowBinding(for: matched, focusTarget: focusSelected)
                return
            }
            if autoSelectGame, let best = list.first(where: \.isGameSession) ?? list.first {
                state.selectedWindowID = best.id
                state.captureRegion = .fullWindow
                attachWindowBinding(for: best, focusTarget: focusSelected || best.isGameSession)
                state.statusText = L10n.t("已绑定：\(best.displayLabel)", "Bound: \(best.displayLabel)", state.language)
            } else if list.isEmpty {
                state.selectedWindowID = nil
                detachParentWindow()
                state.statusText = L10n.t("未检测到可捕获的窗口。", "No capturable windows found.", state.language)
            }
        } catch {
            if let scErr = error as? ScreenCaptureError {
                if case .permissionDenied = scErr {
                    state.hasScreenPermission = false
                }
                state.statusText = scErr.localizedDescription(state.language)
            } else {
                state.statusText = error.localizedDescription
            }
        }
    }

    private func positionWindowOnActiveScreen(_ panel: NSWindow, anchorWindow: NSWindow?) {
        let anchor = anchorWindow ?? NSApp.keyWindow ?? NSApp.mainWindow
        let targetScreen = anchor?.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = targetScreen?.visibleFrame else { return }

        var frame = panel.frame
        if let anchor, anchor.screen == targetScreen {
            let rightX = anchor.frame.maxX + 10
            if rightX + frame.width <= visible.maxX - 8 {
                frame.origin.x = rightX
            } else {
                frame.origin.x = max(visible.minX + 8, anchor.frame.minX - frame.width - 10)
            }
            frame.origin.y = anchor.frame.maxY - frame.height
        } else {
            frame.origin.x = visible.midX - (frame.width / 2)
            frame.origin.y = visible.midY - (frame.height / 2)
        }
        frame.origin.x = max(visible.minX + 8, min(frame.origin.x, visible.maxX - frame.width - 8))
        frame.origin.y = max(visible.minY + 8, min(frame.origin.y, visible.maxY - frame.height - 8))
        panel.setFrame(frame, display: true)
    }

    private func dockBesideBoundWindow(windowID: CGWindowID, force: Bool) {
        guard let panel = window,
              let gameFrame = ScreenRegionCapturer.currentAppKitWindowFrame(windowID: windowID) else {
            return
        }
        if !force && lastDockedGameFrame.equalTo(gameFrame) {
            return
        }
        lastDockedGameFrame = gameFrame

        let center = CGPoint(x: gameFrame.midX, y: gameFrame.midY)
        let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }

        var frame = panel.frame
        let gap: CGFloat = 10
        let rightX = gameFrame.maxX + gap
        if rightX + frame.width <= visible.maxX - 4 {
            frame.origin.x = rightX
        } else {
            frame.origin.x = max(visible.minX + 4, gameFrame.minX - frame.width - gap)
        }
        frame.origin.y = max(visible.minY + 4, min(gameFrame.maxY - frame.height, visible.maxY - frame.height - 4))
        panel.setFrame(frame, display: true)
    }

    private func startDockFollowLoop() {
        dockFollowTask?.cancel()
        dockFollowTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { break }
                guard let self, self.isSessionOpen, self.attachedParentWindow == nil,
                      self.state.dockToGame, let wid = self.state.selectedWindowID else { continue }
                self.dockBesideBoundWindow(windowID: wid, force: false)
            }
        }
    }

    private func stopDockFollowLoop() {
        dockFollowTask?.cancel()
        dockFollowTask = nil
    }

    private func setAutoWatch(_ enabled: Bool) {
        state.autoWatch = enabled
        watchTask?.cancel()
        watchTask = nil
        if enabled && isSessionOpen {
            startAutoWatchLoop()
        }
    }

    private func startAutoWatchLoop() {
        watchTask?.cancel()
        watchTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.scanOnce(force: false, bypassCooldown: false)
                try? await Task.sleep(for: .milliseconds(1000))
            }
        }
    }

    private func requestPermission() {
        let granted = capturer.requestPermission()
        state.hasScreenPermission = granted
        if !granted {
            capturer.openSystemSettings()
        } else {
            Task { await refreshTargetWindows(autoSelectGame: true, focusSelected: false) }
        }
    }

    private func copyToClipboard(_ text: String, label: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        state.statusText = L10n.t("已复制\(label)", "Copied \(label)", state.language)
    }

    public func scanOnce(force: Bool, bypassCooldown: Bool) async {
        guard !state.isScanning else { return }
        guard capturer.hasPermission() else {
            state.hasScreenPermission = false
            state.statusText = ScreenCaptureError.permissionDenied.localizedDescription(state.language)
            return
        }
        state.hasScreenPermission = true

        if state.selectedWindowID == nil {
            await refreshTargetWindows(autoSelectGame: true, focusSelected: false)
        }
        guard let windowID = state.selectedWindowID else { return }

        state.isScanning = true
        defer { state.isScanning = false }
        let generation = activeScanGeneration

        let effectiveRegion: WindowCaptureRegion = {
            if case .fullWindow = state.captureRegion,
               let target = state.selectedWindow,
               target.isPlayfolioWebWindow {
                if let win = NSApp.windows.first(where: { $0.windowNumber == Int(windowID) }),
                   win.frame.height > 1 {
                    let titlebarHeight = max(0, win.frame.height - win.contentLayoutRect.height)
                    let hudBarHeight: CGFloat = 42.0
                    return WindowCaptureRegion.excludingTopChrome(
                        topChromePoints: titlebarHeight + hudBarHeight,
                        windowHeightPoints: win.frame.height
                    )
                }
                return WindowCaptureRegion.excludingTopChrome(
                    topChromePoints: 70.0,
                    windowHeightPoints: target.frame.height
                )
            }
            return state.captureRegion
        }()

        do {
            let image = try await capturer.captureWindow(windowID: windowID, region: effectiveRegion)
            guard generation == activeScanGeneration else { return }

            let frameFingerprint = Self.computeImageFingerprint(image)
            if !force {
                if frameFingerprint != 0 && frameFingerprint == lastFrameFingerprint {
                    return
                }
                // 600ms stability debounce: confirm frame stopped changing before running OCR & translation
                if frameFingerprint != pendingStableFingerprint {
                    pendingStableFingerprint = frameFingerprint
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled, generation == activeScanGeneration else { return }
                    let confirmImage = try await capturer.captureWindow(windowID: windowID, region: effectiveRegion)
                    let confirmFP = Self.computeImageFingerprint(confirmImage)
                    if confirmFP != frameFingerprint {
                        pendingStableFingerprint = confirmFP
                        return
                    }
                }
            }
            lastFrameFingerprint = frameFingerprint
            pendingStableFingerprint = frameFingerprint

            let result = try await ocrEngine.recognizeText(in: image, preset: state.preset)
            guard generation == activeScanGeneration else { return }
            state.lastOCRBadge = "\(result.elapsedMilliseconds) ms"

            if result.text.isEmpty {
                if force {
                    state.recognizedText = ""
                    state.translatedText = ""
                    state.translationError = ""
                    state.translationHint = ""
                    state.lastTranslationBadge = ""
                    state.statusText = L10n.t("未检测到文字（可点击「框选」缩小范围或点刷新重试）", "No text detected (try selecting a region or refreshing).", state.language)
                }
                return
            }

            if !force && Self.isNearDuplicate(result.text, lastRecognizedText) {
                return
            }
            lastRecognizedText = result.text
            state.recognizedText = result.text

            await translateCurrentText(result.text, ocrElapsedMs: result.elapsedMilliseconds, bypassCooldown: bypassCooldown)
        } catch {
            if let scError = error as? ScreenCaptureError {
                if case .permissionDenied = scError {
                    state.hasScreenPermission = false
                } else if case .windowNotFound = scError {
                    state.selectedWindowID = nil
                    detachParentWindow()
                }
                state.statusText = scError.localizedDescription(state.language)
            } else {
                state.statusText = error.localizedDescription
            }
        }
    }

    private func translateCurrentText(_ text: String, ocrElapsedMs: Int, bypassCooldown: Bool) async {
        // Immediately clear stale translation & errors so old output never lingers beneath new text.
        state.translatedText = ""
        state.translationError = ""
        state.translationHint = ""
        state.lastTranslationBadge = ""

        if let dictHit = await mtoolDictionary.lookup(text) {
            state.isTranslating = false
            state.translatedText = dictHit
            state.needsApplePackPrompt = false
            state.lastTranslationBadge = L10n.t("MTool 词典", "MTool Hit", state.language)
            state.statusText = L10n.t("已命中本地 MTool 词典", "Matched local MTool dictionary", state.language)
            return
        }

        let shouldTranslate = translationSettings.enableLiveOCRTranslation ||
            (translationSettings.engine == .customOpenAI && translationSettings.enableLiveFallback)
        guard shouldTranslate else {
            state.isTranslating = false
            state.needsApplePackPrompt = false
            return
        }

        // Skip sending requests when recognized text is already written in the target language.
        if AppleNativeTranslator.isPredominantlyTargetLanguage(text, target: state.targetLanguage) {
            state.isTranslating = false
            state.needsApplePackPrompt = false
            state.translationHint = L10n.t("当前原文已是目标语言，无需翻译。", "Text is already in the target language.", state.language)
            state.statusText = L10n.t("已跳过同语种翻译", "Skipped (same language)", state.language)
            return
        }

        state.isTranslating = true
        state.statusText = L10n.t("正在翻译...", "Translating...", state.language)
        do {
            let output = try await translator.translate(
                text,
                sourceOverride: state.preset.translationSourceLanguage,
                context: "Visual novel / RPG dialogue",
                bypassCooldown: bypassCooldown
            )
            state.isTranslating = false
            state.translatedText = output.text
            state.needsApplePackPrompt = output.needsApplePack
            let badge = output.engineUsed.localizedShortBadge(state.language)
            state.lastTranslationBadge = "\(badge) · \(output.elapsedMs) ms"
            if output.usedGoogleFallback {
                state.statusText = L10n.t("Apple 语言包未就绪，已回退至 Google 在线", "Apple pack missing · fell back to Google", state.language)
            } else {
                state.statusText = L10n.t("识别 \(ocrElapsedMs) ms · 翻译 \(output.elapsedMs) ms", "OCR \(ocrElapsedMs) ms · Tx \(output.elapsedMs) ms", state.language)
            }
        } catch HakuCore.TranslationError.appleLanguagePackNotInstalled {
            let concreteSrc = resolvedConcreteSource(for: text)
            if concreteSrc == state.targetLanguage {
                state.isTranslating = false
                state.translationHint = L10n.t("当前原文已是目标语言，无需翻译。", "Text is already in the target language.", state.language)
                return
            }
            if let srcLocale = concreteSrc.localeLanguage,
               let dstLocale = state.targetLanguage.localeLanguage {
                state.statusText = L10n.t("正在呼出 Apple 原生翻译会话...", "Starting Apple Native translation...", state.language)
                var cfg = TranslationSession.Configuration(source: srcLocale, target: dstLocale)
                cfg.invalidate()
                state.appleTaskMode = .translate(text, startTime: CFAbsoluteTimeGetCurrent())
                state.appleTaskConfiguration = cfg
            } else {
                state.isTranslating = false
                state.needsApplePackPrompt = true
                let msg = L10n.t("Apple 语言包未启用，请点击上方「启用」或「系统设置 ↗」。", "Apple language pack not installed.", state.language)
                state.translationError = msg
                state.statusText = msg
            }
        } catch {
            state.isTranslating = false
            let msg: String
            if let txError = error as? HakuCore.TranslationError {
                msg = txError.localizedMessage(state.language)
            } else {
                msg = error.localizedDescription
            }
            state.translationError = msg
            state.statusText = msg
        }
    }

    private static func isNearDuplicate(_ lhs: String, _ rhs: String) -> Bool {
        if lhs == rhs { return true }
        let a = lhs.filter { !$0.isWhitespace }
        let b = rhs.filter { !$0.isWhitespace }
        if a == b { return true }
        let maxLen = max(a.count, b.count)
        guard maxLen >= 10 else { return false }
        let common = zip(a, b).prefix { $0 == $1 }.count
        return Double(common) / Double(maxLen) > 0.94
    }

    private static func computeImageFingerprint(_ image: CGImage) -> UInt64 {
        let width = 16
        let height = 8
        var pixels = [UInt8](repeating: 0, count: width * height)
        guard let ctx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return 0
        }
        ctx.interpolationQuality = .low
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in pixels {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }
}

private struct SideBySideTranslatorView: View {
    @Bindable var state: OCROverlayState
    let onRefreshWindows: () -> Void
    let onSelectWindow: (CGWindowID) -> Void
    let onStartRegionSelection: () -> Void
    let onFlashRegionHighlight: () -> Void
    let onResetFullWindow: () -> Void
    let onToggleDock: (Bool) -> Void
    let onRefreshScan: () -> Void
    let onToggleAutoWatch: (Bool) -> Void
    let onChangePreset: (OCRLanguagePreset) -> Void
    let onChangeEngine: (OnlineTranslationEngine) -> Void
    let onChangeTarget: (TranslationLanguageCode) -> Void
    let onToggleLiveTranslation: (Bool) -> Void
    let onRequestApplePack: () -> Void
    let onApplePackPrepared: () -> Void
    let onAppleTranslationCompleted: (String, Int) -> Void
    let onAppleTranslationFailed: (String) -> Void
    let onCopyText: (String, String) -> Void
    let onRequestPermission: () -> Void
    let onClose: () -> Void

    private var lang: AppLanguage { state.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(spacing: 10) {
            // Single clean header bar: Window Picker + Region Select + Refresh + Auto + Settings Menu + Close
            HStack(spacing: 6) {
                Menu {
                    if state.availableWindows.isEmpty {
                        Text(t("暂无可选窗口", "No windows available"))
                    } else {
                        ForEach(state.availableWindows) { win in
                            let active = state.selectedWindowID == win.id
                            Button((active ? "✓  " : "    ") + win.displayLabel) {
                                onSelectWindow(win.id)
                            }
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    Divider()
                    Button(t("刷新窗口列表", "Refresh Windows")) {
                        onRefreshWindows()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: state.selectedWindow?.isGameSession == true ? "gamecontroller.fill" : "macwindow")
                            .font(.system(size: 10))
                            .foregroundStyle(state.selectedWindow?.isGameSession == true ? Color.green : Color.secondary)
                        Text(state.selectedWindow?.shortLabel ?? t("选择窗口", "Window"))
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .layoutPriority(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .help(t("选择目标窗口后将立即切焦并共进退", "Select a window to focus and track together"))

                if state.hasCustomRegion {
                    Menu {
                        Button(t("查看范围高亮", "Flash Highlight")) {
                            onFlashRegionHighlight()
                        }
                        Button(t("重新框选...", "Reselect Region...")) {
                            onStartRegionSelection()
                        }
                        Divider()
                        Button(t("恢复全窗口", "Reset to Full Window")) {
                            onResetFullWindow()
                        }
                    } label: {
                        Label(t("已选区", "Region"), systemImage: "crop")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    .fixedSize()
                    .help(t("已自定义识别区域（随窗口缩放同步），点击查看或重置", "Custom region active (tracks resize)"))
                } else {
                    Button {
                        onStartRegionSelection()
                    } label: {
                        Label(t("框选", "Area"), systemImage: "crop")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(state.selectedWindowID == nil)
                    .help(t("默认识别全窗口；点击可在目标窗口上直接框选区域", "Defaults to full window; click to drag-select a region on the target window"))
                }

                Button {
                    onRefreshScan()
                } label: {
                    if state.isScanning || state.isTranslating {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(state.isScanning)
                .help(t("刷新：立即重新识别并翻译", "Refresh: re-scan & translate now"))

                Toggle(t("自动", "Auto"), isOn: Binding(
                    get: { state.autoWatch },
                    set: { onToggleAutoWatch($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .help(t("画面变化并稳定 600ms 后自动识别", "Auto-scans after the window stabilizes for 600ms"))

                Menu {
                    Menu(t("识别语言", "Source Language")) {
                        ForEach(OCRLanguagePreset.allCases) { preset in
                            let active = state.preset == preset
                            Button((active ? "✓  " : "    ") + preset.localizedDisplayName(lang)) {
                                onChangePreset(preset)
                            }
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    Menu(t("目标语言", "Target Language")) {
                        ForEach(TranslationLanguageCode.targetCases) { target in
                            let active = state.targetLanguage == target
                            Button((active ? "✓  " : "    ") + target.localizedName(lang)) {
                                onChangeTarget(target)
                            }
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    Menu(t("翻译引擎", "Translation Engine")) {
                        ForEach(OnlineTranslationEngine.allCases) { eng in
                            let active = state.engine == eng
                            Button((active ? "✓  " : "    ") + eng.localizedTitle(lang)) {
                                onChangeEngine(eng)
                            }
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    Divider()
                    Button((state.liveTranslationEnabled ? "✓  " : "    ") + t("自动翻译", "Auto-Translate")) {
                        onToggleLiveTranslation(!state.liveTranslationEnabled)
                    }
                    Button((state.dockToGame ? "✓  " : "    ") + t("贴边跟随目标窗口", "Dock Beside Window")) {
                        onToggleDock(!state.dockToGame)
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .medium))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help(t("语言、引擎与贴边设置", "Language, engine & docking options"))

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 2)
                .help(t("关闭实时翻译窗 (⇧⌘T)", "Close Live Translator (⇧⌘T)"))
            }

            if !state.hasScreenPermission {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                    Text(t("需要屏幕录制权限以读取窗口", "Screen Recording needed"))
                        .font(.caption2)
                        .lineLimit(1)
                    Spacer()
                    Button(t("开启", "Grant")) {
                        onRequestPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            // Box 1: Original Text
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(t("原文", "ORIGINAL"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    if !state.lastOCRBadge.isEmpty {
                        Text(state.lastOCRBadge)
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Button {
                        onCopyText(state.recognizedText, t("原文", "original"))
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .disabled(state.recognizedText.isEmpty)
                    .help(t("复制原文", "Copy original"))
                }

                ScrollView {
                    if state.recognizedText.isEmpty {
                        Text(t("选择窗口并点击右上角刷新，或开启「自动」...", "Pick a window and press Refresh, or enable Auto..."))
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(state.recognizedText)
                            .font(.system(size: 13))
                            .foregroundStyle(.primary.opacity(0.90))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .padding(11)
            .frame(maxWidth: .infinity, minHeight: 82, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            // Box 2: Translated Text
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(t("译文", "TRANSLATED"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                    if !state.lastTranslationBadge.isEmpty {
                        Text(state.lastTranslationBadge)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                    Spacer()
                    Button {
                        onCopyText(state.translatedText, t("译文", "translation"))
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .disabled(state.translatedText.isEmpty)
                    .help(t("复制译文", "Copy translation"))
                }

                ScrollView {
                    if state.isTranslating {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(t("正在翻译...", "Translating..."))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else if !state.translationError.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(state.translationError)
                                .font(.callout)
                                .foregroundStyle(.red)
                                .textSelection(.enabled)
                            HStack(spacing: 6) {
                                Button(t("重试", "Retry")) {
                                    onRefreshScan()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.mini)

                                if state.needsApplePackPrompt {
                                    Button {
                                        onRequestApplePack()
                                    } label: {
                                        if state.isPreparingApplePack {
                                            ProgressView().controlSize(.mini)
                                        } else {
                                            Text(t("启用语言包", "Enable Pack"))
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .disabled(state.isPreparingApplePack)

                                    Button(t("系统设置 ↗", "Settings ↗")) {
                                        if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") {
                                            NSWorkspace.shared.open(url)
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else if !state.translationHint.isEmpty {
                        Text(state.translationHint)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if state.translatedText.isEmpty {
                        Text(t("译文将实时显示在此处...", "Translated text appears here..."))
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(state.translatedText)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .padding(11)
            .frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if !state.statusText.isEmpty {
                Text(state.statusText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .translationTask(state.appleTaskConfiguration) { session in
            let mode = await MainActor.run { state.appleTaskMode }
            guard let mode else {
                await MainActor.run {
                    state.isPreparingApplePack = false
                    state.isTranslating = false
                    state.appleTaskConfiguration = nil
                }
                return
            }
            let canDownload = session.canRequestDownloads
            switch mode {
            case .prepareOnly:
                do {
                    try await session.prepareTranslation()
                    await MainActor.run {
                        onApplePackPrepared()
                    }
                } catch {
                    let detail = error.localizedDescription
                    await MainActor.run {
                        let prefix = canDownload
                            ? L10n.t("未能自动下载语言包", "Could not download pack", state.language)
                            : L10n.t("当前浮窗无法弹出系统下载框", "Panel cannot present download prompt", state.language)
                        onAppleTranslationFailed("\(prefix)（\(detail)），" + L10n.t("请点「系统设置 ↗」手动安装。", "open System Settings ↗.", state.language))
                    }
                }

            case .translate(let text, let start):
                do {
                    let response = try await session.translate(text)
                    let elapsedMs = max(1, Int(((CFAbsoluteTimeGetCurrent() - start) * 1000).rounded()))
                    await MainActor.run {
                        onAppleTranslationCompleted(response.targetText, elapsedMs)
                    }
                } catch {
                    let detail = error.localizedDescription
                    await MainActor.run {
                        let prefix = canDownload
                            ? L10n.t("Apple 语言包未就绪", "Apple language pack not ready", state.language)
                            : L10n.t("Apple 语言包尚未安装", "Apple language pack not installed", state.language)
                        onAppleTranslationFailed("\(prefix)（\(detail)），" + L10n.t("请点「启用语言包」或「系统设置 ↗」。", "click Enable Pack or System Settings ↗.", state.language))
                    }
                }
            }
        }
    }
}
