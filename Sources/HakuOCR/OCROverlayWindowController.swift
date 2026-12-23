import AppKit
import HakuCore
import SwiftUI
@preconcurrency import Translation

@MainActor
@Observable
public final class OCROverlayState {
    public var preset: OCRLanguagePreset = .japanese
    public var engine: OnlineTranslationEngine = .appleNative
    public var targetLanguage: TranslationLanguageCode = .zhHans
    public var liveTranslationEnabled: Bool = true
    public var subtitleOnlyMode: Bool = false
    public var needsApplePackPrompt: Bool = false
    public var isPreparingApplePack: Bool = false
    public var applePackSetupConfiguration: TranslationSession.Configuration?
    public var recognizedText: String = ""
    public var translatedText: String = ""
    public var statusText: String = ""
    public var isScanning: Bool = false
    public var autoWatch: Bool = false
    public var hasScreenPermission: Bool = true
    public var lastElapsedMs: Int = 0
    public var language: AppLanguage = .system
}

@MainActor
public final class OCROverlayWindowController: NSWindowController, NSWindowDelegate {
    public let state = OCROverlayState()
    public var onVisibilityChanged: ((Bool) -> Void)?
    public var onSettingsMutated: ((TranslationSettings) -> Void)?

    private let ocrEngine = LocalOCREngine()
    private let capturer = ScreenRegionCapturer()
    private let mtoolDictionary: MToolDictionary
    private var translator: UnifiedOnlineTranslator
    private var translationSettings: TranslationSettings
    private var watchTask: Task<Void, Never>?
    private var lastRecognizedHash: String = ""
    private var lastFrameFingerprint: UInt64 = 0
    private var viewfinderFrameInWindow: CGRect = .zero

