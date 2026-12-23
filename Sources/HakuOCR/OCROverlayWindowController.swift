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
    public var regionPreset: CaptureRegionPreset = .dialogueBottom
    public var dockToGame: Bool = true
    public var availableWindows: [CaptureTargetWindow] = []
    public var selectedWindowID: CGWindowID?
    public var needsApplePackPrompt: Bool = false
    public var isPreparingApplePack: Bool = false
    public var appleTaskConfiguration: TranslationSession.Configuration?
    public var appleTaskMode: OCROverlayAppleTaskMode?
    public var recognizedText: String = ""
    public var translatedText: String = ""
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
}

@MainActor
public final class OCROverlayWindowController: NSWindowController, NSWindowDelegate {
    public let state = OCROverlayState()
    public var onVisibilityChanged: ((Bool) -> Void)?
    public var onSettingsMutated: ((TranslationSettings) -> Void)?

    private let ocrEngine = LocalOCREngine()
    private let capturer = ScreenRegionCapturer()
    private let mtoolDictionary: MToolDictionary
    private let activeGameWindowHintsProvider: () -> (pids: Set<pid_t>, webWindowNumbers: Set<Int>)
    private var translator: UnifiedOnlineTranslator
    private var translationSettings: TranslationSettings
    private var watchTask: Task<Void, Never>?
    private var dockFollowTask: Task<Void, Never>?
    private var lastRecognizedHash: String = ""
    private var lastFrameFingerprint: UInt64 = 0
    private var lastDockedGameFrame: CGRect = .zero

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

