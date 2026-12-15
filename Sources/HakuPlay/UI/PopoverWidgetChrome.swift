import AppKit
import HakuCore
import Observation
import SwiftUI

public enum PopoverStudioCoordinateSpace {
    public static let name = "HakuPopoverStudioSpace"
}

public struct PopoverGridSpanKey: LayoutValueKey {
    public static let defaultValue = HakuPopoverWidgetSpan(cols: 1, rows: 1)
}

public struct ControlCenterGridMetrics: Equatable, Sendable {
    public let columns: Int
    public let cellWidth: CGFloat
    public let rowHeight: CGFloat
    public let spacing: CGFloat
    public let totalWidth: CGFloat
    public let originX: CGFloat

    public init(
        availableWidth: CGFloat,
        columns: Int,
        rowHeight: CGFloat = 72,
        spacing: CGFloat = 9
    ) {
        let cols = max(1, columns)
        let usable = max(60, floor(availableWidth))
        let exactCellW = max(44, floor((usable - CGFloat(cols - 1) * spacing) / CGFloat(cols)))
        let totalW = CGFloat(cols) * exactCellW + CGFloat(cols - 1) * spacing
        self.columns = cols
        self.cellWidth = exactCellW
        self.rowHeight = rowHeight
        self.spacing = spacing
        self.totalWidth = totalW
        self.originX = max(0, floor((usable - totalW) / 2))
    }

    public func size(for span: HakuPopoverWidgetSpan) -> CGSize {
        let wCols = min(columns, max(1, span.cols))
        let hRows = max(1, span.rows)
        return CGSize(
            width: CGFloat(wCols) * cellWidth + CGFloat(wCols - 1) * spacing,
            height: CGFloat(hRows) * rowHeight + CGFloat(hRows - 1) * spacing
        )
    }
}

/// First-fit 2D occupancy grid layout delivering Control Center-style fluid tiles.
public struct ControlCenterGridLayout: Layout {
    public var columns: Int
    public var rowHeight: CGFloat
    public var spacing: CGFloat

    public init(columns: Int = 4, rowHeight: CGFloat = 72, spacing: CGFloat = 9) {
        self.columns = max(1, columns)
        self.rowHeight = rowHeight
        self.spacing = spacing
    }

    public static func computePlacements(
        spans: [HakuPopoverWidgetSpan],
        columns: Int,
        availableWidth: CGFloat,
        rowHeight: CGFloat,
        spacing: CGFloat
    ) -> (rects: [CGRect], totalHeight: CGFloat) {
        let metrics = ControlCenterGridMetrics(
            availableWidth: availableWidth,
            columns: columns,
            rowHeight: rowHeight,
            spacing: spacing
        )
        let colsCount = metrics.columns

        var occupied: [[Bool]] = []
        func ensureRows(_ needed: Int) {
            while occupied.count < needed {
                occupied.append([Bool](repeating: false, count: colsCount))
            }
        }
        func fits(row: Int, col: Int, w: Int, h: Int) -> Bool {
            guard col >= 0, col + w <= colsCount else { return false }
            ensureRows(row + h)
            for r in row..<(row + h) {
                for c in col..<(col + w) {
                    if occupied[r][c] { return false }
                }
            }
            return true
        }

        var rects: [CGRect] = []
        rects.reserveCapacity(spans.count)
        var maxY: CGFloat = 0

        for span in spans {
            let w = min(colsCount, max(1, span.cols))
            let h = max(1, span.rows)

            var placedRow = 0
            var placedCol = 0
            var found = false
            var r = 0
            while !found {
                for c in 0...(colsCount - w) {
                    if fits(row: r, col: c, w: w, h: h) {
                        placedRow = r
                        placedCol = c
                        found = true
                        break
                    }
                }
                if !found { r += 1 }
            }

            ensureRows(placedRow + h)
            for rr in placedRow..<(placedRow + h) {
                for cc in placedCol..<(placedCol + w) {
                    occupied[rr][cc] = true
                }
            }

            let tileSize = metrics.size(for: HakuPopoverWidgetSpan(cols: w, rows: h))
            let x = metrics.originX + CGFloat(placedCol) * (metrics.cellWidth + metrics.spacing)
            let y = CGFloat(placedRow) * (metrics.rowHeight + metrics.spacing)
            let rect = CGRect(x: x, y: y, width: tileSize.width, height: tileSize.height)
            rects.append(rect)
            maxY = max(maxY, rect.maxY)
        }

        return (rects, maxY)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width: CGFloat = if let w = proposal.width, w.isFinite, w > 20 { w } else { 360 }
        let spans = subviews.map { $0[PopoverGridSpanKey.self] }
        let (_, totalH) = Self.computePlacements(
            spans: spans,
            columns: columns,
            availableWidth: width,
            rowHeight: rowHeight,
            spacing: spacing
        )
        return CGSize(width: width, height: max(20, totalH))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spans = subviews.map { $0[PopoverGridSpanKey.self] }
        let (rects, _) = Self.computePlacements(
            spans: spans,
            columns: columns,
            availableWidth: bounds.width,
            rowHeight: rowHeight,
            spacing: spacing
        )
        for (idx, subview) in subviews.enumerated() where idx < rects.count {
            let r = rects[idx]
            subview.place(
                at: CGPoint(x: bounds.minX + r.minX, y: bounds.minY + r.minY),
                proposal: ProposedViewSize(width: r.width, height: r.height)
            )
        }
    }
}

