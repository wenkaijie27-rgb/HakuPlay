import HakuCore
import HakuOCR
import SwiftUI
@preconcurrency import Translation

private enum AppleTranslationTaskMode: Sendable {
    case prepareOnly
    case translate(String, startTime: CFAbsoluteTime)
}

@MainActor
private final class TranslationTestModel: ObservableObject {
    @Published var testInput = TranslationLanguageCode.auto.sampleSentence
    @Published var testOutput = ""
    @Published var testMeta = ""
    @Published var isTesting = false
    @Published var testError = ""
    @Published var appleAvailability: AppleTranslationAvailability = .installed
    @Published var isCheckingAvailability = false
    @Published var isPreparingApplePack = false
    @Published var applePackHint = ""
    @Published var appleTaskConfig: TranslationSession.Configuration?
    @Published var appleTaskMode: AppleTranslationTaskMode?
    @Published var showCustomAPIDisclosure = false
}

struct TranslationSettingsView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var testModel = TranslationTestModel()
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
                    Label(appState.t("在线实时翻译引擎", "Online Live Translation Engine"), systemImage: "globe")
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
                            testModel.testError = ""
                            testModel.applePackHint = ""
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
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
                                syncSampleSentence(for: val)
                                testModel.testError = ""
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
                                testModel.testError = ""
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
                            appState.t("语言包未就绪时允许回退至 Google 在线", "Fallback to Google if Apple pack is unavailable"),
                            hint: appState.t("默认关闭，避免在网络限流时意外弹出 HTTP 429；需要时可手动开启。", "Off by default to avoid unexpected Google HTTP 429 errors when Apple Native is selected.")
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
                            hint: appState.t("留空即使用免密钥在线翻译；填写个人官方 API Key 后切换至 Google Cloud v2 接口（可彻底避免共享 IP 429 限流）。", "Leave blank for zero-config online translation. Providing a personal key switches to Google Cloud Translation v2.")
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
                syncSampleSentence(for: appState.translationSettings.sourceLanguage, forceIfEmpty: true)
                refreshAppleAvailability()
            }
            .onChange(of: appState.translationAvailabilityRefreshTick) { _, _ in
                refreshAppleAvailability()
            }
            .translationTask(testModel.appleTaskConfig) { session in
                let mode = await MainActor.run { testModel.appleTaskMode }
                guard let mode else {
                    await MainActor.run {
                        testModel.isPreparingApplePack = false
                        testModel.isTesting = false
                        testModel.appleTaskConfig = nil
                    }
                    return
                }
                let canDownload = session.canRequestDownloads
                switch mode {
                case .prepareOnly:
                    do {
                        try await session.prepareTranslation()
                        await MainActor.run {
                            testModel.isPreparingApplePack = false
                            testModel.appleTaskMode = nil
                            testModel.appleTaskConfig = nil
                            testModel.applePackHint = appState.t(
                                "系统语言包检查完成；现在可直接点击「测试翻译」离线翻译。",
                                "System language pack is ready; click Test to translate offline."
                            )
                            refreshAppleAvailability()
                        }
                    } catch {
                        let detail = error.localizedDescription
                        await MainActor.run {
                            testModel.isPreparingApplePack = false
                            testModel.appleTaskMode = nil
                            testModel.appleTaskConfig = nil
                            let prefix = canDownload
                                ? appState.t("未能完成语言包下载", "Could not download language pack")
                                : appState.t("当前会话无法直接弹窗下载语言包", "This session cannot request downloads")
                            testModel.testError = "\(prefix)：\(detail)。" + appState.t(
                                "请点击「系统设置 ↗」前往 通用 → 语言与地区 → 翻译语言 下载。",
                                " Click System Settings ↗ → General → Language & Region → Translation Languages."
                            )
                            refreshAppleAvailability()
                        }
                    }

                case .translate(let text, let startTime):
                    do {
                        let response = try await session.translate(text)
                        let elapsedMs = max(1, Int(((CFAbsoluteTimeGetCurrent() - startTime) * 1000).rounded()))
                        await MainActor.run {
                            testModel.testOutput = response.targetText
                            testModel.testMeta = "\(OnlineTranslationEngine.appleNative.localizedShortBadge(lang)) · \(elapsedMs) ms"
                            testModel.applePackHint = ""
                            testModel.testError = ""
                            testModel.isTesting = false
                            testModel.appleTaskMode = nil
                            testModel.appleTaskConfig = nil
                            refreshAppleAvailability()
                        }
                    } catch {
                        let detail = error.localizedDescription
                        await MainActor.run {
                            testModel.appleTaskMode = nil
                            testModel.appleTaskConfig = nil
                            refreshAppleAvailability()
                            if appState.translationSettings.autoFallbackToGoogleIfAppleUnavailable {
                                runGoogleFallbackTest(input: text, reason: detail)
                            } else {
                                testModel.isTesting = false
                                let prefix = canDownload
                                    ? appState.t("Apple 原生翻译未能完成", "Apple Native translation failed")
                                    : appState.t("Apple 系统语言包尚未下载", "Apple language pack not downloaded")
                                testModel.testError = "\(prefix)（\(detail)）。" + appState.t(
                                    "请点击「启用系统语言包」或「系统设置 ↗」下载后重试。",
                                    " Click Enable Pack or System Settings ↗ to install."
                                )
                            }
                        }
                    }
                }
            }

            // Section 2: Collapsible Custom OpenAI-Compatible API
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

            // Quick link to Main Window AI & Translation Studio
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.accentColor)
                Text(appState.t(
                    "实时翻译窗、MTool 词典、社区订阅源与大模型排障工作台位于主窗口。",
                    "Side-by-side live translator, MTool dictionaries, BYOS feeds & AI diagnostics live in the Main Window."
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
                Spacer()
                Button {
                    appState.openAIStudio(.liveTranslation)
                } label: {
                    Label(appState.t("打开 AI 与翻译工作台", "Open AI & Translation Studio"), systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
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
                    let src = resolvedConcreteSource(for: testModel.testInput)
                    guard let srcLocale = src.localeLanguage,
                          let dstLocale = appState.translationSettings.targetLanguageCode.localeLanguage else { return }
                    testModel.isPreparingApplePack = true
                    testModel.testError = ""
                    testModel.applePackHint = appState.t(
                        "正在呼出 macOS 系统语言包下载确认框（若未弹出，请点击「系统设置 ↗」手动下载）。",
                        "Requesting macOS language pack prompt (or click System Settings ↗ to install manually)."
                    )
                    var cfg = TranslationSession.Configuration(source: srcLocale, target: dstLocale)
                    cfg.invalidate()
                    testModel.appleTaskMode = .prepareOnly
                    testModel.appleTaskConfig = cfg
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

    private func syncSampleSentence(for code: TranslationLanguageCode, forceIfEmpty: Bool = false) {
        let trimmed = testModel.testInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let knownSamples = Set(TranslationLanguageCode.allCases.map(\.sampleSentence))
        if (forceIfEmpty && trimmed.isEmpty) || trimmed.isEmpty || knownSamples.contains(trimmed) {
            testModel.testInput = code.sampleSentence
        }
    }

    private func resolvedConcreteSource(for text: String) -> TranslationLanguageCode {
        let configured = appState.translationSettings.sourceLanguage
        if configured != .auto {
            return configured
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .japanese : AppleNativeTranslator.detectSourceLanguage(for: trimmed)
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
        let input = testModel.testInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }

        testModel.isTesting = true
        testModel.testError = ""
        testModel.testOutput = ""
        testModel.testMeta = ""

        if appState.translationSettings.engine == .appleNative {
            let src = resolvedConcreteSource(for: input)
            let dst = appState.translationSettings.targetLanguageCode
            if src == dst {
                testModel.isTesting = false
                testModel.testOutput = input
                testModel.testMeta = appState.t("源与目标语言相同", "Same language")
                return
            }
            guard let srcLocale = src.localeLanguage, let dstLocale = dst.localeLanguage else {
                testModel.isTesting = false
                testModel.testError = HakuCore.TranslationError.unsupportedLanguagePair(source: src.rawValue, target: dst.rawValue).localizedMessage(appState.lang)
                return
            }
            testModel.applePackHint = appState.t(
                "正在通过 Apple 原生翻译会话处理（如首次使用该语言包，系统将提示下载）...",
                "Running Apple Native translation session (macOS may prompt to download the pack on first use)..."
            )
            var cfg = TranslationSession.Configuration(source: srcLocale, target: dstLocale)
            cfg.invalidate()
            testModel.appleTaskMode = .translate(input, startTime: CFAbsoluteTimeGetCurrent())
            testModel.appleTaskConfig = cfg
            return
        }

        let settings = appState.translationSettings
        let lang = appState.lang
        Task {
            defer { testModel.isTesting = false }
            do {
                let orchestrator = UnifiedOnlineTranslator(settings: settings)
                let result = try await orchestrator.translate(input, context: "Game dialogue", bypassCooldown: true)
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

    private func runGoogleFallbackTest(input: String, reason: String) {
        let lang = appState.lang
        var fallbackSettings = appState.translationSettings
        fallbackSettings.engine = .googleTranslate
        Task {
            defer { testModel.isTesting = false }
            do {
                let orchestrator = UnifiedOnlineTranslator(settings: fallbackSettings)
                let result = try await orchestrator.translate(input, context: "Game dialogue", bypassCooldown: true)
                testModel.testOutput = result.text
                testModel.testMeta = "\(OnlineTranslationEngine.googleTranslate.localizedShortBadge(lang)) · \(result.elapsedMs) ms" + L10n.t(" · 回退", " · Fallback", lang)
                testModel.applePackHint = appState.t(
                    "Apple 语言包尚未就绪，已按你的设置回退至 Google 在线。",
                    "Apple language pack unavailable; fell back to Google per your setting."
                )
            } catch {
                if let txErr = error as? HakuCore.TranslationError {
                    testModel.testError = txErr.localizedMessage(lang)
                } else {
                    testModel.testError = "\(reason) · \(error.localizedDescription)"
                }
            }
        }
    }
}
