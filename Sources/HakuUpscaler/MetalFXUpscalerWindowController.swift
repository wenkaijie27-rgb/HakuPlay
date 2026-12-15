import AppKit
import CoreGraphics
import HakuCore
import MetalKit
import SwiftUI

@MainActor
@Observable
public final class UpscalerHUDState {
    public var windows: [CapturableWindowInfo] = []
    public var selectedWindowID: CGWindowID?
    public var style: HDUpscaleStyle = .auto
    public var windowPreset: UpscaleWindowPreset = .large1_5x
    public var compareOriginal: Bool = false
    public var forwardInput: Bool = true
    public var isCapturing: Bool = false
    public var statusMessage: String = ""
    public var telemetryText: String = ""
    public var language: AppLanguage = .system
    public var capability: MetalFXCapability = MetalFXCapability.detect()
}

@MainActor
public final class MetalFXUpscalerWindowController: NSWindowController, NSWindowDelegate {
    public let hudState = UpscalerHUDState()
    public var onVisibilityChanged: ((Bool) -> Void)?
    public var onLiveFPSUpdated: ((pid_t, String, Double) -> Void)?
    public var isViewportVisible: Bool { window?.isVisible == true }
    private let renderer: MetalFXRenderer?
    private let captureSession = WindowCaptureSession()
    private var mtkView: InteractiveUpscaleMTKView?
    private var capturedWindowFrame: CGRect = .zero
    private var capturedOwnerPID: pid_t = 0
    private var hasAppliedInitialPresetForWindow = false
    private weak var lastAnchorWindow: NSWindow?

    public init(
        defaultStyle: HDUpscaleStyle = .auto,
        defaultWindowPreset: UpscaleWindowPreset = .large1_5x,
        language: AppLanguage = .system
    ) {
        self.renderer = MetalFXRenderer()
        super.init(window: nil)

        hudState.style = defaultStyle
        hudState.windowPreset = defaultWindowPreset
        hudState.language = language
        renderer?.updateSettings(style: defaultStyle)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1024, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("HakuPlay 超清画质放大视口", "HakuPlay HD Upscale Viewport", language)
        window.minSize = NSSize(width: 680, height: 460)
        window.sharingType = .none // Prevent ScreenCaptureKit recursive self-capture

        self.window = window
        window.delegate = self

        let view = InteractiveUpscaleMTKView(frame: .zero, device: renderer?.device)
        // Event-driven rendering: ~0% GPU when game frame is static!
        view.enableSetNeedsDisplay = true
        view.isPaused = true
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = false
        view.clearColor = MTLClearColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 1.0)
        view.delegate = renderer
        renderer?.attachedView = view

        view.onMouseClickNormalized = { [weak self] viewPoint, viewBounds, isRightClick in
            self?.forwardMouseClickIfEnabled(viewPoint: viewPoint, viewBounds: viewBounds, isRightClick: isRightClick)
        }
        view.onScrollDelta = { [weak self] deltaY, viewPoint, viewBounds in
            self?.forwardScrollIfEnabled(deltaY: deltaY, viewPoint: viewPoint, viewBounds: viewBounds)
        }
        view.onKeyEvent = { [weak self] keyCode, isKeyDown in
            self?.forwardKeyIfEnabled(keyCode: keyCode, isKeyDown: isKeyDown)
        }
        self.mtkView = view