public struct ControlCenterCornerArcShape: Shape {
    public var radius: CGFloat

    public init(radius: CGFloat = 11) {
        self.radius = radius
    }

    public func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(radius, min(rect.width, rect.height) * 0.72)
        let center = CGPoint(x: rect.maxX - r - 2.5, y: rect.maxY - r - 2.5)
        p.addArc(
            center: center,
            radius: r,
            startAngle: .degrees(82),
            endAngle: .degrees(8),
            clockwise: true
        )
        return p
    }
}

@MainActor
@Observable
public final class PopoverStudioState {
    public enum DragOrigin: Equatable, Sendable {
        case popover
        case library
    }

    public var liveWidgets: [HakuPopoverWidgetID] = []
    public var liveSpans: [HakuPopoverWidgetID: HakuPopoverWidgetSpan] = [:]
    public var livePinnedItems: [HakuMenuBarPinID] = []
    public var activeDragWidget: HakuPopoverWidgetID? = nil
    public var activeResizeWidget: HakuPopoverWidgetID? = nil
    public var activeDragPinID: HakuMenuBarPinID? = nil
    public var dragOrigin: DragOrigin = .popover
    public var dragLocation: CGPoint = .zero
    public var isPointerInPopover: Bool = false
    public var isPointerInMenuBarStrip: Bool = false
    public var isOutsideToRemove: Bool = false
    public var isPinDragOutsideToRemove: Bool = false

    public var liveWidth: CGFloat = 384
    public var liveHeight: CGFloat = 520

    @ObservationIgnored public var dragStartWidth: CGFloat? = nil
    @ObservationIgnored public var dragStartHeight: CGFloat? = nil
    @ObservationIgnored public var slotFrames: [HakuPopoverWidgetID: CGRect] = [:]
    @ObservationIgnored public var popoverFrame: CGRect = .zero
    @ObservationIgnored public var menuBarDropFrame: CGRect = .zero
    @ObservationIgnored public var pinSlotFrames: [HakuMenuBarPinID: CGRect] = [:]
    @ObservationIgnored private var initialDragWidgets: [HakuPopoverWidgetID] = []
    @ObservationIgnored private var initialPinnedItems: [HakuMenuBarPinID] = []
    @ObservationIgnored private var lastMagneticIndex: Int? = nil
    @ObservationIgnored private var lastPinMagneticIndex: Int? = nil
    @ObservationIgnored private var resizeStartSpan = HakuPopoverWidgetSpan(cols: 1, rows: 1)
    @ObservationIgnored private var resizeCellMetrics: (cellW: CGFloat, rowH: CGFloat, spacing: CGFloat, maxCols: Int) = (80, 72, 9, 4)

    public init() {}

    public func syncFromSettings(
        widgets: [HakuPopoverWidgetID],
        spans: [HakuPopoverWidgetID: HakuPopoverWidgetSpan]? = nil,
        pinnedItems: [HakuMenuBarPinID]? = nil,
        width: Double,
        height: Double,
        defaultWidth: CGFloat = 384,
        defaultHeight: CGFloat = 520,
        force: Bool = false
    ) {
        guard force || (activeDragWidget == nil && activeResizeWidget == nil && activeDragPinID == nil && dragStartWidth == nil && dragStartHeight == nil) else {
            return
        }
        if liveWidgets != widgets {
            liveWidgets = widgets
        }
        if let spans, liveSpans != spans {
            liveSpans = spans
        }
        if let pinnedItems, livePinnedItems != pinnedItems {
            livePinnedItems = pinnedItems
        }
        let targetW = width > 100 ? CGFloat(width) : defaultWidth
        let targetH = height > 100 ? CGFloat(height) : defaultHeight
        if abs(liveWidth - targetW) > 0.5 {
            liveWidth = targetW
        }
        if abs(liveHeight - targetH) > 0.5 {
            liveHeight = targetH
        }
    }

    public func span(for widget: HakuPopoverWidgetID, fallback: HakuPopoverWidgetSpan) -> HakuPopoverWidgetSpan {
        (liveSpans[widget] ?? fallback).clamped(minSpan: widget.minSpan, maxSpan: widget.maxSpan)
    }

