import HakuCore
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        HStack(spacing: 0) {
            sidebar
                .frame(width: 212)
                .background(Color.primary.opacity(0.035))

            Divider()

            VStack(spacing: 0) {
                detailHeader

                Divider()

                Group {
                    switch appState.selectedSidebar {
                    case .allGames, .favorites, .engine:
                        LibraryView()
                    case .discover:
                        DiscoverGamesView()
                    case .runtimes:
                        RuntimeManagerView()
                    case .translationOCR:
                        TranslationSettingsView()
                    case .settings:
                        SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(minWidth: 0, maxWidth: .infinity)
            .clipped()
            .background(Color(nsColor: .windowBackgroundColor))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !appState.activeSessions.isEmpty {
                    ActiveSessionsFloatingBar()
                        .padding(.top, 6)
                        .padding(.bottom, 12)
                }
            }
            .overlay(alignment: .bottom) {
                if let toast = appState.toastMessage {
                    Text(toast)
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
                        .padding(.bottom, appState.activeSessions.isEmpty ? 16 : 62)
                        .allowsHitTesting(false)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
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

    // MARK: - Left Sidebar (LocalOCR Calm Native Style)

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                PlayfolioIcon(size: 40)

                VStack(alignment: .leading, spacing: 1) {
                    Text(PlayfolioBrand.name)
                        .font(.headline.weight(.bold))
                    Text(appState.hardwareProfile.editionLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 28)
            .padding(.bottom, 6)

            ScrollView(showsIndicators: true) {
                VStack(alignment: .leading, spacing: 3) {
                    SidebarSectionHeader(title: appState.t("游戏库", "LIBRARY"))
                    SidebarRowButton(
                        title: appState.t("全部游戏", "All Games"),
                        symbol: "square.grid.2x2.fill",
                        badge: appState.games.count > 0 ? "\(appState.games.count)" : nil,
                        isSelected: appState.selectedSidebar == .allGames
                    ) {
                        appState.selectedSidebar = .allGames
                    }

                    let stats = computeSidebarStats()
                    SidebarRowButton(
                        title: appState.t("收藏夹", "Favorites"),
                        symbol: "star.fill",
                        badge: stats.favoriteCount > 0 ? "\(stats.favoriteCount)" : nil,
                        isSelected: appState.selectedSidebar == .favorites
                    ) {
                        appState.selectedSidebar = .favorites
                    }

                    SidebarRowButton(
                        title: appState.t("发现 / 下载", "Discover"),
                        symbol: "safari",
                        badge: nil,
                        isSelected: appState.selectedSidebar == .discover
                    ) {
                        appState.selectedSidebar = .discover
                    }

                    let activeEngines = GameEngine.allCases.filter { (stats.engineCounts[$0] ?? 0) > 0 }
                    if !activeEngines.isEmpty {
                        SidebarSectionHeader(title: appState.t("引擎分类", "ENGINES"))
                            .padding(.top, 7)
                        ForEach(activeEngines) { engine in
                            let count = stats.engineCounts[engine] ?? 0
                            SidebarRowButton(
                                title: engine.shortBadge,
                                symbol: engine.symbolName,
                                badge: "\(count)",
                                isSelected: appState.selectedSidebar == .engine(engine)
                            ) {
                                appState.selectedSidebar = .engine(engine)
                            }
                        }
                    }

                    SidebarSectionHeader(title: appState.t("系统与工具", "SYSTEM"))
                        .padding(.top, 7)
                    let updateCount = appState.updateChecker.availableUpdateCount
                    SidebarRowButton(
                        title: appState.t("运行时管理", "Runtime Manager"),
                        symbol: "cpu",
                        badge: updateCount > 0 ? "↑\(updateCount)" : nil,
                        badgeAccent: updateCount > 0,
                        isSelected: appState.selectedSidebar == .runtimes
                    ) {
                        appState.selectedSidebar = .runtimes
                    }
                    SidebarRowButton(
                        title: appState.t("翻译与 OCR", "Translation & OCR"),
                        symbol: "text.viewfinder",
                        badge: nil,
                        isSelected: appState.selectedSidebar == .translationOCR
                    ) {
                        appState.selectedSidebar = .translationOCR
                    }
                    let hasAppUpdate = appState.appUpdateManager.state.hasActionableUpdate
                    SidebarRowButton(
                        title: appState.t("设置与弹窗", "Settings"),
                        symbol: "gearshape.fill",
                        badge: hasAppUpdate ? "↑" : nil,
                        badgeAccent: hasAppUpdate,
                        isSelected: appState.selectedSidebar == .settings
                    ) {
                        appState.selectedSidebar = .settings
                    }
                }
                .padding(.bottom, 10)
            }
            .mask {
                VStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 12)
                }
            }

            Spacer(minLength: 4)

            Divider()
                .padding(.horizontal, 12)
                .padding(.bottom, 4)

            let activeCount = appState.activeSessions.filter(\.isRunning).count
            Button {
                appState.selectedSettingsTab = .popoverStudio
                appState.selectedSidebar = .settings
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
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(appState.t("关闭主窗口后保持菜单栏常驻，点击顶部状态栏图标可随时唤回主库", "Closing main window keeps \(PlayfolioBrand.name) running in the Menu Bar. Click the menu bar icon anytime to reopen."))
            .padding(.horizontal, 10)
            .padding(.bottom, 14)
        }
    }

    // MARK: - Detail Header

    private var detailHeader: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sectionTitle)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                Text(sectionSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(minWidth: 160, alignment: .leading)

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                if showsImportButtons {
                    HeaderActionButton(title: appState.t("导入文件夹", "Import Folder"), symbol: "folder.badge.plus", isProminent: false) {
                        appState.pickAndImportFolder()
                    }
                    HeaderActionButton(title: appState.t("导入压缩包", "Import Archive"), symbol: "archivebox", isProminent: false) {
                        appState.pickAndImportArchive()
                    }
                }
                HeaderActionButton(
                    title: appState.isOCROverlayVisible ? appState.t("OCR 开启中", "OCR Active") : "Local OCR",
                    symbol: appState.isOCROverlayVisible ? "checkmark.circle.fill" : "text.viewfinder",
                    isProminent: appState.isOCROverlayVisible
                ) {
                    appState.toggleOCROverlay()
                }
                .help(appState.t("切换 Apple Vision 悬浮翻译取景框 (⇧⌘T)", "Toggle floating Vision OCR translation overlay (⇧⌘T)"))
            }
            .layoutPriority(1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private var showsImportButtons: Bool {
        switch appState.selectedSidebar {
        case .allGames, .favorites, .engine, .discover:
            return true
        case .runtimes, .translationOCR, .settings:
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
        case .discover: return appState.t("发现免费游戏与 URL 导入", "Discover Games & URL Import")
        case .engine(let e): return e.displayName
        case .runtimes: return appState.t("运行时管理中心", "Runtime Manager")
        case .translationOCR: return appState.t("翻译与 Local OCR", "Translation & Local OCR")
        case .settings: return appState.t("\(PlayfolioBrand.name) 设置与弹窗定制", "Settings & Popover Studio")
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
                "BYOS 可选开源免费站（默认零启用）与直链 URL 一键下载解压",
                "Bring Your Own Source (zero defaults enabled) & direct archive URL importer"
            )
        case .runtimes:
            return appState.t(
                "开源运行时一键安装、版本巡检与进程沙盒治理",
                "One-click open-source runtime governance & isolated process manager"
            )
        case .translationOCR:
            return appState.t(
                "Apple Vision 悬浮翻译取景框、MTool 词典及 Ollama / OpenAI 备选翻译",
                "Apple Vision floating OCR overlay, MTool dictionaries & Ollama/OpenAI fallback"
            )
        case .settings:
            return appState.t(
                "中英文语言切换、常驻生命周期、控制中心菜单栏弹窗实时定制与默认倍速",
                "Bilingual switcher, resident lifecycle, WYSIWYG menu bar popover & default gameplay boost"
            )
        }
    }
}

private struct HeaderActionButton: View {
    let title: String
    let symbol: String
    let isProminent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(isProminent ? .black : .primary)
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(
                    isProminent ? Color.accentColor : Color.primary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isProminent ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct SidebarSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 16)
            .padding(.bottom, 2)
    }
}

@MainActor
private final class SidebarRowHoverState: ObservableObject {
    @Published var isHovered = false
}

private struct SidebarRowButton: View {
    let title: String
    let symbol: String
    let badge: String?
    var badgeAccent: Bool = false
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var hover = SidebarRowHoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 13.5, weight: .semibold))
                    .frame(width: 18)
                Text(title)
                    .font(.callout.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let badge {
                    Text(badge)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(
                            isSelected
                                ? Color.black.opacity(0.22)
                                : (badgeAccent ? Color.orange.opacity(0.25) : Color.primary.opacity(0.10)),
                            in: Capsule()
                        )
                        .foregroundStyle(isSelected ? .black : (badgeAccent ? .orange : .primary))
                }
            }
            .foregroundStyle(isSelected ? .black : .primary)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 36, alignment: .leading)
            .background(
                isSelected
                    ? Color.accentColor
                    : (hover.isHovered ? Color.primary.opacity(0.07) : Color.clear),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .onHover { hovering in
            hover.isHovered = hovering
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
