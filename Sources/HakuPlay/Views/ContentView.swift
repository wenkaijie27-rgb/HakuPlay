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
                    case .runtimes:
                        RuntimeManagerView()
                    case .translationOCR:
                        TranslationSettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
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
        .preferredColorScheme(.dark)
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
    }

    // MARK: - Left Sidebar (LocalOCR Calm Native Style)

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 30, height: 30)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text("HakuPlay")
                        .font(.headline.weight(.bold))
                    Text(appState.hardwareProfile.editionLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 34)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    SidebarSectionHeader(title: "LIBRARY")
                    SidebarRowButton(
                        title: "All Games",
                        symbol: "square.grid.2x2.fill",
                        badge: appState.games.count > 0 ? "\(appState.games.count)" : nil,
                        isSelected: appState.selectedSidebar == .allGames
                    ) {
                        appState.selectedSidebar = .allGames
                    }

                    let stats = computeSidebarStats()
                    SidebarRowButton(
                        title: "Favorites",
                        symbol: "star.fill",
                        badge: stats.favoriteCount > 0 ? "\(stats.favoriteCount)" : nil,
                        isSelected: appState.selectedSidebar == .favorites
                    ) {
                        appState.selectedSidebar = .favorites
                    }

                    let activeEngines = GameEngine.allCases.filter { (stats.engineCounts[$0] ?? 0) > 0 }
                    if !activeEngines.isEmpty {
                        SidebarSectionHeader(title: "ENGINES")
                            .padding(.top, 10)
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

                    SidebarSectionHeader(title: "SYSTEM")
                        .padding(.top, 10)
                    let updateCount = appState.updateChecker.availableUpdateCount
                    SidebarRowButton(
                        title: "Runtime Manager",
                        symbol: "cpu",
                        badge: updateCount > 0 ? "↑\(updateCount)" : nil,
                        badgeAccent: updateCount > 0,
                        isSelected: appState.selectedSidebar == .runtimes
                    ) {
                        appState.selectedSidebar = .runtimes
                    }
                    SidebarRowButton(
                        title: "Translation & OCR",
                        symbol: "text.viewfinder",
                        badge: nil,
                        isSelected: appState.selectedSidebar == .translationOCR
                    ) {
                        appState.selectedSidebar = .translationOCR
                    }
                }
            }

            Spacer(minLength: 8)

            Divider()
                .padding(.horizontal, 12)
                .padding(.bottom, 4)

            HStack(spacing: 8) {
                Circle()
                    .fill(Color.green)
                    .frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Menu Bar Resident")
                        .font(.caption.weight(.semibold))
                    Text("Stays active when closed")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                HeaderActionButton(title: "Import Folder", symbol: "folder.badge.plus", isProminent: false) {
                    appState.pickAndImportFolder()
                }
                HeaderActionButton(title: "Import Archive", symbol: "archivebox", isProminent: false) {
                    appState.pickAndImportArchive()
                }
                HeaderActionButton(title: "Local OCR", symbol: "text.viewfinder", isProminent: true) {
                    appState.toggleOCROverlay()
                }
                .help("Toggle floating Vision OCR translation overlay (⇧⌘T)")
            }
            .layoutPriority(1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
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
        case .allGames: return "Game Library"
        case .favorites: return "Favorites"
        case .engine(let e): return e.displayName
        case .runtimes: return "Runtime Manager"
        case .translationOCR: return "Translation & Local OCR"
        }
    }

    private var sectionSubtitle: String {
        switch appState.selectedSidebar {
        case .allGames, .favorites, .engine:
            return "Tier 1 / 2 / 3 native launcher · Drop folders, .exe, .zip, .7z, .rar, or .swf"
        case .runtimes:
            return "One-click open-source runtime governance & isolated process manager"
        case .translationOCR:
            return "Apple Vision floating OCR overlay, MTool dictionaries & Ollama/OpenAI fallback"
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
        let exitedCount = appState.activeSessions.filter { !$0.isRunning }.count

        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(appState.activeSessions) { session in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(session.isRunning ? Color.green : Color.secondary)
                                    .frame(width: 7, height: 7)
                                Text(session.game.title)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Text(session.backend.shortBadgeName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)

                                if let report = appState.sessionDiagnostics[session.id] {
                                    Button("Diagnose") {
                                        appState.activeDiagnostic = report
                                    }
                                    .buttonStyle(.glass)
                                    .controlSize(.mini)
                                    .tint(.orange)
                                }

                                if !session.logs.isEmpty {
                                    Button("Logs") {
                                        appState.viewingSessionLogs = session
                                    }
                                    .buttonStyle(.glass)
                                    .controlSize(.mini)
                                }

                                if session.isRunning && session.backend != .wkWebView {
                                    Button("Stop") {
                                        session.terminate()
                                    }
                                    .buttonStyle(.glass)
                                    .controlSize(.mini)
                                    .tint(.red)
                                } else if !session.isRunning {
                                    Button {
                                        appState.dismissSession(session)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(.secondary)
                                    .help("Dismiss finished session")
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .mask {
                    if exitedCount >= 2 {
                        HStack(spacing: 0) {
                            Rectangle()
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 16)
                        }
                    } else {
                        Rectangle()
                    }
                }

                if exitedCount >= 2 {
                    Rectangle()
                        .fill(Color.primary.opacity(0.14))
                        .frame(width: 1, height: 16)
                        .padding(.horizontal, 6)

                    Button("Clear") {
                        appState.clearExitedSessions()
                    }
                    .buttonStyle(.glass)
                    .controlSize(.mini)
                    .padding(.trailing, 10)
                    .padding(.vertical, 6)
                }
            }
            .glassEffect(.regular, in: Capsule())
            .shadow(color: .black.opacity(0.30), radius: 10, y: 4)
        }
        .padding(.horizontal, 20)
    }
}
