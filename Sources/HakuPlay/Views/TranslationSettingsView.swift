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
                    Label("Local OCR Floating Overlay (Apple Vision + ScreenCaptureKit)", systemImage: "text.viewfinder")
                        .font(.headline)
                    Text("Position the floating translucent viewfinder above any game window (KiriKiri, ONScripter, Ren'Py, or Tier 3 Windows titles). Press ⇧⌘T globally anytime to toggle.")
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
                    Label("Live AI Fallback Translator (Ollama / LM Studio / OpenAI-Compatible)", systemImage: "sparkles")
                        .font(.headline)

                    HStack {
                        Text("Enable Live Translation Fallback when MTool Dictionary misses")
                            .font(.callout)
                        Spacer()
                        Toggle("", isOn: $state.translationSettings.enableLiveFallback)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }

                    Divider().opacity(0.4)

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("Endpoint URL")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 120, alignment: .leading)
                            TextField("http://127.0.0.1:11434/v1/chat/completions", text: $state.translationSettings.endpointURL)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("Model Name")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            TextField("qwen2.5:7b", text: $state.translationSettings.modelName)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("Target Language")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            TextField("Simplified Chinese", text: $state.translationSettings.targetLanguage)
                                .textFieldStyle(.roundedBorder)
                        }
                        GridRow {
                            Text("API Key")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            SecureField("Optional for local Ollama / LM Studio", text: $state.translationSettings.apiKey)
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
                    Label("Connection Test", systemImage: "bolt.horizontal.circle")
                        .font(.headline)

                    TextField("Sample Line", text: $testModel.testInput)
                        .textFieldStyle(.roundedBorder)

                    HStack(spacing: 12) {
                        Button(testModel.isTesting ? "Translating..." : "Test Endpoint") {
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
            .padding(20)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var ocrOverlayButton: some View {
        Button("Toggle OCR Overlay (⇧⌘T)") {
            appState.toggleOCROverlay()
        }
        .buttonStyle(.borderedProminent)
        .lineLimit(1)
    }

    private var loadMToolButton: some View {
        Button("Load Shared MTool JSON...") {
            appState.loadSharedMToolDictionary()
        }
        .buttonStyle(.bordered)
        .lineLimit(1)
    }

    private var mergeMToolButton: some View {
        Button("Merge Patch JSON...") {
            appState.mergeSharedMToolDictionary()
        }
        .buttonStyle(.bordered)
        .lineLimit(1)
    }

    private var exportMToolButton: some View {
        Button("Export Shared JSON...") {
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
