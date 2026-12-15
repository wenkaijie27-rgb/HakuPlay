import HakuCore
import HakuOCR
import SwiftUI

@MainActor
private final class TranslationTestModel: ObservableObject {
    @Published var testInput = "ようこそ、冒険者さん！ここはハクプレイのテスト村です。"
    @Published var testOutput = ""
    @Published var isTesting = false
    @Published var testError = ""
}

struct TranslationSettingsView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var testModel = TranslationTestModel()

    var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Section 1: Local OCR Overlay & MTool
                VStack(alignment: .leading, spacing: 10) {
                    Label(appState.t("Local OCR 悬浮翻译窗 (Apple Vision + ScreenCaptureKit)", "Local OCR Floating Overlay (Apple Vision + ScreenCaptureKit)"), systemImage: "text.viewfinder")
                        .font(.headline)
                    Text(appState.t("将透明半透视取景框拖至任意游戏窗口（KiriKiri、ONScripter、Ren'Py 或 Tier 3 Windows .exe）上方。任意界面按全局快捷键 ⇧⌘T 即可呼出或收起。", "Position the floating translucent viewfinder above any game window (KiriKiri, ONScripter, Ren'Py, or Tier 3 Windows titles). Press ⇧⌘T globally anytime to toggle."))
                        .font(.caption)
                        .foregroundStyle(.secondary)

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

                // Section 2: OpenAI-Compatible / Ollama Live Fallback
                VStack(alignment: .leading, spacing: 12) {
                    Label(appState.t("实时 AI 备选翻译 (Ollama / LM Studio / OpenAI 兼容)", "Live AI Fallback Translator (Ollama / LM Studio / OpenAI-Compatible)"), systemImage: "sparkles")
                        .font(.headline)

                    HStack {
                        Text(appState.t("当 MTool 词典未命中时自动调用 AI 实时翻译", "Enable Live Translation Fallback when MTool Dictionary misses"))
                            .font(.callout)
                        Spacer()
                        Toggle("", isOn: $state.translationSettings.enableLiveFallback)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }

                    Divider().opacity(0.4)

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(appState.t("接口地址 (Endpoint URL)", "Endpoint URL"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 150, alignment: .leading)
                            TextField("http://127.0.0.1:11434/v1/chat/completions", text: $state.translationSettings.endpointURL)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(appState.t("模型名称 (Model Name)", "Model Name"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            TextField("qwen2.5:7b", text: $state.translationSettings.modelName)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(appState.t("目标翻译语言", "Target Language"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            TextField(appState.t("简体中文", "Simplified Chinese"), text: $state.translationSettings.targetLanguage)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text(appState.t("API 密钥 (可选)", "API Key"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            SecureField(appState.t("本地 Ollama / LM Studio 可留空", "Optional for local Ollama / LM Studio"), text: $state.translationSettings.apiKey)
                                .textFieldStyle(.roundedBorder)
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

                // Section 3: Endpoint Connection Test
                VStack(alignment: .leading, spacing: 10) {
                    Label(appState.t("接口连通性测试", "Connection Test"), systemImage: "bolt.horizontal.circle")
                        .font(.headline)

                    TextField(appState.t("测试例句", "Sample Line"), text: $testModel.testInput)
                        .textFieldStyle(.roundedBorder)

                    HStack(spacing: 12) {
                        Button(testModel.isTesting ? appState.t("正在翻译...", "Translating...") : appState.t("测试翻译接口", "Test Endpoint")) {
                            runTest()
                        }
                        .buttonStyle(.bordered)
                        .disabled(testModel.isTesting)

                        if !testModel.testOutput.isEmpty {
                            Text(testModel.testOutput)
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.green)
                        }
                        if !testModel.testError.isEmpty {
                            Text(testModel.testError)
                                .font(.caption)
                                .foregroundStyle(.red)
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
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .macOSScrollGutter(leading: 20, trailing: 22, top: 20, bottom: 40)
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

    private func runTest() {
        testModel.isTesting = true
        testModel.testError = ""
        testModel.testOutput = ""
        let settings = appState.translationSettings
        let input = testModel.testInput
        Task {
            defer { testModel.isTesting = false }
            do {
                let provider = OpenAICompatibleTranslator(settings: settings)
                let output = try await provider.translate(input, context: "Game dialogue")
                testModel.testOutput = output
            } catch {
                testModel.testError = error.localizedDescription
            }
        }
    }
}
