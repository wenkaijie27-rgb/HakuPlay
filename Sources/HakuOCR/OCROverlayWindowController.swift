import AppKit
import HakuCore
import SwiftUI

@MainActor
@Observable
public final class OCROverlayState {
    public var preset: OCRLanguagePreset = .japanese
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

    private let ocrEngine = LocalOCREngine()
    private let capturer = ScreenRegionCapturer()
    private let mtoolDictionary: MToolDictionary
    private var translator: OpenAICompatibleTranslator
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
        self.translator = OpenAICompatibleTranslator(settings: translationSettings)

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
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.sharingType = .none // Exclude overlay from ScreenCaptureKit screenshots
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 480, height: 260)

        super.init(window: panel)
        panel.delegate = self

        state.language = language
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
            onCopy: { [weak self] in
                self?.copyOutput()
            },
            onRequestPermission: { [weak self] in
                self?.requestPermission()
            }
        )
        panel.contentView = NSHostingView(rootView: rootView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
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
        Task {
            await translator.updateSettings(newSettings)
        }
    }

    public func toggleVisibility(relativeTo anchorWindow: NSWindow? = nil) {
        guard let window else { return }
        if window.isVisible {
            setAutoWatch(false)
            window.orderOut(nil)
            onVisibilityChanged?(false)
        } else {
            state.hasScreenPermission = capturer.hasPermission()
            positionWindowOnActiveScreen(window, anchorWindow: anchorWindow)
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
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
                state.statusText = L10n.t(
                    "Vision 识别 \(result.elapsedMilliseconds) ms · 已命中 MTool 词典",
                    "Vision OCR \(result.elapsedMilliseconds) ms · MTool Dictionary Hit",
                    state.language
                )
                return
            }

            if translationSettings.enableLiveFallback {
                state.statusText = L10n.t(
                    "Vision 识别 \(result.elapsedMilliseconds) ms · 正在翻译...",
                    "Vision OCR \(result.elapsedMilliseconds) ms · Translating...",
                    state.language
                )
                let translated = try await translator.translate(result.text, context: "Visual novel / RPG dialogue")
                state.translatedText = translated
                state.statusText = L10n.t(
                    "Vision 识别 \(result.elapsedMilliseconds) ms · AI 实时翻译完成",
                    "Vision OCR \(result.elapsedMilliseconds) ms · Live AI Translated",
                    state.language
                )
            } else {
                state.translatedText = ""
            }
        } catch {
            if let scError = error as? ScreenCaptureError, case .permissionDenied = scError {
                state.hasScreenPermission = false
            }
            state.statusText = error.localizedDescription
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
    let onCopy: () -> Void
    let onRequestPermission: () -> Void

    private var lang: AppLanguage { state.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    state.autoWatch ? Color.accentColor : Color.primary.opacity(0.65),
                                    style: StrokeStyle(lineWidth: 2, dash: [7, 4])
                                )
                        )

                    Text(state.autoWatch ? t("自动监听 · OCR", "AUTO WATCH · OCR") : t("取景识别区", "CAPTURE ZONE"))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .glassEffect(.regular, in: Capsule())
                        .padding(10)
                }
                .onAppear {
                    onViewfinderFrameChange(geo.frame(in: .named("overlayRoot")))
                }
                .onChange(of: geo.size) { _, _ in
                    onViewfinderFrameChange(geo.frame(in: .named("overlayRoot")))
                }
            }
            .frame(minHeight: 100)
            .padding(.horizontal, 8)
            .padding(.top, 8)

            GlassEffectContainer(spacing: 8) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Picker("", selection: $state.preset) {
                            ForEach(OCRLanguagePreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 158)
                        .controlSize(.small)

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

                        Spacer()

                        if !state.hasScreenPermission {
                            Button(t("录屏权限", "Screen Permission")) {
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
                    }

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

                    Text(state.statusText)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                .padding(14)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .coordinateSpace(name: "overlayRoot")
    }
}
