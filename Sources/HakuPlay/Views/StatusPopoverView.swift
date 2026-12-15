import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class PopoverDropModel: ObservableObject {
    @Published var isDropTargeted = false
}

@MainActor
private final class PopoverRowHoverModel: ObservableObject {
    @Published var isHovered = false
}

struct StatusPopoverView: View {
    @Bindable var appState: AppState
    let isEditMode: Bool
    let studioState: PopoverStudioState?
    let closePopover: () -> Void
    let closePopoverImmediately: () -> Void

    @Environment(\.colorScheme) private var colorScheme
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
    private var readableAccent: Color {
        colorScheme == .light ? Color(red: 0.706, green: 0.325, blue: 0.035) : Color.accentColor
    }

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
                    .macOSScrollGutter(leading: 14, trailing: 18, top: 8, bottom: 8, indicatorTrailing: 3, indicatorVertical: 6)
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
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    if !isEditMode {
                        PopoverResizeGrip()
                            .padding(.trailing, 3)
                            .padding(.bottom, 3)
                    }
                }
            }
        }
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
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
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .glassEffect(.clear, in: Capsule())
            .help(t("点击顶部菜单栏图标可随时唤回主库窗口", "Click the Menu Bar icon anytime to reopen the main window"))

            if !isEditMode {
                HakuHoverGlassPillButton(
                    title: "",
                    systemImage: "slider.horizontal.3",
                    compact: true
                ) {
                    closePopoverImmediately()
                    appState.selectedSettingsTab = .popoverStudio
                    appState.showMainWindow(section: .settings)
                }
                .help(t("自定义外观与菜单栏弹窗布局", "Customize Appearance & Popover Layout"))
            }
        }
    }

    private func footerRow(isSlender: Bool) -> some View {
        HStack(spacing: 5) {
            HakuHoverGlassPillButton(
                title: isSlender ? "" : t("主窗", "Main"),
                systemImage: "macwindow",
                compact: true
            ) {
                closePopoverImmediately()
                appState.showMainWindow(section: .allGames)
            }

            HakuHoverGlassPillButton(
                title: isSlender ? "" : t("运行时", "Runtimes"),
                systemImage: "cpu",
                compact: true
            ) {
                closePopoverImmediately()
                appState.showMainWindow(section: .runtimes)
            }

            HakuHoverGlassPillButton(
                title: isSlender ? "" : t("设置", "Settings"),
                systemImage: "gearshape",
                compact: true
            ) {
                closePopoverImmediately()
                appState.selectedSettingsTab = .general
                appState.showMainWindow(section: .settings)
            }

            Spacer(minLength: 2)

            HakuHoverGlassPillButton(
                title: isSlender ? "" : t("退出", "Quit"),
                systemImage: "power",
                compact: true,
                tint: .red
            ) {
                NSApp.terminate(nil)
            }
        }
        .padding(.trailing, 8)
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
            },
            onCommitPinnedMenuBar: { committedPins, _ in
                appState.settings.pinnedMenuBarItems = committedPins
                appState.notifyMenuBarPinsChanged()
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
                id: "popover.tile.localOCR",
                title: widget.compactTileTitle(lang),
                fullTitle: appState.isOCROverlayVisible ? t("OCR 开启中", "OCR Active") : "Local OCR",
                subtitle: appState.isOCROverlayVisible ? t("点击收起 · ⇧⌘T", "Active · ⇧⌘T") : "⇧⌘T",
                symbol: widget.systemImage,
                tint: Color.accentColor,
                isActive: appState.isOCROverlayVisible,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.toggleOCROverlay()
            }

        case .openLibrary:
            actionTile(
                id: "popover.tile.openLibrary",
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
                id: "popover.tile.importFolder",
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
                id: "popover.tile.importArchive",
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
                id: "popover.tile.discoverGames",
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

        case .upscalerToggle:
            let running = appState.activeSessions.first(where: \.isRunning)
            actionTile(
                id: "popover.tile.upscalerToggle",
                title: widget.compactTileTitle(lang),
                fullTitle: appState.isUpscalerVisible ? t("超清开启中", "HD Active") : t("超清视口", "HD Viewport"),
                subtitle: appState.isUpscalerVisible ? t("点击关闭 · ⌥⌘U", "Active · ⌥⌘U") : "MetalFX · ⌥⌘U",
                symbol: appState.isUpscalerVisible ? "sparkles.tv.fill" : "sparkles.tv",
                tint: .cyan,
                isActive: appState.isUpscalerVisible,
                span: visibleSpan
            ) {
                closePopoverImmediately()
                appState.toggleHDUpscaler(
                    preferredTitle: running?.game.title,
                    preferredPID: running?.processIdentifier,
                    engineHint: running?.game.engine
                )
            }

        case .telemetryOverview:
            telemetryOverviewWidget(span: visibleSpan)

        case .fpsMeter:
            let tel = appState.telemetryMonitor.primaryTelemetry
            singleTelemetryTile(
                title: "FPS",
                valueText: tel?.formattedFPS ?? "—",
                unitOrSubtitle: tel?.fpsSource.localizedLabel(lang) ?? t("等待游戏帧率", "Idle"),
                symbol: "speedometer",
                tint: .green,
                history: tel?.fpsHistory ?? [],
                maxDomain: 120,
                span: visibleSpan
            )

        case .memoryMeter:
            let tel = appState.telemetryMonitor.primaryTelemetry
            singleTelemetryTile(
                title: t("内存", "RAM"),
                valueText: tel?.compactMemory ?? "—",
                unitOrSubtitle: tel.map { "\($0.formattedMemory) · \($0.processCount) proc" } ?? t("未运行游戏", "Idle"),
                symbol: "memorychip",
                tint: .purple,
                history: tel?.memoryHistoryMB ?? [],
                maxDomain: max(512, (tel?.memoryHistoryMB.max() ?? 512) * 1.25),
                span: visibleSpan
            )

        case .cpuMeter:
            let tel = appState.telemetryMonitor.primaryTelemetry
            singleTelemetryTile(
                title: "CPU",
                valueText: tel?.formattedCPU ?? "—",
                unitOrSubtitle: tel.map { "\($0.processCount) \(t("进程", "proc"))" } ?? t("未运行游戏", "Idle"),
                symbol: "cpu",
                tint: .blue,
                history: tel?.cpuHistory ?? [],
                maxDomain: 100,
                span: visibleSpan
            )

        case .gpuMeter:
            let tel = appState.telemetryMonitor.primaryTelemetry
            singleTelemetryTile(
                title: "GPU",
                valueText: tel?.formattedGPU ?? "—",
                unitOrSubtitle: tel?.formattedGPUMemory.map { "VRAM \($0)" } ?? "IOKit Metal",
                symbol: "display",
                tint: .orange,
                history: tel?.gpuHistory ?? [],
                maxDomain: 100,
                span: visibleSpan
            )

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
        id: String,
        title: String,
        fullTitle: String,
        subtitle: String,
        symbol: String,
        tint: Color,
        isActive: Bool = false,
        span: HakuPopoverWidgetSpan,
        action: @escaping () -> Void
    ) -> some View {
        AppleTVParallaxButton(
            id: id,
            store: appState.parallaxStore,
            maxTiltDegrees: 8.0,
            maxOffset: 6.0,
            cornerRadius: 15,
            accentGlow: tint,
            isEnabled: !isEditMode,
            action: action
        ) { parallax, hovered in
            Group {
                if span.cols == 1 {
                    VStack(spacing: 5) {
                        Image(systemName: symbol)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isActive ? .black : tint)
                            .offset(x: parallax.width * 0.85, y: parallax.height * 0.85)
                        Text(title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isActive ? .black : .primary)
                            .lineLimit(1)
                            .offset(x: parallax.width * 0.45, y: parallax.height * 0.45)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HStack(spacing: 9) {
                        Image(systemName: symbol)
                            .font(.system(size: span.rows > 1 ? 20 : 16, weight: .semibold))
                            .foregroundStyle(isActive ? .black : tint)
                            .frame(width: 26)
                            .offset(x: parallax.width * 0.85, y: parallax.height * 0.85)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(fullTitle)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(isActive ? .black : .primary)
                                .lineLimit(1)
                            Text(subtitle)
                                .font(.caption2)
                                .foregroundStyle(isActive ? AnyShapeStyle(Color.black.opacity(0.75)) : AnyShapeStyle(.secondary))
                                .lineLimit(1)
                        }
                        .offset(x: parallax.width * 0.45, y: parallax.height * 0.45)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(
                isActive
                    ? tint.opacity(hovered ? 0.96 : 0.88)
                    : Color.primary.opacity(hovered ? 0.095 : 0.055),
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
        }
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
                        Button {
                            closePopoverImmediately()
                            appState.focusSession(session)
                        } label: {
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
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            appState.toggleHDUpscaler(
                                preferredTitle: session.game.title,
                                engineHint: session.game.engine
                            )
                        } label: {
                            Image(systemName: appState.isUpscalerVisible ? "sparkles.tv.fill" : "sparkles.tv")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .tint(appState.isUpscalerVisible ? readableAccent : .primary)
                        .help(appState.t("切换超清放大视口", "Toggle HD Upscale Viewport"))

                        Button(t("停止", "Stop")) {
                            appState.stopSession(session)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .tint(.red)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(running.isEmpty ? Color.primary.opacity(0.10) : Color.green.opacity(0.28), lineWidth: 0.8)
        )
    }

    private func gameBoostWidget(span: HakuPopoverWidgetSpan) -> some View {
        let speedPresets: [Double] = [1.0, 1.2, 1.5, 2.0]
        let currentSpeed = appState.settings.defaultGameSpeed
        let muted = appState.settings.defaultStartMuted
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.needle.fill")
                    .font(.caption)
                    .foregroundStyle(readableAccent)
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
                        .tint(selected ? readableAccent : .primary)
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
                        .font(.caption2.monospaced().weight(.semibold))
                        .foregroundStyle(readableAccent)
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
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.8)
        )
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
                    .buttonStyle(.bordered)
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
                    let isRunning = appState.isGameRunning(game.id)
                    QuickLaunchRowButton(
                        game: game,
                        isRunning: isRunning,
                        accentColor: readableAccent
                    ) {
                        closePopoverImmediately()
                        if let running = appState.runningSession(for: game.id) {
                            appState.focusSession(running)
                        } else {
                            Task { await appState.launch(game) }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.8)
        )
    }

    private func runtimeHealthWidget(span: HakuPopoverWidgetSpan) -> some View {
        let external = appState.resolvedRuntimes.filter { !$0.descriptor.isBuiltIn }
        let installed = external.filter(\.isAvailable).count
        let updates = appState.updateChecker.availableUpdateCount
        return AppleTVParallaxButton(
            id: "popover.tile.runtimeHealth",
            store: appState.parallaxStore,
            maxTiltDegrees: 6.0,
            maxOffset: 4.5,
            cornerRadius: 15,
            accentGlow: updates > 0 ? .orange : .teal,
            isEnabled: !isEditMode
        ) {
            closePopoverImmediately()
            appState.showMainWindow(section: .runtimes)
        } content: { parallax, hovered in
            HStack(spacing: 8) {
                Image(systemName: "cpu")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.teal)
                    .offset(x: parallax.width * 0.7, y: parallax.height * 0.7)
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
            .background(Color.primary.opacity(hovered ? 0.095 : 0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
    }

    private func telemetryOverviewWidget(span: HakuPopoverWidgetSpan) -> some View {
        let tel = appState.telemetryMonitor.primaryTelemetry
        let expanded = span.rows >= 2

        return VStack(alignment: .leading, spacing: expanded ? 8 : 6) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tel != nil ? Color.green : .secondary)
                Text(tel?.gameTitle ?? t("实时性能监控", "LIVE TELEMETRY"))
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(tel != nil ? .primary : .secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let tel {
                    Text("\(tel.processCount) \(t("进程", "proc"))")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                } else {
                    Text(t("闲时零开销", "0% Idle"))
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }

            if let tel {
                if expanded {
                    HStack(spacing: 8) {
                        telemetryOverviewMetricBox(
                            label: "FPS",
                            value: tel.formattedFPS,
                            color: .green,
                            history: tel.fpsHistory,
                            maxDomain: 120
                        )
                        telemetryOverviewMetricBox(
                            label: t("内存", "RAM"),
                            value: tel.compactMemory,
                            color: .purple,
                            history: tel.memoryHistoryMB,
                            maxDomain: max(512, (tel.memoryHistoryMB.max() ?? 512) * 1.25)
                        )
                        telemetryOverviewMetricBox(
                            label: "CPU",
                            value: tel.formattedCPU,
                            color: .blue,
                            history: tel.cpuHistory,
                            maxDomain: 100
                        )
                        telemetryOverviewMetricBox(
                            label: "GPU",
                            value: tel.formattedGPU,
                            color: .orange,
                            history: tel.gpuHistory,
                            maxDomain: 100
                        )
                    }
                } else {
                    HStack(spacing: 6) {
                        telemetryCompactPill(label: "FPS", value: tel.formattedFPS, color: .green)
                        telemetryCompactPill(label: "RAM", value: tel.compactMemory, color: .purple)
                        telemetryCompactPill(label: "CPU", value: tel.formattedCPU, color: .blue)
                        telemetryCompactPill(label: "GPU", value: tel.formattedGPU, color: .orange)
                    }
                }
            } else {
                Spacer(minLength: 0)
                Text(t("启动任意游戏后自动开启 1Hz 帧率、内存与 CPU/GPU 实时遥测。", "Launch any game to stream live 1Hz FPS, RAM, CPU, and GPU telemetry."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(tel != nil ? Color.green.opacity(0.24) : Color.primary.opacity(0.10), lineWidth: 0.8)
        )
    }

    private func telemetryCompactPill(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                .foregroundStyle(value == "—" ? Color.secondary : color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func telemetryOverviewMetricBox(
        label: String,
        value: String,
        color: Color,
        history: [Double],
        maxDomain: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                .foregroundStyle(value == "—" ? Color.secondary : color)
                .lineLimit(1)
            TelemetrySparklineView(samples: history, tint: color, maxDomain: maxDomain)
                .frame(height: 26)
        }
        .padding(7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func singleTelemetryTile(
        title: String,
        valueText: String,
        unitOrSubtitle: String,
        symbol: String,
        tint: Color,
        history: [Double],
        maxDomain: Double,
        span: HakuPopoverWidgetSpan
    ) -> some View {
        let isExpanded = span.cols >= 2 || span.rows >= 2
        return Group {
            if span.cols == 1 && span.rows == 1 {
                VStack(spacing: 3) {
                    Image(systemName: symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(valueText)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(valueText == "—" ? .secondary : .primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(title)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: symbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(tint)
                        Text(title)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 2)
                        Text(valueText)
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundStyle(valueText == "—" ? Color.secondary : tint)
                            .lineLimit(1)
                    }
                    if isExpanded {
                        TelemetrySparklineView(samples: history, tint: tint, maxDomain: maxDomain)
                            .frame(maxHeight: .infinity)
                    }
                    Text(unitOrSubtitle)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.8)
        )
    }

    private var quickDropWidget: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            Image(systemName: dropModel.isDropTargeted ? "arrow.down.circle.fill" : "arrow.down.doc")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(dropModel.isDropTargeted ? readableAccent : .secondary)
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
            Color.primary.opacity(dropModel.isDropTargeted ? 0.10 : 0.045),
            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    dropModel.isDropTargeted ? readableAccent : Color.primary.opacity(0.18),
                    style: StrokeStyle(lineWidth: 1.3, dash: [5, 3])
                )
        }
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

private struct TelemetrySparklineView: View {
    let samples: [Double]
    let tint: Color
    let maxDomain: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let clean = samples.filter(\.isFinite)

            if clean.count < 2 || w < 8 || h < 6 {
                Rectangle()
                    .fill(tint.opacity(0.16))
                    .frame(height: 1.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            } else {
                let effectiveMax = max(1.0, max(maxDomain, clean.max() ?? 1.0))
                let stepX = w / CGFloat(max(1, clean.count - 1))
                let points: [CGPoint] = clean.enumerated().map { idx, val in
                    let x = CGFloat(idx) * stepX
                    let normY = min(1.0, max(0.0, val / effectiveMax))
                    let y = h - CGFloat(normY) * (h - 2.0) - 1.0
                    return CGPoint(x: x, y: y)
                }

                ZStack {
                    Path { path in
                        guard let first = points.first, let last = points.last else { return }
                        path.move(to: CGPoint(x: first.x, y: h))
                        path.addLine(to: first)
                        for pt in points.dropFirst() {
                            path.addLine(to: pt)
                        }
                        path.addLine(to: CGPoint(x: last.x, y: h))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.28), tint.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        guard let first = points.first else { return }
                        path.move(to: first)
                        for pt in points.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                }
            }
        }
    }
}

private struct QuickLaunchRowButton: View {
    let game: GameEntry
    let isRunning: Bool
    let accentColor: Color
    let action: () -> Void

    @StateObject private var hoverModel = PopoverRowHoverModel()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: isRunning ? "play.circle.fill" : game.engine.symbolName)
                    .font(.caption2)
                    .foregroundStyle(isRunning ? .green : accentColor)
                    .frame(width: 14)
                Text(game.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(game.engine.shortBadge)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(accentColor.opacity(0.14), in: Capsule())
                Image(systemName: isRunning ? "macwindow" : "play.fill")
                    .font(.caption2)
                    .foregroundStyle(isRunning ? .green : .secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                Color.primary.opacity(hoverModel.isHovered ? 0.11 : 0.05),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .onHover { hoverModel.isHovered = $0 }
    }
}
