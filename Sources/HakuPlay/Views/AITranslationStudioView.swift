import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class NativeLocalizationViewModel: ObservableObject {
    @Published var selectedGameID: UUID?
    @Published var targetLanguage: TranslationLanguageCode = .zhHans
    @Published var isScanning = false
    @Published var scanError = ""
    @Published var scanErrorRecommendsLiveTranslator = false
    @Published var scannedPackage: LocalizationPackage?
    @Published var exportedChunks: [LocalizationMarkdownChunk] = []
    @Published var promptPreviewText = ""
    @Published var showPreviewDisclosure = false
    @Published var statusNotice = ""

    @Published var showingPasteSheet = false
    @Published var pastedReplyText = ""
    @Published var importedTranslations: [String: String] = [:]
    @Published var validation: LocalizationImportValidation?
    @Published var showControlIssues = false

    @Published var customDestinationRoot: URL?
    @Published var isCloning = false
    @Published var cloneError = ""
    @Published var lastCloneResult: LocalizationCloneResult?
    @Published var lastClonedGameTitle = ""

    func clearForSelectionChange() {
        scanError = ""
        scanErrorRecommendsLiveTranslator = false
        scannedPackage = nil
        exportedChunks = []
        promptPreviewText = ""
        statusNotice = ""
        importedTranslations = [:]
        validation = nil
        cloneError = ""
        lastCloneResult = nil
        lastClonedGameTitle = ""
    }
}

@MainActor
private final class StudioCommunityFeedViewModel: ObservableObject {
    @Published var newName = ""
    @Published var newKind: CommunityFeedKind = .mtoolDictionary
    @Published var newURL = ""
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var statusMessage = ""
    @Published var pendingDictSource: CommunityFeedSource?
    @Published var pendingDictEntries: [String: String] = [:]
    @Published var pendingDictPreview: MToolMergePreview?
    @Published var dictMergeStrategy: MToolMergeStrategy = .fillMissingOnly
    @Published var pendingRecipePreview: CommunityRecipeFeedPreview?
    @Published var overwriteExistingRecipeOverrides = false
}

