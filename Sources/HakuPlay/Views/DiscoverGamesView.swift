import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class DiscoverViewModel: ObservableObject {
    @Published var directURLInput: String = ""
    @Published var showAddSourcePopover: Bool = false
    @Published var newSourceName: String = ""
    @Published var newSourceKind: GameSourceKind = .rssFeed
    @Published var newSourceURL: String = ""
    @Published var newSourceTag: String = "Indie"
}

struct DiscoverGamesView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var vm = DiscoverViewModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private let columns = [
        GridItem(.adaptive(minimum: 270, maximum: 380), spacing: 12)
    ]

    var body: some View {
        let enabledPortals = appState.settings.catalogSources.filter { $0.isEnabled && $0.kind == .webPortal }
        let enabledFeedCount = appState.settings.catalogSources.filter { $0.isEnabled && $0.kind != .webPortal }.count

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Card 1: Direct URL 1-Click Downloader & Importer
                directURLCard

                // Card 2: Optional BYOS Game Sources Manager (Zero enabled by default)
                sourcesManagerCard

                // Card 3: Enabled Japanese / Indie Web Portals Strip
                if !enabledPortals.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t("已启用的网页直达站（点击前往浏览免费作品，下载后拖入即可运行）", "Enabled Free Game Portals (Browse, Download, Drop onto \(PlayfolioBrand.name))"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 10) {
                            ForEach(enabledPortals) { portal in
                                if let url = portal.url {
                                    Link(destination: url) {
                                        HStack(spacing: 8) {
                                            Image(systemName: "safari")
                                                .foregroundStyle(Color.accentColor)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(portal.name)
                                                    .font(.callout.weight(.semibold))
                                                Text(portal.tag)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            Image(systemName: "arrow.up.right")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        .padding(11)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }

                // Card 4: Discovered Feed Results
                if let err = appState.sourceFetchError {
                    Label(err, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                }

                if appState.isFetchingSources {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(t("正在拉取已启用的游戏订阅源...", "Fetching enabled indie game feeds..."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .center)
                } else if !appState.discoveredItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(t("发现列表 (\(appState.discoveredItems.count))", "Discovered Titles (\(appState.discoveredItems.count))"))
                                .font(.headline)
                            Spacer()
                            Button(t("刷新列表", "Refresh")) {
                                Task { await appState.refreshEnabledSources() }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(appState.discoveredItems) { item in
                                discoveredItemCard(item)
                            }
                        }
                    }
                } else if enabledFeedCount > 0 {
                    HStack {
                        Text(t("已启用 \(enabledFeedCount) 个订阅源，点击「拉取列表」获取最新免费独立游戏。", "\(enabledFeedCount) RSS/JSON source(s) enabled — click Fetch Feeds to load titles."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(t("拉取列表", "Fetch Feeds")) {
                            Task { await appState.refreshEnabledSources() }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(16)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
                } else if enabledPortals.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "shield.checkered")
                            .font(.system(size: 26))
                            .foregroundStyle(.secondary)
                        Text(t("默认不预设开启任何外部游戏源", "Zero External Game Sources Enabled by Default"))
                            .font(.callout.weight(.semibold))
                        Text(t("你可以在上方自由开启 itch.io / Freem! / NovelGame.jp 等开源免费站，添加自己的 RSS/JSON 目录源，或直接粘贴直链下载游玩。", "Enable optional open/free indie sources above, add custom RSS/JSON feeds, or paste a direct archive URL to download & play."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 520)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity)
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
        .macOSScrollGutter(leading: 20, trailing: 22, top: 20, bottom: 24)
    }

    private var directURLCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(t("直链 URL 一键下载并导入", "Direct URL One-Click Download & Import"), systemImage: "arrow.down.circle.fill")
                    .font(.headline)
                Spacer()
                Text(".zip / .7z / .rar / .swf / .exe")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }

            Text(t("输入任意公开游戏压缩包或文件直链，\(PlayfolioBrand.name) 会自动高速下载、处理 Shift-JIS/GBK 编码并识别引擎加入游戏库。", "Paste a direct archive or game file URL. \(PlayfolioBrand.name) downloads, decodes Shift-JIS/GBK filenames, fingerprints the engine, and imports it."))
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                TextField("https://example.com/my-indie-game.zip", text: $vm.directURLInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))

                if appState.directDownloadProgress != nil {
                    Button(t("取消下载", "Cancel")) {
                        appState.cancelDirectDownload()
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                } else {
                    Button {
                        appState.downloadAndImportDirectURL(vm.directURLInput)
                    } label: {
                        Label(t("下载并导入", "Download & Import"), systemImage: "arrow.down.to.line")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.directURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            if let progress = appState.directDownloadProgress {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: progress)
                        .tint(Color.accentColor)
                    Text(appState.directDownloadDetail)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var sourcesManagerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(t("可选游戏源 (BYOS · Bring Your Own Source)", "Optional Game Sources (BYOS)"), systemImage: "dot.radiowaves.left.and.right")
                    .font(.headline)
                Spacer()
                Button {
                    vm.showAddSourcePopover.toggle()
                } label: {
                    Label(t("添加自定义源...", "Add Custom Source..."), systemImage: "plus")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .popover(isPresented: $vm.showAddSourcePopover) {
                    addSourcePopover
                }

                Button {
                    Task { await appState.refreshEnabledSources() }
                } label: {
                    Label(t("拉取已启用源", "Fetch Enabled"), systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(appState.isFetchingSources || !appState.settings.catalogSources.contains(where: { $0.isEnabled && $0.kind != .webPortal }))
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 360), spacing: 8)], spacing: 8) {
                ForEach(appState.settings.catalogSources) { source in
                    HStack(spacing: 8) {
                        HakuToggleSwitch(
                            isOn: Binding(
                                get: { source.isEnabled },
                                set: { _ in appState.toggleCatalogSource(id: source.id) }
                            ),
                            isMini: true
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(source.name)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Text(source.tag)
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.accentColor.opacity(0.16), in: Capsule())
                            }
                            Text(source.kind.displayName(lang))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 2)

                        if !source.isBuiltInPreset {
                            Button {
                                appState.removeCatalogSource(id: source.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(9)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(source.isEnabled ? Color.accentColor.opacity(0.35) : Color.primary.opacity(0.06), lineWidth: 1)
                    )
                }
            }
        }
        .padding(16)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var addSourcePopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("添加自定义 RSS / JSON 源", "Add Custom RSS / JSON Source"))
                .font(.headline)

            TextField(t("源名称（如：我的免费独立游戏源）", "Source Name"), text: $vm.newSourceName)
                .textFieldStyle(.roundedBorder)

            Picker(t("源类型", "Type"), selection: $vm.newSourceKind) {
                ForEach(GameSourceKind.allCases) { kind in
                    Text(kind.displayName(lang)).tag(kind)
                }
            }

            TextField("https://itch.io/games/free/tag-rpg-maker.xml", text: $vm.newSourceURL)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11.5, design: .monospaced))

            TextField(t("标签（如：RPG Maker / VN）", "Tag"), text: $vm.newSourceTag)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button(t("取消", "Cancel")) {
                    vm.showAddSourcePopover = false
                }
                .buttonStyle(.bordered)
                Button(t("添加并启用", "Add & Enable")) {
                    appState.addCustomCatalogSource(
                        name: vm.newSourceName,
                        kind: vm.newSourceKind,
                        urlString: vm.newSourceURL,
                        tag: vm.newSourceTag
                    )
                    vm.newSourceName = ""
                    vm.newSourceURL = ""
                    vm.showAddSourcePopover = false
                    Task { await appState.refreshEnabledSources() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.newSourceURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    private func discoveredItemCard(_ item: DiscoveredGameItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                Text(item.title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 4)
                if let hint = item.engineHint {
                    Text(hint)
                        .font(.system(size: 9.5, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }
            }

            if !item.summary.isEmpty {
                Text(item.summary)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Text(item.sourceName)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)

                Spacer()

                if let dl = item.directDownloadURL {
                    Button {
                        appState.downloadAndImportDirectURL(dl.absoluteString)
                    } label: {
                        Label(t("一键下载", "Download"), systemImage: "arrow.down.circle.fill")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                } else {
                    Link(destination: item.pageURL) {
                        Label(t("打开页面 ↗", "Open Page ↗"), systemImage: "safari")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
