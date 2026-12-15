import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class LibraryViewModel: ObservableObject {
    @Published var isDropTargeted = false
}

struct LibraryView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var viewModel = LibraryViewModel()

    private let columns = [
        GridItem(.adaptive(minimum: 300, maximum: 400), spacing: 14)
    ]

    var body: some View {
        @Bindable var state = appState
        let visibleGames = appState.filteredGames

        VStack(spacing: 0) {
            HStack(spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(appState.t("搜索游戏名或引擎...", "Search games or engines..."), text: $state.searchText)
                        .textFieldStyle(.plain)
                    if !state.searchText.isEmpty {
                        Button {
                            state.searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
                .frame(maxWidth: 320)

                Spacer()

                Button {
                    Task { await appState.createAndImportDemoGame() }
                } label: {
                    Label(appState.t("体验内置 Demo", "Try Built-in Demo"), systemImage: "sparkles")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            Divider().opacity(0.45)

            if visibleGames.isEmpty {
                EmptyLibraryDropView(isDropTargeted: viewModel.isDropTargeted)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(visibleGames) { game in
                            GameCardView(game: game)
                                .frame(maxHeight: .infinity, alignment: .top)
                        }
                    }
                }
                .macOSScrollGutter(leading: 20, trailing: 22, top: 20, bottom: 24, indicatorTrailing: 4, indicatorVertical: 6)
            }
        }
        .overlay {
            if viewModel.isDropTargeted && !visibleGames.isEmpty {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(14)
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "arrow.down.doc.fill")
                                .font(.system(size: 34))
                            Text(appState.t("拖入游戏文件夹、.exe、.zip、.7z、.rar 或 .swf 即可导入", "Drop Game Folder, .exe, .zip, .7z, .rar, or .swf"))
                                .font(.headline)
                        }
                        .padding(22)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
            }
        }
        .onDrop(of: [.fileURL], isTargeted: Binding(
            get: { viewModel.isDropTargeted },
            set: { viewModel.isDropTargeted = $0 }
        )) { providers in
            handleDrop(providers: providers)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                guard let data = item as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                Task { @MainActor in
                    await appState.importURL(url)
                }
            }
        }
        return accepted
    }
}

private struct EmptyLibraryDropView: View {
    @Environment(AppState.self) private var appState
    let isDropTargeted: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 78, height: 78)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(spacing: 6) {
                    Text(appState.t("将任意经典 PC 游戏拖入此处", "Drop Any Classic PC Game Here"))
                        .font(.title3.weight(.bold))
                    Text(appState.t("支持 RPG Maker (2000~MZ)、KiriKiri2/Z、ONScripter、TyranoScript、Ren'Py、Flash (.swf)、HTML5、Windows .exe (Micro-Wine) 及 Shift-JIS/GBK 压缩包。", "Supports RPG Maker (2000~MZ), KiriKiri2/Z, ONScripter, TyranoScript, Ren'Py, Flash (.swf), HTML5, Windows .exe (Micro-Wine), and Shift-JIS / GBK ZIP archives."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 500)
                }

                HStack(spacing: 10) {
                    Button(appState.t("导入文件夹...", "Import Folder...")) {
                        appState.pickAndImportFolder()
                    }
                    .buttonStyle(.borderedProminent)

                    Button(appState.t("导入压缩包 (.zip/.7z/.rar)...", "Import Archive (.zip/.7z/.rar)...")) {
                        appState.pickAndImportArchive()
                    }
                    .buttonStyle(.bordered)

                    Button(appState.t("启动内置 Demo RPG", "Launch Built-in Demo RPG")) {
                        Task { await appState.createAndImportDemoGame() }
                    }
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 56)
            .padding(.horizontal, 24)
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor : Color.primary.opacity(0.14),
                    style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])
                )
                .background(
                    (isDropTargeted ? Color.accentColor.opacity(0.08) : Color.primary.opacity(0.025)),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .padding(20)
        )
    }
}

@MainActor
private final class CardHoverModel: ObservableObject {
    @Published var isHovered = false
}

private struct GameCardView: View {
    @Environment(AppState.self) private var appState
    let game: GameEntry
    @StateObject private var hoverModel = CardHoverModel()

    private var runtimeAvailable: Bool {
        appState.resolvedRuntime(for: game.preferredBackend)?.isAvailable ?? false
    }

    private var runningSession: RunningSession? {
        appState.runningSession(for: game.id)
    }