struct AITranslationStudioView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var feedModel = StudioCommunityFeedViewModel()
    @StateObject private var locModel = NativeLocalizationViewModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(spacing: 0) {
            // Top pill switcher with visible checkmark indicators
            HStack(spacing: 8) {
                ForEach(AIStudioTab.allCases) { tab in
                    let isSelected = appState.selectedAIStudioTab == tab
                    Button {
                        appState.selectedAIStudioTab = tab
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.caption)
                                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            Image(systemName: tab.systemImage)
                                .font(.caption)
                            Text(tab.localizedTitle(lang))
                                .font(.callout.weight(isSelected ? .semibold : .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.09), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                }

                Spacer(minLength: 8)

                Button {
                    appState.openSettings(.translationOCR)
                } label: {
                    Label(t("在线翻译设置...", "Translation Settings..."), systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            Divider().opacity(0.35)

            ScrollView {
                Group {
                    switch appState.selectedAIStudioTab {
                    case .liveTranslation:
                        liveTranslationTabContent
                    case .diagnosticsLLM:
                        AITroubleshooterView()
                    case .nativeLocalization:
                        nativeLocalizationTabContent
                    }
                }
                .frame(maxWidth: 860, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
            .macOSScrollGutter(leading: 20, trailing: 22, top: 18, bottom: 40)
        }
        .onAppear {
            appState.refreshDiagnosticSessions()
        }
    }

    // MARK: - Tab 1: Live Translation & MTool

    private var liveTranslationTabContent: some View {
        let runningGames = appState.activeSessions.filter(\.isRunning)
        let activeEngine = appState.translationSettings.engine

        return VStack(alignment: .leading, spacing: 14) {
            // Hero Card: Game-Bound Side-by-Side Live Translator
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "rectangle.split.2x1.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 40, height: 40)
                        .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(t("游戏侧边实时翻译窗 (⇧⌘T)", "Game-Bound Side-by-Side Live Translator (⇧⌘T)"))
                                .font(.headline)
                            InfoHintButton(
                                title: t("无感贴合窗口说明", "Window-Bound OCR"),
                                message: t(
                                    "无边框单层液态玻璃浮窗，绑定目标窗口后自动切焦并共进退。默认识别全窗口，也可点击「框选」直接在游戏窗口上拖动选取范围（随缩放等比同步）；提供刷新按钮与简洁原文/译文双框。",
                                    "Borderless single-surface Liquid Glass panel that focuses and moves with your bound window. Defaults to full window with optional drag-to-select region (tracks resize), explicit Refresh button, and clean Original + Translated boxes."
                                )
                            )
                        }
                        HStack(spacing: 8) {
                            Label(activeEngine.localizedShortBadge(lang), systemImage: activeEngine.systemImage)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.08), in: Capsule())

                            Text("\(appState.translationSettings.sourceLanguage.localizedName(lang)) → \(appState.translationSettings.targetLanguageCode.localizedName(lang))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                            if let first = runningGames.first {
                                Label(t("检测到运行中：\(first.game.displayTitle)", "Running: \(first.game.displayTitle)"), systemImage: "play.circle.fill")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.green)
                                    .lineLimit(1)
                            } else {
                                Text(t("无运行中游戏（仍可绑定任意窗口）", "No active game (can bind any window)"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer(minLength: 8)
                }

                HStack(spacing: 10) {
                    Button {
                        appState.toggleOCROverlay()
                    } label: {
                        Label(
                            appState.isOCROverlayVisible
                                ? t("关闭实时翻译窗 (⇧⌘T)", "Close Live Translator (⇧⌘T)")
                                : t("打开侧边实时翻译窗 (⇧⌘T)", "Open Side-by-Side Translator (⇧⌘T)"),
                            systemImage: appState.isOCROverlayVisible ? "checkmark.circle.fill" : "text.viewfinder"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(appState.isOCROverlayVisible ? .green : Color.accentColor)

                    Button {
                        appState.openSettings(.translationOCR)
                    } label: {
                        Label(t("切换引擎与系统语言包...", "Engine & Language Packs..."), systemImage: "globe")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Global MTool Dictionary Card
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Label(t("全局 MTool 词典", "Global MTool Dictionary"), systemImage: "books.vertical.fill")
                        .font(.headline)
                    InfoHintButton(
                        title: t("MTool 词典说明", "About MTool Dictionaries"),
                        message: t(
                            "识别到对白时会优先查询已加载的全局 ManualTransFile.json 词典（毫秒级命中且零网络请求）；未命中再交由在线实时翻译引擎处理。",
                            "OCR matches check your loaded ManualTransFile.json first (instant offline hit) before falling back to the selected online translation engine."
                        )
                    )
                }

                HStack(spacing: 10) {
                    Button(t("加载全局 MTool JSON...", "Load Shared MTool JSON...")) {
                        appState.loadSharedMToolDictionary()
                    }
                    .buttonStyle(.bordered)

                    Button(t("合并补丁 JSON...", "Merge Patch JSON...")) {
                        appState.mergeSharedMToolDictionary()
                    }
                    .buttonStyle(.bordered)

                    Button(t("导出全局 JSON...", "Export Shared JSON...")) {
                        appState.exportSharedMToolDictionary()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // BYOS Community Feeds Card (prose tucked into InfoHintButton)
            communityFeedsSection
        }
    }

    // MARK: - BYOS Community Feeds

    private var communityFeedsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label(
                    t("社区词典与兼容配方订阅 (BYOS)", "Community Feeds & Recipes (BYOS)"),
                    systemImage: "tray.and.arrow.down.fill"
                )
                .font(.headline)
                InfoHintButton(
                    title: t("安全只读预览说明", "Read-Only Preview Safety"),
                    message: t(
                        "默认不内置任何第三方订阅地址。添加自选 https:// 或本地 JSON 源后，拉取仅做只读预览与冲突安全合并；兼容配方永远忽略 DLL 覆盖、自定义参数、环境变量与路径字段。",
                        "No third-party feed URLs are bundled by default. Added https:// or local JSON feeds are fetched read-only for preview and conflict-safe merge. Unsafe fields (DLL overrides, args, env, paths) are always ignored."
                    )
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    TextField(t("订阅名称（如 个人词典补丁）", "Feed name..."), text: $feedModel.newName)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 220)
                    Picker("", selection: $feedModel.newKind) {
                        ForEach(CommunityFeedKind.allCases) { kind in
                            Text(kind.localizedTitle(lang)).tag(kind)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                HStack(spacing: 8) {
                    TextField("https://example.com/feed.json", text: $feedModel.newURL)
                        .textFieldStyle(.roundedBorder)
                    Button(t("选择本地 JSON...", "Local JSON...")) {
                        appState.pickLocalCommunityFeedFile { url in
                            feedModel.newURL = url.absoluteString
                            if feedModel.newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                feedModel.newName = url.deletingPathExtension().lastPathComponent
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Button(t("添加源", "Add Feed")) {
                        let rawURL = feedModel.newURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !rawURL.isEmpty else { return }
                        let rawName = feedModel.newName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let finalName = rawName.isEmpty ? (URL(string: rawURL)?.lastPathComponent ?? "Custom Feed") : rawName
                        appState.settings.communityFeeds.append(
                            CommunityFeedSource(name: finalName, kind: feedModel.newKind, urlString: rawURL)
                        )
                        feedModel.newName = ""
                        feedModel.newURL = ""
                        feedModel.errorMessage = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(feedModel.newURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            if appState.settings.communityFeeds.isEmpty {
                Text(t("尚未添加任何订阅源。", "No community feeds configured yet."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 2)
            } else {
                Divider().opacity(0.35)
                ForEach(appState.settings.communityFeeds) { source in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(source.name)
                                    .font(.callout.weight(.medium))
                                Text(source.kind.localizedTitle(lang))
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Color.accentColor.opacity(0.14), in: Capsule())
                                    .foregroundStyle(Color.accentColor)
                            }
                            Text(source.urlString)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button(feedModel.isLoading ? t("读取中...", "Loading...") : t("拉取并预览", "Fetch & Preview")) {
                            previewFeed(source)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(feedModel.isLoading)

                        Button(role: .destructive) {
                            appState.settings.communityFeeds.removeAll { $0.id == source.id }
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t("移除订阅源", "Remove feed"))
                    }
                }
            }

            if !feedModel.errorMessage.isEmpty {
                Text(feedModel.errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if !feedModel.statusMessage.isEmpty {
                Text(feedModel.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.green)
            }

            if let dictPreview = feedModel.pendingDictPreview, let dictSource = feedModel.pendingDictSource {
                VStack(alignment: .leading, spacing: 8) {
                    Text(t(
                        "词典合并预览：\(dictSource.name)（新增 \(dictPreview.newKeysCount) · 冲突 \(dictPreview.conflictKeysCount) · 相同 \(dictPreview.identicalKeysCount)）",
                        "Dictionary preview: \(dictSource.name) (+\(dictPreview.newKeysCount) new · \(dictPreview.conflictKeysCount) conflicts · \(dictPreview.identicalKeysCount) identical)"
                    ))
                    .font(.caption.weight(.semibold))

                    if !dictPreview.sampleConflicts.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(t("冲突示例（最多显示 5 条）：", "Sample conflicts (up to 5):"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.orange)
                            ForEach(dictPreview.sampleConflicts) { sample in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(sample.key).font(.caption2.monospaced().bold())
                                    Text(t("本地：\(sample.localValue)", "Local: \(sample.localValue)"))
                                        .font(.caption2).foregroundStyle(.secondary)
                                    Text(t("订阅：\(sample.incomingValue)", "Feed: \(sample.incomingValue)"))
                                        .font(.caption2).foregroundStyle(.blue)
                                }
                            }
                        }
                        .padding(8)
                        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    ForEach(MToolMergeStrategy.allCases) { strat in
                        let chosen = feedModel.dictMergeStrategy == strat
                        Button {
                            feedModel.dictMergeStrategy = strat
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(chosen ? Color.accentColor : .secondary)
                                Text(strat.localizedTitle(lang)).font(.caption)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                        .accessibilityValue(chosen ? t("已选中", "Selected") : "")
                    }

                    HStack(spacing: 8) {
                        Button(t("确认合并", "Confirm Merge")) {
                            let entries = feedModel.pendingDictEntries
                            let strat = feedModel.dictMergeStrategy
                            Task {
                                let res = await appState.commitCommunityDictionaryMerge(entries, strategy: strat)
                                feedModel.statusMessage = t(
                                    "已合并完成：新增 \(res.addedCount)，覆盖 \(res.overwrittenCount)，跳过冲突 \(res.skippedConflictCount)。",
                                    "Merge complete: +\(res.addedCount) added, \(res.overwrittenCount) updated, \(res.skippedConflictCount) skipped."
                                )
                                feedModel.pendingDictPreview = nil
                                feedModel.pendingDictEntries = [:]
                                feedModel.pendingDictSource = nil
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button(t("取消", "Cancel")) {
                            feedModel.pendingDictPreview = nil
                            feedModel.pendingDictEntries = [:]
                            feedModel.pendingDictSource = nil
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(12)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            }

            if let recipePreview = feedModel.pendingRecipePreview {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(t(
                            "兼容配方预览：\(recipePreview.feedName)（共 \(recipePreview.totalRecipes) 条，匹配本机 \(recipePreview.matchedGames.count) 款）",
                            "Recipe preview: \(recipePreview.feedName) (\(recipePreview.totalRecipes) recipes, \(recipePreview.matchedGames.count) matched)"
                        ))
                        .font(.caption.weight(.semibold))
                        Spacer()
                        Button(t("关闭预览", "Close")) {
                            feedModel.pendingRecipePreview = nil
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }

                    if !recipePreview.ignoredUnsafeFields.isEmpty {
                        Label(
                            t(
                                "已自动忽略不安全字段：\(recipePreview.ignoredUnsafeFields.joined(separator: ", "))",
                                "Ignored unsafe fields: \(recipePreview.ignoredUnsafeFields.joined(separator: ", "))"
                            ),
                            systemImage: "shield.lefthalf.filled"
                        )
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    }

                    HStack(spacing: 12) {
                        Button {
                            feedModel.overwriteExistingRecipeOverrides = false
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: !feedModel.overwriteExistingRecipeOverrides ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(!feedModel.overwriteExistingRecipeOverrides ? Color.accentColor : .secondary)
                                Text(t("仅补充未覆盖项（安全默认）", "Fill unset fields only"))
                                    .font(.caption2)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(!feedModel.overwriteExistingRecipeOverrides ? .isSelected : [])

                        Button {
                            feedModel.overwriteExistingRecipeOverrides = true
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: feedModel.overwriteExistingRecipeOverrides ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(feedModel.overwriteExistingRecipeOverrides ? Color.accentColor : .secondary)
                                Text(t("覆盖已有兼容设置", "Overwrite existing"))
                                    .font(.caption2)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(feedModel.overwriteExistingRecipeOverrides ? .isSelected : [])
                    }

                    if recipePreview.matchedGames.isEmpty {
                        Text(t("本机游戏库中没有与订阅配方标题及引擎均唯一匹配的游戏。", "No unique title+engine matches found in your library."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recipePreview.matchedGames) { match in
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(match.gameTitle).font(.caption.weight(.semibold))
                                    Text(match.proposedChanges.isEmpty
                                         ? t("当前配置已与配方一致", "Already matches recipe")
                                         : match.proposedChanges.joined(separator: " · "))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    if !match.conflictsWithExistingOverrides.isEmpty {
                                        Text(t("与本地覆盖冲突：\(match.conflictsWithExistingOverrides.joined(separator: ", "))",
                                                "Conflicts with local overrides: \(match.conflictsWithExistingOverrides.joined(separator: ", "))"))
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                }
                                Spacer()
                                Button(t("应用", "Apply")) {
                                    let overwrite = feedModel.overwriteExistingRecipeOverrides
                                    Task {
                                        _ = await appState.applyCommunityRecipe(match.recipe, toGameID: match.gameID, overwriteExisting: overwrite)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(match.proposedChanges.isEmpty)
                            }
                            .padding(8)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .padding(12)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Tab 3: Native Game Localization Studio (Phase 15C)

    private var activeLocalizationGame: GameEntry? {
        if let id = locModel.selectedGameID,
           let matched = appState.games.first(where: { $0.id == id }) {
            return matched
        }
        return appState.games.first
    }

    private var nativeLocalizationTabContent: some View {
        let selectedGame = activeLocalizationGame
        let destRoot = locModel.customDestinationRoot ?? appState.saveManager.translatedGamesRootURL

        return VStack(alignment: .leading, spacing: 14) {
            // Step 1: Game & Target Language Selection + Scan
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Label(t("1. 选择游戏并扫描文本", "1. Select Game & Scan Text"), systemImage: "doc.text.magnifyingglass")
                        .font(.headline)
                    InfoHintButton(
                        title: t("无损汉化原理", "Non-Destructive Localization"),
                        message: t(
                            "仅读取原游戏目录内的明文语言包或脚本（绝不修改原游戏），导出带章节上下文、说话人与术语表的 .playfolio-tl.md 与专属提示词，交由任意大模型翻译后生成独立 APFS CoW 副本。",
                            "Scans plaintext locales/scripts read-only (never touches your original game), exports context-preserving .playfolio-tl.md + LLM prompt, and builds an isolated APFS CoW translated clone."
                        )
                    )
                    Spacer()
                }

                if appState.games.isEmpty {
                    Text(t("尚未导入游戏。请先在「游戏库」导入游戏或点击「体验内置 Demo」。", "No games imported yet. Import a game or try the built-in Demo RPG first."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 10) {
                        Menu {
                            ForEach(appState.games) { game in
                                let active = selectedGame?.id == game.id
                                Button((active ? "✓  " : "    ") + "\(game.displayTitle) (\(game.engine.shortBadge))") {
                                    if locModel.selectedGameID != game.id {
                                        locModel.selectedGameID = game.id
                                        locModel.clearForSelectionChange()
                                    }
                                }
                                .accessibilityAddTraits(active ? .isSelected : [])
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: selectedGame?.engine.symbolName ?? "gamecontroller")
                                    .font(.caption)
                                Text(selectedGame?.displayTitle ?? t("选择游戏", "Select Game"))
                                    .font(.callout.weight(.medium))
                                    .lineLimit(1)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)

                        Image(systemName: "arrow.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)

                        Menu {
                            ForEach(TranslationLanguageCode.targetCases) { code in
                                let active = locModel.targetLanguage == code
                                Button((active ? "✓  " : "    ") + code.localizedName(lang)) {
                                    if locModel.targetLanguage != code {
                                        locModel.targetLanguage = code
                                        locModel.clearForSelectionChange()
                                    }
                                }
                                .accessibilityAddTraits(active ? .isSelected : [])
                            }
                        } label: {
                            Text(locModel.targetLanguage.localizedName(lang))
                                .font(.callout.weight(.medium))
                        }
                        .fixedSize()

                        Spacer()

                        Button {
                            if let selectedGame {
                                runLocalizationScan(for: selectedGame)
                            }
                        } label: {
                            if locModel.isScanning {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.mini)
                                    Text(t("扫描中...", "Scanning..."))
                                }
                            } else {
                                Label(t("扫描文本", "Scan Text"), systemImage: "magnifyingglass")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(locModel.isScanning || selectedGame == nil)
                    }

                    if let selectedGame {
                        let readiness = localizationReadiness(for: selectedGame.engine)
                        HStack(spacing: 8) {
                            Text(selectedGame.engine.displayName)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(readiness.label)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(readiness.color.opacity(0.16), in: Capsule())
                                .foregroundStyle(readiness.color)
                            Spacer()
                        }
                    }
                }

                if !locModel.scanError.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(locModel.scanError)
                            .font(.caption)
                            .foregroundStyle(.red)
                        if locModel.scanErrorRecommendsLiveTranslator {
                            Button {
                                appState.toggleOCROverlay()
                            } label: {
                                Label(t("打开侧边实时翻译窗 (⇧⌘T)", "Open Side-by-Side Live Translator (⇧⌘T)"), systemImage: "text.viewfinder")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }

                if let pkg = locModel.scannedPackage {
                    HStack(spacing: 12) {
                        statPill(label: t("格式", "Adapter"), value: pkg.adapter.localizedTitle(lang))
                        statPill(label: t("文本段", "Segments"), value: "\(pkg.totalSegmentCount)")
                        statPill(label: t("章节", "Sections"), value: "\(pkg.sections.count)")
                        statPill(label: t("术语", "Glossary"), value: "\(pkg.glossary.count)")
                        statPill(label: t("分卷", "Chunks"), value: "\(locModel.exportedChunks.count)")
                        Spacer()
                    }
                    if !pkg.warnings.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(pkg.warnings, id: \.self) { note in
                                Label(note, systemImage: "info.circle")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Step 2: Export Context Markdown & Prompt
            if let pkg = locModel.scannedPackage, !locModel.exportedChunks.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Label(t("2. 导出上下文 Markdown 与提示词", "2. Export Context Markdown & Prompt"), systemImage: "square.and.arrow.up")
                        .font(.headline)

                    HStack(spacing: 10) {
                        Button {
                            exportLocalizationChunks(pkg: pkg)
                        } label: {
                            Label(
                                locModel.exportedChunks.count == 1
                                    ? t("导出 .playfolio-tl.md...", "Export .playfolio-tl.md...")
                                    : t("导出全部 \(locModel.exportedChunks.count) 卷至文件夹...", "Export \(locModel.exportedChunks.count) Chunks..."),
                                systemImage: "doc.badge.arrow.up"
                            )
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(locModel.promptPreviewText, forType: .string)
                            locModel.statusNotice = t("已复制专属翻译提示词", "Copied tailored LLM prompt")
                        } label: {
                            Label(t("复制提示词", "Copy Prompt"), systemImage: "doc.on.doc")
                        }
                        .buttonStyle(.bordered)

                        if locModel.exportedChunks.count == 1 {
                            Button {
                                let combined = locModel.promptPreviewText + "\n\n" + locModel.exportedChunks[0].markdown
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(combined, forType: .string)
                                locModel.statusNotice = t("已复制提示词 + 完整译包（可直接粘贴给任意大模型）", "Copied prompt + full package")
                            } label: {
                                Label(t("一键复制提示词 + 原文", "Copy Prompt + Text"), systemImage: "sparkles")
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if !locModel.statusNotice.isEmpty {
                        Label(locModel.statusNotice, systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }

                    DisclosureGroup(isExpanded: $locModel.showPreviewDisclosure) {
                        ScrollView {
                            Text(locModel.promptPreviewText + "\n\n---\n\n" + String(locModel.exportedChunks[0].markdown.prefix(2200)))
                                .font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                        }
                        .frame(maxHeight: 200)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                        .padding(.top, 6)
                    } label: {
                        Text(t("预览提示词与导出格式", "Preview prompt & Markdown format"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Step 3: Import Translated Markdown & Clone Game Non-Destructively
                VStack(alignment: .leading, spacing: 12) {
                    Label(t("3. 导入译文并生成无损汉化副本", "3. Import Translation & Create Non-Destructive Clone"), systemImage: "square.and.arrow.down")
                        .font(.headline)

                    HStack(spacing: 10) {
                        Button {
                            importTranslatedFiles(for: pkg)
                        } label: {
                            Label(t("导入译文 .md 文件...", "Import Translated .md..."), systemImage: "folder")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            locModel.pastedReplyText = ""
                            locModel.showingPasteSheet = true
                        } label: {
                            Label(t("粘贴大模型回复...", "Paste LLM Reply..."), systemImage: "text.bubble")
                        }
                        .buttonStyle(.bordered)
                    }

                    if let val = locModel.validation {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                statPill(label: t("已匹配", "Matched"), value: "\(val.matchedCount)/\(val.totalSegments)")
                                statPill(label: t("已翻译改动", "Translated"), value: "\(val.changedCount)")
                                statPill(label: t("未变动", "Unchanged"), value: "\(val.untranslatedCount)")
                                if val.controlCodeIssues.isEmpty {
                                    Label(t("控制符全部完整 ✓", "Control codes intact ✓"), systemImage: "checkmark.shield.fill")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.green)
                                } else {
                                    Button {
                                        locModel.showControlIssues.toggle()
                                    } label: {
                                        Label(t("\(val.controlCodeIssues.count) 条控制符缺失", "\(val.controlCodeIssues.count) control code issue(s)"), systemImage: "exclamationmark.triangle.fill")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.orange)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            if locModel.showControlIssues && !val.controlCodeIssues.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(val.controlCodeIssues.prefix(10)) { issue in
                                        Text("• \(issue.id): \(t("缺少", "missing")) \(issue.missingTokens.joined(separator: ", "))")
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(.orange)
                                    }
                                }
                                .padding(8)
                                .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                    }

                    HStack(spacing: 8) {
                        Text(t("副本存放目录：", "Clone destination:"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(destRoot.path)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button(t("更改...", "Change...")) {
                            let panel = NSOpenPanel()
                            panel.title = t("选择汉化副本存放目录", "Choose Translated Games Folder")
                            panel.canChooseFiles = false
                            panel.canChooseDirectories = true
                            panel.allowsMultipleSelection = false
                            FilePanelPresenter.presentOpen(panel) { response, urls in
                                if response == .OK, let url = urls.first {
                                    locModel.customDestinationRoot = url
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }

                    HStack(spacing: 10) {
                        Button {
                            if let selectedGame, let val = locModel.validation {
                                runCloneAndApply(game: selectedGame, pkg: pkg, validation: val, destRoot: destRoot)
                            }
                        } label: {
                            if locModel.isCloning {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.mini)
                                    Text(t("正在生成副本...", "Creating Clone..."))
                                }
                            } else {
                                Label(t("生成无损汉化副本并加入游戏库", "Create Translated Clone & Add to Library"), systemImage: "checkmark.seal.fill")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(locModel.isCloning || locModel.validation == nil || (locModel.validation?.changedCount ?? 0) == 0)
                    }

                    if !locModel.cloneError.isEmpty {
                        Text(locModel.cloneError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if let done = locModel.lastCloneResult {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t("已生成无损汉化副本：\(locModel.lastClonedGameTitle)", "Translated clone ready: \(locModel.lastClonedGameTitle)"))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.green)
                                Text(t(
                                    "写入 \(done.appliedSegmentsCount) 条译文 · 更新 \(done.patchedFilesCount) 个文件 · \(done.usedAPFSCoW ? "APFS 写时复制（零冗余占用）" : "独立完整副本")",
                                    "Applied \(done.appliedSegmentsCount) segments across \(done.patchedFilesCount) file(s) · \(done.usedAPFSCoW ? "APFS CoW" : "Full Copy")"
                                ))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(t("在 Finder 显示", "Reveal")) {
                                NSWorkspace.shared.activateFileViewerSelecting([done.clonedGameURL])
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            Button(t("前往游戏库", "Go to Library")) {
                                appState.selectedSidebar = .allGames
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        .padding(11)
                        .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .sheet(isPresented: $locModel.showingPasteSheet) {
            VStack(alignment: .leading, spacing: 12) {
                Text(t("粘贴大模型返回的译文", "Paste Translated LLM Reply"))
                    .font(.headline)
                Text(t("直接粘贴完整回复即可，自动提取 `### [ID: ...]` 下的 `tl` 代码块，忽略前后寒暄文字。", "Paste the full reply verbatim — extracts every `tl` block under `### [ID: ...]` and ignores surrounding prose."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $locModel.pastedReplyText)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minHeight: 260)
                    .border(Color.primary.opacity(0.15))
                HStack {
                    Spacer()
                    Button(t("取消", "Cancel")) {
                        locModel.showingPasteSheet = false
                    }
                    .buttonStyle(.bordered)
                    Button(t("解析并校验", "Parse & Validate")) {
                        if let pkg = locModel.scannedPackage {
                            mergeTranslatedText(locModel.pastedReplyText, against: pkg)
                        }
                        locModel.showingPasteSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(locModel.pastedReplyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(20)
            .frame(width: 600, height: 420)
            .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
        }
    }

    private func statPill(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.primary.opacity(0.07), in: Capsule())
    }

    private func runLocalizationScan(for game: GameEntry) {
        locModel.clearForSelectionChange()
        locModel.isScanning = true
        let engine = appState.nativeLocalizationEngine
        let targetLang = locModel.targetLanguage
        let uiLang = lang

        Task {
            defer { locModel.isScanning = false }
            do {
                let (pkg, chunks) = try await Task.detached(priority: .userInitiated) {
                    let extracted = try engine.extractPackage(for: game, targetLanguage: targetLang)
                    guard extracted.totalSegmentCount > 0 else {
                        throw NativeLocalizationError.noTranslatableTextFound
                    }
                    let split = NativeLocalizationMarkdownCodec.exportMarkdownChunks(package: extracted)
                    return (extracted, split)
                }.value
                locModel.scannedPackage = pkg
                locModel.exportedChunks = chunks
                locModel.promptPreviewText = NativeLocalizationMarkdownCodec.buildLLMPrompt(
                    for: pkg,
                    chunkIndex: 1,
                    totalChunks: chunks.count,
                    language: uiLang
                )
            } catch {
                if let locErr = error as? NativeLocalizationError {
                    locModel.scanError = locErr.localizedMessage(uiLang)
                    locModel.scanErrorRecommendsLiveTranslator = locErr.recommendsLiveTranslator
                } else {
                    locModel.scanError = error.localizedDescription
                    locModel.scanErrorRecommendsLiveTranslator = false
                }
            }
        }
    }

    private func exportLocalizationChunks(pkg: LocalizationPackage) {
        let chunks = locModel.exportedChunks
        guard !chunks.isEmpty else { return }

        if chunks.count == 1 {
            let panel = NSSavePanel()
            panel.title = t("导出上下文翻译包 (.playfolio-tl.md)", "Export Localization Package (.playfolio-tl.md)")
            panel.nameFieldStringValue = chunks[0].suggestedFileName
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
            FilePanelPresenter.presentSave(panel) { response, url in
                guard response == .OK, let url else { return }
                do {
                    try chunks[0].markdown.write(to: url, atomically: true, encoding: .utf8)
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                    locModel.statusNotice = t("已导出 \(url.lastPathComponent)", "Exported \(url.lastPathComponent)")
                } catch {
                    locModel.scanError = error.localizedDescription
                }
            }
        } else {
            let panel = NSOpenPanel()
            panel.title = t("选择存放全部 \(chunks.count) 卷翻译包的文件夹", "Choose Folder for \(chunks.count) Chunks")
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            FilePanelPresenter.presentOpen(panel) { response, urls in
                guard response == .OK, let folder = urls.first else { return }
                do {
                    var written: [URL] = []
                    for chunk in chunks {
                        let out = folder.appendingPathComponent(chunk.suggestedFileName)
                        try chunk.markdown.write(to: out, atomically: true, encoding: .utf8)
                        written.append(out)
                    }
                    NSWorkspace.shared.activateFileViewerSelecting(written)
                    locModel.statusNotice = t("已导出全部 \(chunks.count) 卷翻译包", "Exported \(chunks.count) chunk files")
                } catch {
                    locModel.scanError = error.localizedDescription
                }
            }
        }
    }

    private func importTranslatedFiles(for pkg: LocalizationPackage) {
        let panel = NSOpenPanel()
        panel.title = t("导入已翻译的 .playfolio-tl.md 文件（支持多选）", "Import Translated .md File(s)")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        FilePanelPresenter.presentOpen(panel) { response, urls in
            guard response == .OK, !urls.isEmpty else { return }
            var combined = ""
            for url in urls {
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    combined.append(text)
                    combined.append("\n")
                }
            }
            mergeTranslatedText(combined, against: pkg)
        }
    }

    private func mergeTranslatedText(_ raw: String, against pkg: LocalizationPackage) {
        let parsed = NativeLocalizationMarkdownCodec.parseTranslatedMarkdown(raw)
        for (k, v) in parsed {
            locModel.importedTranslations[k] = v
        }
        locModel.validation = NativeLocalizationMarkdownCodec.validateImport(
            translationsByID: locModel.importedTranslations,
            against: pkg
        )
        locModel.cloneError = ""
    }

    private func runCloneAndApply(
        game: GameEntry,
        pkg: LocalizationPackage,
        validation: LocalizationImportValidation,
        destRoot: URL
    ) {
        locModel.isCloning = true
        locModel.cloneError = ""
        let engine = appState.nativeLocalizationEngine
        let uiLang = lang

        Task {
            defer { locModel.isCloning = false }
            do {
                let res = try await Task.detached(priority: .userInitiated) {
                    try engine.cloneAndApply(
                        package: pkg,
                        validation: validation,
                        sourceGame: game,
                        destinationRootURL: destRoot
                    )
                }.value
                let newEntry = await appState.registerTranslatedGameClone(
                    from: game,
                    clonedURL: res.clonedGameURL,
                    targetLanguage: pkg.targetLanguage
                )
                locModel.lastCloneResult = res
                locModel.lastClonedGameTitle = newEntry?.displayTitle ?? res.clonedGameURL.lastPathComponent
            } catch {
                if let locErr = error as? NativeLocalizationError {
                    locModel.cloneError = locErr.localizedMessage(uiLang)
                } else {
                    locModel.cloneError = error.localizedDescription
                }
            }
        }
    }

    private func localizationReadiness(for engine: GameEngine) -> (label: String, color: Color) {
        switch engine {
        case .rpgMakerMV, .rpgMakerMZ, .renpy, .tyrano, .onscripter, .html5:
            return (t("支持无损提取与回导", "Supported (Non-Destructive)"), .green)
        case .rpgMakerRGSS, .rpgMaker2k, .kirikiri:
            return (t("支持无损提取（加密包需实时翻译）", "Supported (Live Translator if encrypted)"), .teal)
        default:
            return (t("推荐使用侧边实时翻译窗", "Use Live Translator"), .secondary)
        }
    }

    private func previewFeed(_ source: CommunityFeedSource) {
        feedModel.isLoading = true
        feedModel.errorMessage = ""
        feedModel.statusMessage = ""
        feedModel.pendingDictPreview = nil
        feedModel.pendingRecipePreview = nil
        Task {
            defer { feedModel.isLoading = false }
            do {
                switch source.kind {
                case .mtoolDictionary:
                    let res = try await appState.communityFeedManager.fetchAndPreviewDictionary(
                        from: source,
                        against: appState.sharedMToolDictionary
                    )
                    feedModel.pendingDictSource = source
                    feedModel.pendingDictEntries = res.entries
                    feedModel.pendingDictPreview = res.preview
                case .compatibilityRecipes:
                    let preview = try await appState.communityFeedManager.fetchAndPreviewRecipes(
                        from: source,
                        matching: appState.games
                    )
                    feedModel.pendingRecipePreview = preview
                }
            } catch {
                feedModel.errorMessage = error.localizedDescription
            }
        }
    }
}
