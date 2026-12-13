import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class GameInspectorModel: ObservableObject {
    @Published var draft: GameEntry
    @Published var customArgsText: String
    @Published var appliedPresetName: String?

    init(game: GameEntry) {
        self.draft = game
        self.customArgsText = game.customArguments.joined(separator: " ")
    }

    func markPresetApplied(_ title: String) {
        appliedPresetName = title
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if self?.appliedPresetName == title {
                self?.appliedPresetName = nil
            }
        }
    }
}

struct GameInspectorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @StateObject private var model: GameInspectorModel

    init(game: GameEntry) {
        _model = StateObject(wrappedValue: GameInspectorModel(game: game))
    }

    private var wineConfigBinding: Binding<WineGameConfig> {
        Binding(
            get: { model.draft.wineConfig ?? WineGameConfig() },
            set: { model.draft.wineConfig = $0 }
        )
    }

    private var virtualDesktopBinding: Binding<String> {
        Binding(
            get: { model.draft.wineConfig?.virtualDesktop ?? "" },
            set: { newValue in
                var cfg = model.draft.wineConfig ?? WineGameConfig()
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                cfg.virtualDesktop = trimmed.isEmpty ? nil : trimmed
                model.draft.wineConfig = cfg
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Game Configuration")
                    .font(.title3.weight(.semibold))
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(16)

            Divider().opacity(0.35)

            Form {
                Section("Identity") {
                    TextField("Title", text: $model.draft.title)
                    LabeledContent("Engine") {
                        Text(model.draft.subEngineDetail ?? model.draft.engine.displayName)
                            .foregroundStyle(.secondary)
                    }
                    LabeledContent("Path") {
                        HStack {
                            Text(model.draft.rootPath)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Button("Reveal") {
                                NSWorkspace.shared.activateFileViewerSelecting([model.draft.rootURL])
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }

                Section("Runtime & Compatibility") {
                    LabeledContent("Quick Preset") {
                        HStack(spacing: 8) {
                            Menu("Apply Compatibility Recipe...") {
                                ForEach(CompatibilityPresetCatalog.presets) { preset in
                                    Button(preset.title) {
                                        preset.apply(to: &model.draft)
                                        model.markPresetApplied(preset.title)
                                    }
                                }
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()

                            if model.appliedPresetName != nil {
                                Label("Applied", systemImage: "checkmark.circle.fill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.green)
                                    .transition(.opacity)
                            }
                        }
                    }

                    Picker("Runtime Backend", selection: $model.draft.preferredBackend) {
                        ForEach(model.draft.engine.supportedBackends) { backend in
                            Text(backend.displayName).tag(backend)
                        }
                    }

                    Picker("Text Encoding", selection: $model.draft.encodingPreference) {
                        ForEach(TextEncodingPreference.allCases) { enc in
                            Text(enc.displayName).tag(enc)
                        }
                    }

                    Picker("Locale Environment", selection: $model.draft.localePreset) {
                        ForEach(LocalePreset.allCases) { loc in
                            Text(loc.displayName).tag(loc)
                        }
                    }

                    TextField("Custom CLI Arguments", text: $model.customArgsText)
                }

                if model.draft.preferredBackend == .microWine {
                    Section("Micro-Wine Compatibility (Tier 3)") {
                        Picker("Graphics Backend", selection: wineConfigBinding.graphicsBackend) {
                            ForEach(WineGraphicsBackend.allCases) { option in
                                Text(option.displayName).tag(option)
                            }
                        }

                        Picker("Container Prefix", selection: wineConfigBinding.prefixMode) {
                            ForEach(WinePrefixMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }

                        Picker("Windows Version", selection: wineConfigBinding.windowsVersion) {
                            ForEach(WineWindowsVersion.allCases) { ver in
                                Text(ver.displayName).tag(ver)
                            }
                        }

                        Toggle("Enable ESync", isOn: wineConfigBinding.enableESync)
                        Toggle("Retina HiDPI Mode", isOn: wineConfigBinding.enableRetinaMode)
                        TextField("Virtual Desktop (e.g. 1280x720)", text: virtualDesktopBinding)
                        TextField("DLL Overrides (e.g. dinput8=n,b)", text: wineConfigBinding.dllOverrides)

                        Button("Open Prefix C: Drive") {
                            appState.openWinePrefixDriveC(for: model.draft)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                Section("MTool Translation Dictionary") {
                    HStack {
                        Text(model.draft.mtoolDictionaryPath ?? "None selected")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("Choose ManualTransFile.json...") {
                            pickDictionary()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                let activeWarnings = model.draft.activeWarnings
                if !activeWarnings.isEmpty {
                    Section("Fingerprinter Notes") {
                        ForEach(activeWarnings, id: \.self) { warning in
                            Label(warning, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Section("Isolated Saves") {
                    Button("Open Isolated Save Folder in Finder") {
                        if let dir = try? appState.saveManager.saveDirectory(for: model.draft.id) {
                            NSWorkspace.shared.activateFileViewerSelecting([dir])
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
            .formStyle(.grouped)
            .scrollIndicators(.visible)

            Divider().opacity(0.35)

            HStack {
                Button("Remove", role: .destructive) {
                    Task {
                        await appState.removeGame(model.draft)
                        dismiss()
                    }
                }
                .buttonStyle(.bordered)
                .tint(.red)

                Spacer()

                Button("Save Changes") {
                    model.draft.customArguments = model.customArgsText
                        .split(separator: " ", omittingEmptySubsequences: true)
                        .map(String.init)
                    Task {
                        await appState.updateGame(model.draft)
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(width: 580, height: model.draft.preferredBackend == .microWine ? 690 : 600)
        .preferredColorScheme(.dark)
    }

    private func pickDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Select ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                model.draft.mtoolDictionaryPath = url.path
            }
        }
    }
}