    var body: some View {
        let activeSession = runningSession
        let isRunning = activeSession != nil
        let isHovered = hoverModel.isHovered

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                GameIconThumbnail(game: game)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .top, spacing: 6) {
                        Text(game.title)
                            .font(.headline)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        if isRunning {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 6, height: 6)
                                Text(appState.t("运行中", "Running"))
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.green)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.15), in: Capsule())
                        } else if game.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption)
                                .foregroundStyle(.yellow)
                        }
                    }

                    Text(game.subEngineDetail ?? game.engine.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        BadgePill(text: game.engine.shortBadge, color: .accentColor)
                        BadgePill(
                            text: runtimeAvailable ? game.preferredBackend.shortBadgeName : appState.t("缺少运行时", "Runtime Missing"),
                            color: runtimeAvailable ? .green : .orange
                        )
                    }
                }
            }

            let activeWarnings = game.activeWarnings
            if !activeWarnings.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Text(activeWarnings[0])
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            let cardInstallState = appState.installManager.state(for: game.preferredBackend)
            if case .downloading(let progress, let detail) = cardInstallState {
                VStack(alignment: .leading, spacing: 3) {
                    ProgressView(value: progress).progressViewStyle(.linear)
                    Text("\(appState.t("正在安装", "Installing")) \(game.preferredBackend.shortBadgeName): \(detail)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else if case .fetchingMetadata = cardInstallState {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(appState.t("正在获取 \(game.preferredBackend.shortBadgeName) 最新版本...", "Fetching \(game.preferredBackend.shortBadgeName) release..."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else if case .extracting = cardInstallState {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(appState.t("正在解压 \(game.preferredBackend.shortBadgeName)...", "Extracting \(game.preferredBackend.shortBadgeName)..."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            HStack {
                Text(formattedPlayTime(game.playTimeSeconds))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Spacer()

                Button {
                    appState.inspectingGame = game
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(appState.t("配置运行后端、编码、兼容参数与 MTool 词典", "Configure backend, encoding, and MTool dictionary"))

                let installState = appState.installManager.state(for: game.preferredBackend)
                if let activeSession {
                    Button {
                        appState.focusSession(activeSession)
                    } label: {
                        Label(appState.t("切回", "Focus"), systemImage: "macwindow")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.green)
                    .controlSize(.small)

                    Button {
                        appState.stopSession(activeSession)
                    } label: {
                        Image(systemName: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .controlSize(.small)
                    .help(appState.t("停止运行此游戏", "Stop running game"))
                } else if runtimeAvailable {
                    if isHovered {
                        Button {
                            Task { await appState.launch(game) }
                        } label: {
                            Label(appState.t("启动", "Play"), systemImage: "play.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else {
                        Button {
                            Task { await appState.launch(game) }
                        } label: {
                            Label(appState.t("启动", "Play"), systemImage: "play.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(Color.accentColor)
                        .controlSize(.small)
                    }
                } else if installState.isInProgress {
                    Button {
                        appState.cancelRuntimeInstall(game.preferredBackend)
                    } label: {
                        HStack(spacing: 4) {
                            ProgressView().controlSize(.mini)
                            Text(appState.t("取消", "Cancel"))
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.red)
                } else if RuntimeInstallCatalog.canAutoInstall(game.preferredBackend) {
                    Button {
                        appState.installRuntime(game.preferredBackend, autoLaunchGame: game)
                    } label: {
                        Label("\(appState.t("安装", "Install")) \(game.preferredBackend.shortBadgeName)", systemImage: "arrow.down.circle.fill")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                } else {
                    Button {
                        appState.selectedSidebar = .runtimes
                    } label: {
                        Label(appState.t("前往配置", "Setup"), systemImage: "cpu")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            Color.primary.opacity(isHovered ? 0.075 : 0.045),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    isRunning ? Color.green.opacity(0.45) : Color.primary.opacity(isHovered ? 0.16 : 0.08),
                    lineWidth: 1
                )
        )
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .onHover { hovering in
            hoverModel.isHovered = hovering
        }
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture(count: 2) {
            if let activeSession {
                appState.focusSession(activeSession)
            } else if runtimeAvailable {
                Task { await appState.launch(game) }
            } else {
                appState.inspectingGame = game
            }
        }
        .contextMenu {
            Button(appState.t("启动", "Play")) {
                Task { await appState.launch(game) }
            }
            Button(game.isFavorite ? appState.t("取消收藏", "Unfavorite") : appState.t("收藏", "Favorite")) {
                Task { await appState.toggleFavorite(game) }
            }
            Button(appState.t("游戏配置...", "Game Settings...")) {
                appState.inspectingGame = game
            }
            Button(appState.t("在 Finder 显示游戏目录", "Reveal Game Folder in Finder")) {
                NSWorkspace.shared.activateFileViewerSelecting([game.rootURL])
            }
            Divider()
            Button(appState.t("从游戏库移除", "Remove from Library"), role: .destructive) {
                Task { await appState.removeGame(game) }
            }
        }
    }

    private func formattedPlayTime(_ seconds: TimeInterval) -> String {
        if seconds < 60 { return appState.t("从未游玩", "Never played") }
        let mins = Int(seconds / 60)
        if mins < 60 { return appState.t("已游玩 \(mins) 分钟", "\(mins)m played") }
        let hours = mins / 60
        let remMins = mins % 60
        return appState.t("已游玩 \(hours) 小时 \(remMins) 分钟", "\(hours)h \(remMins)m played")
    }
}

@MainActor
private final class GameIconCache {
    static let shared = GameIconCache()

    private let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 200
        c.totalCostLimit = 32 * 1024 * 1024
        return c
    }()

    func image(for url: URL) -> NSImage? {
        let key = url.path as NSString
        if let hit = cache.object(forKey: key) {
            return hit
        }
        guard let loaded = NSImage(contentsOf: url) else { return nil }
        let targetSize = NSSize(width: 100, height: 100)
        let resized = NSImage(size: targetSize, flipped: false) { rect in
            loaded.draw(in: rect)
            return true
        }
        let cost = 100 * 100 * 4
        cache.setObject(resized, forKey: key, cost: cost)
        return resized
    }
}

private struct GameIconThumbnail: View {
    let game: GameEntry

    var body: some View {
        Group {
            if let iconURL = game.iconURL, let nsImage = GameIconCache.shared.image(for: iconURL) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color.accentColor.opacity(0.16)
                    Image(systemName: game.engine.symbolName)
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .frame(width: 50, height: 50)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.primary.opacity(0.10)))
    }
}

private struct BadgePill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }
}