    public func setSlotFrame(_ rect: CGRect, for widget: HakuPopoverWidgetID) {
        slotFrames[widget] = rect
    }

    public func setPinSlotFrame(_ rect: CGRect, for pin: HakuMenuBarPinID) {
        pinSlotFrames[pin] = rect
    }

    // MARK: - 2D Control Center Corner-Arc Tile Resize

    public func beginTileResize(
        widget: HakuPopoverWidgetID,
        initialSpan: HakuPopoverWidgetSpan,
        cellWidth: CGFloat,
        rowHeight: CGFloat,
        spacing: CGFloat,
        gridColumns: Int
    ) {
        guard activeResizeWidget == nil else { return }
        activeResizeWidget = widget
        let visibleCols = min(max(1, gridColumns), initialSpan.cols)
        resizeStartSpan = HakuPopoverWidgetSpan(cols: visibleCols, rows: initialSpan.rows)
        resizeCellMetrics = (max(28, cellWidth), max(32, rowHeight), spacing, max(1, gridColumns))
        if liveSpans[widget] == nil {
            liveSpans[widget] = initialSpan
        }
    }

    public func updateTileResize(translation: CGSize) {
        guard let widget = activeResizeWidget else { return }
        let stepX = resizeCellMetrics.cellW + resizeCellMetrics.spacing
        let stepY = resizeCellMetrics.rowH + resizeCellMetrics.spacing
        let deltaCols = Int((translation.width / max(24, stepX)).rounded())
        let deltaRows = Int((translation.height / max(24, stepY)).rounded())

        let raw = HakuPopoverWidgetSpan(
            cols: resizeStartSpan.cols + deltaCols,
            rows: resizeStartSpan.rows + deltaRows
        )
        var finalSpan = raw.clamped(
            minSpan: widget.minSpan,
            maxSpan: widget.maxSpan,
            maxColumns: resizeCellMetrics.maxCols
        )
        if widget.snapsToFullWidthAtMaxCols && finalSpan.cols >= resizeCellMetrics.maxCols && widget.maxSpan.cols >= 6 {
            finalSpan.cols = 6
        }

        if liveSpans[widget] != finalSpan {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                liveSpans[widget] = finalSpan
            }
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    @discardableResult
    public func endTileResize() -> (widget: HakuPopoverWidgetID, span: HakuPopoverWidgetSpan)? {
        guard let widget = activeResizeWidget else { return nil }
        let finalSpan = liveSpans[widget] ?? resizeStartSpan
        activeResizeWidget = nil
        return (widget, finalSpan)
    }

    // MARK: - 2D Magnetic Reorder / Library Drag-In / Drag-Out Removal

    public func beginDrag(
        widget: HakuPopoverWidgetID,
        origin: DragOrigin,
        location: CGPoint,
        currentWidgets: [HakuPopoverWidgetID],
        currentPinnedItems: [HakuMenuBarPinID] = []
    ) {
        guard activeResizeWidget == nil, activeDragPinID == nil else { return }
        if activeDragWidget == nil {
            initialDragWidgets = currentWidgets
            liveWidgets = currentWidgets
            initialPinnedItems = currentPinnedItems
            livePinnedItems = currentPinnedItems
            activeDragWidget = widget
            dragOrigin = origin
            isOutsideToRemove = false
            isPointerInMenuBarStrip = false
            lastMagneticIndex = currentWidgets.firstIndex(of: widget)
            lastPinMagneticIndex = nil
        }
        updateDrag(location: location)
    }

    public func updateDrag(location: CGPoint) {
        dragLocation = location
        guard let dragged = activeDragWidget else { return }

        let canPinToMenuBar = (dragged.menuBarPinID != nil)
        let insideMenuBar = canPinToMenuBar
            && menuBarDropFrame.width > 40
            && menuBarDropFrame.height > 12
            && menuBarDropFrame.insetBy(dx: -12, dy: -16).contains(location)
        isPointerInMenuBarStrip = insideMenuBar

        if insideMenuBar, let pinID = dragged.menuBarPinID {
            isPointerInPopover = false
            isOutsideToRemove = false

            if dragOrigin == .popover {
                if liveWidgets != initialDragWidgets {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                        liveWidgets = initialDragWidgets
                    }
                }
            } else if liveWidgets.contains(dragged) {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                    liveWidgets.removeAll { $0 == dragged }
                }
            }

            let targetPinIdx = computeHorizontalPinInsertionIndex(excluding: pinID, at: location)
            var nextPins = initialPinnedItems.filter { $0 != pinID }
            let clampedPin = min(nextPins.count, max(0, targetPinIdx))
            nextPins.insert(pinID, at: clampedPin)
            if nextPins != livePinnedItems {
                withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                    livePinnedItems = nextPins
                }
                if lastPinMagneticIndex != clampedPin {
                    lastPinMagneticIndex = clampedPin
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
            }
            return
        }

