import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class GameInspectorModel: ObservableObject {
    @Published var draft: GameEntry
    @Published var customArgsText: String
    @Published var appliedPresetName: String?
    @Published var snapshots: [SaveSnapshot] = []
    @Published var newSnapshotLabel: String = ""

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

    private var perGameSpeedBinding: Binding<Double> {
        Binding(
            get: { model.draft.effectiveDefaultSpeed },
            set: { model.draft.defaultSpeed = AppSettings.clampSpeed($0) }
        )
    }

    private var perGameVolumeBinding: Binding<Double> {
        Binding(
            get: { model.draft.effectiveDefaultVolume },
            set: { model.draft.defaultVolume = AppSettings.clampVolume($0) }
        )
    }

    private var perGameMutedBinding: Binding<Bool> {
        Binding(
            get: { model.draft.effectiveStartMuted },
            set: { model.draft.startMuted = $0 }
        )
    }

    private func t(_ zh: String, _ en: String) -> String {
        appState.t(zh, en)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(t("游戏配置与兼容设置", "Game Configuration"))
                    .font(.title3.weight(.semibold))
                Spacer()
                Button(t("关闭", "Close")) { dismiss() }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(16)

            Divider().opacity(0.35)

            Form {
                Section(t("基本信息", "Identity")) {
                    TextField(t("游戏名称", "Title"), text: $model.draft.title)
                    LabeledContent(t("识别引擎", "Engine")) {
                        Text(model.draft.subEngineDetail ?? model.draft.engine.displayName)
                            .foregroundStyle(.secondary)
                    }
                    LabeledContent(t("游戏目录", "Path")) {
                        HStack {
                            Text(model.draft.rootPath)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Button(t("在 Finder 显示", "Reveal")) {
                                NSWorkspace.shared.activateFileViewerSelecting([model.draft.rootURL])
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }

                Section(t("运行时与兼容性", "Runtime & Compatibility")) {
                    LabeledContent(t("快速预设", "Quick Preset")) {
                        HStack(spacing: 8) {
                            Menu(t("应用一键兼容配方...", "Apply Compatibility Recipe...")) {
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
                                Label(t("已应用", "Applied"), systemImage: "checkmark.circle.fill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.green)
                                    .transition(.opacity)
                            }
                        }
                    }

                    Picker(t("运行后端", "Runtime Backend"), selection: $model.draft.preferredBackend) {
                        ForEach(model.draft.engine.supportedBackends) { backend in
                            Text(backend.localizedDisplayName(appState.lang)).tag(backend)
                        }
                    }

                    Picker(t("文本编码", "Text Encoding"), selection: $model.draft.encodingPreference) {
                        ForEach(TextEncodingPreference.allCases) { enc in
                            Text(enc.localizedDisplayName(appState.lang)).tag(enc)
                        }
                    }

                    Picker(t("区域语言环境", "Locale Environment"), selection: $model.draft.localePreset) {
                        ForEach(LocalePreset.allCases) { loc in
                            Text(loc.localizedDisplayName(appState.lang)).tag(loc)
                        }
                    }

                    TextField(t("自定义启动参数 (CLI)", "Custom CLI Arguments"), text: $model.customArgsText)
                }

                if model.draft.preferredBackend == .microWine {
                    Section(t("Micro-Wine 兼容层设置 (Tier 3)", "Micro-Wine Compatibility (Tier 3)")) {
                        Picker(t("图形后端", "Graphics Backend"), selection: wineConfigBinding.graphicsBackend) {
                            ForEach(WineGraphicsBackend.allCases) { option in
                                Text(option.localizedDisplayName(appState.lang)).tag(option)
                            }
                        }

                        Picker(t("容器前缀模式", "Container Prefix"), selection: wineConfigBinding.prefixMode) {
                            ForEach(WinePrefixMode.allCases) { mode in
                                Text(mode.localizedDisplayName(appState.lang)).tag(mode)
                            }
                        }

                        Picker(t("Windows 版本", "Windows Version"), selection: wineConfigBinding.windowsVersion) {
                            ForEach(WineWindowsVersion.allCases) { ver in
                                Text(ver.localizedDisplayName(appState.lang)).tag(ver)
                            }
                        }

                        Toggle(t("启用 ESync 线程同步", "Enable ESync"), isOn: wineConfigBinding.enableESync)
                        Toggle(t("使用 Wine 原生窗口（停用拉伸与超分）", "Use native Wine window (disable resizing and upscaling)"), isOn: wineConfigBinding.useNativeWindow)
                            .help(t("仅对本游戏生效。下次启动时绕过画面和鼠标坐标处理。", "Bypass display and pointer adjustments for this game on next launch."))
                        Toggle(t("Retina 高分屏模式", "Retina HiDPI Mode"), isOn: wineConfigBinding.enableRetinaMode)
                        Toggle(t("显示 Apple Metal 性能 HUD (FPS/GPU)", "Show Apple Metal Performance HUD (FPS/GPU)"), isOn: wineConfigBinding.enableMetalHUD)
                        TextField(t("虚拟桌面分辨率（如 1280x720）", "Virtual Desktop (e.g. 1280x720)"), text: virtualDesktopBinding)
                        TextField(t("DLL 覆盖（如 dinput8=n,b）", "DLL Overrides (e.g. dinput8=n,b)"), text: wineConfigBinding.dllOverrides)

                        Button(t("打开容器 C: 盘目录", "Open Prefix C: Drive")) {
                            appState.openWinePrefixDriveC(for: model.draft)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                Section(t("MTool 翻译词典", "MTool Translation Dictionary")) {
                    HStack {
                        Text(model.draft.mtoolDictionaryPath ?? t("未绑定词典文件", "None selected"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button(t("选择 ManualTransFile.json...", "Choose ManualTransFile.json...")) {
                            pickDictionary()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                let activeWarnings = model.draft.activeWarnings
                if !activeWarnings.isEmpty {
                    Section(t("引擎检测提示", "Fingerprinter Notes")) {
                        ForEach(activeWarnings, id: \.self) { warning in
                            Label(warning, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Section(t("游玩增强设置 (WebRuntime)", "Gameplay Boost (WebRuntime)")) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(t("默认游戏倍速", "Default Speed"))
                            Spacer()
                            Text(String(format: "%.1fx", model.draft.effectiveDefaultSpeed))
                                .font(.caption.monospaced().weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                        }
                        HStack(spacing: 6) {
                            ForEach([0.5, 1.0, 1.2, 1.5, 2.0, 3.0], id: \.self) { mult in
                                Button(mult == 1.0 ? "1.0x" : String(format: "%.1fx", mult)) {
                                    model.draft.defaultSpeed = mult
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .tint(abs(model.draft.effectiveDefaultSpeed - mult) < 0.05 ? Color.accentColor : .primary)
                            }
                        }
                        Slider(value: perGameSpeedBinding, in: 0.5...5.0, step: 0.1)
                            .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(t("默认音量", "Default Volume"))
                            Spacer()
                            Text(model.draft.effectiveStartMuted ? t("静音", "Muted") : "\(Int((model.draft.effectiveDefaultVolume * 100).rounded()))%")
                                .font(.caption.monospaced())
                                .foregroundStyle(model.draft.effectiveStartMuted ? .red : .secondary)
                        }
                        Slider(value: perGameVolumeBinding, in: 0.0...1.0, step: 0.05)
                            .labelsHidden()
                    }
                    Toggle(t("启动时自动静音", "Start Game Muted"), isOn: perGameMutedBinding)
                }

                Section(t("存档时间线快照 (全引擎通用)", "Isolated Save Snapshots (All Engines)")) {
                    HStack(spacing: 8) {
                        TextField(t("快照备注（可选）", "Snapshot label..."), text: $model.newSnapshotLabel)
                        Button(t("创建快照", "Create Snapshot")) {
                            let fallback = t("手动存档快照", "Manual Snapshot")
                            let label = model.newSnapshotLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallback : model.newSnapshotLabel
                            model.snapshots = appState.createSaveSnapshot(for: model.draft, label: label)
                            model.newSnapshotLabel = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }

                    if model.snapshots.isEmpty {
                        Text(t("暂无快照。点击「创建快照」可随时备份并还原当前游戏隔离存档。", "No snapshots yet. Click Create Snapshot to back up isolated saves before risky runs."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(model.snapshots) { snap in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(snap.localizedLabel(appState.lang))
                                        .font(.caption.weight(.semibold))
                                    Text("\(snap.localizedFileCount(appState.lang)) · \(snap.formattedSize) · \(snap.formattedCreatedAt(appState.lang))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(t("还原", "Restore")) {
                                    model.snapshots = appState.restoreSaveSnapshot(snap, for: model.draft)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                Button {
                                    model.snapshots = appState.deleteSaveSnapshot(snap, for: model.draft)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button(t("在 Finder 中打开隔离存档目录", "Open Isolated Save Folder in Finder")) {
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
                Button(t("移除游戏", "Remove"), role: .destructive) {
                    Task {
                        await appState.removeGame(model.draft)
                        dismiss()
                    }
                }
                .buttonStyle(.bordered)
                .tint(.red)

                Spacer()

                Button(t("保存设置", "Save Changes")) {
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
        .frame(width: 600, height: model.draft.preferredBackend == .microWine ? 720 : 640)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
        .onAppear {
            model.snapshots = appState.listSaveSnapshots(for: model.draft)
        }
    }

    private func pickDictionary() {
        let panel = NSOpenPanel()
        panel.title = t("选择 ManualTransFile.json 翻译词典", "Select ManualTransFile.json")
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
