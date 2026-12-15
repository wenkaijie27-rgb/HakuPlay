import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class PopoverDropModel: ObservableObject {
    @Published var isDropTargeted = false
}

struct StatusPopoverView: View {
    @Bindable var appState: AppState
    let isEditMode: Bool
    let studioState: PopoverStudioState?
    let closePopover: () -> Void
    let closePopoverImmediately: () -> Void

    @StateObject private var dropModel = PopoverDropModel()

    init(
        appState: AppState,
        isEditMode: Bool = false,
        studioState: PopoverStudioState? = nil,
        closePopover: @escaping () -> Void = {},
        closePopoverImmediately: @escaping () -> Void = {}
    ) {
        self.appState = appState
        self.isEditMode = isEditMode
        self.studioState = studioState
        self.closePopover = closePopover
        self.closePopoverImmediately = closePopoverImmediately
    }

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private var displayedWidgets: [HakuPopoverWidgetID] {
        if isEditMode, let studioState {
            if studioState.activeDragWidget != nil || !studioState.liveWidgets.isEmpty {
                return studioState.liveWidgets
            }
        }
        let configured = appState.settings.popoverWidgets
        return configured.isEmpty ? HakuPopoverLayoutPreset.fullLauncher.widgets : configured
    }

    private func resolvedSpan(for widget: HakuPopoverWidgetID) -> HakuPopoverWidgetSpan {
        let stored = appState.settings.span(for: widget)
        if isEditMode, let studioState {
            return studioState.span(for: widget, fallback: stored)
        }
        return stored
    }

