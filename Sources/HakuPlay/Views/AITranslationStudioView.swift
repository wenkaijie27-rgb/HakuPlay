import HakuCore
import SwiftUI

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
                        DiagnosticsAIView()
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

    // MARK: - Tab 3: Native Game Localization (Phase 15C Ready)

    private var nativeLocalizationTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(t("原生游戏汉化工坊", "Native Game Localization Studio"))
                                .font(.headline)
                            Text("Phase 15C")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.16), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }
                        Text(t(
                            "将在当前 15B.2 验收后接入，生成完全独立的 APFS CoW 无损汉化副本（原游戏绝不受影响）。",
                            "Launching in Phase 15C right after 15B.2 verification — produces non-destructive APFS CoW translated game clones."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                Divider().opacity(0.3)

                VStack(alignment: .leading, spacing: 8) {
                    workflowStepRow(num: "1", title: t("自动扫描游戏语言包与对话脚本", "Scan game language packs & dialogue scripts"))
                    workflowStepRow(num: "2", title: t("导出带上下文与术语表的 .playfolio-tl.md + LLM Prompt", "Export context-preserving .playfolio-tl.md + LLM Prompt"))
                    workflowStepRow(num: "3", title: t("复制粘贴至任意大模型完成信达雅翻译", "Translate with any LLM preserving character tone & context"))
                    workflowStepRow(num: "4", title: t("校验控制符并一键生成无损汉化副本至 TranslatedGames/", "Validate control codes & clone into TranslatedGames/"))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 10) {
                Text(t("当前游戏库引擎支持情况", "Library Localization Readiness"))
                    .font(.callout.weight(.semibold))

                if appState.games.isEmpty {
                    Text(t("尚未导入游戏。", "No games imported yet."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.games) { game in
                        let readiness = localizationReadiness(for: game.engine)
                        HStack(spacing: 10) {
                            Image(systemName: game.engine.symbolName)
                                .foregroundStyle(.secondary)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(game.displayTitle)
                                    .font(.callout.weight(.medium))
                                    .lineLimit(1)
                                Text(game.engine.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(readiness.label)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(readiness.color.opacity(0.16), in: Capsule())
                                .foregroundStyle(readiness.color)
                        }
                        .padding(.vertical, 4)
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
        }
    }

    private func workflowStepRow(num: String, title: String) -> some View {
        HStack(spacing: 10) {
            Text(num)
                .font(.caption2.bold().monospaced())
                .foregroundStyle(Color.accentColor)
                .frame(width: 20, height: 20)
                .background(Color.accentColor.opacity(0.15), in: Circle())
            Text(title)
                .font(.caption)
                .foregroundStyle(.primary)
        }
    }

    private func localizationReadiness(for engine: GameEngine) -> (label: String, color: Color) {
        switch engine {
        case .rpgMakerMV, .rpgMakerMZ, .renpy, .tyrano, .onscripter, .html5:
            return (t("15C 首批支持", "15C Wave 1"), .green)
        case .rpgMakerRGSS, .rpgMaker2k, .kirikiri:
            return (t("15D 支持（加密包需 OCR）", "15D (OCR if encrypted)"), .orange)
        default:
            return (t("推荐侧边实时 OCR", "Use Live OCR"), .secondary)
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