        renderer?.onMetricsUpdated = { [weak self] metrics in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let label = self.hudState.compareOriginal
                    ? L10n.t("对比原画 (未超分)", "Compare Original (Bypass)", self.hudState.language)
                    : metrics.pipeline.badgeLabel(self.hudState.language)
                let scaleTag = (!self.hudState.compareOriginal && metrics.backingScaleFactor >= 1.9) ? " · Retina" : ""
                self.hudState.telemetryText = "\(label) · \(metrics.sourceWidth)×\(metrics.sourceHeight) → \(metrics.outputWidth)×\(metrics.outputHeight)\(scaleTag)"
            }
        }

        let rootView = HDUpscalerContainerView(
            hudState: hudState,
            mtkView: view,
            hasRenderer: renderer != nil,
            onRefreshWindows: { [weak self] in
                Task { await self?.refreshWindowsAndMaybeAttach(preferredTitle: nil, preferredPID: nil, engineHint: nil, targetWindowID: nil) }
            },
            onSelectWindow: { [weak self] winID in
                Task { await self?.startCapturing(windowID: winID, engineHint: nil) }
            },
            onStyleChanged: { [weak self] newStyle in
                self?.hudState.style = newStyle
                self?.renderer?.updateSettings(style: newStyle, bypassComparison: self?.hudState.compareOriginal)
            },
            onPresetChanged: { [weak self] preset in
                self?.applyWindowPreset(preset)
            },
            onToggleCompare: { [weak self] in
                guard let self else { return }
                self.hudState.compareOriginal.toggle()
                self.renderer?.updateSettings(style: self.hudState.style, bypassComparison: self.hudState.compareOriginal)
            },
            onOpenScreenPermission: {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                }
            },
            onCloseWindow: { [weak self] in
                self?.window?.close()
            }
        )
        window.contentView = NSHostingView(rootView: rootView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func updateLanguage(_ lang: AppLanguage) {
        hudState.language = lang
        window?.title = L10n.t("HakuPlay 超清画质放大视口", "HakuPlay HD Upscale Viewport", lang)
    }

    public func updateDefaults(style: HDUpscaleStyle, windowPreset: UpscaleWindowPreset) {
        hudState.style = style
        hudState.windowPreset = windowPreset
        renderer?.updateSettings(style: style)
        if hudState.isCapturing {
            applyWindowPreset(windowPreset)
        }
    }

    public func showAndAttach(
        preferredTitle: String? = nil,
        preferredPID: pid_t? = nil,
        engineHint: GameEngine? = nil,
        targetWindowID: CGWindowID? = nil,
        anchorWindow: NSWindow? = nil
    ) {
        lastAnchorWindow = anchorWindow ?? NSApp.keyWindow ?? NSApp.mainWindow
        if let window {
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            if !window.isVisible,
               let initialScreen = lastAnchorWindow?.screen ?? NSScreen.main ?? NSScreen.screens.first {
                centerWindow(window, on: initialScreen)
            }
        }
        showWindow(nil)
        window?.orderFrontRegardless()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        onVisibilityChanged?(true)
        if let engineHint {
            renderer?.updateSettings(style: hudState.style, engineHint: engineHint)
        }
        if let targetWindowID, targetWindowID != hudState.selectedWindowID {
            hasAppliedInitialPresetForWindow = false
            hudState.telemetryText = L10n.t("正在连接超清管线...", "Connecting HD pipeline...", hudState.language)
            renderer?.clearFrame()
        } else if preferredTitle != nil && hudState.selectedWindowID == nil {
            hudState.telemetryText = L10n.t("正在连接超清管线...", "Connecting HD pipeline...", hudState.language)
        }
        Task {
            await refreshWindowsAndMaybeAttach(
                preferredTitle: preferredTitle,
                preferredPID: preferredPID,
                engineHint: engineHint,
                targetWindowID: targetWindowID
            )
        }
    }

    public func closeViewport() {
        window?.close()
    }

    public func windowWillClose(_ notification: Notification) {
        onVisibilityChanged?(false)
        hudState.telemetryText = ""
        hudState.isCapturing = false
        Task {
            await captureSession.stopCapture()
            await MainActor.run {
                self.hudState.isCapturing = false
                self.hudState.telemetryText = ""
                self.hasAppliedInitialPresetForWindow = false
                self.renderer?.clearFrame()
            }
        }
    }

    public func applyWindowPreset(_ preset: UpscaleWindowPreset, preferTargetWindowScreen: Bool = false) {
        hudState.windowPreset = preset
        guard let window else { return }

        let isCurrentlyFullscreen = window.styleMask.contains(.fullScreen)
        if preset == .fullscreen {
            if !isCurrentlyFullscreen {
                window.toggleFullScreen(nil)
            }
            return
        }

        if isCurrentlyFullscreen {
            window.toggleFullScreen(nil)
        }

        let sourceSize: CGSize
        if capturedWindowFrame.width >= 320, capturedWindowFrame.height >= 240 {
            sourceSize = capturedWindowFrame.size
        } else if let selected = hudState.windows.first(where: { $0.windowID == hudState.selectedWindowID }) {
            sourceSize = selected.frame.size
        } else {
            sourceSize = CGSize(width: 960, height: 640)
        }

        let targetScreen: NSScreen? = if preferTargetWindowScreen {
            Self.screenContainingCGFrame(capturedWindowFrame)
                ?? lastAnchorWindow?.screen
                ?? window.screen
                ?? NSScreen.main
                ?? NSScreen.screens.first
        } else {
            window.screen
                ?? Self.screenContainingCGFrame(capturedWindowFrame)
                ?? lastAnchorWindow?.screen
                ?? NSScreen.main
                ?? NSScreen.screens.first
        }

        let visibleFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let targetContentSize = UpscalePlanner.targetWindowContentSize(
            sourceLogicalSize: sourceSize,
            preset: preset,
            visibleScreenFrame: visibleFrame,
            toolbarHeight: 46
        )
        window.setContentSize(targetContentSize)
        if let targetScreen {
            centerWindow(window, on: targetScreen)
        }
        mtkView?.setNeedsDisplay(mtkView?.bounds ?? .zero)
    }

    private static func screenContainingCGFrame(_ cgRect: CGRect) -> NSScreen? {
        guard cgRect.width > 10, cgRect.height > 10,
              let primaryHeight = NSScreen.screens.first?.frame.height else {
            return nil
        }
        let appKitRect = CGRect(
            x: cgRect.minX,
            y: primaryHeight - cgRect.maxY,
            width: cgRect.width,
            height: cgRect.height
        )
        let center = CGPoint(x: appKitRect.midX, y: appKitRect.midY)
        if let exact = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
            return exact
        }
        var bestScreen: NSScreen?
        var bestArea: CGFloat = 0
        for screen in NSScreen.screens {
            let intersection = screen.frame.intersection(appKitRect)
            if !intersection.isNull {
                let score = intersection.width * intersection.height
                if score > bestArea {
                    bestArea = score
                    bestScreen = screen
                }
            }
        }
        return bestScreen
    }

    private func centerWindow(_ window: NSWindow, on screen: NSScreen) {
        let vf = screen.visibleFrame
        let currentSize = window.frame.size
        let clampedW = min(currentSize.width, vf.width)
        let clampedH = min(currentSize.height, vf.height)
        let x = vf.minX + floor((vf.width - clampedW) / 2)
        let y = vf.minY + floor((vf.height - clampedH) / 2)
        window.setFrame(NSRect(x: x, y: y, width: clampedW, height: clampedH), display: true, animate: false)
    }

    private func refreshWindowsAndMaybeAttach(
        preferredTitle: String?,
        preferredPID: pid_t?,
        engineHint: GameEngine?,
        targetWindowID: CGWindowID?
    ) async {
        do {
            let ownWinNum = window?.windowNumber
            let list = try await WindowCaptureSession.listCapturableWindows(excludingWindowNumber: ownWinNum)
            hudState.windows = list
            hudState.statusMessage = ""

            let chosen: CapturableWindowInfo? = {
                if let targetWindowID,
                   let match = list.first(where: { $0.windowID == targetWindowID }) {
                    return match
                }
                if let preferredTitle, !preferredTitle.isEmpty,
                   let match = list.first(where: { $0.title.localizedCaseInsensitiveContains(preferredTitle) || $0.appName.localizedCaseInsensitiveContains(preferredTitle) }) {
                    return match
                }
                if let preferredPID, preferredPID > 0,
                   let match = list.first(where: { $0.ownerPID == preferredPID }) {
                    return match
                }
                if let current = hudState.selectedWindowID,
                   let match = list.first(where: { $0.windowID == current }) {
                    return match
                }
                return list.first
            }()

            if let chosen {
                if hudState.selectedWindowID != chosen.windowID {
                    hasAppliedInitialPresetForWindow = false
                }
                hudState.selectedWindowID = chosen.windowID
                await startCapturing(windowID: chosen.windowID, engineHint: engineHint)
            } else {
                hudState.statusMessage = L10n.t(
                    "未检测到可超分的游戏窗口，请先启动一款游戏。",
                    "No active game windows detected. Launch a game first.",
                    hudState.language
                )
            }
        } catch {
            hudState.telemetryText = ""
            hudState.statusMessage = WindowCaptureSession.localizedErrorMessage(error, language: hudState.language)
        }
    }

    private func startCapturing(windowID: CGWindowID, engineHint: GameEngine?) async {
        guard let renderer else {
            hudState.statusMessage = L10n.t("当前设备不支持 Metal 渲染。", "Metal rendering unavailable on this Mac.", hudState.language)
            return
        }
        renderer.clearFrame()
        hudState.telemetryText = L10n.t("正在连接超清管线...", "Connecting HD pipeline...", hudState.language)
        hudState.statusMessage = ""
        do {
            hudState.selectedWindowID = windowID
            let targetInfo = try await captureSession.startCapture(
                windowID: windowID,
                onFrame: { pixelBuffer in
                    renderer.updateSourceFrame(pixelBuffer)
                },
                onFPSUpdate: { [weak self] fps in
                    Task { @MainActor [weak self] in
                        guard let self, self.hudState.isCapturing else { return }
                        let title = self.hudState.windows.first(where: { $0.windowID == self.hudState.selectedWindowID })?.title ?? ""
                        self.onLiveFPSUpdated?(self.capturedOwnerPID, title, fps)
                    }
                },
                onError: { [weak self] error in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.hudState.isCapturing = false
                        self.hudState.telemetryText = ""
                        self.hudState.statusMessage = WindowCaptureSession.localizedErrorMessage(error, language: self.hudState.language)
                    }
                }
            )
            capturedWindowFrame = targetInfo.frame
            capturedOwnerPID = targetInfo.ownerPID
            if let engineHint {
                renderer.updateSettings(style: hudState.style, engineHint: engineHint)
            }
            hudState.isCapturing = true
            hudState.statusMessage = ""
            if !hasAppliedInitialPresetForWindow {
                hasAppliedInitialPresetForWindow = true
                applyWindowPreset(hudState.windowPreset, preferTargetWindowScreen: true)
            }
            if let mtkView {
                window?.makeFirstResponder(mtkView)
            }
        } catch {
            hudState.isCapturing = false
            hudState.telemetryText = ""
            hudState.statusMessage = WindowCaptureSession.localizedErrorMessage(error, language: hudState.language)
        }
    }

    // MARK: - Input Forwarding (Mouse + Scroll + Keyboard)

    private func mappedPointInTargetWindow(viewPoint: CGPoint, viewBounds: CGRect) -> CGPoint? {
        guard hudState.forwardInput,
              hudState.isCapturing,
              let renderer,
              viewBounds.width > 10, viewBounds.height > 10 else {
            return nil
        }

        let normViewX = viewPoint.x / viewBounds.width
        let normViewY = 1.0 - (viewPoint.y / viewBounds.height)
        let contentRect = renderer.normalizedContentRect()
        guard contentRect.contains(CGPoint(x: normViewX, y: normViewY)) else { return nil }

        let relX = (normViewX - contentRect.minX) / max(0.01, contentRect.width)
        let relY = (normViewY - contentRect.minY) / max(0.01, contentRect.height)

        let winFrame = capturedWindowFrame.width > 10
            ? capturedWindowFrame
            : (hudState.windows.first(where: { $0.windowID == hudState.selectedWindowID })?.frame ?? .zero)
        guard winFrame.width > 10, winFrame.height > 10 else { return nil }

        return CGPoint(
            x: winFrame.minX + relX * winFrame.width,
            y: winFrame.minY + relY * winFrame.height
        )
    }

    private func forwardMouseClickIfEnabled(viewPoint: CGPoint, viewBounds: CGRect, isRightClick: Bool) {
        guard let destPoint = mappedPointInTargetWindow(viewPoint: viewPoint, viewBounds: viewBounds) else { return }
        let downType: CGEventType = isRightClick ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = isRightClick ? .rightMouseUp : .leftMouseUp
        let button: CGMouseButton = isRightClick ? .right : .left

        if let down = CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: destPoint, mouseButton: button),
           let up = CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: destPoint, mouseButton: button) {
            let ownPID = ProcessInfo.processInfo.processIdentifier
            if capturedOwnerPID > 0, capturedOwnerPID != ownPID {
                down.postToPid(capturedOwnerPID)
                up.postToPid(capturedOwnerPID)
            } else {
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
            }
        }
    }

    private func forwardScrollIfEnabled(deltaY: CGFloat, viewPoint: CGPoint, viewBounds: CGRect) {
        guard mappedPointInTargetWindow(viewPoint: viewPoint, viewBounds: viewBounds) != nil else { return }
        let wheelDelta = Int32(deltaY.rounded())
        guard wheelDelta != 0 else { return }
        if let event = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: wheelDelta, wheel2: 0, wheel3: 0) {
            event.post(tap: .cghidEventTap)
        }
    }

    private func forwardKeyIfEnabled(keyCode: UInt16, isKeyDown: Bool) {
        guard hudState.forwardInput, hudState.isCapturing else { return }
        guard let ev = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: isKeyDown) else { return }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        if capturedOwnerPID > 0, capturedOwnerPID != ownPID {
            ev.postToPid(capturedOwnerPID)
        } else {
            ev.post(tap: .cghidEventTap)
        }
    }
}

