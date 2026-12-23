import HakuCore
import HakuOCR
import SwiftUI
@preconcurrency import Translation

@MainActor
private final class TranslationTestModel: ObservableObject {
    @Published var testInput = "ようこそ、冒険者さん！ここはプレイフォリオのテスト村です。"
    @Published var testOutput = ""
    @Published var testMeta = ""
    @Published var isTesting = false
    @Published var testError = ""
    @Published var appleAvailability: AppleTranslationAvailability = .installed
    @Published var isCheckingAvailability = false
    @Published var isPreparingApplePack = false
    @Published var applePackHint = ""
    @Published var appleSetupConfig: TranslationSession.Configuration?
    @Published var showCustomAPIDisclosure = false
}

@MainActor
private final class CommunityFeedViewModel: ObservableObject {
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

struct TranslationSettingsView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var testModel = TranslationTestModel()
    @StateObject private var feedModel = CommunityFeedViewModel()
    var embeddedInSettings: Bool = false

    var body: some View {
        if embeddedInSettings {
            contentStack
        } else {
            ScrollView {
                contentStack
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
            .macOSScrollGutter(leading: 20, trailing: 22, top: 20, bottom: 40)
        }
    }

    @ViewBuilder
    private var contentStack: some View {
        @Bindable var state = appState
        let lang = appState.lang
        VStack(alignment: .leading, spacing: 14) {
            // Section 1: Online Real-Time Translation (Apple Native / Google Online / Optional Custom API)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Label(appState.t("在线实时翻译", "Online Live Translation"), systemImage: "globe")
                        .font(.headline)
                    InfoHintButton(
                        title: appState.t("零模型内置说明", "No Bundled Models"),
                        message: appState.t(
                            "Playfolio 不会内置或下载任何本地 AI 模型：Apple 原生翻译复用 macOS 系统级语言包；Google 在线翻译直接走 HTTPS 请求（0 MB 本地占用）。",
                            "Playfolio bundles zero AI models. Apple Native uses macOS system language packs; Google Translate uses lightweight HTTPS (0 MB local disk)."
                        )
                    )
                    Spacer()
                    Text(appState.t("OCR 后自动翻译", "Auto-Translate OCR"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HakuToggleSwitch(isOn: $state.translationSettings.enableLiveOCRTranslation, isMini: true)
                }

                // 3 Engine Radio Cards with visible checkmarks
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], alignment: .leading, spacing: 10) {
                    ForEach(OnlineTranslationEngine.allCases) { eng in
                        let selected = appState.translationSettings.engine == eng
                        Button {
                            appState.recordSettingsChange(
                                scope: .translationAndOCR,
                                titleZh: "切换在线实时翻译引擎",
                                titleEn: "Change Live Translation Engine"
                            ) {
                                appState.translationSettings.engine = eng
                            }
                            if eng == .customOpenAI {
                                testModel.showCustomAPIDisclosure = true
                            }
                            refreshAppleAvailability()
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.caption)
                                        .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                                    Image(systemName: eng.systemImage)
                                        .font(.caption)
                                    Text(eng.localizedTitle(lang))
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                }
                                Text(eng.localizedSubtitle(lang))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(
                                selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.08), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityValue(selected ? appState.t("已选中", "Selected") : "")
                    }
                }

                Divider().opacity(0.35)

                // Source & Target Language Pickers
                HStack(spacing: 12) {
                    HStack(spacing: 6) {
                        Text(appState.t("源语言", "Source"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Picker("", selection: Binding(
                            get: { appState.translationSettings.sourceLanguage },
                            set: { val in
                                appState.translationSettings.sourceLanguage = val
                                refreshAppleAvailability()
                            }
                        )) {
                            ForEach(TranslationLanguageCode.sourceCases) { code in
                                Text(code.localizedName(lang)).tag(code)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 128)
                    }

                    Image(systemName: "arrow.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 6) {
                        Text(appState.t("目标语言", "Target"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Picker("", selection: Binding(
                            get: { appState.translationSettings.targetLanguageCode },
                            set: { val in
                                appState.translationSettings.targetLanguageCode = val
                                appState.translationSettings.targetLanguage = val.englishPromptName
                                refreshAppleAvailability()
                            }
                        )) {
                            ForEach(TranslationLanguageCode.targetCases) { code in
                                Text(code.localizedName(lang)).tag(code)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 128)
                    }

                    Spacer()

                    if appState.translationSettings.engine == .appleNative {
                        applePackStatusView
                    }
                }

                if appState.translationSettings.engine == .appleNative {
                    HStack {
                        SettingRowLabel(
                            appState.t("系统语言包未就绪时自动回退 Google 在线", "Auto-fallback to Google if Apple pack missing"),
                            hint: appState.t("在未启用系统翻译语言包时无缝使用 Google 在线翻译，不中断游戏体验。", "Seamlessly falls back to Google Translate when the macOS language pack isn't enabled yet.")
                        )
                        .font(.caption)
                        Spacer()
                        HakuToggleSwitch(isOn: $state.translationSettings.autoFallbackToGoogleIfAppleUnavailable, isMini: true)
                    }
                }

                if appState.translationSettings.engine == .googleTranslate {
                    HStack(spacing: 10) {
                        SettingRowLabel(
                            appState.t("Google Cloud Key（可选）", "Google Cloud Key (Optional)"),
                            hint: appState.t("留空即使用免密钥在线翻译，零配置开箱即用；填写个人官方 API Key 后切换至 Google Cloud v2 接口。", "Leave blank for zero-config online translation. Providing a key switches to Google Cloud Translation v2.")
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        SecureField(appState.t("留空即可免配置使用", "Optional — works without a key"), text: $state.translationSettings.googleAPIKey)
                            .textFieldStyle(.roundedBorder)
                    }
                }

                Divider().opacity(0.3)

                // Quick live test row
                HStack(spacing: 8) {
                    TextField(appState.t("输入例句试测翻译...", "Type a sample line to test..."), text: $testModel.testInput)
                        .textFieldStyle(.roundedBorder)
                    Button(testModel.isTesting ? appState.t("翻译中...", "Testing...") : appState.t("测试翻译", "Test")) {
                        runTest()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(testModel.isTesting)
                }

                if !testModel.testOutput.isEmpty {
                    HStack(spacing: 8) {
                        Text(testModel.testOutput)
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.green)
                            .textSelection(.enabled)
                        if !testModel.testMeta.isEmpty {
                            Text(testModel.testMeta)
                                .font(.caption2.monospaced())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.14), in: Capsule())
                                .foregroundStyle(.green)
                        }
                    }
                }
                if !testModel.applePackHint.isEmpty {
                    Text(testModel.applePackHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !testModel.testError.isEmpty {
                    Text(testModel.testError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .onAppear {
                testModel.showCustomAPIDisclosure = (appState.translationSettings.engine == .customOpenAI)
                refreshAppleAvailability()
            }
            .onChange(of: appState.translationAvailabilityRefreshTick) { _, _ in
                refreshAppleAvailability()
            }
            .translationTask(testModel.appleSetupConfig) { session in
                do {
                    try await session.prepareTranslation()
                    await MainActor.run {
                        testModel.isPreparingApplePack = false
                        testModel.appleSetupConfig = nil
                        testModel.applePackHint = appState.t(
                            "系统语言包检查完成；如仍提示未安装，请打开「系统设置 ↗」手动下载。",
                            "System language pack check completed. If still unavailable, open System Settings ↗ to download."
                        )
                        refreshAppleAvailability()
                    }
                } catch {
                    await MainActor.run {
                        testModel.isPreparingApplePack = false
                        testModel.appleSetupConfig = nil
                        testModel.testError = appState.t(
                            "未能自动唤起语言包下载，请点击「系统设置 ↗」前往 通用 → 语言与地区 → 翻译语言 下载。",
                            "Could not start automatic language pack download. Click System Settings ↗ to install under General → Language & Region → Translation Languages."
                        )
                        refreshAppleAvailability()
                    }
                }
            }

            // Section 2: Local OCR Overlay & MTool Dictionary
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Label(appState.t("Local OCR 悬浮翻译窗 (⇧⌘T)", "Local OCR Floating Overlay (⇧⌘T)"), systemImage: "text.viewfinder")
                        .font(.headline)
                    InfoHintButton(
                        title: appState.t("使用说明", "Usage"),
                        message: appState.t("将透明半透视取景框拖至任意游戏窗口上方，任意界面按 ⇧⌘T 唤出或收起；浮窗内可直接切换源/目标语言、翻译引擎与字幕条形态。", "Drag the translucent viewfinder over any game window. Press ⇧⌘T anytime to toggle. Switch languages, engine, or compact subtitle mode right inside the overlay.")
                    )
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        ocrOverlayButton
                        loadMToolButton
                        mergeMToolButton
                        exportMToolButton
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            ocrOverlayButton
                            loadMToolButton
                        }
                        HStack(spacing: 10) {
                            mergeMToolButton
                            exportMToolButton
                        }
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

            // Section 3: Collapsible Custom OpenAI-Compatible API
            VStack(alignment: .leading, spacing: 8) {
                DisclosureGroup(
                    isExpanded: Binding(
                        get: { testModel.showCustomAPIDisclosure || appState.translationSettings.engine == .customOpenAI },
                        set: { testModel.showCustomAPIDisclosure = $0 }
                    )
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(appState.t("MTool 词典未命中时启用自定义接口", "Enable fallback when MTool dictionary misses"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            HakuToggleSwitch(isOn: $state.translationSettings.enableLiveFallback, isMini: true)
                        }
                        .padding(.top, 6)

                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                            GridRow {
                                Text(appState.t("接口地址", "Endpoint URL"))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 110, alignment: .leading)
                                TextField("http://127.0.0.1:11434/v1/chat/completions", text: $state.translationSettings.endpointURL)
                                    .textFieldStyle(.roundedBorder)
                            }
                            GridRow {
                                Text(appState.t("模型名称", "Model Name"))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                TextField("qwen2.5:7b", text: $state.translationSettings.modelName)
                                    .textFieldStyle(.roundedBorder)
                            }
                            GridRow {
                                Text(appState.t("API 密钥", "API Key"))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                SecureField(appState.t("本地 Ollama / LM Studio 可留空", "Optional for local Ollama / LM Studio"), text: $state.translationSettings.apiKey)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                    }
                } label: {
                    Label(appState.t("自定义 OpenAI 兼容接口（可选）", "Custom OpenAI-Compatible API (Optional)"), systemImage: "sparkles")
                        .font(.callout.weight(.semibold))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Section 4: BYOS Community MTool Dictionary & Compatibility Recipe Subscriptions
            communityFeedsSection
        }
    }

    private var communityFeedsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(
                appState.t("社区 MTool 词典与兼容配方订阅 (BYOS 只读预览)", "Community MTool Dictionaries & Recipes (BYOS Read-Only Preview)"),
                systemImage: "tray.and.arrow.down.fill"
            )
            .font(.headline)

            Text(appState.t(
                "默认不内置任何第三方订阅地址。添加自选 https:// 或本地 JSON 源后，拉取仅做只读预览与冲突安全合并；兼容配方永远忽略 DLL 覆盖、自定义参数、环境变量与路径字段。",
                "No third-party feed URLs are bundled by default. Added https:// or local JSON feeds are fetched read-only for preview and conflict-safe merge. Unsafe fields (DLL overrides, args, env, paths) are always ignored."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    TextField(appState.t("订阅名称（如 个人词典补丁）", "Feed name..."), text: $feedModel.newName)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 220)
                    Picker("", selection: $feedModel.newKind) {
                        ForEach(CommunityFeedKind.allCases) { kind in
                            Text(kind.localizedTitle(appState.lang)).tag(kind)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                HStack(spacing: 8) {
                    TextField("https://example.com/feed.json", text: $feedModel.newURL)
                        .textFieldStyle(.roundedBorder)
                    Button(appState.t("选择本地 JSON...", "Local JSON...")) {
                        appState.pickLocalCommunityFeedFile { url in
                            feedModel.newURL = url.absoluteString
                            if feedModel.newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                feedModel.newName = url.deletingPathExtension().lastPathComponent
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Button(appState.t("添加源", "Add Feed")) {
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
                Text(appState.t("尚未添加任何订阅源。", "No community feeds configured yet."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                Divider().opacity(0.35)
                ForEach(appState.settings.communityFeeds) { source in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(source.name)
                                    .font(.callout.weight(.medium))
                                Text(source.kind.localizedTitle(appState.lang))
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
                        Button(feedModel.isLoading ? appState.t("读取中...", "Loading...") : appState.t("拉取并预览", "Fetch & Preview")) {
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
                        .accessibilityLabel(appState.t("移除订阅源", "Remove feed"))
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
                    Text(appState.t(
                        "词典合并预览：\(dictSource.name)（新增 \(dictPreview.newKeysCount) · 冲突 \(dictPreview.conflictKeysCount) · 相同 \(dictPreview.identicalKeysCount)）",
                        "Dictionary preview: \(dictSource.name) (+\(dictPreview.newKeysCount) new · \(dictPreview.conflictKeysCount) conflicts · \(dictPreview.identicalKeysCount) identical)"
                    ))
                    .font(.caption.weight(.semibold))

                    if !dictPreview.sampleConflicts.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appState.t("冲突示例（最多显示 5 条）：", "Sample conflicts (up to 5):"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.orange)
                            ForEach(dictPreview.sampleConflicts) { sample in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(sample.key).font(.caption2.monospaced().bold())
                                    Text(appState.t("本地：\(sample.localValue)", "Local: \(sample.localValue)"))
                                        .font(.caption2).foregroundStyle(.secondary)
                                    Text(appState.t("订阅：\(sample.incomingValue)", "Feed: \(sample.incomingValue)"))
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
                                Text(strat.localizedTitle(appState.lang)).font(.caption)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                        .accessibilityValue(chosen ? appState.t("已选中", "Selected") : "")
                    }

                    HStack(spacing: 8) {
                        Button(appState.t("确认合并", "Confirm Merge")) {
                            let entries = feedModel.pendingDictEntries
                            let strat = feedModel.dictMergeStrategy
                            Task {
                                let res = await appState.commitCommunityDictionaryMerge(entries, strategy: strat)
                                feedModel.statusMessage = appState.t(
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

                        Button(appState.t("取消", "Cancel")) {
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
                        Text(appState.t(
                            "兼容配方预览：\(recipePreview.feedName)（共 \(recipePreview.totalRecipes) 条，匹配本机 \(recipePreview.matchedGames.count) 款）",
                            "Recipe preview: \(recipePreview.feedName) (\(recipePreview.totalRecipes) recipes, \(recipePreview.matchedGames.count) matched)"
                        ))
                        .font(.caption.weight(.semibold))
                        Spacer()
                        Button(appState.t("关闭预览", "Close")) {
                            feedModel.pendingRecipePreview = nil
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }

                    if !recipePreview.ignoredUnsafeFields.isEmpty {
                        Label(
                            appState.t(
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
                                Text(appState.t("仅补充未覆盖项（安全默认）", "Fill unset fields only"))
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
                                Text(appState.t("覆盖已有兼容设置", "Overwrite existing"))
                                    .font(.caption2)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(feedModel.overwriteExistingRecipeOverrides ? .isSelected : [])
                    }

                    if recipePreview.matchedGames.isEmpty {
                        Text(appState.t("本机游戏库中没有与订阅配方标题及引擎均唯一匹配的游戏。", "No unique title+engine matches found in your library."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recipePreview.matchedGames) { match in
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(match.gameTitle).font(.caption.weight(.semibold))
                                    Text(match.proposedChanges.isEmpty
                                         ? appState.t("当前配置已与配方一致", "Already matches recipe")
                                         : match.proposedChanges.joined(separator: " · "))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    if !match.conflictsWithExistingOverrides.isEmpty {
                                        Text(appState.t("与本地覆盖冲突：\(match.conflictsWithExistingOverrides.joined(separator: ", "))",
                                                        "Conflicts with local overrides: \(match.conflictsWithExistingOverrides.joined(separator: ", "))"))
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                }
                                Spacer()
                                Button(appState.t("应用", "Apply")) {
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

    private var ocrOverlayButton: some View {
        Button {
            appState.toggleOCROverlay()
        } label: {
            Label(
                appState.isOCROverlayVisible
                    ? appState.t("关闭 OCR 浮窗 (⇧⌘T)", "Close OCR Overlay (⇧⌘T)")
                    : appState.t("打开 OCR 浮窗 (⇧⌘T)", "Open OCR Overlay (⇧⌘T)"),
                systemImage: appState.isOCROverlayVisible ? "checkmark.circle.fill" : "text.viewfinder"
            )
        }
        .buttonStyle(.bordered)
        .tint(appState.isOCROverlayVisible ? .accentColor : .primary)
        .lineLimit(1)
    }

    private var loadMToolButton: some View {
        Button(appState.t("加载全局 MTool JSON...", "Load Shared MTool JSON...")) {
            appState.loadSharedMToolDictionary()
        }
        .buttonStyle(.bordered)
        .lineLimit(1)
    }

    private var mergeMToolButton: some View {
        Button(appState.t("合并补丁 JSON...", "Merge Patch JSON...")) {
            appState.mergeSharedMToolDictionary()
        }
        .buttonStyle(.bordered)
        .lineLimit(1)
    }

    private var exportMToolButton: some View {
        Button(appState.t("导出全局 JSON...", "Export Shared JSON...")) {
            appState.exportSharedMToolDictionary()
        }
        .buttonStyle(.bordered)
        .lineLimit(1)
    }

    @ViewBuilder
    private var applePackStatusView: some View {
        switch testModel.appleAvailability {
        case .installed:
            Label(appState.t("系统语言包已就绪", "Pack Ready"), systemImage: "checkmark.circle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.green)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.14), in: Capsule())
        case .needsSystemPack:
            HStack(spacing: 6) {
                Button(appState.t("系统设置 ↗", "System Settings ↗")) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button {
                    let src = appState.translationSettings.sourceLanguage == .auto ? .japanese : appState.translationSettings.sourceLanguage
                    guard let srcLocale = src.localeLanguage,
                          let dstLocale = appState.translationSettings.targetLanguageCode.localeLanguage else { return }
                    testModel.isPreparingApplePack = true
                    testModel.testError = ""
                    testModel.applePackHint = appState.t("正在请求 macOS 系统翻译语言包下载...", "Requesting macOS language pack download...")
                    var cfg = TranslationSession.Configuration(source: srcLocale, target: dstLocale)
                    cfg.invalidate()
                    testModel.appleSetupConfig = cfg
                } label: {
                    if testModel.isPreparingApplePack {
                        HStack(spacing: 4) {
                            ProgressView().controlSize(.mini)
                            Text(appState.t("请求中...", "Requesting..."))
                        }
                    } else {
                        Label(appState.t("启用系统语言包", "Enable Pack"), systemImage: "arrow.down.circle.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
                .disabled(testModel.isPreparingApplePack)
            }
        case .unsupported:
            Label(appState.t("不支持该语种对", "Unsupported Pair"), systemImage: "exclamationmark.triangle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.orange)
        }
    }

    private func refreshAppleAvailability() {
        let src = appState.translationSettings.sourceLanguage
        let dst = appState.translationSettings.targetLanguageCode
        testModel.isCheckingAvailability = true
        Task {
            let status = await AppleNativeTranslator.availability(source: src, target: dst)
            await MainActor.run {
                testModel.appleAvailability = status
                testModel.isCheckingAvailability = false
            }
        }
    }

    private func runTest() {
        testModel.isTesting = true
        testModel.testError = ""
        testModel.testOutput = ""
        testModel.testMeta = ""
        let settings = appState.translationSettings
        let input = testModel.testInput
        let lang = appState.lang
        Task {
            defer { testModel.isTesting = false }
            do {
                let orchestrator = UnifiedOnlineTranslator(settings: settings)
                let result = try await orchestrator.translate(input, context: "Game dialogue")
                testModel.testOutput = result.text
                let fallbackNote = result.usedGoogleFallback
                    ? L10n.t(" · 自动回退", " · Fallback", lang)
                    : ""
                testModel.testMeta = "\(result.engineUsed.localizedShortBadge(lang)) · \(result.elapsedMs) ms\(fallbackNote)"
            } catch {
                if let txErr = error as? HakuCore.TranslationError {
                    testModel.testError = txErr.localizedMessage(lang)
                } else {
                    testModel.testError = error.localizedDescription
                }
            }
        }
    }
}