    var body: some View {
        let activeList = displayedWidgets
        let spanSignature = activeList.map { "\($0.rawValue):\(resolvedSpan(for: $0).badgeText)" }.joined(separator: "|")

        GeometryReader { geo in
            let width = geo.size.width
            let isCompact = width < 420
            let isSlender = width < 330
            let contentWidth = max(210, width - 32)
            let gridColumns = HakuPopoverWidgetSpan.gridColumns(forContentWidth: contentWidth)
            let metrics = ControlCenterGridMetrics(
                availableWidth: contentWidth,
                columns: gridColumns,
                rowHeight: 72,
                spacing: 9
            )

            GlassEffectContainer(spacing: 10) {
                VStack(alignment: .leading, spacing: 8) {
                    headerRow(isCompact: isCompact)
                        .padding(.horizontal, 14)
                        .padding(.top, 13)

                    ScrollView(.vertical, showsIndicators: true) {
                        if activeList.isEmpty && isEditMode {
                            Text(t("将右侧组件拖入此处", "Drop widgets from the right library here"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 88)
                                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.accentColor.opacity(0.4), style: StrokeStyle(lineWidth: 1.2, dash: [5, 3]))
                                }
                        } else {
                            ControlCenterGridLayout(columns: gridColumns, rowHeight: metrics.rowHeight, spacing: metrics.spacing) {
                                ForEach(activeList) { widget in
                                    let span = resolvedSpan(for: widget)
                                    let visibleSpan = HakuPopoverWidgetSpan(cols: min(gridColumns, span.cols), rows: span.rows)
                                    let exactSize = metrics.size(for: visibleSpan)
                                    wrappedWidgetView(
                                        widget,
                                        span: span,
                                        visibleSpan: visibleSpan,
                                        gridColumns: gridColumns,
                                        cellWidth: metrics.cellWidth,
                                        rowHeight: metrics.rowHeight,
                                        gridSpacing: metrics.spacing
                                    )
                                    .frame(width: exactSize.width, height: exactSize.height)
                                    .layoutValue(key: PopoverGridSpanKey.self, value: span)
                                }
                            }
                            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: activeList)
                            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: spanSignature)
                            .animation(.spring(response: 0.34, dampingFraction: 0.78), value: gridColumns)
                        }
                    }
                    .padding(.horizontal, 14)
                    .clipped()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    Divider()
                        .opacity(0.28)
                        .padding(.horizontal, 14)

                    footerRow(isSlender: isSlender)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 13)
                        .allowsHitTesting(!isEditMode)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    if !isEditMode {
                        PopoverResizeGrip()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header & Footer

    private func headerRow(isCompact: Bool) -> some View {
        let runningCount = appState.activeSessions.filter(\.isRunning).count
        return HStack(spacing: 10) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 30, height: 30)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text("HakuPlay")
                    .font(.headline.weight(.bold))
                    .lineLimit(1)
                if !isCompact {
                    Text(appState.hardwareProfile.editionLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 5) {
                Circle()
                    .fill(runningCount > 0 ? Color.green : Color.blue)
                    .frame(width: 7, height: 7)
                Text(runningCount > 0
                    ? t("运行 \(runningCount)", "\(runningCount) Live")
                    : t("后台常驻", "Resident"))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .glassEffect(.clear, in: Capsule())

            if !isEditMode {
                Button {
                    closePopoverImmediately()
                    appState.selectedSettingsTab = .popoverStudio
                    appState.showMainWindow(section: .settings)
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.glass)
                .controlSize(.mini)
                .help(t("自定义菜单栏弹窗布局", "Customize Menu Bar Popover Layout"))
            }
        }
    }

    private func footerRow(isSlender: Bool) -> some View {
        HStack(spacing: 7) {
            Button {
                closePopoverImmediately()
                appState.showMainWindow(section: .runtimes)
            } label: {
                Label(isSlender ? "" : t("运行时", "Runtimes"), systemImage: "cpu")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
            }
            .buttonStyle(.glass)
            .controlSize(.small)

            Button {
                closePopoverImmediately()
                appState.selectedSettingsTab = .general
                appState.showMainWindow(section: .settings)
            } label: {
                Label(isSlender ? "" : t("设置", "Settings"), systemImage: "gearshape")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
            }
            .buttonStyle(.glass)
            .controlSize(.small)

            Spacer(minLength: 4)

            Button(t("退出", "Quit")) {
                NSApp.terminate(nil)
            }
            .buttonStyle(.glass)
            .controlSize(.small)
            .tint(.red)
        }
    }

    // MARK: - Edit Wrapper + Widget Rendering

    private func wrappedWidgetView(
        _ widget: HakuPopoverWidgetID,
        span: HakuPopoverWidgetSpan,
        visibleSpan: HakuPopoverWidgetSpan,
        gridColumns: Int,
        cellWidth: CGFloat,
        rowHeight: CGFloat,
        gridSpacing: CGFloat
    ) -> some View {
        PopoverWidgetEditWrapper(
            widget: widget,
            currentSpan: span,
            gridColumns: gridColumns,
            cellWidth: cellWidth,
            rowHeight: rowHeight,
            gridSpacing: gridSpacing,
            isEditMode: isEditMode,
            canRemove: displayedWidgets.count > 1,
            lang: lang,
            studioState: studioState,
            currentWidgetsProvider: { displayedWidgets },
            onCommitSpan: { finalSpan in
                appState.settings.setSpan(finalSpan, for: widget)
                appState.notifyPopoverLayoutChanged()
            },
            onRemove: {
                var next = appState.settings.popoverWidgets
                if next.count > 1 {
                    next.removeAll { $0 == widget }
                    appState.settings.popoverWidgets = next
                    appState.syncPopoverStudioFromSettings(force: true)
                    appState.notifyPopoverLayoutChanged()
                }
            },
            onCommitWidgets: { committed in
                appState.settings.popoverWidgets = committed
                appState.syncPopoverStudioFromSettings(force: true)
                appState.notifyPopoverLayoutChanged()
            }
        ) {
            widgetBody(widget, visibleSpan: visibleSpan)
        }
    }

    @ViewBuilder
    private func widgetBody(_ widget: HakuPopoverWidgetID, visibleSpan: HakuPopoverWidgetSpan) -> some View {
        switch widget {
        case .localOCR:
            actionTile(
                title: widget.compactTileTitle(lang),
                fullTitle: "Local OCR",
                subtitle: "⇧⌘T",
                symbol: widget.systemImage,
                tint: Color.accentColor,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.toggleOCROverlay()
            }

        case .openLibrary:
            actionTile(
                title: widget.compactTileTitle(lang),
                fullTitle: t("游戏库", "Library"),
                subtitle: "\(appState.games.count) \(t("款", "Games"))",
                symbol: widget.systemImage,
                tint: .indigo,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.showMainWindow(section: .allGames)
            }

        case .importFolder:
            actionTile(
                title: widget.compactTileTitle(lang),
                fullTitle: t("导入目录", "Import Folder"),
                subtitle: t("自动识别", "Auto Detect"),
                symbol: widget.systemImage,
                tint: .teal,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.pickAndImportFolder()
            }

        case .importArchive:
            actionTile(
                title: widget.compactTileTitle(lang),
                fullTitle: t("导入压缩包", "Import Archive"),
                subtitle: "Shift-JIS / GBK",
                symbol: widget.systemImage,
                tint: .purple,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.pickAndImportArchive()
            }

        case .discoverGames:
            actionTile(
                title: widget.compactTileTitle(lang),
                fullTitle: t("发现游戏", "Discover"),
                subtitle: t("BYOS 源 / URL", "Feeds / URL"),
                symbol: widget.systemImage,
                tint: .orange,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.showMainWindow(section: .discover)
            }

        case .activeSessions:
            activeSessionsWidget(span: visibleSpan)

        case .gameBoostBar:
            gameBoostWidget(span: visibleSpan)

        case .quickLaunch:
            quickLaunchWidget(span: visibleSpan)

        case .runtimeHealth:
            runtimeHealthWidget(span: visibleSpan)

        case .quickDropZone:
            quickDropWidget
        }
    }

    @ViewBuilder
    private func actionTile(
        title: String,
        fullTitle: String,
        subtitle: String,
        symbol: String,
        tint: Color,
        span: HakuPopoverWidgetSpan,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            if span.cols == 1 {
                VStack(spacing: 5) {
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                }
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassEffect(.clear.interactive(), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            } else {
                HStack(spacing: 9) {
                    Image(systemName: symbol)
                        .font(.system(size: span.rows > 1 ? 20 : 16, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fullTitle)
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassEffect(.clear.interactive(), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
        }
        .buttonStyle(.plain)
    }

    private func activeSessionsWidget(span: HakuPopoverWidgetSpan) -> some View {
        let running = appState.activeSessions.filter(\.isRunning)
        let maxVisible = span.rows >= 2 ? 3 : 1
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(t("运行中游戏", "ACTIVE SESSIONS"), systemImage: "play.circle.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(running.count)")
                    .font(.caption2.monospaced().weight(.bold))
                    .foregroundStyle(running.isEmpty ? Color.secondary : Color.green)
            }

            if running.isEmpty {
                Spacer(minLength: 0)
                Text(t("当前没有正在运行的游戏。", "No active game sessions right now."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer(minLength: 0)
            } else {
                ForEach(running.prefix(maxVisible)) { session in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text(session.game.title)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text(session.backend.shortBadgeName)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        if session.backend != .wkWebView {
                            Button(t("停止", "Stop")) {
                                session.terminate()
                            }
                            .buttonStyle(.glass)
                            .controlSize(.mini)
                            .tint(.red)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private func gameBoostWidget(span: HakuPopoverWidgetSpan) -> some View {
        let speedPresets: [Double] = [1.0, 1.2, 1.5, 2.0]
        let currentSpeed = appState.settings.defaultGameSpeed
        let muted = appState.settings.defaultStartMuted
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.needle.fill")
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                Text(t("倍速与静音", "Speed & Mute"))
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    ForEach(speedPresets, id: \.self) { mult in
                        let selected = abs(currentSpeed - mult) < 0.05
                        Button(mult == 1.0 ? "1x" : String(format: "%.1fx", mult)) {
                            appState.applyLiveWebBoost(speed: mult)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .tint(selected ? Color.accentColor : .primary)
                    }
                    Button {
                        appState.applyLiveWebBoost(muted: !muted)
                    } label: {
                        Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .frame(width: 16)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(muted ? .red : .primary)
                    .help(t("静音/恢复 WebRuntime 音频", "Toggle WebRuntime Mute"))
                }
            }
            if span.rows >= 2 {
                HStack(spacing: 8) {
                    Text(String(format: "%.1fx", currentSpeed))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .frame(width: 32, alignment: .leading)
                    Slider(
                        value: Binding(
                            get: { appState.settings.defaultGameSpeed },
                            set: { appState.applyLiveWebBoost(speed: $0) }
                        ),
                        in: 0.5...5.0,
                        step: 0.1
                    )
                    .controlSize(.mini)
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private func quickLaunchWidget(span: HakuPopoverWidgetSpan) -> some View {
        let maxCount = span.rows >= 3 ? 5 : 3
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(t("快速启动", "QUICK LAUNCH"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer()
                if appState.games.isEmpty {
                    Button(t("演示 RPG", "Demo RPG")) {
                        closePopover()
                        Task { await appState.createAndImportDemoGame() }
                    }
                    .buttonStyle(.glass)
                    .controlSize(.mini)
                }
            }

            if appState.games.isEmpty {
                Spacer(minLength: 0)
                Text(t("将游戏文件夹或 .zip 拖到菜单栏图标即可自动识别导入。", "Drop a game folder or .zip onto the menu bar icon anytime."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer(minLength: 0)
            } else {
                ForEach(appState.games.prefix(maxCount)) { game in
                    Button {
                        closePopoverImmediately()
                        Task { await appState.launch(game) }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: game.engine.symbolName)
                                .font(.caption2)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 14)
                            Text(game.title)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(game.engine.shortBadge)
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.accentColor.opacity(0.18), in: Capsule())
                            Image(systemName: "play.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private func runtimeHealthWidget(span: HakuPopoverWidgetSpan) -> some View {
        let external = appState.resolvedRuntimes.filter { !$0.descriptor.isBuiltIn }
        let installed = external.filter(\.isAvailable).count
        let updates = appState.updateChecker.availableUpdateCount
        return Button {
            closePopoverImmediately()
            appState.showMainWindow(section: .runtimes)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "cpu")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.teal)
                Text(span.cols < 4
                    ? "\(installed)/\(external.count)"
                    : "\(t("运行时", "Runtimes")): \(installed)/\(external.count) · \(RuntimeStorageManager.formatBytes(appState.totalManagedRuntimeBytes))")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 2)
                if updates > 0 {
                    Text("↑\(updates)")
                        .font(.system(size: 9.5, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.22), in: Capsule())
                        .foregroundStyle(.orange)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassEffect(.clear.interactive(), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var quickDropWidget: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            Image(systemName: dropModel.isDropTargeted ? "arrow.down.circle.fill" : "arrow.down.doc")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(dropModel.isDropTargeted ? Color.accentColor : .secondary)
            Text(t("拖入游戏文件夹 / .zip / .7z / .exe 导入", "Drop Game Folder / .zip / .7z / .exe Here"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    dropModel.isDropTargeted ? Color.accentColor : Color.primary.opacity(0.18),
                    style: StrokeStyle(lineWidth: 1.3, dash: [5, 3])
                )
        )
        .onDrop(of: [.fileURL], isTargeted: Binding(
            get: { dropModel.isDropTargeted },
            set: { dropModel.isDropTargeted = $0 }
        )) { providers in
            var accepted = false
            for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                accepted = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        closePopoverImmediately()
                        await appState.importURL(url)
                        appState.showMainWindow(section: .allGames)
                    }
                }
            }
            return accepted
        }
    }
}