private final class InteractiveUpscaleMTKView: MTKView {
    var onMouseClickNormalized: ((CGPoint, CGRect, Bool) -> Void)?
    var onScrollDelta: ((CGFloat, CGPoint, CGRect) -> Void)?
    var onKeyEvent: ((UInt16, Bool) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let pt = convert(event.locationInWindow, from: nil)
        onMouseClickNormalized?(pt, bounds, false)
    }

    override func rightMouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let pt = convert(event.locationInWindow, from: nil)
        onMouseClickNormalized?(pt, bounds, true)
    }

    override func scrollWheel(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        onScrollDelta?(event.scrollingDeltaY, pt, bounds)
    }

    override func keyDown(with event: NSEvent) {
        onKeyEvent?(event.keyCode, true)
    }

    override func keyUp(with event: NSEvent) {
        onKeyEvent?(event.keyCode, false)
    }
}

private struct MTKViewRepresentable: NSViewRepresentable {
    let mtkView: InteractiveUpscaleMTKView

    func makeNSView(context: Context) -> InteractiveUpscaleMTKView {
        mtkView
    }

    func updateNSView(_ nsView: InteractiveUpscaleMTKView, context: Context) {}
}

private struct HDUpscalerContainerView: View {
    @Bindable var hudState: UpscalerHUDState
    let mtkView: InteractiveUpscaleMTKView
    let hasRenderer: Bool
    let onRefreshWindows: () -> Void
    let onSelectWindow: (CGWindowID) -> Void
    let onStyleChanged: (HDUpscaleStyle) -> Void
    let onPresetChanged: (UpscaleWindowPreset) -> Void
    let onToggleCompare: () -> Void
    let onOpenScreenPermission: () -> Void
    let onCloseWindow: () -> Void