    public init(
        mtoolDictionary: MToolDictionary,
        translationSettings: TranslationSettings,
        language: AppLanguage = .system
    ) {
        self.mtoolDictionary = mtoolDictionary
        self.translationSettings = translationSettings
        self.translator = UnifiedOnlineTranslator(settings: translationSettings)

        let panel = NSPanel(
            contentRect: NSRect(x: 240, y: 180, width: 640, height: 350),
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = L10n.t("\(PlayfolioBrand.name) 本地 OCR 与实时翻译", "\(PlayfolioBrand.name) Local OCR & Live Translator", language)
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
        panel.minSize = NSSize(width: 480, height: 220)

        super.init(window: panel)
        panel.delegate = self

        state.language = language
        state.engine = translationSettings.engine
        state.targetLanguage = translationSettings.targetLanguageCode
        state.liveTranslationEnabled = translationSettings.enableLiveOCRTranslation
        state.preset = Self.preset(for: translationSettings.sourceLanguage)
        state.statusText = Self.defaultIdleStatus(language)
        state.hasScreenPermission = capturer.hasPermission()

        let rootView = OCROverlayView(
            state: state,
            onViewfinderFrameChange: { [weak self] frame in
                self?.viewfinderFrameInWindow = frame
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
                self.state.applePackSetupConfiguration = nil
                Task {
                    await self.translator.invalidateAppleSessions()
                    await self.scanOnce(force: true)
                }
            },
            onCopy: { [weak self] in
                self?.copyOutput()
            },
            onRequestPermission: { [weak self] in
                self?.requestPermission()
            },
            onClose: { [weak self] in
                self?.setAutoWatch(false)
                self?.window?.orderOut(nil)
                self?.onVisibilityChanged?(false)
            }
        )
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = hostingController
    }

    public func updateAppearance(_ appearance: NSAppearance?) {
        window?.appearance = appearance
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func preset(for source: TranslationLanguageCode) -> OCRLanguagePreset {
        switch source {
        case .japanese, .auto: return .japanese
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
        window?.title = L10n.t("\(PlayfolioBrand.name) 本地 OCR 与实时翻译", "\(PlayfolioBrand.name) Local OCR & Live Translator", lang)
        if state.statusText.isEmpty || state.statusText == prevDefaultZh || state.statusText == prevDefaultEn {
            state.statusText = Self.defaultIdleStatus(lang)
        }
    }

    private static func defaultIdleStatus(_ lang: AppLanguage) -> String {
        L10n.t(
            "将半透明取景框拖到任意游戏对话框上方即可识别。",
            "Drag the translucent viewfinder over any game dialogue box.",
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
                await scanOnce(force: true)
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
                await scanOnce(force: true)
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
        guard let src = state.preset.translationSourceLanguage.localeLanguage,
              let dst = state.targetLanguage.localeLanguage else { return }
        state.isPreparingApplePack = true
        state.statusText = L10n.t("正在调用系统语言包下载...", "Requesting macOS language pack...", state.language)
        var config = TranslationSession.Configuration(source: src, target: dst)
        config.invalidate()
        state.applePackSetupConfiguration = config
    }

    public func toggleVisibility(relativeTo anchorWindow: NSWindow? = nil) {
        guard let window else { return }
        if window.isVisible && window.occlusionState.contains(.visible) {
            setAutoWatch(false)
            window.orderOut(nil)
            onVisibilityChanged?(false)
        } else {
            state.hasScreenPermission = capturer.hasPermission()
            positionWindowOnActiveScreen(window, anchorWindow: anchorWindow)
            window.orderFrontRegardless()
            if NSApp.isActive {
                window.makeKeyAndOrderFront(nil)
            }
            onVisibilityChanged?(true)
        }
    }

    public func windowWillClose(_ notification: Notification) {
        setAutoWatch(false)
        onVisibilityChanged?(false)
    }

    private func positionWindowOnActiveScreen(_ panel: NSWindow, anchorWindow: NSWindow?) {
        let anchor = anchorWindow ?? NSApp.keyWindow ?? NSApp.mainWindow
        let targetScreen = anchor?.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = targetScreen?.visibleFrame else { return }

        var frame = panel.frame
        if let anchor, anchor.screen == targetScreen {
            frame.origin.x = anchor.frame.midX - (frame.width / 2)
            frame.origin.y = anchor.frame.minY + 36
        } else {
            frame.origin.x = visible.midX - (frame.width / 2)
            frame.origin.y = visible.midY - (frame.height / 2)
        }

        frame.origin.x = max(visible.minX + 12, min(frame.origin.x, visible.maxX - frame.width - 12))
        frame.origin.y = max(visible.minY + 12, min(frame.origin.y, visible.maxY - frame.height - 12))
        panel.setFrame(frame, display: true)
    }

    private func setAutoWatch(_ enabled: Bool) {
        state.autoWatch = enabled
        watchTask?.cancel()
        watchTask = nil
        if enabled {
            watchTask = Task { [weak self] in
                while !Task.isCancelled {
                    await self?.scanOnce(force: false)
                    try? await Task.sleep(for: .milliseconds(1200))
                }
            }
        }
    }

    private func requestPermission() {
        let granted = capturer.requestPermission()
        state.hasScreenPermission = granted
        if !granted {
            capturer.openSystemSettings()
        }
    }

    private func copyOutput() {
        let text = state.translatedText.isEmpty ? state.recognizedText : state.translatedText
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        state.statusText = L10n.t("已复制到剪贴板", "Copied to clipboard", state.language)
    }

    public func scanOnce(force: Bool) async {
        guard let window, !state.isScanning else { return }
        state.isScanning = true
        defer { state.isScanning = false }

        let contentFrame = window.contentView?.frame ?? window.frame
        let vf = viewfinderFrameInWindow
        let captureRectInContent: CGRect
        if vf.width > 20 && vf.height > 20 {
            captureRectInContent = CGRect(
                x: vf.minX,
                y: contentFrame.height - vf.maxY,
                width: vf.width,
                height: vf.height
            )
        } else {
            captureRectInContent = CGRect(
                x: 0,
                y: contentFrame.height * 0.45,
                width: contentFrame.width,
                height: contentFrame.height * 0.55
            )
        }
        let screenRect = window.convertToScreen(captureRectInContent)

        do {
            let image = try await capturer.capture(
                appKitScreenRect: screenRect,
                excludingWindowNumber: window.windowNumber
            )
            state.hasScreenPermission = true

            // Skip Vision OCR & translation inference entirely when static dialogue pixels haven't changed
            let frameFingerprint = Self.computeImageFingerprint(image)
            if !force && frameFingerprint != 0 && frameFingerprint == lastFrameFingerprint {
                return
            }
            lastFrameFingerprint = frameFingerprint

            let result = try await ocrEngine.recognizeText(in: image, preset: state.preset)
            state.lastElapsedMs = result.elapsedMilliseconds

            if result.text.isEmpty {
                if force {
                    state.recognizedText = ""
                    state.translatedText = ""
                    state.statusText = L10n.t(
                        "未检测到文字 (\(result.elapsedMilliseconds) ms)",
                        "No text detected (\(result.elapsedMilliseconds) ms)",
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
            state.statusText = L10n.t(
                "Vision 识别 · \(result.elapsedMilliseconds) ms",
                "Vision OCR · \(result.elapsedMilliseconds) ms",
                state.language
            )

            if let dictHit = await mtoolDictionary.lookup(result.text) {
                state.translatedText = dictHit
                state.needsApplePackPrompt = false
                state.statusText = L10n.t(
                    "Vision \(result.elapsedMilliseconds) ms · 已命中 MTool 词典",
                    "Vision \(result.elapsedMilliseconds) ms · MTool Hit",
                    state.language
                )
                return
            }

            let shouldTranslate = translationSettings.enableLiveOCRTranslation ||
                (translationSettings.engine == .customOpenAI && translationSettings.enableLiveFallback)
            if shouldTranslate {
                state.statusText = L10n.t(
                    "Vision \(result.elapsedMilliseconds) ms · 正在翻译...",
                    "Vision \(result.elapsedMilliseconds) ms · Translating...",
                    state.language
                )
                let output = try await translator.translate(
                    result.text,
                    sourceOverride: state.preset.translationSourceLanguage,
                    context: "Visual novel / RPG dialogue"
                )
                state.translatedText = output.text
                state.needsApplePackPrompt = output.needsApplePack
                let badge = output.engineUsed.localizedShortBadge(state.language)
                if output.usedGoogleFallback {
                    state.statusText = L10n.t(
                        "Vision \(result.elapsedMilliseconds) ms · \(badge) \(output.elapsedMs) ms（Apple 语言包未就绪，已自动回退）",
                        "Vision \(result.elapsedMilliseconds) ms · \(badge) \(output.elapsedMs) ms (Apple pack missing · fallback)",
                        state.language
                    )
                } else {
                    state.statusText = L10n.t(
                        "Vision \(result.elapsedMilliseconds) ms · \(badge) \(output.elapsedMs) ms",
                        "Vision \(result.elapsedMilliseconds) ms · \(badge) \(output.elapsedMs) ms",
                        state.language
                    )
                }
            } else {
                state.translatedText = ""
                state.needsApplePackPrompt = false
            }
        } catch HakuCore.TranslationError.appleLanguagePackNotInstalled {
            state.needsApplePackPrompt = true
            state.statusText = L10n.t(
                "Apple 系统翻译语言包未启用，请点击上方「启用语言包」或切至 Google 在线",
                "Apple language pack not installed. Click Enable Pack above or switch to Google.",
                state.language
            )
        } catch {
            if let scError = error as? ScreenCaptureError, case .permissionDenied = scError {
                state.hasScreenPermission = false
            }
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

        // FNV-1a 64-bit hash over 128 luminance samples
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in pixels {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }
}

private struct OCROverlayView: View {
    @Bindable var state: OCROverlayState
    let onViewfinderFrameChange: (CGRect) -> Void
    let onScanOnce: () -> Void
    let onToggleAutoWatch: (Bool) -> Void
    let onChangePreset: (OCRLanguagePreset) -> Void
    let onChangeEngine: (OnlineTranslationEngine) -> Void
    let onChangeTarget: (TranslationLanguageCode) -> Void
    let onToggleLiveTranslation: (Bool) -> Void
    let onRequestApplePack: () -> Void
    let onApplePackPrepared: () -> Void
    let onCopy: () -> Void
    let onRequestPermission: () -> Void
    let onClose: () -> Void

    private var lang: AppLanguage { state.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.accentColor.opacity(state.subtitleOnlyMode ? 0.03 : 0.07))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    state.autoWatch ? Color.accentColor : Color.white.opacity(state.subtitleOnlyMode ? 0.45 : 0.78),
                                    style: StrokeStyle(lineWidth: state.subtitleOnlyMode ? 1.5 : 2, dash: [7, 4])
                                )
                        )

                    if !state.subtitleOnlyMode {
                        Text(state.autoWatch ? t("自动监听 · OCR", "AUTO WATCH · OCR") : t("取景识别区", "CAPTURE ZONE"))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .glassEffect(.regular, in: Capsule())
                            .padding(10)
                    }
                }
                .onAppear {
                    onViewfinderFrameChange(geo.frame(in: .named("overlayRoot")))
                }
                .onChange(of: geo.size) { _, _ in
                    onViewfinderFrameChange(geo.frame(in: .named("overlayRoot")))
                }
            }
            .frame(minHeight: state.subtitleOnlyMode ? 70 : 100)
            .padding(.horizontal, 8)
            .padding(.top, 8)

            GlassEffectContainer(spacing: 8) {
                VStack(alignment: .leading, spacing: state.subtitleOnlyMode ? 6 : 9) {
                    HStack(spacing: 6) {
                        // Source OCR language -> Target language compact menus with visible checkmarks
                        Menu {
                            ForEach(OCRLanguagePreset.allCases) { preset in
                                let active = state.preset == preset
                                Button((active ? "✓  " : "    ") + preset.displayName) {
                                    onChangePreset(preset)
                                }
                                .accessibilityAddTraits(active ? .isSelected : [])
                            }
                        } label: {
                            Text(state.preset.shortLabel(lang))
                                .font(.caption.weight(.semibold))
                        }
                        .fixedSize()
                        .help(t("识别语言（源语言）", "OCR source language"))

                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .bold))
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
                                .font(.caption.weight(.semibold))
                        }
                        .fixedSize()
                        .help(t("翻译目标语言", "Target translation language"))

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
                            HStack(spacing: 4) {
                                Image(systemName: state.engine.systemImage)
                                    .font(.system(size: 10))
                                Text(state.engine.localizedShortBadge(lang))
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                        }
                        .fixedSize()
                        .help(t("切换在线实时翻译引擎", "Switch online live translation engine"))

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

                        Spacer(minLength: 4)

                        Button {
                            state.subtitleOnlyMode.toggle()
                        } label: {
                            Image(systemName: state.subtitleOnlyMode ? "rectangle.expand.vertical" : "captions.bubble")
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .help(state.subtitleOnlyMode
                            ? t("切换回双栏对照视图", "Switch to dual-pane view")
                            : t("切换为简洁字幕条", "Switch to compact subtitle bar"))

                        if !state.hasScreenPermission {
                            Button(t("权限", "Perm")) {
                                onRequestPermission()
                            }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                            .tint(.orange)
                        }

                        Button {
                            onCopy()
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .help(t("复制识别或翻译结果", "Copy recognized/translated text"))

                        Button {
                            onClose()
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .help(t("关闭 OCR 浮窗 (⇧⌘T)", "Close OCR overlay (⇧⌘T)"))
                    }

                    if state.needsApplePackPrompt {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(.orange)
                            Text(t(
                                "Apple 语言包（\(state.preset.shortLabel(lang)) → \(state.targetLanguage.shortLabel(lang))）未安装",
                                "Apple pack (\(state.preset.shortLabel(lang)) → \(state.targetLanguage.shortLabel(lang))) not installed"
                            ))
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
                                    Text(t("启用语言包", "Enable Pack"))
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                            .disabled(state.isPreparingApplePack)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }

                    if state.subtitleOnlyMode {
                        let line = state.translatedText.isEmpty
                            ? (state.recognizedText.isEmpty
                                ? t("等待游戏对话...", "Waiting for dialogue...")
                                : state.recognizedText)
                            : state.translatedText
                        Text(line)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                            .textSelection(.enabled)
                            .lineLimit(3)
                            .padding(.vertical, 2)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 6) {
                                if !state.recognizedText.isEmpty {
                                    Text(state.recognizedText)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                } else {
                                    Text(t("原文 OCR 识别结果将显示在此处...", "Original OCR text appears here..."))
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }

                                if !state.translatedText.isEmpty {
                                    Text(state.translatedText)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .textSelection(.enabled)
                                } else {
                                    Text(t("译文结果将显示在此处...", "Translated output appears here..."))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(height: 82)
                    }

                    Text(state.statusText)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                .padding(state.subtitleOnlyMode ? 11 : 14)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .coordinateSpace(name: "overlayRoot")
        .translationTask(state.applePackSetupConfiguration) { session in
            do {
                try await session.prepareTranslation()
                await MainActor.run {
                    onApplePackPrepared()
                }
            } catch {
                await MainActor.run {
                    state.isPreparingApplePack = false
                    state.statusText = L10n.t(
                        "未能自动安装语言包，请点「系统设置 ↗」→ 通用 → 语言与地区 → 翻译语言 下载。",
                        "Could not download pack automatically. Open System Settings → General → Language & Region → Translation Languages.",
                        state.language
                    )
                    state.applePackSetupConfiguration = nil
                }
            }
        }
    }
}
