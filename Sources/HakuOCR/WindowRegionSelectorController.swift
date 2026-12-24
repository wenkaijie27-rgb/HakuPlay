import AppKit
import CoreGraphics
import HakuCore

/// Pure AppKit on-window region drag selector and non-blocking region highlight flasher.
@MainActor
public final class WindowRegionSelectorController {
    private var selectionPanel: NSPanel?
    private var highlightPanel: NSPanel?
    private var highlightDismissTask: Task<Void, Never>?

    public init() {}

    public func cancelSelection() {
        selectionPanel?.orderOut(nil)
        selectionPanel = nil
    }

    public func selectRegion(
        overWindowFrame appKitFrame: CGRect,
        language: AppLanguage,
        completion: @escaping @MainActor (CGRect?) -> Void
    ) {
        cancelSelection()
        guard appKitFrame.width >= 60, appKitFrame.height >= 60 else {
            completion(nil)
            return
        }

        let panel = KeyableOverlayPanel(
            contentRect: appKitFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let overlayView = RegionSelectionOverlayView(
            frame: NSRect(origin: .zero, size: appKitFrame.size),
            hintText: L10n.t(
                "在目标窗口上拖动框选要识别的区域 · Esc 取消",
                "Drag on the window to select OCR region · Esc to cancel",
                language
            ),
            onFinish: { [weak self] normalized in
                self?.selectionPanel?.orderOut(nil)
                self?.selectionPanel = nil
                completion(normalized)
            }
        )
        panel.contentView = overlayView
        self.selectionPanel = panel

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(overlayView)
    }

    public func flashHighlight(normalizedRect: CGRect, overWindowFrame appKitFrame: CGRect) {
        highlightDismissTask?.cancel()
        highlightPanel?.orderOut(nil)
        highlightPanel = nil

        guard appKitFrame.width >= 40, appKitFrame.height >= 40 else { return }

        let panel = NSPanel(
            contentRect: appKitFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = RegionHighlightView(
            frame: NSRect(origin: .zero, size: appKitFrame.size),
            normalizedRect: normalizedRect
        )
        panel.contentView = view
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()
        self.highlightPanel = panel

        highlightDismissTask = Task { [weak self, weak panel] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled, let panel else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.25
                panel.animator().alphaValue = 0.0
            } completionHandler: { [weak self, weak panel] in
                Task { @MainActor in
                    panel?.orderOut(nil)
                    if self?.highlightPanel === panel {
                        self?.highlightPanel = nil
                    }
                }
            }
        }
    }
}

private final class KeyableOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class RegionSelectionOverlayView: NSView {
    private let hintText: String
    private let onFinish: @MainActor (CGRect?) -> Void
    private var dragStart: NSPoint?
    private var dragCurrent: NSPoint?
    private var didComplete = false

    init(frame: NSRect, hintText: String, onFinish: @escaping @MainActor (CGRect?) -> Void) {
        self.hintText = hintText
        self.onFinish = onFinish
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.invalidateCursorRects(for: self)
        NSCursor.crosshair.set()
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        dragStart = pt
        dragCurrent = pt
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        dragCurrent = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard !didComplete else { return }
        didComplete = true
        defer { NSCursor.arrow.set() }
        guard let start = dragStart else {
            onFinish(nil)
            return
        }
        let end = convert(event.locationInWindow, from: nil)
        let dragRect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
        let normalized = WindowCaptureRegion.normalizedRect(fromAppKitDragRect: dragRect, insideWindowSize: bounds.size)
        onFinish(normalized)
    }

    override func rightMouseDown(with event: NSEvent) {
        cancel()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            cancel()
        } else {
            super.keyDown(with: event)
        }
    }

    private func cancel() {
        guard !didComplete else { return }
        didComplete = true
        NSCursor.arrow.set()
        onFinish(nil)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        // Subtle dark scrim covering only the target window
        let scrimPath = NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10)
        var cutout: CGRect?
        if let start = dragStart, let current = dragCurrent {
            let rect = CGRect(
                x: min(start.x, current.x),
                y: min(start.y, current.y),
                width: abs(current.x - start.x),
                height: abs(current.y - start.y)
            ).intersection(bounds)
            if !rect.isNull && rect.width >= 2 && rect.height >= 2 {
                cutout = rect
                scrimPath.append(NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6))
                scrimPath.windingRule = .evenOdd
            }
        }
        NSColor.black.withAlphaComponent(0.32).setFill()
        scrimPath.fill()

        if let cutout {
            let border = NSBezierPath(roundedRect: cutout, xRadius: 6, yRadius: 6)
            border.lineWidth = 2.0
            NSColor.controlAccentColor.setStroke()
            border.stroke()

            let dimLabel = "\(Int(cutout.width)) × \(Int(cutout.height))"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: NSColor.white
            ]
            let size = dimLabel.size(withAttributes: attrs)
            let pillRect = CGRect(
                x: min(bounds.maxX - size.width - 18, max(8, cutout.minX)),
                y: max(8, cutout.minY - size.height - 14),
                width: size.width + 14,
                height: size.height + 6
            )
            NSColor.black.withAlphaComponent(0.75).setFill()
            NSBezierPath(roundedRect: pillRect, xRadius: 6, yRadius: 6).fill()
            dimLabel.draw(at: CGPoint(x: pillRect.minX + 7, y: pillRect.minY + 3), withAttributes: attrs)
        } else {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor.white
            ]
            let size = hintText.size(withAttributes: attrs)
            let pillRect = CGRect(
                x: bounds.midX - size.width / 2 - 16,
                y: bounds.midY - size.height / 2 - 9,
                width: size.width + 32,
                height: size.height + 18
            )
            NSColor.black.withAlphaComponent(0.72).setFill()
            NSBezierPath(roundedRect: pillRect, xRadius: pillRect.height / 2, yRadius: pillRect.height / 2).fill()
            hintText.draw(at: CGPoint(x: pillRect.minX + 16, y: pillRect.minY + 9), withAttributes: attrs)
        }
    }
}

private final class RegionHighlightView: NSView {
    private let normalizedRect: CGRect

    init(frame: NSRect, normalizedRect: CGRect) {
        self.normalizedRect = normalizedRect
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let rect = WindowCaptureRegion.appKitRect(fromNormalized: normalizedRect, insideWindowSize: bounds.size)
        guard rect.width >= 2, rect.height >= 2 else { return }

        let path = NSBezierPath(roundedRect: rect.insetBy(dx: 1.5, dy: 1.5), xRadius: 8, yRadius: 8)
        NSColor.controlAccentColor.withAlphaComponent(0.14).setFill()
        path.fill()
        path.lineWidth = 3.0
        NSColor.controlAccentColor.setStroke()
        path.stroke()
    }
}
