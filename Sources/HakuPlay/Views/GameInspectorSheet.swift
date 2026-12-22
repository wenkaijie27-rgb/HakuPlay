import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class GameInspectorModel: ObservableObject {
    @Published var draft: GameEntry
    @Published var newCustomArgText: String = ""
    @Published var newEnvKeyText: String = ""
    @Published var newEnvValueText: String = ""
    @Published var appliedPresetName: String?
    @Published var snapshots: [SaveSnapshot] = []
    @Published var newSnapshotLabel: String = ""
    @Published var includeSnapshotsInExport: Bool = true
    @Published var pendingArchiveImport: SaveArchiveInspection? = nil
    @Published var archiveImportMode: SaveArchiveImportMode = .replaceCurrentSaves
    @Published var easyRPGFPSLimitText: String

    init(game: GameEntry) {
        var copy = game
        if copy.title != copy.displayTitle {
            copy.title = copy.displayTitle
        }
        self.draft = copy
        if let fps = game.engineOverrides?.easyRPG?.fpsLimit {
            self.easyRPGFPSLimitText = "\(fps)"
        } else {
            self.easyRPGFPSLimitText = ""
        }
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

private enum TriStateOverride: Int, CaseIterable, Identifiable {
    case inherit = 0
    case enabled = 1
    case disabled = 2

    var id: Int { rawValue }

    init(_ value: Bool?) {
        switch value {
        case nil: self = .inherit
        case true?: self = .enabled
        case false?: self = .disabled
        }
    }

    var boolValue: Bool? {
        switch self {
        case .inherit: return nil
        case .enabled: return true
        case .disabled: return false
        }
    }

    func label(_ lang: AppLanguage, inheritedDefault: Bool? = nil) -> String {
        switch self {
        case .inherit:
            if let inheritedDefault {
                let d = inheritedDefault ? L10n.t("开", "On", lang) : L10n.t("关", "Off", lang)
                return L10n.t("继承全局 (\(d))", "Inherit (\(d))", lang)
            }
            return L10n.t("继承全局", "Inherit", lang)
        case .enabled:
            return L10n.t("强制开启", "Enable", lang)
        case .disabled:
            return L10n.t("明确关闭", "Disable", lang)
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
            get: { model.draft.wineConfig ?? defaultWineConfigFromGlobals },
            set: { model.draft.wineConfig = $0 }
        )
    }

    private var defaultWineConfigFromGlobals: WineGameConfig {
        let g = appState.settings.runtimeDefaults
        return WineGameConfig(
            graphicsBackend: g.wineGraphicsBackend,
            prefixMode: g.winePrefixMode,
            windowsVersion: g.wineWindowsVersion,
            enableESync: g.wineEnableESync,
            useNativeWindow: false,
            enableRetinaMode: g.wineEnableRetinaMode,
            enableMetalHUD: false,
            virtualDesktop: nil,
            dllOverrides: "",
            mouseWarpOverride: .inherit,
            dxmtConfigOverride: ""
        )
    }

    private var virtualDesktopBinding: Binding<String> {
        Binding(
            get: { model.draft.wineConfig?.virtualDesktop ?? "" },
            set: { newValue in
                var cfg = model.draft.wineConfig ?? defaultWineConfigFromGlobals
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                cfg.virtualDesktop = trimmed.isEmpty ? nil : trimmed
                model.draft.wineConfig = cfg
            }
        )
    }

    private var perGameSpeedBinding: Binding<Double> {
        Binding(
            get: { model.draft.defaultSpeed ?? appState.settings.defaultGameSpeed },
            set: { model.draft.defaultSpeed = AppSettings.clampSpeed($0) }
        )
    }

    private var perGameVolumeBinding: Binding<Double> {
        Binding(
            get: { model.draft.defaultVolume ?? appState.settings.defaultGameVolume },
            set: { model.draft.defaultVolume = AppSettings.clampVolume($0) }
        )
    }

    private var perGameMutedBinding: Binding<Bool> {
        Binding(
            get: { model.draft.startMuted ?? appState.settings.defaultStartMuted },
            set: { model.draft.startMuted = $0 }
        )
    }

    private func t(_ zh: String, _ en: String) -> String {
        appState.t(zh, en)
    }

    private func ensureOverrides() -> EngineLaunchOverrides {
        model.draft.engineOverrides ?? EngineLaunchOverrides()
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

                    customArgumentsEditor
                }

                displayEnhancementSection

                if model.draft.preferredBackend == .microWine {
                    microWineSection
                }

                engineSpecificOverridesSection
                customEnvironmentSection
                resolvedLaunchPreviewSection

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

                Section(t("游玩增强设置", "Gameplay Boost")) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(t("默认游戏倍速", "Default Speed"))
                            Spacer()
                            if model.draft.defaultSpeed == nil {
                                sourcePill(ConfigResolutionSource.runtimeDefault.localizedBadge(appState.lang), tint: .secondary)
                            } else {
                                sourcePill(ConfigResolutionSource.gameOverride.localizedBadge(appState.lang), tint: .accentColor)
                            }
                            Text(String(format: "%.1fx", perGameSpeedBinding.wrappedValue))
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
                                .tint(abs(perGameSpeedBinding.wrappedValue - mult) < 0.05 ? Color.accentColor : .primary)
                            }
                            Spacer()
                            if model.draft.defaultSpeed != nil {
                                Button(t("恢复继承", "Inherit")) {
                                    model.draft.defaultSpeed = nil
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                        }
                        Slider(value: perGameSpeedBinding, in: 0.5...5.0, step: 0.1)
                            .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(t("默认音量", "Default Volume"))
                            Spacer()
                            if model.draft.defaultVolume == nil {
                                sourcePill(ConfigResolutionSource.runtimeDefault.localizedBadge(appState.lang), tint: .secondary)
                            } else {
                                sourcePill(ConfigResolutionSource.gameOverride.localizedBadge(appState.lang), tint: .accentColor)
                            }
                            Text(perGameMutedBinding.wrappedValue ? t("静音", "Muted") : "\(Int((perGameVolumeBinding.wrappedValue * 100).rounded()))%")
                                .font(.caption.monospaced())
                                .foregroundStyle(perGameMutedBinding.wrappedValue ? .red : .secondary)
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

                    Divider().opacity(0.35)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(t("便携存档归档 (.playfolio-save.zip)", "Portable Save Archive (.playfolio-save.zip)"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        Toggle(t("导出时包含历史快照", "Include snapshots when exporting"), isOn: $model.includeSnapshotsInExport)
                            .font(.caption)

                        HStack(spacing: 8) {
                            Button {
                                appState.exportSaveArchive(for: model.draft, includeSnapshots: model.includeSnapshotsInExport)
                            } label: {
                                Label(t("导出归档...", "Export Archive..."), systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button {
                                appState.inspectSaveArchiveForImport(for: model.draft) { inspection in
                                    model.archiveImportMode = (inspection.matchesTargetGameID && inspection.matchesTargetEngine)
                                        ? .replaceCurrentSaves
                                        : .importAsSnapshotOnly
                                    model.pendingArchiveImport = inspection
                                }
                            } label: {
                                Label(t("导入归档...", "Import Archive..."), systemImage: "square.and.arrow.down")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        if let pending = model.pendingArchiveImport {
                            VStack(alignment: .leading, spacing: 7) {
                                Label(
                                    t("待导入存档归档：\(pending.manifest.gameTitle)", "Archive ready: \(pending.manifest.gameTitle)"),
                                    systemImage: "archivebox.fill"
                                )
                                .font(.caption.weight(.semibold))

                                Text(t(
                                    "引擎：\(pending.manifest.engine.shortBadge) · 存档文件 \(pending.actualSaveFileCount) 个 · 历史快照 \(pending.actualSnapshotCount) 个 · \(pending.manifest.exportedAt.formatted(date: .abbreviated, time: .shortened))",
                                    "Engine: \(pending.manifest.engine.shortBadge) · \(pending.actualSaveFileCount) save file(s) · \(pending.actualSnapshotCount) snapshot(s) · \(pending.manifest.exportedAt.formatted(date: .abbreviated, time: .shortened))"
                                ))
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                                if !pending.matchesTargetGameID || !pending.matchesTargetEngine {
                                    Label(
                                        t(
                                            !pending.matchesTargetEngine
                                                ? "引擎与当前游戏不同，默认建议「仅导入为新快照」以防覆盖错误进度。"
                                                : "来源游戏 UUID 与本机不同（可能来自其他 Mac 或重装导入），请确认后再选择替换或导入快照。",
                                            !pending.matchesTargetEngine
                                                ? "Engine differs from this game. Importing as a snapshot only is recommended."
                                                : "Game UUID differs (likely exported from another Mac). Confirm before replacing live saves."
                                        ),
                                        systemImage: "exclamationmark.triangle.fill"
                                    )
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                                }

                                ForEach(SaveArchiveImportMode.allCases) { mode in
                                    radioRow(
                                        title: mode.localizedTitle(appState.lang),
                                        selected: model.archiveImportMode == mode
                                    ) {
                                        model.archiveImportMode = mode
                                    }
                                }

                                HStack(spacing: 8) {
                                    Button(t("确认导入", "Confirm Import")) {
                                        model.snapshots = appState.commitSaveArchiveImport(
                                            pending,
                                            for: model.draft,
                                            mode: model.archiveImportMode
                                        )
                                        model.pendingArchiveImport = nil
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)

                                    Button(t("取消", "Cancel")) {
                                        model.pendingArchiveImport = nil
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                            .padding(10)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder((!pending.matchesTargetEngine ? Color.orange : Color.accentColor).opacity(0.45), lineWidth: 1)
                            )
                        }
                    }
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

                Button(t("重置为继承全局", "Reset Overrides")) {
                    model.draft.engineOverrides = nil
                    model.draft.customArguments = []
                    model.draft.customEnvironment = nil
                    model.draft.enhancementModeOverride = nil
                    model.draft.enhancementLimitOverride = nil
                    model.draft.defaultSpeed = nil
                    model.draft.defaultVolume = nil
                    model.draft.startMuted = nil
                    model.easyRPGFPSLimitText = ""
                }
                .buttonStyle(.bordered)

                Spacer()

                Button(t("保存设置", "Save Changes")) {
                    model.draft.customArguments = model.draft.customArguments
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    if let emptyCfg = model.draft.engineOverrides, emptyCfg.isEmpty {
                        model.draft.engineOverrides = nil
                    }
                    Task {
                        await appState.updateGame(model.draft)
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(width: 620, height: model.draft.preferredBackend == .microWine ? 740 : 660)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
        .onAppear {
            model.snapshots = appState.listSaveSnapshots(for: model.draft)
        }
    }

    // MARK: - Subsections

    @ViewBuilder
    private var customArgumentsEditor: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(t("启动参数列表 (逐项透传，不经 Shell 拆分)", "Launch Arguments (Argv Array, Space-Safe)"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !model.draft.customArguments.isEmpty {
                    Text("\(model.draft.customArguments.count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(Array(model.draft.customArguments.enumerated()), id: \.offset) { idx, _ in
                HStack(spacing: 6) {
                    TextField(
                        t("参数 \(idx + 1)", "Arg \(idx + 1)"),
                        text: Binding(
                            get: { model.draft.customArguments.indices.contains(idx) ? model.draft.customArguments[idx] : "" },
                            set: { newVal in
                                if model.draft.customArguments.indices.contains(idx) {
                                    model.draft.customArguments[idx] = newVal
                                }
                            }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    Button {
                        if model.draft.customArguments.indices.contains(idx) {
                            model.draft.customArguments.remove(at: idx)
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t("移除参数", "Remove argument"))
                }
            }

            HStack(spacing: 6) {
                TextField(t("添加新参数（保留引号内空格，如 --title=My Game）", "Add argument (spaces preserved)..."), text: $model.newCustomArgText)
                    .textFieldStyle(.roundedBorder)
                Button(t("添加", "Add")) {
                    let trimmed = model.newCustomArgText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    model.draft.customArguments.append(trimmed)
                    model.newCustomArgText = ""
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(model.newCustomArgText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    @ViewBuilder
    private var displayEnhancementSection: some View {
        let globalMode = appState.settings.enhancementMode ?? .original
        let globalLimit = appState.settings.enhancementLimit
        let modeSource: ConfigResolutionSource = model.draft.enhancementModeOverride != nil ? .gameOverride : .runtimeDefault
        let supportsEnhancement = !model.draft.usesNativeWineWindow &&
            (model.draft.preferredBackend == .wkWebView || SessionControlChannel.supportsCompanionInjection(backend: model.draft.preferredBackend))

        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(t("默认画面增强模式", "Display Mode Override"))
                    Spacer()
                    sourcePill(modeSource.localizedBadge(appState.lang), tint: modeSource == .gameOverride ? .accentColor : .secondary)
                    if model.draft.enhancementModeOverride != nil || model.draft.enhancementLimitOverride != nil {
                        Button(t("恢复继承", "Reset to Inherit")) {
                            model.draft.enhancementModeOverride = nil
                            model.draft.enhancementLimitOverride = nil
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }

                if !supportsEnhancement {
                    Text(model.draft.usesNativeWineWindow
                         ? t("已开启 Wine 原生窗口，本次不启用画面增强。", "Native Wine window is enabled; frame enhancement is bypassed.")
                         : t("当前运行后端不支持游戏画面增强覆盖。", "Selected backend does not support frame enhancement."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    radioRow(
                        title: t("继承全局 (\(globalMode.title(appState.lang)))", "Inherit Global (\(globalMode.title(appState.lang)))"),
                        selected: model.draft.enhancementModeOverride == nil
                    ) {
                        model.draft.enhancementModeOverride = nil
                    }
                    ForEach(EnhancementMode.allCases) { mode in
                        radioRow(
                            title: mode.title(appState.lang) + " · " + mode.detail(appState.lang),
                            selected: model.draft.enhancementModeOverride == mode
                        ) {
                            model.draft.enhancementModeOverride = mode
                        }
                    }

                    if (model.draft.enhancementModeOverride ?? globalMode) == .automatic {
                        HStack {
                            Text(t("处理宽度上限", "Processing Limit"))
                            Spacer()
                            Picker("", selection: Binding<Int>(
                                get: { model.draft.enhancementLimitOverride?.rawValue ?? -1 },
                                set: { raw in
                                    model.draft.enhancementLimitOverride = (raw == -1) ? nil : EnhancementLimit(rawValue: raw)
                                }
                            )) {
                                Text(t("继承全局 (\(globalLimit.title(appState.lang)))", "Inherit (\(globalLimit.title(appState.lang)))")).tag(-1)
                                ForEach(EnhancementLimit.allCases, id: \.rawValue) { lim in
                                    Text(lim.title(appState.lang)).tag(lim.rawValue)
                                }
                            }.labelsHidden().fixedSize()
                        }
                    }
                }
            }
        } header: {
            Text(t("画面增强（按游戏覆盖）", "Display Enhancement (Per-Game Override)"))
        }
    }

    @ViewBuilder
    private var microWineSection: some View {
        let activePrefixes = Set(
            appState.activeSessions
                .filter { $0.isRunning && $0.backend == .microWine }
                .compactMap(\.activeWinePrefixPath)
        )
        let inspection = appState.microWineManager.inspectContainer(
            for: model.draft,
            allGames: appState.games,
            activePrefixPaths: activePrefixes,
            runtimeDefaults: appState.settings.runtimeDefaults
        )

        Section(t("Micro-Wine 兼容层与容器防污染 (Tier 3)", "Micro-Wine Compatibility & Anti-Pollution (Tier 3)")) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(t("当前容器归属", "Assigned Container"))
                        .font(.callout.weight(.medium))
                    Spacer()
                    sourcePill(inspection.resolvedPrefixURL.lastPathComponent, tint: inspection.resolvedPrefixURL == appState.microWineManager.defaultPrefixURL ? .secondary : .green)
                }
                Text(inspection.bindingReason.localizedDescription(appState.lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !inspection.sameExeNameConflicts.isEmpty {
                    let names = inspection.sameExeNameConflicts.prefix(3).joined(separator: "、")
                    let exeLabel = inspection.resolvedExeBasename ?? "Game.exe"
                    HStack(alignment: .top, spacing: 8) {
                        Label(
                            t("与「\(names)」同为 \(exeLabel)，建议独立容器隔离注册表与存档",
                              "Shares \(exeLabel) with \"\(names)\"; use an isolated prefix to prevent AppDefaults collisions"),
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                        Spacer()
                        if (model.draft.wineConfig?.prefixMode ?? appState.settings.runtimeDefaults.winePrefixMode) == .shared {
                            Button(t("改用独立容器", "Isolate")) {
                                var cfg = model.draft.wineConfig ?? defaultWineConfigFromGlobals
                                cfg.prefixMode = .isolated
                                model.draft.wineConfig = cfg
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                }

                if inspection.hasDualPrefixSaveBranch {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(
                            t("发现双容器存档分支（只读检查，绝不自动覆盖或合并）：", "Detected saves in both shared & isolated prefixes (read-only):"),
                            systemImage: "externaldrive.badge.exclamationmark"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                        Text("• default: \(inspection.sharedCandidate.saveFileCount) files (\(ByteCountFormatter.string(fromByteCount: inspection.sharedCandidate.totalSaveBytes, countStyle: .file)))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                        Text("• \(inspection.isolatedCandidate.prefixURL.lastPathComponent): \(inspection.isolatedCandidate.saveFileCount) files (\(ByteCountFormatter.string(fromByteCount: inspection.isolatedCandidate.totalSaveBytes, countStyle: .file)))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                }
            }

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

            VStack(alignment: .leading, spacing: 4) {
                Picker(t("指针回中 (MouseWarpOverride)", "Mouse Warp (DirectInput)"), selection: wineConfigBinding.mouseWarpOverride) {
                    ForEach(WineMouseWarpOverride.allCases) { mode in
                        Text(mode.localizedTitle(appState.lang)).tag(mode)
                    }
                }
                if inspection.isDirectInputDisabled {
                    Text(t("当前游戏已禁用 dinput/dinput8（KiriKiri2 默认优化），指针回中选项暂不生效。", "DirectInput (dinput/dinput8) is disabled for this game, so MouseWarpOverride has no effect."))
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }

            Toggle(t("启用 ESync 线程同步", "Enable ESync"), isOn: wineConfigBinding.enableESync)
            Toggle(t("使用 Wine 原生窗口（停用拉伸与超分）", "Use native Wine window (disable resizing and upscaling)"), isOn: wineConfigBinding.useNativeWindow)
                .help(t("仅对本游戏生效。下次启动时绕过画面和鼠标坐标处理。", "Bypass display and pointer adjustments for this game on next launch."))
            Toggle(t("Retina 高分屏模式", "Retina HiDPI Mode"), isOn: wineConfigBinding.enableRetinaMode)
            Toggle(t("显示 Apple Metal 性能 HUD (FPS/GPU)", "Show Apple Metal Performance HUD (FPS/GPU)"), isOn: wineConfigBinding.enableMetalHUD)
            TextField(t("虚拟桌面分辨率（如 1280x720）", "Virtual Desktop (e.g. 1280x720)"), text: virtualDesktopBinding)
            TextField(t("DLL 覆盖（如 dinput8=n,b）", "DLL Overrides (e.g. dinput8=n,b)"), text: wineConfigBinding.dllOverrides)
            TextField(t("DXMT 进程级配置 (DXMT_CONFIG)", "DXMT Config (DXMT_CONFIG)"), text: wineConfigBinding.dxmtConfigOverride)

            let draftWineCfg = model.draft.wineConfig ?? defaultWineConfigFromGlobals
            let dxmtReady = appState.microWineManager.isDXMTInstalled()
            let metalFXReady = MetalFXCapability.current.supportsMetalFXSpatial
            let willUseDXMT = appState.microWineManager.shouldUseDXMT(config: draftWineCfg, game: model.draft)
            let dxmtInspection = appState.microWineManager.inspectDXMTConfig(
                config: draftWineCfg,
                gameRootURL: model.draft.rootURL,
                useDXMT: willUseDXMT
            )
            let canPickDXMTSwapchain = dxmtReady && metalFXReady && willUseDXMT

            VStack(alignment: .leading, spacing: 4) {
                Picker(t("DXMT MetalFX 交换链超分 (D3D11 · 需重启)", "DXMT MetalFX Swapchain (D3D11 · Relaunch)"), selection: wineConfigBinding.dxmtMetalFXSwapchain) {
                    ForEach(DXMTMetalFXSwapchainMode.allCases) { mode in
                        Text(mode.localizedTitle(appState.lang)).tag(mode)
                    }
                }
                .disabled(!canPickDXMTSwapchain)

                if !dxmtReady {
                    Text(t("尚未安装 DXMT，可前往「运行时管理」一键安装。", "DXMT is not installed. Install it from Runtime Manager."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if !metalFXReady {
                    Text(t("当前 GPU 不支持 MetalFX 空间缩放。", "This GPU does not support MetalFX spatial scaling."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if !willUseDXMT {
                    Text(t("当前图形后端为 WineD3D（或自动避开 2D 引擎），需切换至 DXMT 后才生效。", "Graphics backend is WineD3D (or auto-skipped for 2D engines); switch to DXMT to enable."))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if dxmtInspection.isSwapchainUpscalingActive, let factor = dxmtInspection.effectiveFactor {
                    let factorStr = factor.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", factor) : String(format: "%.1f", factor)
                    let sourceText: String = {
                        switch dxmtInspection.source {
                        case .dxmtConfigOverride: return t("DXMT_CONFIG 覆盖", "DXMT_CONFIG override")
                        case .gameConfFile: return t("游戏目录 dxmt.conf", "game dxmt.conf")
                        default: return t("本游戏设置", "game setting")
                        }
                    }()
                    Label(
                        t("已检测到 DXMT MetalFX 交换链超分（\(factorStr)×，来源：\(sourceText)）；启动时将自动暂停外层窗口增强以避免双重缩放。",
                          "DXMT MetalFX swapchain active (\(factorStr)× from \(sourceText)); outer window enhancement pauses automatically to avoid double scaling."),
                        systemImage: "sparkles.rectangle.stack"
                    )
                    .font(.caption2)
                    .foregroundStyle(.blue)
                }
            }

            Button(t("打开容器 C: 盘目录", "Open Prefix C: Drive")) {
                appState.openWinePrefixDriveC(for: model.draft)
            }
            .buttonStyle(.bordered)

            if model.draft.engine == .rpgMakerRGSS && model.draft.preferredBackend == .microWine {
                Label(
                    t(
                        "RGSS3 音频提示：在 Rosetta 2 下，部分 RPG Maker VX Ace 游戏在解码 OGG 背景音乐时可能出现约 187 ms 的周期性微卡顿（由 RGSS300.dll 内部解码锁触发）。若本作不依赖仅限 Windows 的 DLL，可将「运行组件」切换为原生 mkxp-z（Metal + arm64），既可消除卡顿又能完整保留 LOOPSTART/LOOPLENGTH 无缝循环。",
                        "RGSS3 Audio Note: Under Rosetta 2, decoding OGG BGM inside RGSS300.dll may cause periodic ~187 ms stalls due to an internal lock. If this game doesn't require Windows-only DLLs, switch Runtime Backend to native mkxp-z (Metal + arm64) to eliminate stalls while preserving LOOPSTART/LOOPLENGTH loop points."
                    ),
                    systemImage: "waveform.path.ecg"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    @ViewBuilder
    private var engineSpecificOverridesSection: some View {
        let g = appState.settings.runtimeDefaults
        switch model.draft.preferredBackend {
        case .easyRPG:
            Section(t("EasyRPG 引擎高级参数 (按游戏独立)", "EasyRPG Advanced Options (Per-Game)")) {
                triStatePicker(
                    title: t("失焦时暂停 (--pause-focus-lost)", "Pause on focus lost"),
                    defaultValue: g.easyRPGPauseOnFocusLost,
                    get: { model.draft.engineOverrides?.easyRPG?.pauseOnFocusLost },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.easyRPG ?? EasyRPGOverrides()
                        sub.pauseOnFocusLost = val
                        all.easyRPG = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("垂直同步 (VSync)", "VSync"),
                    defaultValue: g.easyRPGVSync,
                    get: { model.draft.engineOverrides?.easyRPG?.vsync },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.easyRPG ?? EasyRPGOverrides()
                        sub.vsync = val
                        all.easyRPG = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("静音排障 (--no-audio)", "Disable Audio (--no-audio)"),
                    defaultValue: g.easyRPGDisableAudio,
                    get: { model.draft.engineOverrides?.easyRPG?.disableAudio },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.easyRPG ?? EasyRPGOverrides()
                        sub.disableAudio = val
                        all.easyRPG = sub
                        model.draft.engineOverrides = all
                    }
                )
                Toggle(t("排障：禁用 RTP 查找 (--disable-rtp)", "Troubleshooting: Disable RTP (--disable-rtp)"), isOn: Binding(
                    get: { model.draft.engineOverrides?.easyRPG?.disableRTP ?? false },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.easyRPG ?? EasyRPGOverrides()
                        sub.disableRTP = v ? true : nil
                        all.easyRPG = sub
                        model.draft.engineOverrides = all
                    }
                ))
                HStack {
                    Text(t("帧率上限 (--fps-limit，15–240，留空不限)", "FPS Limit (15–240, empty = off)"))
                    Spacer()
                    TextField("60", text: $model.easyRPGFPSLimitText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                        .onChange(of: model.easyRPGFPSLimitText) { _, txt in
                            var all = ensureOverrides()
                            var sub = all.easyRPG ?? EasyRPGOverrides()
                            let trimmed = txt.trimmingCharacters(in: .whitespacesAndNewlines)
                            sub.fpsLimit = trimmed.isEmpty ? nil : Int(trimmed).map { min(240, max(15, $0)) }
                            all.easyRPG = sub
                            model.draft.engineOverrides = all
                        }
                }
            }

        case .mkxpZ:
            Section(t("mkxp-z 引擎高级参数 (按游戏独立 · APFS 隔离)", "mkxp-z Advanced Options (Isolated)")) {
                triStatePicker(
                    title: t("平滑缩放采样 (smoothScaling)", "Smooth Scaling"),
                    defaultValue: g.mkxpZSmoothScaling,
                    get: { model.draft.engineOverrides?.mkxpZ?.smoothScaling },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.mkxpZ ?? MkxpZOverrides()
                        sub.smoothScaling = val
                        all.mkxpZ = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("垂直同步 (vsync)", "VSync"),
                    defaultValue: g.mkxpZVSync,
                    get: { model.draft.engineOverrides?.mkxpZ?.vsync },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.mkxpZ ?? MkxpZOverrides()
                        sub.vsync = val
                        all.mkxpZ = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("锁定宽高比 (fixedAspectRatio)", "Fixed Aspect Ratio"),
                    defaultValue: g.mkxpZFixedAspectRatio,
                    get: { model.draft.engineOverrides?.mkxpZ?.fixedAspectRatio },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.mkxpZ ?? MkxpZOverrides()
                        sub.fixedAspectRatio = val
                        all.mkxpZ = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("允许跳帧 (frameSkip)", "Frame Skip (frameSkip)"),
                    defaultValue: g.mkxpZFrameSkip,
                    get: { model.draft.engineOverrides?.mkxpZ?.frameSkip },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.mkxpZ ?? MkxpZOverrides()
                        sub.frameSkip = val
                        all.mkxpZ = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("实心字体渲染 (solidFonts)", "Solid Fonts (solidFonts)"),
                    defaultValue: g.mkxpZSolidFonts,
                    get: { model.draft.engineOverrides?.mkxpZ?.solidFonts },
                    set: { val in
                        var all = ensureOverrides()
                        var sub = all.mkxpZ ?? MkxpZOverrides()
                        sub.solidFonts = val
                        all.mkxpZ = sub
                        model.draft.engineOverrides = all
                    }
                )
            }

        case .onscripterYuri:
            Section(t("ONScripter-Yuri 高级参数 (按游戏独立)", "ONScripter-Yuri Options (Per-Game)")) {
                triStatePicker(
                    title: t("字体描边 (--render-font-outline)", "Font Outline (--render-font-outline)"),
                    defaultValue: g.onscripterRenderFontOutline,
                    get: { model.draft.engineOverrides?.onscripter?.renderFontOutline },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.onscripter ?? ONScripterOverrides()
                        sub.renderFontOutline = v
                        all.onscripter = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("鼠标滚轮推进剧情 (--enable-wheeldown-advance)", "Wheel-down Advance"),
                    defaultValue: g.onscripterWheelDownAdvance,
                    get: { model.draft.engineOverrides?.onscripter?.wheelDownAdvance },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.onscripter ?? ONScripterOverrides()
                        sub.wheelDownAdvance = v
                        all.onscripter = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("排障：跳过视频播放 (--no-video)", "Troubleshooting: Skip Video (--no-video)"),
                    defaultValue: g.onscripterDisableVideo,
                    get: { model.draft.engineOverrides?.onscripter?.disableVideo },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.onscripter ?? ONScripterOverrides()
                        sub.disableVideo = v
                        all.onscripter = sub
                        model.draft.engineOverrides = all
                    }
                )
            }

        case .ruffle:
            Section(t("Ruffle Flash 高级参数 (按游戏独立)", "Ruffle Flash Options (Per-Game)")) {
                Picker(t("舞台画质 (--quality)", "Stage Quality"), selection: Binding<String>(
                    get: { model.draft.engineOverrides?.ruffle?.quality?.rawValue ?? "inherit" },
                    set: { raw in
                        var all = ensureOverrides()
                        var sub = all.ruffle ?? RuffleOverrides()
                        sub.quality = RuffleQuality(rawValue: raw)
                        all.ruffle = sub
                        model.draft.engineOverrides = all
                    }
                )) {
                    Text(t("继承全局 (\(g.ruffleQuality?.localizedTitle(appState.lang) ?? "Auto"))", "Inherit (\(g.ruffleQuality?.localizedTitle(appState.lang) ?? "Auto"))")).tag("inherit")
                    ForEach(RuffleQuality.allCases) { q in
                        Text(q.localizedTitle(appState.lang)).tag(q.rawValue)
                    }
                }
                Picker(t("缩放方式 (--scale)", "Scale Mode"), selection: Binding<String>(
                    get: { model.draft.engineOverrides?.ruffle?.scaleMode?.rawValue ?? "inherit" },
                    set: { raw in
                        var all = ensureOverrides()
                        var sub = all.ruffle ?? RuffleOverrides()
                        sub.scaleMode = RuffleScaleMode(rawValue: raw)
                        all.ruffle = sub
                        model.draft.engineOverrides = all
                    }
                )) {
                    Text(t("继承全局 (\(g.ruffleScaleMode?.localizedTitle(appState.lang) ?? "Auto"))", "Inherit (\(g.ruffleScaleMode?.localizedTitle(appState.lang) ?? "Auto"))")).tag("inherit")
                    ForEach(RuffleScaleMode.allCases) { s in
                        Text(s.localizedTitle(appState.lang)).tag(s.rawValue)
                    }
                }
                Picker(t("GPU 功耗偏好 (--power)", "GPU Power Preference"), selection: Binding<String>(
                    get: { model.draft.engineOverrides?.ruffle?.powerPreference?.rawValue ?? "inherit" },
                    set: { raw in
                        var all = ensureOverrides()
                        var sub = all.ruffle ?? RuffleOverrides()
                        sub.powerPreference = RufflePowerPreference(rawValue: raw)
                        all.ruffle = sub
                        model.draft.engineOverrides = all
                    }
                )) {
                    Text(t("继承全局 (\(g.rufflePowerPreference?.localizedTitle(appState.lang) ?? "Auto"))", "Inherit (\(g.rufflePowerPreference?.localizedTitle(appState.lang) ?? "Auto"))")).tag("inherit")
                    ForEach(RufflePowerPreference.allCases) { p in
                        Text(p.localizedTitle(appState.lang)).tag(p.rawValue)
                    }
                }
            }

        case .renpySDK:
            Section(t("Ren'Py 兼容设置 (按游戏独立)", "Ren'Py Compatibility (Per-Game)")) {
                Picker(t("渲染器后端 (RENPY_RENDERER)", "Renderer (RENPY_RENDERER)"), selection: Binding<String>(
                    get: { model.draft.engineOverrides?.renpy?.renderer?.rawValue ?? "inherit" },
                    set: { raw in
                        var all = ensureOverrides()
                        var sub = all.renpy ?? RenpyOverrides()
                        sub.renderer = RenpyRenderer(rawValue: raw)
                        all.renpy = sub
                        model.draft.engineOverrides = all
                    }
                )) {
                    Text(t("继承全局 (\(g.renpyRenderer?.localizedTitle(appState.lang) ?? "Auto"))", "Inherit (\(g.renpyRenderer?.localizedTitle(appState.lang) ?? "Auto"))")).tag("inherit")
                    ForEach(RenpyRenderer.allCases) { r in
                        Text(r.localizedTitle(appState.lang)).tag(r.rawValue)
                    }
                }
                triStatePicker(
                    title: t("OpenGL 垂直同步 (RENPY_GL_VSYNC)", "OpenGL VSync (RENPY_GL_VSYNC)"),
                    defaultValue: g.renpyGLVSync,
                    get: { model.draft.engineOverrides?.renpy?.glVSync },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.renpy ?? RenpyOverrides()
                        sub.glVSync = v
                        all.renpy = sub
                        model.draft.engineOverrides = all
                    }
                )
            }

        case .nwjs:
            Section(t("NW.js 兼容排障 (按游戏独立)", "NW.js Compatibility (Per-Game)")) {
                triStatePicker(
                    title: t("独立 Profile (--user-data-dir)", "Isolate Profile (--user-data-dir)"),
                    defaultValue: g.nwjsIsolateUserDataDir,
                    get: { model.draft.engineOverrides?.nwjs?.isolateUserDataDir },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.nwjs ?? NWJSOverrides()
                        sub.isolateUserDataDir = v
                        all.nwjs = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("忽略 GPU 黑名单 (--ignore-gpu-blocklist)", "Ignore GPU Blocklist"),
                    defaultValue: g.nwjsIgnoreGPUBlocklist,
                    get: { model.draft.engineOverrides?.nwjs?.ignoreGPUBlocklist },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.nwjs ?? NWJSOverrides()
                        sub.ignoreGPUBlocklist = v
                        all.nwjs = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("禁用硬件 GPU (--disable-gpu)", "Disable Hardware GPU (--disable-gpu)"),
                    defaultValue: g.nwjsDisableGPU,
                    get: { model.draft.engineOverrides?.nwjs?.disableGPU },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.nwjs ?? NWJSOverrides()
                        sub.disableGPU = v
                        all.nwjs = sub
                        model.draft.engineOverrides = all
                    }
                )
            }

        case .wkWebView:
            Section(t("WebRuntime 高级兼容 (按游戏独立)", "WebRuntime Compatibility (Per-Game)")) {
                triStatePicker(
                    title: t("缺失图片透明守卫 (Asset Guard)", "Missing-Image Guard"),
                    defaultValue: g.webEnableMissingImageGuard,
                    get: { model.draft.engineOverrides?.webRuntime?.enableMissingImageGuard },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.webRuntime ?? WebRuntimeOverrides()
                        sub.enableMissingImageGuard = v
                        all.webRuntime = sub
                        model.draft.engineOverrides = all
                    }
                )
                triStatePicker(
                    title: t("音频格式双向回退 (.ogg ↔ .m4a)", "Audio Sibling Fallback"),
                    defaultValue: g.webEnableAudioSiblingFallback,
                    get: { model.draft.engineOverrides?.webRuntime?.enableAudioSiblingFallback },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.webRuntime ?? WebRuntimeOverrides()
                        sub.enableAudioSiblingFallback = v
                        all.webRuntime = sub
                        model.draft.engineOverrides = all
                    }
                )
                if appState.settings.showAdvancedDeveloperTools || !(model.draft.engineOverrides?.webRuntime?.customUserScript?.isEmpty ?? true) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t("自定义启动 JS 注入（异常隔离，仅影响本游戏）", "Custom Boot UserJS (Isolated per game)"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextEditor(text: Binding(
                            get: { model.draft.engineOverrides?.webRuntime?.customUserScript ?? "" },
                            set: { v in
                                var all = ensureOverrides()
                                var sub = all.webRuntime ?? WebRuntimeOverrides()
                                sub.customUserScript = v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : v
                                all.webRuntime = sub
                                model.draft.engineOverrides = all
                            }
                        ))
                        .font(.system(.caption, design: .monospaced))
                        .frame(height: 74)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.14)))
                    }
                }
            }

        case .kirikiriSDL2:
            Section(t("KirikiriSDL2 高级参数 (按游戏独立)", "KirikiriSDL2 Options (Per-Game)")) {
                Picker(t("SDL 渲染后端 (SDL_RENDER_DRIVER)", "SDL Renderer Driver"), selection: Binding<String>(
                    get: { model.draft.engineOverrides?.kirikiriSDL2?.renderer ?? "inherit" },
                    set: { raw in
                        var all = ensureOverrides()
                        var sub = all.kirikiriSDL2 ?? KirikiriSDL2Overrides()
                        sub.renderer = (raw == "inherit") ? nil : raw
                        all.kirikiriSDL2 = sub
                        model.draft.engineOverrides = all
                    }
                )) {
                    Text(t("继承全局 (\(g.kirikiriRenderer.isEmpty ? "Auto" : g.kirikiriRenderer))", "Inherit (\(g.kirikiriRenderer.isEmpty ? "Auto" : g.kirikiriRenderer))")).tag("inherit")
                    Text("metal").tag("metal")
                    Text("opengl").tag("opengl")
                    Text("software").tag("software")
                }
                triStatePicker(
                    title: t("Retina HiDPI 缩放", "Retina HiDPI Scaling"),
                    defaultValue: g.kirikiriHighDPI,
                    get: { model.draft.engineOverrides?.kirikiriSDL2?.highDPI },
                    set: { v in
                        var all = ensureOverrides()
                        var sub = all.kirikiriSDL2 ?? KirikiriSDL2Overrides()
                        sub.highDPI = v
                        all.kirikiriSDL2 = sub
                        model.draft.engineOverrides = all
                    }
                )
            }

        case .microWine:
            EmptyView()
        }
    }

    @ViewBuilder
    private var customEnvironmentSection: some View {
        let envDict = model.draft.customEnvironment ?? [:]
        if appState.settings.showAdvancedDeveloperTools || !envDict.isEmpty {
            Section(t("自定义环境变量 (按游戏独立)", "Custom Environment Variables (Per-Game)")) {
                if !envDict.isEmpty {
                    ForEach(envDict.keys.sorted(), id: \.self) { key in
                        HStack(spacing: 6) {
                            Text(key)
                                .font(.caption.monospaced().weight(.semibold))
                                .frame(minWidth: 110, alignment: .leading)
                            Text("=")
                                .foregroundStyle(.secondary)
                            TextField("", text: Binding(
                                get: { model.draft.customEnvironment?[key] ?? "" },
                                set: { newVal in
                                    var copy = model.draft.customEnvironment ?? [:]
                                    copy[key] = newVal
                                    model.draft.customEnvironment = copy
                                }
                            ))
                            .font(.caption.monospaced())
                            .textFieldStyle(.roundedBorder)
                            Button {
                                var copy = model.draft.customEnvironment ?? [:]
                                copy.removeValue(forKey: key)
                                model.draft.customEnvironment = copy.isEmpty ? nil : copy
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                HStack(spacing: 6) {
                    TextField("KEY", text: $model.newEnvKeyText)
                        .font(.caption.monospaced())
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 140)
                    TextField("VALUE", text: $model.newEnvValueText)
                        .font(.caption.monospaced())
                        .textFieldStyle(.roundedBorder)
                    Button(t("添加", "Add")) {
                        let k = model.newEnvKeyText.trimmingCharacters(in: .whitespacesAndNewlines)
                        let sanitized = GameLaunchConfigResolver.sanitizedCustomEnvironment([k: model.newEnvValueText])
                        guard !sanitized.isEmpty else { return }
                        var copy = model.draft.customEnvironment ?? [:]
                        for (sk, sv) in sanitized { copy[sk] = sv }
                        model.draft.customEnvironment = copy
                        model.newEnvKeyText = ""
                        model.newEnvValueText = ""
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(model.newEnvKeyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Text(t("为保护运行稳定性，自动忽略 DYLD_INSERT_LIBRARIES / HAKU_SESSION_* 等系统保留变量。", "System-reserved variables (DYLD_INSERT_LIBRARIES, HAKU_SESSION_*) are filtered automatically."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var resolvedLaunchPreviewSection: some View {
        let preview = appState.previewLaunchSummary(for: model.draft)
        Section {
            DisclosureGroup(t("最终生效启动参数预览 (Resolved Launch Preview)", "Resolved Launch Preview")) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        sourcePill(preview.scope.localizedBadge(appState.lang), tint: preview.scope == .containerPrefix ? .orange : .green)
                        Spacer()
                        Button(t("复制命令", "Copy")) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(preview.commandLineSummary, forType: .string)
                            appState.showToast(t("已复制启动参数预览", "Copied launch preview"))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    Text(preview.commandLineSummary)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                    if !preview.envOverrides.isEmpty {
                        let envLines = preview.envOverrides.keys.sorted().map { "\($0)=\(preview.envOverrides[$0] ?? "")" }.joined(separator: "\n")
                        Text(envLines)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    Text(preview.isolationNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }
        }
    }

    @ViewBuilder
    private func triStatePicker(
        title: String,
        defaultValue: Bool,
        get: @escaping () -> Bool?,
        set: @escaping (Bool?) -> Void
    ) -> some View {
        Picker(title, selection: Binding<TriStateOverride>(
            get: { TriStateOverride(get()) },
            set: { set($0.boolValue) }
        )) {
            ForEach(TriStateOverride.allCases) { item in
                Text(item.label(appState.lang, inheritedDefault: defaultValue)).tag(item)
            }
        }
    }

    @ViewBuilder
    private func radioRow(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(selected ? t("已选中", "Selected") : "")
    }

    private func sourcePill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(tint.opacity(0.16), in: Capsule())
            .foregroundStyle(tint)
    }

    private func pickDictionary() {
        let panel = NSOpenPanel()
        panel.title = t("选择 ManualTransFile.json 翻译词典", "Select ManualTransFile.json")
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        FilePanelPresenter.presentOpen(panel) { response, urls in
            guard response == .OK, let url = urls.first else { return }
            model.draft.mtoolDictionaryPath = url.path
        }
    }
}
