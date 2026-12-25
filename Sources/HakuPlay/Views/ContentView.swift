import HakuCore
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        let selectionBinding = Binding<SidebarSection?>(
            get: { appState.selectedSidebar },
            set: { next in
                if let next {
                    appState.selectedSidebar = next
                }
            }
        )
        let stats = computeSidebarStats()
        let activeEngines = GameEngine.allCases.filter { (stats.engineCounts[$0] ?? 0) > 0 }
        let updateCount = appState.updateChecker.availableUpdateCount
        let hasAppUpdate = appState.appUpdateManager.state.hasActionableUpdate
        let activeCount = appState.activeSessions.filter(\.isRunning).count

        NavigationSplitView {
            List(selection: selectionBinding) {
                Section(appState.t("游戏库", "LIBRARY")) {
                    sidebarRow(
                        section: .allGames,
                        title: appState.t("全部游戏", "All Games"),
                        symbol: "square.grid.2x2.fill",
                        badge: appState.games.count > 0 ? "\(appState.games.count)" : nil
                    )
                    .tag(SidebarSection.allGames)

                    sidebarRow(
                        section: .favorites,
                        title: appState.t("收藏夹", "Favorites"),
                        symbol: "star.fill",
                        badge: stats.favoriteCount > 0 ? "\(stats.favoriteCount)" : nil
                    )
                    .tag(SidebarSection.favorites)

                    sidebarRow(
                        section: .discover,
                        title: appState.t("发现 / 下载", "Discover"),
                        symbol: "safari",
                        badge: nil
                    )
                    .tag(SidebarSection.discover)
                }

                if !activeEngines.isEmpty {
                    Section(appState.t("引擎分类", "ENGINES")) {
                        ForEach(activeEngines) { engine in
                            let count = stats.engineCounts[engine] ?? 0
                            sidebarRow(
                                section: .engine(engine),
                                title: engine.shortBadge,
                                symbol: engine.symbolName,
                                badge: "\(count)"
                            )
                            .tag(SidebarSection.engine(engine))
                        }
                    }
                }

                Section(appState.t("工具", "TOOLS")) {
                    sidebarRow(
                        section: .runtimes,
                        title: appState.t("运行时管理", "Runtime Manager"),
                        symbol: "cpu",
                        badge: updateCount > 0 ? "↑\(updateCount)" : nil,
                        badgeAccent: updateCount > 0
                    )
                    .tag(SidebarSection.runtimes)

                    sidebarRow(
                        section: .aiStudio,
                        title: appState.t("AI 与翻译工作台", "AI & Translation"),
                        symbol: "sparkles",
                        badge: nil
                    )
                    .tag(SidebarSection.aiStudio)
                }
            }
            .listStyle(.sidebar)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .navigationSplitViewColumnWidth(min: 204, ideal: 224, max: 260)
            .safeAreaInset(edge: .top, spacing: 4) {
                HStack(spacing: 10) {
                    PlayfolioIcon(size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(PlayfolioBrand.name)
                            .font(.headline.weight(.bold))
                        Text(appState.hardwareProfile.editionLabel)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 6)
            }
            .safeAreaInset(edge: .bottom, spacing: 6) {
                VStack(spacing: 6) {
                    Divider()
                        .padding(.horizontal, 12)

                    Button {
                        appState.openSettings(.menuBarPopover)
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(activeCount > 0 ? Color.green : Color.blue)
                                .frame(width: 7, height: 7)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(appState.t("菜单栏后台常驻", "Menu Bar Resident"))
                                    .font(.caption.weight(.semibold))
                                Text(activeCount > 0
                                    ? appState.t("运行中 \(activeCount) 款 · 定制", "\(activeCount) Live · Customize")
                                    : appState.t("后台常驻 · 定制弹窗", "Background · Customize"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(appState.t("关闭主窗口后保持菜单栏常驻，点击可定制弹窗与钉选指标", "Keeps running in Menu Bar when closed. Click to customize popover & pinned metrics."))

                    Button {
                        appState.openSettings(.general)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(appState.t("设置...", "Settings..."))
                                .font(.callout.weight(.medium))
                            Spacer(minLength: 4)
                            if hasAppUpdate {
                                Text("↑")
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.orange.opacity(0.22), in: Capsule())
                                    .foregroundStyle(.orange)
                            }
                            Text("⌘,")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(appState.t("打开独立设置窗口 (⌘,)", "Open Settings window (⌘,)"))
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        } detail: {
            Group {
                switch appState.selectedSidebar {
                case .allGames, .favorites, .engine:
                    LibraryView()
                case .discover:
                    DiscoverGamesView()
                case .runtimes:
                    RuntimeManagerView()
                case .aiStudio:
                    AITranslationStudioView()
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .navigationTitle(sectionTitle)
            .navigationSubtitle(sectionSubtitle)
            .toolbar {
                if showsImportButtons {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button {
                            appState.pickAndImportFolder()
                        } label: {
                            Label(appState.t("导入文件夹", "Import Folder"), systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(.glass)

                        Button {
                            appState.pickAndImportArchive()
                        } label: {
                            Label(appState.t("导入压缩包", "Import Archive"), systemImage: "archivebox")
                        }
                        .buttonStyle(.glass)
                    }

                    ToolbarSpacer(.fixed, placement: .primaryAction)
                }

                ToolbarItem(placement: .primaryAction) {
                    if appState.isOCROverlayVisible {
                        Button {
                            appState.toggleOCROverlay()
                        } label: {
                            Label(appState.t("OCR 开启中", "OCR Active"), systemImage: "checkmark.circle.fill")
                                .labelStyle(.titleAndIcon)
                        }
                        .buttonStyle(.glassProminent)
                        .help(appState.t("切换游戏侧边实时翻译窗 (⇧⌘T)", "Toggle game-bound live translator (⇧⌘T)"))
                    } else {
                        Button {
                            appState.toggleOCROverlay()
                        } label: {
                            Label("Local OCR", systemImage: "text.viewfinder")
                                .labelStyle(.titleAndIcon)
                        }
                        .buttonStyle(.glass)
                        .help(appState.t("切换游戏侧边实时翻译窗 (⇧⌘T)", "Toggle game-bound live translator (⇧⌘T)"))
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !appState.activeSessions.isEmpty {
                    ActiveSessionsFloatingBar()
                        .padding(.top, 6)
                        .padding(.bottom, 12)
                }
            }
            .overlay(alignment: .bottom) {
                if let toast = appState.toastMessage {
                    HStack(spacing: 10) {
                        Text(toast)
                            .font(.callout.weight(.medium))
                        if let actionTitle = appState.toastActionTitle,
                           let action = appState.toastAction {
                            Button(actionTitle) {
                                action()
                                appState.dismissToast()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
                    .padding(.bottom, appState.activeSessions.isEmpty ? 16 : 62)
                    .allowsHitTesting(appState.toastAction != nil)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .overlay {
            if appState.isBusy {
                ZStack {
                    Color.black.opacity(0.32).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.large)
                        Text(appState.busyMessage)
                            .font(.callout.weight(.medium))
                    }
                    .padding(24)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
        .alert("Notice", isPresented: Binding(
            get: { appState.bannerError != nil },
            set: { if !$0 { appState.bannerError = nil } }
        )) {
            Button("OK", role: .cancel) { appState.bannerError = nil }
        } message: {
            Text(appState.bannerError ?? "")
        }
        .sheet(item: $state.inspectingGame) { game in
            GameInspectorSheet(game: game)
        }
        .sheet(item: $state.viewingSessionLogs) { session in
            LogViewerSheet(session: session)
        }
        .sheet(isPresented: $state.showingInstallLog) {
            InstallLogSheet()
        }
        .sheet(item: $state.activeDiagnostic) { report in
            LaunchDiagnosticSheet(report: report)
        }
        .sheet(isPresented: $state.showingOnboarding) {
            OnboardingView()
        }
    }

    // MARK: - Sidebar Row

    private func sidebarRow(
        section: SidebarSection,
        title: String,
        symbol: String,
        badge: String?,
        badgeAccent: Bool = false
    ) -> some View {
        let isSelected = appState.selectedSidebar == section
        return HStack(spacing: 8) {
            Label {
                Text(title)
                    .lineLimit(1)
            } icon: {
                Image(systemName: symbol)
            }
            Spacer(minLength: 4)
            if let badge {
                Text(badge)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        badgeAccent ? Color.orange.opacity(0.24) : Color.primary.opacity(isSelected ? 0.14 : 0.10),
                        in: Capsule()
                    )
                    .foregroundStyle(badgeAccent ? .orange : (isSelected ? .primary : .secondary))
            }
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.primary)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isSelected ? appState.t("已选中", "Selected") : "")
    }

    private var showsImportButtons: Bool {
        switch appState.selectedSidebar {
        case .allGames, .favorites, .engine, .discover:
            return true
        case .runtimes, .aiStudio:
            return false
        }
    }

    private func computeSidebarStats() -> (favoriteCount: Int, engineCounts: [GameEngine: Int]) {
        var favs = 0
        var counts: [GameEngine: Int] = [:]
        for game in appState.games {
            if game.isFavorite { favs += 1 }
            counts[game.engine, default: 0] += 1
        }
        return (favs, counts)
    }

    private var sectionTitle: String {
        switch appState.selectedSidebar {
        case .allGames: return appState.t("游戏库", "Game Library")
        case .favorites: return appState.t("收藏夹", "Favorites")
        case .discover: return appState.t("发现 / 下载", "Discover")
        case .engine(let e): return e.displayName
        case .runtimes: return appState.t("运行时管理", "Runtime Manager")
        case .aiStudio: return appState.t("AI 与翻译工作台", "AI & Translation")
        }
    }

    private var sectionSubtitle: String {
        switch appState.selectedSidebar {
        case .allGames, .favorites, .engine:
            return appState.t(
                "拖入文件夹、.exe、.zip、.7z、.rar 或 .swf 即可导入",
                "Drop folders, .exe, .zip, .7z, .rar, or .swf"
            )
        case .discover:
            return appState.t(
                "自带源（默认零启用）与直链压缩包导入",
                "Bring Your Own Source & direct archive URL import"
            )
        case .runtimes:
            return appState.t(
                "开源运行时安装、版本巡检与进程沙盒",
                "Open-source runtime governance & isolated processes"
            )
        case .aiStudio:
            return appState.t(
                "侧边实时翻译、MTool 词典、大模型排障与原生汉化",
                "Live translator, MTool dictionaries, AI diagnostics & localization"
            )
        }
    }
}

private struct ActiveSessionsFloatingBar: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let sessions = appState.activeSessions
        let exitedCount = sessions.filter { !$0.isRunning }.count
        let s = appState.settings

        GlassEffectContainer(spacing: 8) {
            VStack(alignment: .trailing, spacing: 6) {
                if exitedCount >= 2 {
                    Button(appState.t("清空已退出 (\(exitedCount))", "Clear Exited (\(exitedCount))")) {
                        appState.clearExitedSessions()
                    }
                    .buttonStyle(.glass)
                    .controlSize(.mini)
                    .shadow(color: .black.opacity(0.20), radius: 5, y: 2)
                }

                if sessions.count > 3 {
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(spacing: 6) {
                            ForEach(sessions) { session in
                                sessionCard(session: session, settings: s)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(maxHeight: 168)
                } else {
                    VStack(spacing: 6) {
                        ForEach(sessions) { session in
                            sessionCard(session: session, settings: s)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private func sessionCard(session: RunningSession, settings: AppSettings) -> some View {
        let running = appState.activeSessions.filter(\.isRunning)
        let number = running.count > 1 ? (running.firstIndex { $0.id == session.id }.map { $0 + 1 } ?? 0) : 0
        SessionStrip(appState: appState, session: session, layout: settings.resolvedSessionBar,
                     number: number, selected: appState.selectedControlSession?.id == session.id)
            .padding(4)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12))
    }
}