    private var lang: AppLanguage { hudState.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Menu {
                    if hudState.windows.isEmpty {
                        Text(t("未发现可捕获窗口", "No capturable windows"))
                    } else {
                        ForEach(hudState.windows) { win in
                            Button(win.displayLabel) {
                                onSelectWindow(win.windowID)
                            }
                        }
                    }
                } label: {
                    let currentLabel = hudState.windows.first(where: { $0.windowID == hudState.selectedWindowID })?.displayLabel
                        ?? t("选择目标游戏窗口...", "Select Game Window...")
                    Label(currentLabel, systemImage: "macwindow")
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
                .menuStyle(.borderedButton)
                .frame(maxWidth: 220)

                Button(action: onRefreshWindows) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(t("刷新窗口列表", "Refresh window list"))

                Picker("", selection: Binding(
                    get: { hudState.style },
                    set: { onStyleChanged($0) }
                )) {
                    ForEach(HDUpscaleStyle.allCases) { s in
                        Text(s.localizedTitle(lang)).tag(s)
                    }
                }
                .labelsHidden()
                .frame(width: 155)

                HStack(spacing: 4) {
                    ForEach(UpscaleWindowPreset.allCases) { preset in
                        let isSelected = hudState.windowPreset == preset
                        Button(preset.localizedTitle(lang)) {
                            onPresetChanged(preset)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(isSelected ? Color.accentColor : .primary)
                    }
                }

                Toggle(t("操作穿透", "Input Forward"), isOn: $hudState.forwardInput)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .help(t("将鼠标点击与键盘按键转发到原游戏窗口", "Forward mouse clicks and keys to the target game window"))

                Button {
                    onToggleCompare()
                } label: {
                    Label(t("对比原画", "Compare"), systemImage: hudState.compareOriginal ? "eye.slash" : "eye")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(hudState.compareOriginal ? .orange : .primary)
                .help(t("实时切换超清增强前后画面对比", "Toggle between original and upscaled output live"))

                Spacer(minLength: 6)

                if !hudState.telemetryText.isEmpty {
                    Text(hudState.telemetryText)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.04))

            Divider()

            ZStack {
                if hasRenderer {
                    MTKViewRepresentable(mtkView: mtkView)
                }

                if !hudState.isCapturing || !hudState.statusMessage.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "sparkles.tv")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.accentColor)
                        Text(hudState.statusMessage.isEmpty
                             ? t("正在准备高清画质增强视口...", "Preparing HD Upscale Viewport...")
                             : hudState.statusMessage)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 460)
                        HStack(spacing: 10) {
                            Button(t("刷新并连接窗口", "Refresh & Attach")) {
                                onRefreshWindows()
                            }
                            .buttonStyle(.borderedProminent)
                            if !hudState.statusMessage.isEmpty {
                                Button(t("关闭视口", "Close Viewport")) {
                                    onCloseWindow()
                                }
                                .buttonStyle(.bordered)
                            }
                            if !WindowCaptureSession.hasScreenPermission() {
                                Button(t("打开录屏权限设置", "Screen Recording Settings")) {
                                    onOpenScreenPermission()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding(24)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