        // Restore livePinnedItems if pointer leaves the Menu Bar strip before drop
        if livePinnedItems != initialPinnedItems {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                livePinnedItems = initialPinnedItems
            }
            lastPinMagneticIndex = nil
        }

        let insidePopover = popoverFrame.width > 20
            && popoverFrame.height > 20
            && popoverFrame.insetBy(dx: -18, dy: -18).contains(location)
        isPointerInPopover = insidePopover

        if insidePopover {
            isOutsideToRemove = false
            let targetIndex = computeMagneticInsertionIndex(excluding: dragged, at: location)
            var next = liveWidgets.filter { $0 != dragged }
            let clamped = min(next.count, max(0, targetIndex))
            next.insert(dragged, at: clamped)

            if next != liveWidgets {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                    liveWidgets = next
                }
                if lastMagneticIndex != clamped {
                    lastMagneticIndex = clamped
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
            }
        } else {
            if dragOrigin == .library {
                isOutsideToRemove = false
                if liveWidgets.contains(dragged) {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                        liveWidgets.removeAll { $0 == dragged }
                    }
                    lastMagneticIndex = nil
                }
            } else {
                let removableBoundary = popoverFrame.insetBy(dx: -34, dy: -34)
                isOutsideToRemove = liveWidgets.count > 1 && !removableBoundary.contains(location)
            }
        }
    }

    @discardableResult
    public func endDragReturningPinCommit() -> (widgets: [HakuPopoverWidgetID], pinnedItems: [HakuMenuBarPinID]?, pinnedTarget: HakuMenuBarPinID?) {
        let dragged = activeDragWidget
        if isPointerInMenuBarStrip, let pinID = dragged?.menuBarPinID {
            let committedWidgets = initialDragWidgets.isEmpty ? liveWidgets : initialDragWidgets
            let committedPins = livePinnedItems
            liveWidgets = committedWidgets
            activeDragWidget = nil
            isPointerInPopover = false
            isPointerInMenuBarStrip = false
            isOutsideToRemove = false
            initialDragWidgets = []
            initialPinnedItems = []
            lastMagneticIndex = nil
            lastPinMagneticIndex = nil
            return (committedWidgets, committedPins, pinID)
        }

        let committedWidgets = endDrag()
        return (committedWidgets, nil, nil)
    }

    @discardableResult
    public func endDrag() -> [HakuPopoverWidgetID] {
        if let dragged = activeDragWidget,
           dragOrigin == .popover,
           isOutsideToRemove,
           liveWidgets.count > 1 {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                liveWidgets.removeAll { $0 == dragged }
            }
        }
        let committed = liveWidgets.isEmpty ? initialDragWidgets : liveWidgets
        liveWidgets = committed
        livePinnedItems = initialPinnedItems.isEmpty ? livePinnedItems : initialPinnedItems
        activeDragWidget = nil
        isPointerInPopover = false
        isPointerInMenuBarStrip = false
        isOutsideToRemove = false
        initialDragWidgets = []
        initialPinnedItems = []
        lastMagneticIndex = nil
        lastPinMagneticIndex = nil
        return committed
    }

    // MARK: - Menu Bar Strip Chip Dragging (Reorder / Drag-Down-to-Unpin)

    public func beginPinDrag(pin: HakuMenuBarPinID, location: CGPoint, currentPinnedItems: [HakuMenuBarPinID]) {
        guard activeResizeWidget == nil, activeDragWidget == nil else { return }
        if activeDragPinID == nil {
            initialPinnedItems = currentPinnedItems
            livePinnedItems = currentPinnedItems
            activeDragPinID = pin
            isPinDragOutsideToRemove = false
            lastPinMagneticIndex = currentPinnedItems.firstIndex(of: pin)
        }
        updatePinDrag(location: location)
    }

    public func updatePinDrag(location: CGPoint) {
        dragLocation = location
        guard let dragged = activeDragPinID else { return }
        let stripBoundary = menuBarDropFrame.insetBy(dx: -24, dy: -28)
        let inside = menuBarDropFrame.width > 40 && stripBoundary.contains(location)
        isPinDragOutsideToRemove = !inside

        if inside {
            let targetIndex = computeHorizontalPinInsertionIndex(excluding: dragged, at: location)
            var next = livePinnedItems.filter { $0 != dragged }
            let clamped = min(next.count, max(0, targetIndex))
            next.insert(dragged, at: clamped)
            if next != livePinnedItems {
                withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                    livePinnedItems = next
                }
                if lastPinMagneticIndex != clamped {
                    lastPinMagneticIndex = clamped
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
            }
        }
    }

    @discardableResult
    public func endPinDrag() -> [HakuMenuBarPinID] {
        if let dragged = activeDragPinID, isPinDragOutsideToRemove {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                livePinnedItems.removeAll { $0 == dragged }
            }
        }
        let committed = livePinnedItems
        activeDragPinID = nil
        isPinDragOutsideToRemove = false
        initialPinnedItems = []
        lastPinMagneticIndex = nil
        return committed
    }

    private func computeHorizontalPinInsertionIndex(excluding pin: HakuMenuBarPinID, at location: CGPoint) -> Int {
        let others = livePinnedItems.filter { $0 != pin }
        guard !others.isEmpty else { return 0 }
        var rects: [(index: Int, rect: CGRect)] = []
        for (idx, p) in others.enumerated() {
            if let r = pinSlotFrames[p], r.width > 1 {
                rects.append((idx, r))
            }
        }
        guard !rects.isEmpty else { return others.count }
        for item in rects.sorted(by: { $0.rect.minX < $1.rect.minX }) {
            if location.x < item.rect.midX {
                return item.index
            }
        }
        return others.count
    }

    public func updateResize(
        translationWidth: CGFloat,
        translationHeight: CGFloat,
        minW: CGFloat,
        maxW: CGFloat,
        minH: CGFloat,
        maxH: CGFloat,
        adjustWidth: Bool,
        adjustHeight: Bool
    ) {
        if adjustWidth {
            if dragStartWidth == nil { dragStartWidth = liveWidth }
            let baseW = dragStartWidth ?? liveWidth
            liveWidth = min(maxW, max(minW, (baseW + translationWidth).rounded()))
        }
        if adjustHeight {
            if dragStartHeight == nil { dragStartHeight = liveHeight }
            let baseH = dragStartHeight ?? liveHeight
            liveHeight = min(maxH, max(minH, (baseH + translationHeight).rounded()))
        }
    }

    public func endResize() -> (width: Double, height: Double) {
        dragStartWidth = nil
        dragStartHeight = nil
        return (Double(liveWidth.rounded()), Double(liveHeight.rounded()))
    }

    public func computeMagneticInsertionIndex(excluding dragged: HakuPopoverWidgetID, at location: CGPoint) -> Int {
        let others = liveWidgets.filter { $0 != dragged }
        guard !others.isEmpty else { return 0 }

        var positioned: [(otherIndex: Int, rect: CGRect)] = []
        positioned.reserveCapacity(others.count)
        for (idx, w) in others.enumerated() {
            if let rect = slotFrames[w], rect.width > 1, rect.height > 1 {
                positioned.append((idx, rect))
            }
        }
        guard !positioned.isEmpty else { return others.count }

        let currentIndex = liveWidgets.firstIndex(of: dragged)
        let draggedRect = slotFrames[dragged].flatMap { $0.width > 1 && $0.height > 1 ? $0 : nil }

        let sameRow = positioned.filter { location.y >= ($0.rect.minY - 6) && location.y <= ($0.rect.maxY + 6) }
        if !sameRow.isEmpty {
            let sortedX = sameRow.sorted { $0.rect.minX < $1.rect.minX }
            for item in sortedX {
                let thresholdX: CGFloat
                if let cur = currentIndex {
                    if item.otherIndex >= cur {
                        let refRect = (draggedRect != nil && item.rect.midX < draggedRect!.midX) ? draggedRect! : item.rect
                        thresholdX = refRect.minX + refRect.width * 0.25
                    } else {
                        let refRect = (draggedRect != nil && item.rect.midX > draggedRect!.midX) ? draggedRect! : item.rect
                        thresholdX = refRect.maxX - refRect.width * 0.25
                    }
                } else {
                    thresholdX = item.rect.midX
                }
                if location.x < thresholdX {
                    return item.otherIndex
                }
            }
            return (sortedX.last?.otherIndex ?? others.count - 1) + 1
        }

        let sortedY = positioned.sorted {
            if abs($0.rect.midY - $1.rect.midY) > 6 {
                return $0.rect.midY < $1.rect.midY
            }
            return $0.rect.minX < $1.rect.minX
        }
        for item in sortedY where location.y < item.rect.midY {
            return item.otherIndex
        }
        return others.count
    }
}