        let panel = NSPanel(
            contentRect: NSRect(x: 240, y: 180, width: 344, height: 430),
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = L10n.t("\(PlayfolioBrand.name) 实时翻译", "\(PlayfolioBrand.name) Live Translator", language)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 290, height: 280)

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
                Task { await self?.refreshTargetWindows(autoSelectGame: false) }
            },
            onSelectWindow: { [weak self] windowID in
                self?.selectTargetWindow(windowID)
            },
            onChangeRegion: { [weak self] region in
                self?.applyRegionPreset(region)
            },
            onToggleDock: { [weak self] enabled in
                self?.setDockToGame(enabled)
            },
            onScanOnce: { [weak self] in
                Task { await self?.scanOnce(force: true) }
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
                    await self.scanOnce(force: true)
                }
            },
            onAppleTranslationCompleted: { [weak self] translatedText, elapsedMs in
                guard let self else { return }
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
                self.state.isPreparingApplePack = false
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
        panel.contentViewController = hostingController
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func updateAppearance(_ appearance: NSAppearance?) {
        window?.appearance = appearance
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
            "选择游戏窗口后自动按比例识字，移动或缩放窗口均自动同步。",
            "Bind a game window to translate seamlessly — moving or resizing tracks automatically.",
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

    private func selectTargetWindow(_ windowID: CGWindowID) {
        state.selectedWindowID = windowID
        lastRecognizedHash = ""
        lastFrameFingerprint = 0
        lastDockedGameFrame = .zero
        if state.dockToGame {
            dockBesideBoundWindow(windowID: windowID, force: true)
        }
        Task { await scanOnce(force: true) }
    }

    private func applyRegionPreset(_ region: CaptureRegionPreset) {
        state.regionPreset = region
        lastRecognizedHash = ""
        lastFrameFingerprint = 0
        if state.selectedWindowID != nil {
            Task { await scanOnce(force: true) }
        }
    }

    private func setDockToGame(_ enabled: Bool) {
        state.dockToGame = enabled
        lastDockedGameFrame = .zero
        if enabled {
            if let wid = state.selectedWindowID {
                dockBesideBoundWindow(windowID: wid, force: true)
            }
            startDockFollowLoop()
        } else {
            stopDockFollowLoop()
        }
    }

    private func applyPreset(_ newPreset: OCRLanguagePreset) {
        state.preset = newPreset
        translationSettings.sourceLanguage = newPreset.translationSourceLanguage
        lastRecognizedHash = ""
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
                await translateCurrentText(state.recognizedText, ocrElapsedMs: 0)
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
                await translateCurrentText(state.recognizedText, ocrElapsedMs: 0)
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
        guard let window else { return }
        if window.isVisible && window.occlusionState.contains(.visible) {
            hide()
        } else {
            state.hasScreenPermission = capturer.hasPermission()
            positionWindowOnActiveScreen(window, anchorWindow: anchorWindow)
            window.orderFrontRegardless()
            if NSApp.isActive {
                window.makeKeyAndOrderFront(nil)
            }
            onVisibilityChanged?(true)
            if state.dockToGame {
                startDockFollowLoop()
            }
            Task {
                await refreshTargetWindows(autoSelectGame: true)
            }
        }
    }

    public func hide() {
        setAutoWatch(false)
        stopDockFollowLoop()
        window?.orderOut(nil)
        onVisibilityChanged?(false)
    }

    public func windowWillClose(_ notification: Notification) {
        setAutoWatch(false)
        stopDockFollowLoop()
        onVisibilityChanged?(false)
    }

    public func refreshTargetWindows(autoSelectGame: Bool) async {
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
               list.contains(where: { $0.id == existing }) {
                if state.dockToGame {
                    dockBesideBoundWindow(windowID: existing, force: false)
                }
                return
            }
            if autoSelectGame, let best = list.first(where: \.isGameSession) ?? list.first {
                state.selectedWindowID = best.id
                lastDockedGameFrame = .zero
                if state.dockToGame {
                    dockBesideBoundWindow(windowID: best.id, force: true)
                }
                state.statusText = L10n.t(
                    "已自动绑定：\(best.displayLabel)",
                    "Bound: \(best.displayLabel)",
                    state.language
                )
            } else if list.isEmpty {
                state.selectedWindowID = nil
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
        let gap: CGFloat = 8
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
                guard let self, self.state.dockToGame, let wid = self.state.selectedWindowID else { continue }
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
        if enabled {
            watchTask = Task { [weak self] in
                while !Task.isCancelled {
                    await self?.scanOnce(force: false)
                    try? await Task.sleep(for: .milliseconds(1000))
                }
            }
        }
    }

    private func requestPermission() {
        let granted = capturer.requestPermission()
        state.hasScreenPermission = granted
        if !granted {
            capturer.openSystemSettings()
        } else {
            Task { await refreshTargetWindows(autoSelectGame: true) }
        }
    }

    private func copyToClipboard(_ text: String, label: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        state.statusText = L10n.t("已复制\(label)", "Copied \(label)", state.language)
    }

    public func scanOnce(force: Bool) async {
        guard !state.isScanning else { return }
        guard capturer.hasPermission() else {
            state.hasScreenPermission = false
            state.statusText = ScreenCaptureError.permissionDenied.localizedDescription(state.language)
            return
        }
        state.hasScreenPermission = true

        if state.selectedWindowID == nil {
            await refreshTargetWindows(autoSelectGame: true)
        }
        guard let windowID = state.selectedWindowID else { return }

        state.isScanning = true
        defer { state.isScanning = false }

        do {
            let image = try await capturer.captureWindow(windowID: windowID, region: state.regionPreset)

            // Skip Vision OCR & translation inference when static game pixels haven't changed
            let frameFingerprint = Self.computeImageFingerprint(image)
            if !force && frameFingerprint != 0 && frameFingerprint == lastFrameFingerprint {
                return
            }
            lastFrameFingerprint = frameFingerprint

            let result = try await ocrEngine.recognizeText(in: image, preset: state.preset)
            state.lastOCRBadge = "\(result.elapsedMilliseconds) ms"

            if result.text.isEmpty {
                if force {
                    state.recognizedText = ""
                    state.translatedText = ""
                    state.lastTranslationBadge = ""
                    state.statusText = L10n.t(
                        "当前区域未检测到文字（可尝试切换「下半屏」或「全画面」）",
                        "No text detected (try Lower Half or Full Window).",
                        state.language
                    )
                }
                return
            }

            if !force && result.text == lastRecognizedHash {
                return
            }
            lastRecognizedHash = result.text
            state.recognizedText = result.text

            await translateCurrentText(result.text, ocrElapsedMs: result.elapsedMilliseconds)
        } catch {
            if let scError = error as? ScreenCaptureError {
                if case .permissionDenied = scError {
                    state.hasScreenPermission = false
                } else if case .windowNotFound = scError {
                    state.selectedWindowID = nil
                }
                state.statusText = scError.localizedDescription(state.language)
            } else {
                state.statusText = error.localizedDescription
            }
        }
    }

    private func translateCurrentText(_ text: String, ocrElapsedMs: Int) async {
        if let dictHit = await mtoolDictionary.lookup(text) {
            state.translatedText = dictHit
            state.needsApplePackPrompt = false
            state.lastTranslationBadge = L10n.t("MTool 词典", "MTool Hit", state.language)
            state.statusText = L10n.t("已命中本地 MTool 词典", "Matched local MTool dictionary", state.language)
            return
        }

        let shouldTranslate = translationSettings.enableLiveOCRTranslation ||
            (translationSettings.engine == .customOpenAI && translationSettings.enableLiveFallback)
        guard shouldTranslate else {
            state.translatedText = ""
            state.lastTranslationBadge = ""
            state.needsApplePackPrompt = false
            return
        }

        state.statusText = L10n.t("正在翻译...", "Translating...", state.language)
        do {
            let output = try await translator.translate(
                text,
                sourceOverride: state.preset.translationSourceLanguage,
                context: "Visual novel / RPG dialogue"
            )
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
                state.translatedText = text
                state.lastTranslationBadge = L10n.t("同语种", "Same lang", state.language)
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
                state.needsApplePackPrompt = true
                state.statusText = L10n.t("Apple 语言包未启用，请点击上方「启用语言包」。", "Apple language pack not installed.", state.language)
            }
        } catch {
            if let txError = error as? HakuCore.TranslationError {
                state.statusText = txError.localizedMessage(state.language)
            } else {
                state.statusText = error.localizedDescription
            }
        }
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
    let onChangeRegion: (CaptureRegionPreset) -> Void
    let onToggleDock: (Bool) -> Void
    let onScanOnce: () -> Void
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
            // Row 1: Window Binding + Region + Dock + Close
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
                    HStack(spacing: 4) {
                        Image(systemName: state.selectedWindow?.isGameSession == true ? "gamecontroller.fill" : "macwindow")
                            .font(.system(size: 10))
                            .foregroundStyle(state.selectedWindow?.isGameSession == true ? Color.green : Color.secondary)
                        Text(state.selectedWindow?.displayLabel ?? t("选择游戏窗口", "Bind Window"))
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .help(t("绑定游戏窗口（移动、放大、缩小均自动同步）", "Bind target window (tracks move & resize automatically)"))

                Menu {
                    ForEach(CaptureRegionPreset.allCases) { region in
                        let active = state.regionPreset == region
                        Button((active ? "✓  " : "    ") + region.localizedTitle(lang)) {
                            onChangeRegion(region)
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                } label: {
                    Text(state.regionPreset.shortLabel(lang))
                        .font(.caption2.weight(.semibold))
                }
                .fixedSize()
                .help(t("按比例选择识别区域（随窗口缩放自动同步）", "Proportional capture region inside the bound window"))

                Button {
                    onToggleDock(!state.dockToGame)
                } label: {
                    Image(systemName: state.dockToGame ? "sidebar.right" : "rectangle.on.rectangle")
                        .font(.system(size: 11))
                        .foregroundStyle(state.dockToGame ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.glass)
                .controlSize(.small)
                .help(state.dockToGame ? t("已开启贴边跟随游戏窗口", "Docked beside game window") : t("已解除贴边跟随", "Free-floating"))

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.glass)
                .controlSize(.small)
                .help(t("关闭实时翻译窗 (⇧⌘T)", "Close Live Translator (⇧⌘T)"))
            }

            // Row 2: Scan + Auto + Source -> Target + Engine
            HStack(spacing: 6) {
                Button {
                    onScanOnce()
                } label: {
                    Label(t("识别", "Scan"), systemImage: "text.viewfinder")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.glassProminent)
                .controlSize(.small)
                .disabled(state.isScanning)

                Toggle(t("自动", "Auto"), isOn: Binding(
                    get: { state.autoWatch },
                    set: { onToggleAutoWatch($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)

                Spacer(minLength: 2)

                Menu {
                    ForEach(OCRLanguagePreset.allCases) { preset in
                        let active = state.preset == preset
                        Button((active ? "✓  " : "    ") + preset.localizedDisplayName(lang)) {
                            onChangePreset(preset)
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                } label: {
                    Text(state.preset.shortLabel(lang))
                        .font(.caption2.weight(.semibold))
                }
                .fixedSize()

                Image(systemName: "arrow.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)

                Menu {
                    ForEach(TranslationLanguageCode.targetCases) { target in
                        let active = state.targetLanguage == target
                        Button((active ? "✓  " : "    ") + target.localizedName(lang)) {
                            onChangeTarget(target)
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                } label: {
                    Text(state.targetLanguage.shortLabel(lang))
                        .font(.caption2.weight(.semibold))
                }
                .fixedSize()

                Menu {
                    ForEach(OnlineTranslationEngine.allCases) { eng in
                        let active = state.engine == eng
                        Button((active ? "✓  " : "    ") + eng.localizedTitle(lang)) {
                            onChangeEngine(eng)
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                    Divider()
                    Button((state.liveTranslationEnabled ? "✓  " : "    ") + t("自动翻译开关", "Auto-Translate")) {
                        onToggleLiveTranslation(!state.liveTranslationEnabled)
                    }
                } label: {
                    Image(systemName: state.engine.systemImage)
                        .font(.system(size: 11))
                }
                .fixedSize()
                .help(state.engine.localizedTitle(lang))
            }

            if !state.hasScreenPermission {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                    Text(t("需要屏幕录制权限以无感读取窗口", "Screen Recording needed"))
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

            if state.needsApplePackPrompt {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(.orange)
                    Text(t("Apple 语言包未就绪", "Apple pack missing"))
                        .font(.caption2)
                        .lineLimit(1)
                    Spacer()
                    Button(t("系统设置 ↗", "Settings ↗")) {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Button {
                        onRequestApplePack()
                    } label: {
                        if state.isPreparingApplePack {
                            ProgressView().controlSize(.mini)
                        } else {
                            Text(t("启用", "Enable"))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .disabled(state.isPreparingApplePack)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            // Box 1: Original Text (Clean LocalOCR-style Card)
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
                        Text(t("绑定窗口后点击「识别」或开启「自动」...", "Bind a window and click Scan or enable Auto..."))
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(state.recognizedText)
                            .font(.system(size: 13))
                            .foregroundStyle(.primary.opacity(0.88))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .padding(11)
            .frame(maxWidth: .infinity, minHeight: 82, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Box 2: Translated Text (Clean LocalOCR-style Prominent Card)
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
                    if state.translatedText.isEmpty {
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
            .background(Color.accentColor.opacity(0.065), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(0.22), lineWidth: 1)
            )

            Text(state.statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(6)
        .translationTask(state.appleTaskConfiguration) { session in
            let mode = await MainActor.run { state.appleTaskMode }
            guard let mode else {
                await MainActor.run {
                    state.isPreparingApplePack = false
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
                        onAppleTranslationFailed("\(prefix)（\(detail)），" + L10n.t("请点「启用」或「系统设置 ↗」。", "click Enable or System Settings ↗.", state.language))
                    }
                }
            }
        }
    }
}