public struct PopoverWidgetEditWrapper<Content: View>: View {
    public let widget: HakuPopoverWidgetID
    public let currentSpan: HakuPopoverWidgetSpan
    public let gridColumns: Int
    public let cellWidth: CGFloat
    public let rowHeight: CGFloat
    public let gridSpacing: CGFloat
    public let isEditMode: Bool
    public let canRemove: Bool
    public let lang: AppLanguage
    public let studioState: PopoverStudioState?
    public let currentWidgetsProvider: () -> [HakuPopoverWidgetID]
    public let onCommitSpan: (HakuPopoverWidgetSpan) -> Void
    public let onRemove: () -> Void
    public let onCommitWidgets: ([HakuPopoverWidgetID]) -> Void
    public let onCommitPinnedMenuBar: (([HakuMenuBarPinID], HakuMenuBarPinID) -> Void)?
    @ViewBuilder public let content: () -> Content

    public init(
        widget: HakuPopoverWidgetID,
        currentSpan: HakuPopoverWidgetSpan,
        gridColumns: Int = 4,
        cellWidth: CGFloat = 80,
        rowHeight: CGFloat = 72,
        gridSpacing: CGFloat = 9,
        isEditMode: Bool,
        canRemove: Bool,
        lang: AppLanguage,
        studioState: PopoverStudioState? = nil,
        currentWidgetsProvider: @escaping () -> [HakuPopoverWidgetID] = { [] },
        onCommitSpan: @escaping (HakuPopoverWidgetSpan) -> Void = { _ in },
        onRemove: @escaping () -> Void,
        onCommitWidgets: @escaping ([HakuPopoverWidgetID]) -> Void = { _ in },
        onCommitPinnedMenuBar: (([HakuMenuBarPinID], HakuMenuBarPinID) -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.widget = widget
        self.currentSpan = currentSpan
        self.gridColumns = gridColumns
        self.cellWidth = cellWidth
        self.rowHeight = rowHeight
        self.gridSpacing = gridSpacing
        self.isEditMode = isEditMode
        self.canRemove = canRemove
        self.lang = lang
        self.studioState = studioState
        self.currentWidgetsProvider = currentWidgetsProvider
        self.onCommitSpan = onCommitSpan
        self.onRemove = onRemove
        self.onCommitWidgets = onCommitWidgets
        self.onCommitPinnedMenuBar = onCommitPinnedMenuBar
        self.content = content
    }

    private var isBeingDragged: Bool {
        studioState?.activeDragWidget == widget
    }

    private var isBeingResized: Bool {
        studioState?.activeResizeWidget == widget
    }

    private var showRemoveHint: Bool {
        isBeingDragged && (studioState?.isOutsideToRemove == true)
    }

    private var canResize: Bool {
        widget.minSpan != widget.maxSpan
    }

    public var body: some View {
        if !isEditMode {
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ZStack {
                if isBeingDragged {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(showRemoveHint ? Color.red.opacity(0.12) : Color.accentColor.opacity(0.14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    showRemoveHint ? Color.red.opacity(0.75) : Color.accentColor.opacity(0.8),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [5, 3])
                                )
                        }
                        .overlay {
                            VStack(spacing: 3) {
                                Image(systemName: showRemoveHint ? "trash" : "arrow.down.circle.dotted")
                                    .font(.caption)
                                Text(showRemoveHint
                                    ? L10n.t("松开移除", "Remove", lang)
                                    : L10n.t("落位", "Drop", lang))
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundStyle(showRemoveHint ? Color.red : Color.accentColor)
                        }
                } else {
                    content()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    isBeingResized ? Color.accentColor.opacity(0.88) : Color.white.opacity(0.22),
                                    style: StrokeStyle(lineWidth: isBeingResized ? 1.8 : 1.0, dash: isBeingResized ? [] : [4, 3])
                                )
                        }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .onHover { hovering in
                if hovering { NSCursor.openHand.push() } else { NSCursor.pop() }
            }
            .highPriorityGesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                    .onChanged { val in
                        guard let studioState, studioState.activeResizeWidget == nil else { return }
                        if studioState.activeDragWidget == nil {
                            studioState.beginDrag(
                                widget: widget,
                                origin: .popover,
                                location: val.location,
                                currentWidgets: currentWidgetsProvider(),
                                currentPinnedItems: studioState.livePinnedItems
                            )
                        } else {
                            studioState.updateDrag(location: val.location)
                        }
                    }
                    .onEnded { _ in
                        guard let studioState, studioState.activeDragWidget != nil else { return }
                        let result = studioState.endDragReturningPinCommit()
                        if let pinnedItems = result.pinnedItems, let targetPin = result.pinnedTarget {
                            onCommitPinnedMenuBar?(pinnedItems, targetPin)
                        } else {
                            onCommitWidgets(result.widgets)
                        }
                    }
            )
            .overlay(alignment: .center) {
                if isBeingResized {
                    Text(currentSpan.badgeText)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.95), in: Capsule())
                        .shadow(color: .black.opacity(0.28), radius: 6, y: 2)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topLeading) {
                if canRemove && !isBeingDragged {
                    Button(action: onRemove) {
                        ZStack {
                            Circle()
                                .fill(Color(white: 0.20).opacity(0.94))
                            Circle()
                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 0.8)
                            Image(systemName: "minus")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 18, height: 18)
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                    .offset(x: -5, y: -5)
                    .help(L10n.t("从控制中心移除", "Remove tile", lang))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if canResize && !isBeingDragged {
                    ControlCenterCornerArcShape(radius: 11)
                        .stroke(
                            isBeingResized ? Color.accentColor : Color.white.opacity(0.68),
                            style: StrokeStyle(lineWidth: 4.2, lineCap: .round)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                        .offset(x: 3, y: 3)
                        .onHover { hovering in
                            if hovering { NSCursor.crosshair.push() } else { NSCursor.pop() }
                        }
                        .highPriorityGesture(
                            DragGesture(minimumDistance: 2, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                                .onChanged { val in
                                    guard let studioState else { return }
                                    if studioState.activeResizeWidget == nil {
                                        studioState.beginTileResize(
                                            widget: widget,
                                            initialSpan: currentSpan,
                                            cellWidth: cellWidth,
                                            rowHeight: rowHeight,
                                            spacing: gridSpacing,
                                            gridColumns: gridColumns
                                        )
                                    }
                                    studioState.updateTileResize(translation: val.translation)
                                }
                                .onEnded { _ in
                                    guard let studioState,
                                          let (_, finalSpan) = studioState.endTileResize() else { return }
                                    onCommitSpan(finalSpan)
                                }
                        )
                        .help(L10n.t("拖拽角弧自由拉宽/拉高", "Drag corner arc to resize tile", lang))
                }
            }
            .background {
                GeometryReader { geo in
                    let frame = geo.frame(in: .named(PopoverStudioCoordinateSpace.name))
                    let _ = studioState?.setSlotFrame(frame, for: widget)
                    Color.clear
                }
            }
        }
    }
}

public struct PopoverStudioFloatingDragCard: View {
    public let studioState: PopoverStudioState
    public let lang: AppLanguage

    public init(studioState: PopoverStudioState, lang: AppLanguage) {
        self.studioState = studioState
        self.lang = lang
    }

    public var body: some View {
        if let widget = studioState.activeDragWidget {
            HStack(spacing: 8) {
                Image(systemName: widget.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(studioState.isOutsideToRemove ? Color.red : badgeColor)
                Text(widget.localizedTitle(lang))
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text(badgeText)
                    .font(.system(size: 9.5, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeColor.opacity(0.18), in: Capsule())
                    .foregroundStyle(badgeColor)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(badgeColor.opacity(0.75), lineWidth: 1.5)
            }
            .shadow(color: .black.opacity(0.32), radius: 12, y: 6)
            .position(x: studioState.dragLocation.x, y: studioState.dragLocation.y - 16)
            .allowsHitTesting(false)
            .zIndex(999)
        } else if let pin = studioState.activeDragPinID {
            let removing = studioState.isPinDragOutsideToRemove
            let color: Color = removing ? .red : .green
            HStack(spacing: 6) {
                Image(systemName: pin.systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(color)
                Text(pin.sampleMenuBarText(lang))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                Text(removing ? L10n.t("松开取消固定", "Release to Unpin", lang) : L10n.t("调整菜单栏顺序", "Reorder Menu Bar", lang))
                    .font(.system(size: 9.5, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(color.opacity(0.18), in: Capsule())
                    .foregroundStyle(color)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule().strokeBorder(color.opacity(0.8), lineWidth: 1.4)
            }
            .shadow(color: .black.opacity(0.28), radius: 10, y: 5)
            .position(x: studioState.dragLocation.x, y: studioState.dragLocation.y - 14)
            .allowsHitTesting(false)
            .zIndex(999)
        }
    }

    private var badgeColor: Color {
        if studioState.isOutsideToRemove { return .red }
        if studioState.isPointerInMenuBarStrip { return .green }
        if studioState.isPointerInPopover { return .accentColor }
        return .secondary
    }

    private var badgeText: String {
        if studioState.isOutsideToRemove {
            return L10n.t("松开移除", "Drop to Remove", lang)
        }
        if studioState.isPointerInMenuBarStrip {
            return L10n.t("+ 固定到菜单栏", "+ Pin to Menu Bar", lang)
        }
        if studioState.isPointerInPopover {
            return L10n.t("磁吸落位", "Magnetic Snap", lang)
        }
        if studioState.activeDragWidget?.menuBarPinID != nil {
            return L10n.t("拖入弹窗或顶部菜单栏", "Drop in Popover or Menu Bar", lang)
        }
        return L10n.t("拖入左侧弹窗", "Drag into Popover", lang)
    }
}

public struct WYSIWYGResizablePopoverStage<Content: View>: View {
    public let studioState: PopoverStudioState
    public let minWidth: CGFloat
    public let maxWidth: CGFloat
    public let minHeight: CGFloat
    public let maxHeight: CGFloat
    public let availableWidth: CGFloat?
    public let lang: AppLanguage
    public let onCommitResize: (Double, Double) -> Void
    @ViewBuilder public let content: () -> Content

    public init(
        studioState: PopoverStudioState,
        minWidth: CGFloat = 290,
        maxWidth: CGFloat = 620,
        minHeight: CGFloat = 320,
        maxHeight: CGFloat = 600,
        availableWidth: CGFloat? = nil,
        lang: AppLanguage,
        onCommitResize: @escaping (Double, Double) -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.studioState = studioState
        self.minWidth = minWidth
        self.maxWidth = maxWidth
        self.minHeight = minHeight
        self.maxHeight = maxHeight
        self.availableWidth = availableWidth
        self.lang = lang
        self.onCommitResize = onCommitResize
        self.content = content
    }

    private var effectiveW: CGFloat {
        min(maxWidth, max(minWidth, studioState.liveWidth))
    }

    private var effectiveH: CGFloat {
        min(maxHeight, max(minHeight, studioState.liveHeight))
    }

    private var fitScale: CGFloat {
        guard let availableWidth, availableWidth > 120 else { return 1.0 }
        let needed = effectiveW + 28
        return min(1.0, max(0.55, (availableWidth - 24) / needed))
    }

    public var body: some View {
        let scale = fitScale
        let scaledW = (effectiveW + 18) * scale
        let scaledH = effectiveH * scale

        VStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                content()
                    .frame(width: effectiveW, height: effectiveH)
                    .background {
                        GeometryReader { geo in
                            let _ = studioState.popoverFrame = geo.frame(in: .named(PopoverStudioCoordinateSpace.name))
                            Color.clear
                        }
                    }
                    .overlay {
                        if studioState.isPointerInPopover && studioState.dragOrigin == .library {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Color.accentColor.opacity(0.85), lineWidth: 2)
                                .allowsHitTesting(false)
                        }
                    }
                    .shadow(color: .black.opacity(0.28), radius: 14, y: 6)

                Capsule()
                    .fill(Color.accentColor.opacity(0.72))
                    .frame(width: 6, height: 68)
                    .overlay { Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 0.8) }
                    .contentShape(Rectangle().inset(by: -10))
                    .onHover { hovering in
                        if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                            .onChanged { val in
                                studioState.updateResize(
                                    translationWidth: val.translation.width / scale,
                                    translationHeight: 0,
                                    minW: minWidth,
                                    maxW: maxWidth,
                                    minH: minHeight,
                                    maxH: maxHeight,
                                    adjustWidth: true,
                                    adjustHeight: false
                                )
                            }
                            .onEnded { _ in
                                let finalSize = studioState.endResize()
                                onCommitResize(finalSize.width, finalSize.height)
                            }
                    )
                    .help(L10n.t("左右拖拽实时调整弹窗宽度（自动切换 3–6 列）", "Drag horizontally to resize popover width (3-6 adaptive cols)", lang))
            }
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: scaledW, height: scaledH, alignment: .topLeading)

            HStack(spacing: 10) {
                Capsule()
                    .fill(Color.accentColor.opacity(0.72))
                    .frame(width: 72, height: 6)
                    .overlay { Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 0.8) }
                    .contentShape(Rectangle().inset(by: -8))
                    .onHover { hovering in
                        if hovering { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                            .onChanged { val in
                                studioState.updateResize(
                                    translationWidth: 0,
                                    translationHeight: val.translation.height / scale,
                                    minW: minWidth,
                                    maxW: maxWidth,
                                    minH: minHeight,
                                    maxH: maxHeight,
                                    adjustWidth: false,
                                    adjustHeight: true
                                )
                            }
                            .onEnded { _ in
                                let finalSize = studioState.endResize()
                                onCommitResize(finalSize.width, finalSize.height)
                            }
                    )
                    .help(L10n.t("上下拖拽实时调整弹窗高度", "Drag vertically to resize popover height", lang))

                let cols = HakuPopoverWidgetSpan.gridColumns(forContentWidth: effectiveW - 32)
                let scaleTag = scale < 0.99 ? " · \(Int((scale * 100).rounded()))%" : ""
                Text("\(Int(effectiveW))×\(Int(effectiveH)) · \(cols)col\(scaleTag)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.08), in: Capsule())

                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(5)
                    .background(Color.primary.opacity(0.08), in: Circle())
                    .onHover { hovering in
                        if hovering { NSCursor.crosshair.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                            .onChanged { val in
                                studioState.updateResize(
                                    translationWidth: val.translation.width / scale,
                                    translationHeight: val.translation.height / scale,
                                    minW: minWidth,
                                    maxW: maxWidth,
                                    minH: minHeight,
                                    maxH: maxHeight,
                                    adjustWidth: true,
                                    adjustHeight: true
                                )
                            }
                            .onEnded { _ in
                                let finalSize = studioState.endResize()
                                onCommitResize(finalSize.width, finalSize.height)
                            }
                    )
                    .help(L10n.t("斜向拖拽同时调节宽高", "Drag diagonally to resize both width & height", lang))
            }
        }
    }
}
