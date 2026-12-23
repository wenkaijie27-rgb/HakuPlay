import AppKit
import HakuCore
import SwiftUI

private enum P12TransferMode: Identifiable {
    case export
    case importCert
    var id: Self { self }
}

@MainActor
private final class SettingsStudioNoticeModel: ObservableObject {
    @Published var saveNotice: String?
    @Published var includeAPIKeyInBackup: Bool = false
    @Published var studioStageWidth: CGFloat = 560
    @Published var showingResetChoiceSheet: Bool = false
    @Published var isSearchPresented: Bool = false
    @Published var p12SheetMode: P12TransferMode?
    @Published var p12Passphrase: String = ""

    func flashNotice(_ text: String) {
        saveNotice = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.2))
            if self?.saveNotice == text {
                self?.saveNotice = nil
            }
        }
    }
}

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var noticeModel = SettingsStudioNoticeModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private var isSearching: Bool {
        !appState.settingsSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        let selectionBinding = Binding<SettingsTab?>(
            get: { isSearching ? nil : appState.selectedSettingsTab },
            set: { next in
                guard let next else { return }
                appState.settingsSearchQuery = ""
                appState.selectedSettingsTab = next
                if next == .menuBarPopover {
                    appState.syncPopoverStudioFromSettings(force: true)
                }
            }
        )

        NavigationSplitView {
            List(selection: selectionBinding) {
                Section(t("基础", "General")) {
                    ForEach(SettingsTab.foundationTabs) { tab in
                        settingsSidebarRow(tab)
                            .tag(tab)
                    }
                }

                Section(t("体验", "Experience")) {
                    ForEach(SettingsTab.experienceTabs) { tab in
                        settingsSidebarRow(tab)
                            .tag(tab)
                    }
                }

                Section(t("高级", "Advanced")) {
                    ForEach(SettingsTab.advancedTabs) { tab in
                        settingsSidebarRow(tab)
                            .tag(tab)
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .navigationSplitViewColumnWidth(min: 200, ideal: 224, max: 256)
        } detail: {
            Group {
                if isSearching {
                    ScrollView {
                        SettingsSearchResultsView(
                            query: appState.settingsSearchQuery,
                            onRequestResetAll: { noticeModel.showingResetChoiceSheet = true },
                            onRequestP12Export: {
                                noticeModel.p12Passphrase = ""
                                noticeModel.p12SheetMode = .export
                            },
                            onRequestP12Import: {
                                noticeModel.p12Passphrase = ""
                                noticeModel.p12SheetMode = .importCert
                            }
                        )
                        .frame(maxWidth: 820, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                    }
                    .scrollEdgeEffectStyle(.soft, for: .all)
                } else {
                    detailPane(for: appState.selectedSettingsTab)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .navigationTitle(isSearching ? t("搜索结果", "Search Results") : appState.selectedSettingsTab.localizedTitle(lang))
            .toolbar {
                if let notice = appState.settingsInlineNotice ?? noticeModel.saveNotice {
                    ToolbarItem(placement: .status) {
                        Label(notice, systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                    }
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        appState.undoConfigurationChange()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .disabled(!appState.configUndoManager.canUndo)
                    .help(appState.configUndoManager.nextUndoTitle(lang).map { t("撤回：\($0) (⌘Z)", "Undo: \($0) (⌘Z)") } ?? t("暂无可撤回操作 (⌘Z)", "Nothing to undo (⌘Z)"))

                    Button {
                        appState.redoConfigurationChange()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .disabled(!appState.configUndoManager.canRedo)
                    .help(appState.configUndoManager.nextRedoTitle(lang).map { t("重做：\($0) (⇧⌘Z)", "Redo: \($0) (⇧⌘Z)") } ?? t("暂无可重做操作 (⇧⌘Z)", "Nothing to redo (⇧⌘Z)"))

                    Button {
                        noticeModel.showingResetChoiceSheet = true
                    } label: {
                        Label(t("恢复默认...", "Reset..."), systemImage: "arrow.counterclockwise")
                            .labelStyle(.titleAndIcon)
                    }
                    .help(t("恢复当前页或全部默认设置（可 ⌘Z 撤回）", "Reset current pane or all settings (undoable with ⌘Z)"))
                }
            }
        }
        .searchable(
            text: Binding(
                get: { appState.settingsSearchQuery },
                set: { appState.settingsSearchQuery = $0 }
            ),
            isPresented: $noticeModel.isSearchPresented,
            placement: .sidebar,
            prompt: t("搜索设置...", "Search settings...")
        )
        .onChange(of: appState.focusSettingsSearchTrigger) { _, _ in
            noticeModel.isSearchPresented = true
        }
        .onChange(of: appState.settings.showAdvancedDeveloperTools) { _, _ in
            appState.syncLocalMCPServerState()
        }
        .onAppear {
            appState.syncPopoverStudioFromSettings()
            appState.refreshCheckpoints()
        }
        .sheet(isPresented: $noticeModel.showingResetChoiceSheet) {
            SettingsResetChoiceSheet(
                tab: appState.selectedSettingsTab,
                lang: lang,
                onResetCurrentTab: {
                    noticeModel.showingResetChoiceSheet = false
                    appState.resetSettingsTabToDefaults(appState.selectedSettingsTab)
                },
                onResetAll: {
                    noticeModel.showingResetChoiceSheet = false
                    appState.resetAllSettingsToDefaults()
                },
                onCancel: {
                    noticeModel.showingResetChoiceSheet = false
                }
            )
            .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
        }
        .sheet(item: $noticeModel.p12SheetMode) { mode in
            p12TransferSheet(mode: mode)
        }
    }

    // MARK: - Sidebar Row

    private func settingsSidebarRow(_ tab: SettingsTab) -> some View {
        let isSelected = !isSearching && appState.selectedSettingsTab == tab
        let hasUpdateBadge = (tab == .updatesAndPermissions) && appState.appUpdateManager.state.hasActionableUpdate
        return HStack(spacing: 8) {
            Label {
                Text(tab.localizedTitle(lang))
                    .lineLimit(1)
            } icon: {
                Image(systemName: tab.systemImage)
            }
            Spacer(minLength: 4)
            if hasUpdateBadge {
                Text("↑")
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.orange.opacity(0.22), in: Capsule())
                    .foregroundStyle(.orange)
            }
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
    }

    // MARK: - Detail Pane Router

    @ViewBuilder
    private func detailPane(for tab: SettingsTab) -> some View {
        switch tab {
        case .general:
            groupedFormPane {
                generalPaneContent
                paneResetSection(for: .general)
            }
        case .updatesAndPermissions:
            groupedFormPane {
                updatesAndPermissionsPaneContent
                paneResetSection(for: .updatesAndPermissions)
            }
        case .menuBarPopover:
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 14) {
                        menuBarPopoverPaneContent
                        Divider().opacity(0.3)
                        paneResetFooterBar(for: .menuBarPopover)
                    }
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
                    .padding(20)
                }
                .scrollIndicators(.visible)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .onAppear { handlePendingScroll(with: proxy) }
                .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                    handlePendingScroll(with: proxy)
                }
            }
        case .gameplayDisplay:
            groupedFormPane {
                gameplayDisplayPaneContent
                paneResetSection(for: .gameplayDisplay)
            }
        case .translationOCR:
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        TranslationSettingsView(embeddedInSettings: true)
                            .id("section-translation")
                        Divider().opacity(0.3)
                        paneResetFooterBar(for: .translationOCR)
                    }
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
                .scrollEdgeEffectStyle(.soft, for: .all)
                .onAppear { handlePendingScroll(with: proxy) }
                .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                    handlePendingScroll(with: proxy)
                }
            }
        case .backupReset:
            groupedFormPane {
                backupResetPaneContent
                paneResetSection(for: .backupReset)
            }
        case .advancedRuntimes:
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        AdvancedRuntimeSettingsView()
                        Divider().opacity(0.3)
                        paneResetFooterBar(for: .advancedRuntimes)
                    }
                    .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
                .scrollEdgeEffectStyle(.soft, for: .all)
                .onAppear { handlePendingScroll(with: proxy) }
                .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                    handlePendingScroll(with: proxy)
                }
            }
        case .diagnosticsAI:
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text(t("大模型排障与 MCP 接口", "AI Diagnostics & MCP"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                appState.openAIStudio(.diagnosticsLLM)
                            } label: {
                                Label(t("在主窗口打开 AI 与翻译工作台", "Open in AI & Translation Studio"), systemImage: "arrow.up.right.square")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        DiagnosticsAIView()
                        Divider().opacity(0.3)
                        paneResetFooterBar(for: .diagnosticsAI)
                    }
                    .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
                .scrollEdgeEffectStyle(.soft, for: .all)
                .onAppear { handlePendingScroll(with: proxy) }
                .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                    handlePendingScroll(with: proxy)
                }
            }
        }
    }

    private func groupedFormPane<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let bodyContent = content()
        return ScrollViewReader { proxy in
            Form {
                bodyContent
            }
            .formStyle(.grouped)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .onAppear { handlePendingScroll(with: proxy) }
            .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                handlePendingScroll(with: proxy)
            }
        }
    }

    private func handlePendingScroll(with proxy: ScrollViewProxy) {
        guard let target = appState.pendingSettingsScrollTarget, !target.isEmpty else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.easeInOut(duration: 0.22)) {
                proxy.scrollTo(target, anchor: .top)
            }
            if appState.pendingSettingsScrollTarget == target {
                appState.pendingSettingsScrollTarget = nil
            }
        }
    }

    // MARK: - Pane Reset Footer

    private func paneResetSection(for tab: SettingsTab) -> some View {
        Section {
            paneResetFooterBar(for: tab)
        }
    }

    private func paneResetFooterBar(for tab: SettingsTab) -> some View {
        HStack(spacing: 10) {
            Text(t("更改会自动保存，并支持 ⌘Z 撤回。", "Changes save automatically and can be undone with ⌘Z."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                noticeModel.showingResetChoiceSheet = true
            } label: {
                Label(t("恢复默认设置...", "Reset to Defaults..."), systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    // MARK: - 1. General

    @ViewBuilder
    private var generalPaneContent: some View {
        Section(t("语言与外观", "Language & Appearance")) {
            LabeledContent {
                Picker("", selection: Binding(
                    get: { appState.settings.appLanguage },
                    set: { val in
                        appState.recordSettingsChange(scope: .general, titleZh: "切换界面语言", titleEn: "Change Language") {
                            appState.setAppLanguage(val)
                        }
                    }
                )) {
                    ForEach(AppLanguage.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
            } label: {
                SettingRowLabel(
                    t("界面语言", "Interface Language"),
                    hint: t("实时同步至主窗口、设置、菜单栏弹窗与内置 WebRuntime 工具栏，无需重启。", "Applies instantly to Main Window, Settings, Menu Bar popover, and WebRuntime HUD without restarting.")
                )
            }
            .id("section-language")

            VStack(alignment: .leading, spacing: 8) {
                SettingRowLabel(
                    t("外观模式", "Appearance Mode"),
                    hint: t("跟随系统或强制浅色/深色。浅色与深色模式均适配 macOS 27.3 液态玻璃对比度。", "Follow macOS or force Light/Dark with tuned Liquid Glass contrast.")
                )
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        let isSelected = appState.settings.appAppearanceMode == mode
                        Button {
                            appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换外观模式", titleEn: "Change Appearance Mode") {
                                appState.settings.appAppearanceMode = mode
                                appState.applyAppearanceAndHoverStyle()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                                Image(systemName: mode.systemImage)
                                    .font(.caption2)
                                Text(mode.localizedTitle(lang))
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.09), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                    }
                }
            }
            .id("section-appearance")

            VStack(alignment: .leading, spacing: 8) {
                SettingRowLabel(
                    t("按钮悬停动效", "Button Hover Style"),
                    hint: t("仅应用于独立动作按钮磁贴；多控件游戏卡片与列表保持静止稳定。", "Applies only to single-action button tiles; game cards and lists remain steady.")
                )
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(ButtonHoverStyle.allCases) { style in
                        let isSelected = appState.settings.buttonHoverStyle == style
                        Button {
                            appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换按钮悬停动效", titleEn: "Change Hover Style") {
                                appState.settings.buttonHoverStyle = style
                                appState.applyAppearanceAndHoverStyle()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                                Text(style.localizedTitle(lang))
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.09), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                    }
                }
            }
        }

        Section(t("窗口与常驻", "Window & Resident")) {
            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.keepResidentInMenuBar },
                    set: { val in
                        appState.recordSettingsChange(scope: .general, titleZh: "切换菜单栏常驻", titleEn: "Toggle Menu Bar Resident") {
                            appState.settings.keepResidentInMenuBar = val
                        }
                    }
                ))
            } label: {
                SettingRowLabel(
                    t("关闭主窗口后保持菜单栏常驻", "Keep Resident in Menu Bar"),
                    hint: t("关闭主窗口后继续托管运行中的游戏会话、菜单栏快捷控制与 ⇧⌘T 全局热键。", "Closing the main window keeps active games, menu bar controls, and the ⇧⌘T global hotkey running.")
                )
            }
            .id("section-resident")

            LabeledContent {
                Button(t("打开向导...", "Open Guide...")) {
                    appState.showingOnboarding = true
                    appState.showMainWindow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } label: {
                SettingRowLabel(
                    t("欢迎引导向导", "Welcome Guide"),
                    hint: t("随时重看引擎分级、MTool 词典、OCR 与快捷键说明。", "Revisit the 4-step guide covering engines, MTool, OCR, and shortcuts.")
                )
            }
        }

        Section(t("高级与诊断", "Advanced & Diagnostics")) {
            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.showAdvancedDeveloperTools },
                    set: { val in
                        appState.recordSettingsChange(scope: .general, titleZh: "切换底层技术参数显示", titleEn: "Toggle Extra Technical Details") {
                            appState.settings.showAdvancedDeveloperTools = val
                        }
                    }
                ))
            } label: {
                SettingRowLabel(
                    t("显示额外底层技术参数", "Show Extra Technical Details"),
                    hint: t("「引擎高级默认」与「开发者与 MCP」已常驻侧栏；此开关仅控制界面内额外的底层调试字段显示。", "Engine Defaults and Developer & MCP are always visible in the sidebar. This toggle only reveals extra low-level debug fields.")
                )
            }
            .id("section-advanced-toggle")
        }
    }

    // MARK: - 2. Updates & Permissions

    @ViewBuilder
    private var updatesAndPermissionsPaneContent: some View {
        Section(t("应用更新与签名", "Updates & Signing")) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge)")
                            .font(.callout.weight(.semibold))
                        signatureStatusPill
                    }
                    Text(appState.hardwareProfile.editionLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    Button(t("导出加密签名证书 (.p12)...", "Export Encrypted Certificate (.p12)...")) {
                        noticeModel.p12Passphrase = ""
                        noticeModel.p12SheetMode = .export
                    }
                    Button(t("导入签名证书 (.p12)...", "Import Certificate (.p12)...")) {
                        noticeModel.p12Passphrase = ""
                        noticeModel.p12SheetMode = .importCert
                    }
                } label: {
                    Label(t("证书迁移", "Cert (.p12)"), systemImage: "key.horizontal")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                switch appState.localSigningManager.status {
                case .adHoc, .persistentForeign:
                    Button {
                        appState.applyPersistentLocalSigning()
                    } label: {
                        if appState.localSigningManager.isSigning {
                            ProgressView().controlSize(.mini)
                        } else {
                            Text(t("启用持久签名", "Enable Local Signing"))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(appState.localSigningManager.isSigning)
                case .persistentLocal:
                    Button(t("校验签名", "Re-verify")) {
                        appState.localSigningManager.refreshSignatureStatus()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                default:
                    EmptyView()
                }
            }
            .id("section-updates")

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.autoCheckAppUpdates },
                    set: { val in
                        appState.recordSettingsChange(scope: .general, titleZh: "切换自动检查更新", titleEn: "Toggle Auto-Check Updates") {
                            appState.settings.autoCheckAppUpdates = val
                        }
                    }
                ))
            } label: {
                SettingRowLabel(
                    t("启动时自动检查新版本", "Check for Updates Automatically"),
                    hint: t("每 12 小时通过 ETag 缓存静默检查 GitHub Releases 最新版本。", "Checks GitHub Releases silently every 12 hours using ETag caching.")
                )
            }

            LabeledContent {
                HakuToggleSwitch(
                    isOn: Binding(
                        get: { appState.settings.autoDownloadAppUpdates },
                        set: { val in
                            appState.recordSettingsChange(scope: .general, titleZh: "切换自动下载更新", titleEn: "Toggle Auto-Download Updates") {
                                appState.settings.autoDownloadAppUpdates = val
                            }
                        }
                    ),
                    isDisabled: !appState.settings.autoCheckAppUpdates
                )
            } label: {
                SettingRowLabel(
                    t("自动下载并持久重签", "Auto-Download & Re-sign"),
                    hint: t("后台下载新版并移除隔离属性、沿用本机签名，就绪后点击重启即可升级。", "Stages updates in the background, strips quarantine, and preserves your local signature.")
                )
            }
            .opacity(appState.settings.autoCheckAppUpdates ? 1.0 : 0.48)

            appUpdateStatusBar
        }

        Section {
            HStack {
                Text(t("核心游玩、等比缩放、画面增强、倍速与静音均无需系统权限。", "Core gameplay, aspect resize, enhancement, speedhack & mute need zero permissions."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    appState.permissionsManager.refresh()
                } label: {
                    Label(t("刷新", "Refresh"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .id("section-permissions")

            if !appState.localSigningManager.status.isPersistent,
               appState.localSigningManager.status != .developmentRun {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                    Text(t("建议先启用本机持久签名，避免每次更新后重新授权。", "Enable persistent signing first so updates keep permissions."))
                        .font(.caption)
                    Spacer()
                    Button(t("立即签名", "Sign Now")) {
                        appState.applyPersistentLocalSigning()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(appState.localSigningManager.isSigning)
                }
            }

            permissionRow(
                title: t("屏幕录制", "Screen Recording"),
                hint: t("仅在使用可选的 Local OCR 悬浮取景框 (⇧⌘T) 截取对话框文字时需要。", "Only needed when using the optional floating Local OCR overlay (⇧⌘T)."),
                badgeText: appState.permissionsManager.hasScreenRecording ? t("已授权 ✓", "Granted ✓") : t("按需开启", "Optional"),
                badgeColor: appState.permissionsManager.hasScreenRecording ? .green : .secondary,
                buttonTitle: t("申请 / 设置", "Grant / Open"),
                action: { appState.permissionsManager.requestScreenRecording() }
            )

            permissionRow(
                title: t("辅助功能", "Accessibility"),
                hint: t("仅用于在其他应用处于前台时通过全局热键 (⇧⌘T) 唤起 Local OCR。", "Only needed for background global hotkey (⇧⌘T) to toggle Local OCR."),
                badgeText: appState.permissionsManager.hasAccessibility ? t("已授权 ✓", "Granted ✓") : t("按需开启", "Optional"),
                badgeColor: appState.permissionsManager.hasAccessibility ? .green : .secondary,
                buttonTitle: t("打开设置", "Open Settings"),
                action: { appState.permissionsManager.openAccessibilitySettings() }
            )
        } header: {
            Text(t("系统权限", "System Permissions"))
        }
    }

    // MARK: - 3. Menu Bar & Popover Studio

    private var menuBarPopoverPaneContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(t("预设布局：", "Presets:"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ForEach(HakuPopoverLayoutPreset.allCases) { preset in
                        Button(preset.localizedTitle(lang)) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                appState.settings.popoverWidgets = preset.widgets
                                appState.syncPopoverStudioFromSettings(force: true)
                            }
                            appState.notifyPopoverLayoutChanged()
                            noticeModel.flashNotice(t("已套用「\(preset.localizedTitle(lang))」", "Applied \"\(preset.localizedTitle(lang))\""))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Spacer()

                    InfoHintButton(
                        title: t("菜单栏与弹窗定制说明", "Menu Bar & Popover Guide"),
                        message: t("拖拽右侧支持固定的组件到上方菜单栏预览即可常驻状态栏；在弹窗内拖拽卡片可换位，拖右下角弧柄可调整跨度；所有修改实时生效。", "Drag pinnable widgets onto the Menu Bar preview to pin them. Drag tiles inside the popover to reorder, or pull the corner arc to resize spans.")
                    )
                }

                HStack(spacing: 6) {
                    Text(t("快捷尺寸：", "Size:"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    dimensionButton(title: t("纤细 320×500", "Slender 320×500"), w: 320, h: 500)
                    dimensionButton(title: t("标准 384×520", "Standard 384×520"), w: 384, h: 520)
                    dimensionButton(title: t("宽屏 520×560", "Wide 520×560"), w: 520, h: 560)
                    Button(t("自动尺寸", "Auto")) {
                        appState.settings.popoverCustomWidth = 0
                        appState.settings.popoverCustomHeight = 0
                        appState.syncPopoverStudioFromSettings(force: true)
                        appState.notifyPopoverLayoutChanged()
                        noticeModel.flashNotice(t("已切回自动弹窗尺寸", "Reset to auto dimensions"))
                    }
                    .controlSize(.mini)

                    Spacer()
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .id("section-popover-studio")

            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    simulatedMenuBarStrip

                    WYSIWYGResizablePopoverStage(
                        studioState: appState.popoverStudio,
                        minWidth: 290,
                        maxWidth: 620,
                        minHeight: 320,
                        maxHeight: 600,
                        availableWidth: noticeModel.studioStageWidth,
                        lang: lang,
                        onCommitResize: { w, h in
                            appState.settings.popoverCustomWidth = w
                            appState.settings.popoverCustomHeight = h
                            appState.notifyPopoverLayoutChanged()
                            noticeModel.flashNotice(t("已更新弹窗尺寸 \(Int(w))×\(Int(h))", "Saved size \(Int(w))×\(Int(h))"))
                        }
                    ) {
                        StatusPopoverView(
                            appState: appState,
                            isEditMode: true,
                            studioState: appState.popoverStudio
                        )
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .top)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { newWidth in
                    if newWidth > 0 && abs(noticeModel.studioStageWidth - newWidth) > 0.5 {
                        noticeModel.studioStageWidth = newWidth
                    }
                }
                .background(
                    LinearGradient(
                        colors: [Color.primary.opacity(0.045), Color.accentColor.opacity(0.055)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(t("组件库", "Widget Library"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 6) {
                        ForEach(HakuPopoverWidgetID.allCases) { widget in
                            libraryWidgetRow(widget)
                        }
                    }
                }
                .frame(width: 268, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .coordinateSpace(name: PopoverStudioCoordinateSpace.name)
        .overlay {
            PopoverStudioFloatingDragCard(studioState: appState.popoverStudio, lang: lang)
        }
    }

    private func dimensionButton(title: String, w: Double, h: Double) -> some View {
        Button(title) {
            appState.settings.popoverCustomWidth = w
            appState.settings.popoverCustomHeight = h
            appState.syncPopoverStudioFromSettings(force: true)
            appState.notifyPopoverLayoutChanged()
            noticeModel.flashNotice(t("已切换尺寸 \(Int(w))×\(Int(h))", "Set size \(Int(w))×\(Int(h))"))
        }
        .controlSize(.mini)
    }

    private func libraryWidgetRow(_ widget: HakuPopoverWidgetID) -> some View {
        let isEnabled = appState.settings.popoverWidgets.contains(widget)
        let currentSpan = appState.settings.span(for: widget)
        return HStack(spacing: 9) {
            Image(systemName: widget.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isEnabled ? Color.accentColor : .secondary)
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(widget.localizedTitle(lang))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(currentSpan.badgeText)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.primary.opacity(0.09), in: Capsule())
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            if let pinID = widget.menuBarPinID {
                let isPinned = appState.settings.isPinnedToMenuBar(pinID)
                Button {
                    appState.settings.toggleMenuBarPin(pinID)
                    appState.notifyMenuBarPinsChanged()
                    noticeModel.flashNotice(
                        isPinned
                            ? t("已取消固定「\(pinID.localizedTitle(lang))」", "Unpinned \(pinID.localizedTitle(lang))")
                            : t("已固定「\(pinID.localizedTitle(lang))」到菜单栏", "Pinned \(pinID.localizedTitle(lang))")
                    )
                } label: {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isPinned ? Color.orange : Color.secondary)
                        .frame(width: 22, height: 22)
                        .background(isPinned ? Color.orange.opacity(0.14) : Color.primary.opacity(0.05), in: Circle())
                }
                .buttonStyle(.plain)
                .help(isPinned ? t("从菜单栏取消固定", "Unpin from Menu Bar") : t("固定到顶部菜单栏", "Pin to Menu Bar"))
            }

            Button {
                toggleWidget(widget)
            } label: {
                Image(systemName: isEnabled ? "checkmark.circle.fill" : "plus.circle")
                    .font(.system(size: 15))
                    .foregroundStyle(isEnabled ? Color.green : Color.accentColor)
            }
            .buttonStyle(.plain)
            .help(isEnabled ? t("从弹窗移除", "Remove from popover") : t("添加到弹窗", "Add to popover"))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isEnabled ? Color.accentColor.opacity(0.28) : Color.primary.opacity(0.07), lineWidth: 1)
        )
        .gesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                .onChanged { val in
                    let studio = appState.popoverStudio
                    guard studio.activeResizeWidget == nil else { return }
                    if studio.activeDragWidget == nil {
                        studio.beginDrag(
                            widget: widget,
                            origin: .library,
                            location: val.location,
                            currentWidgets: appState.settings.popoverWidgets,
                            currentPinnedItems: appState.settings.pinnedMenuBarItems
                        )
                    } else {
                        studio.updateDrag(location: val.location)
                    }
                }
                .onEnded { _ in
                    let studio = appState.popoverStudio
                    guard studio.activeDragWidget != nil else { return }
                    let result = studio.endDragReturningPinCommit()
                    if let pinnedItems = result.pinnedItems, let targetPin = result.pinnedTarget {
                        appState.settings.pinnedMenuBarItems = pinnedItems
                        appState.notifyMenuBarPinsChanged()
                        noticeModel.flashNotice(t("已固定「\(targetPin.localizedTitle(lang))」", "Pinned \(targetPin.localizedTitle(lang))"))
                    } else {
                        appState.settings.popoverWidgets = result.widgets
                        appState.syncPopoverStudioFromSettings(force: true)
                        appState.notifyPopoverLayoutChanged()
                    }
                }
        )
    }

    private var simulatedMenuBarStrip: some View {
        let studio = appState.popoverStudio
        let displayedPins = (studio.activeDragPinID != nil || studio.isPointerInMenuBarStrip)
            ? studio.livePinnedItems
            : appState.settings.pinnedMenuBarItems

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text(t("菜单栏预览", "Menu Bar"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if displayedPins.isEmpty {
                    Text(t("拖入组件或点击右侧图钉 📌", "Drag widgets here or click 📌"))
                        .font(.system(size: 10))
                        .foregroundStyle(studio.isPointerInMenuBarStrip ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
                        .lineLimit(1)
                } else {
                    HStack(spacing: 4) {
                        ForEach(displayedPins) { pin in
                            simulatedMenuBarPinChip(pin)
                        }
                    }
                }

                HStack(spacing: 4) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.accentColor)
                    Text("12:00")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .padding(.leading, 4)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        studio.isPointerInMenuBarStrip ? Color.accentColor : Color.primary.opacity(0.14),
                        style: studio.isPointerInMenuBarStrip ? StrokeStyle(lineWidth: 1.8, dash: [5, 3]) : StrokeStyle(lineWidth: 0.8)
                    )
            }
            .background {
                GeometryReader { geo in
                    let frame = geo.frame(in: .named(PopoverStudioCoordinateSpace.name))
                    let _ = studio.menuBarDropFrame = frame
                    Color.clear
                }
            }

            HStack(spacing: 8) {
                HakuToggleSwitch(
                    isOn: Binding(
                        get: { appState.settings.showTelemetryInMenuBarOnlyWhenGaming },
                        set: { newVal in
                            appState.settings.showTelemetryInMenuBarOnlyWhenGaming = newVal
                            appState.notifyMenuBarPinsChanged()
                        }
                    ),
                    isMini: true
                )
                Text(t("性能指标仅在游戏运行时显示", "Show telemetry only while gaming"))
                    .font(.caption2)

                Spacer(minLength: 4)

                if !appState.settings.pinnedMenuBarItems.isEmpty {
                    Button(t("清空固定", "Clear Pins")) {
                        appState.settings.pinnedMenuBarItems = []
                        appState.notifyMenuBarPinsChanged()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func simulatedMenuBarPinChip(_ pin: HakuMenuBarPinID) -> some View {
        let studio = appState.popoverStudio
        let isDraggingThis = studio.activeDragPinID == pin
        return HStack(spacing: 4) {
            Image(systemName: pin.systemImage)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(pin.isTelemetryMetric ? Color.green : Color.accentColor)
            Text(pin.sampleMenuBarText(lang))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .lineLimit(1)
            Button {
                appState.settings.unpinFromMenuBar(pin)
                appState.notifyMenuBarPinsChanged()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(t("从菜单栏移除", "Unpin"))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(
            isDraggingThis ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.08),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .strokeBorder(isDraggingThis ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: 0.7)
        )
        .opacity(isDraggingThis ? 0.55 : 1.0)
        .background {
            GeometryReader { geo in
                let _ = studio.setPinSlotFrame(geo.frame(in: .named(PopoverStudioCoordinateSpace.name)), for: pin)
                Color.clear
            }
        }
        .highPriorityGesture(
            DragGesture(minimumDistance: 3, coordinateSpace: .named(PopoverStudioCoordinateSpace.name))
                .onChanged { val in
                    if studio.activeDragPinID == nil {
                        studio.beginPinDrag(
                            pin: pin,
                            location: val.location,
                            currentPinnedItems: appState.settings.pinnedMenuBarItems
                        )
                    } else {
                        studio.updatePinDrag(location: val.location)
                    }
                }
                .onEnded { _ in
                    guard studio.activeDragPinID != nil else { return }
                    let committed = studio.endPinDrag()
                    appState.settings.pinnedMenuBarItems = committed
                    appState.notifyMenuBarPinsChanged()
                }
        )
    }

    private func toggleWidget(_ widget: HakuPopoverWidgetID) {
        var list = appState.settings.popoverWidgets
        if list.contains(widget) {
            if list.count > 1 {
                list.removeAll { $0 == widget }
            }
        } else {
            list.append(widget)
        }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            appState.settings.popoverWidgets = list
            appState.syncPopoverStudioFromSettings(force: true)
        }
        appState.notifyPopoverLayoutChanged()
    }

    // MARK: - 4. Gameplay & Display

    @ViewBuilder
    private var gameplayDisplayPaneContent: some View {
        let presets: [Double] = [0.5, 1.0, 1.2, 1.5, 2.0, 3.0]
        let cap = MetalFXCapability.current

        Section(t("默认倍速与音量", "Default Speed & Audio")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SettingRowLabel(
                        t("默认运行倍速", "Default Speed"),
                        hint: t("仅作为新启动游戏的初始默认值；运行中每款游戏各自独立调节。", "Sets the initial speed for newly launched games only. Active sessions stay independent.")
                    )
                    Spacer()
                    Text(String(format: "%.1fx", appState.settings.defaultGameSpeed))
                        .font(.system(.title3, design: .monospaced).weight(.bold))
                        .foregroundStyle(Color.accentColor)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(presets, id: \.self) { mult in
                        let selected = abs(appState.settings.defaultGameSpeed - mult) < 0.05
                        let label = mult == 1.0 ? "1.0x" : String(format: "%.1fx", mult)
                        Button {
                            appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认倍速", titleEn: "Change Default Speed") {
                                appState.applyLiveWebBoost(speed: mult)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 10))
                                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                                Text(label)
                                    .font(.caption.monospacedDigit().weight(selected ? .bold : .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.09), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityValue(selected ? t("已选中", "Selected") : "")
                    }
                }

                Slider(
                    value: Binding(
                        get: { appState.settings.defaultGameSpeed },
                        set: { val in
                            appState.recordSettingsChange(scope: .gameplayAndBoost, coalesceKey: "defaultSpeed", titleZh: "调整默认倍速", titleEn: "Adjust Default Speed") {
                                appState.applyLiveWebBoost(speed: val)
                            }
                        }
                    ),
                    in: 0.5...5.0,
                    step: 0.1
                )
            }
            .id("section-speed-audio")

            HStack(spacing: 10) {
                Text(t("默认音量", "Default Volume"))
                Slider(
                    value: Binding(
                        get: { appState.settings.defaultGameVolume },
                        set: { val in
                            appState.recordSettingsChange(scope: .gameplayAndBoost, coalesceKey: "defaultVolume", titleZh: "调整默认音量", titleEn: "Adjust Default Volume") {
                                appState.applyLiveWebBoost(volume: val)
                            }
                        }
                    ),
                    in: 0.0...1.0,
                    step: 0.05
                )
                Text(appState.settings.defaultStartMuted ? t("静音", "Muted") : "\(Int((appState.settings.defaultGameVolume * 100).rounded()))%")
                    .font(.caption.monospaced())
                    .foregroundStyle(appState.settings.defaultStartMuted ? .red : .secondary)
                    .frame(width: 44, alignment: .trailing)
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.defaultStartMuted },
                    set: { val in
                        appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认静音", titleEn: "Toggle Default Mute") {
                            appState.applyLiveWebBoost(muted: val)
                        }
                    }
                ))
            } label: {
                Text(t("新游戏启动即静音", "Start New Games Muted"))
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.autoSnapshotBeforeTrainer },
                    set: { val in
                        appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换修改器自动快照", titleEn: "Toggle Auto-Snapshot") {
                            appState.settings.autoSnapshotBeforeTrainer = val
                        }
                    }
                ))
            } label: {
                SettingRowLabel(
                    t("修改器写入前自动快照", "Auto-Snapshot Before Trainer"),
                    hint: t("每次会话首次使用修改器前自动备份隔离存档目录，随时可还原。", "Backs up isolated save files once per session before first Trainer write.")
                )
            }
            .id("section-snapshot-safety")
        }

        Section(t("画面增强", "Image Enhancement")) {
            HStack(spacing: 8) {
                Text(cap.deviceName == "Unavailable" ? t("未检测到 Metal 设备", "No Metal device") :
                     cap.supportsMetalFXSpatial
                     ? t("MetalFX 空间缩放就绪", "MetalFX Ready")
                     : t("运行时尝试 FSR 1.0", "FSR 1.0 Fallback"))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background((cap.supportsMetalFXSpatial ? Color.green : Color.blue).opacity(0.18), in: Capsule())
                    .foregroundStyle(cap.supportsMetalFXSpatial ? .green : .blue)
                if cap.deviceName != "Unavailable" {
                    Text(cap.deviceName)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                InfoHintButton(
                    title: t("画面增强说明", "Image Enhancement"),
                    message: t("新游戏默认保持原画。自动增强不限制窗口自由缩放，处理宽度上限仅用于控制 GPU 开销。", "New games default to Original. Auto Enhance does not restrict window resizing; the width cap only limits GPU cost.")
                )
            }
            .id("section-enhancement")

            let settings = appState.settings
            let legacy = settings.enhancementMode == nil && settings.defaultUpscaleFactor.isEnabled
            EnhancementChoices(lang: lang, selection: legacy ? nil : (settings.enhancementMode ?? .original)) { mode in
                appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认画面增强", titleEn: "Change Enhancement Mode") {
                    settings.enhancementMode = mode
                }
            }
            if settings.enhancementMode == .automatic {
                EnhancementLimitPicker(lang: lang, limit: Binding(
                    get: { settings.enhancementLimit },
                    set: { val in
                        appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "修改增强处理上限", titleEn: "Change Enhancement Limit") {
                            settings.enhancementLimit = val
                        }
                    }
                ))
            }
        }

        Section(t("游戏控制栏布局", "Game Control Layout")) {
            SessionLayoutEditor(appState: appState)
                .id("section-session-layout")
        }

        Section(t("运行组件默认兼容", "Runtime Component Defaults")) {
            LabeledContent {
                Picker("", selection: Binding(
                    get: { appState.settings.runtimeDefaults.wineGraphicsBackend },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Wine 图形后端", titleEn: "Change Default Wine Graphics") {
                            appState.settings.runtimeDefaults.wineGraphicsBackend = val
                        }
                    }
                )) {
                    ForEach(WineGraphicsBackend.allCases) { opt in
                        Text(opt.localizedDisplayName(lang)).tag(opt)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 140, maxWidth: 240)
            } label: {
                SettingRowLabel(
                    t("Wine 图形后端", "Wine Graphics Backend"),
                    hint: t("Auto 在安装 DXMT 时优先使用 D3D11→Metal；老 DirectDraw/GDI 游戏通常更适合 WineD3D。", "Auto prefers DXMT (D3D11→Metal) when installed; WineD3D fits older DirectDraw/GDI titles.")
                )
            }
            .id("section-runtime-defaults")

            LabeledContent(t("Wine 容器模式", "Wine Container Mode")) {
                Picker("", selection: Binding(
                    get: { appState.settings.runtimeDefaults.winePrefixMode },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Wine 容器模式", titleEn: "Change Default Wine Prefix") {
                            appState.settings.runtimeDefaults.winePrefixMode = val
                        }
                    }
                )) {
                    ForEach(WinePrefixMode.allCases) { opt in
                        Text(opt.localizedDisplayName(lang)).tag(opt)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 140, maxWidth: 240)
            }

            LabeledContent(t("Wine Windows 版本", "Wine Windows Version")) {
                Picker("", selection: Binding(
                    get: { appState.settings.runtimeDefaults.wineWindowsVersion },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Windows 版本", titleEn: "Change Default Windows Version") {
                            appState.settings.runtimeDefaults.wineWindowsVersion = val
                        }
                    }
                )) {
                    ForEach(WineWindowsVersion.allCases) { ver in
                        Text(ver.localizedDisplayName(lang)).tag(ver)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 140, maxWidth: 240)
            }

            LabeledContent(t("Wine 指针回中", "Wine Mouse Warp")) {
                Picker("", selection: Binding(
                    get: { appState.settings.runtimeDefaults.wineMouseWarpOverride },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认指针回中", titleEn: "Change Default Mouse Warp") {
                            appState.settings.runtimeDefaults.wineMouseWarpOverride = val
                        }
                    }
                )) {
                    ForEach([WineMouseWarpOverride.disable, .force], id: \.self) { warp in
                        Text(warp.localizedTitle(lang)).tag(warp)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 140, maxWidth: 240)
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.wineEnableESync },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 ESync", titleEn: "Toggle Default ESync") {
                            appState.settings.runtimeDefaults.wineEnableESync = val
                        }
                    }
                ))
            } label: {
                Text(t("Wine ESync 同步", "Wine ESync"))
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.wineEnableRetinaMode },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 Retina HiDPI", titleEn: "Toggle Default Retina") {
                            appState.settings.runtimeDefaults.wineEnableRetinaMode = val
                        }
                    }
                ))
            } label: {
                Text(t("Wine Retina HiDPI", "Wine Retina HiDPI"))
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG 失焦暂停", titleEn: "Toggle EasyRPG Pause") {
                            appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost = val
                        }
                    }
                ))
            } label: {
                Text(t("EasyRPG 失焦暂停", "EasyRPG Pause Unfocused"))
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.easyRPGVSync },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG VSync", titleEn: "Toggle EasyRPG VSync") {
                            appState.settings.runtimeDefaults.easyRPGVSync = val
                        }
                    }
                ))
            } label: {
                Text("EasyRPG VSync")
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.mkxpZSmoothScaling },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 平滑采样", titleEn: "Toggle mkxp-z Smooth") {
                            appState.settings.runtimeDefaults.mkxpZSmoothScaling = val
                        }
                    }
                ))
            } label: {
                Text(t("mkxp-z 平滑采样", "mkxp-z Smooth Scaling"))
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.mkxpZVSync },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z VSync", titleEn: "Toggle mkxp-z VSync") {
                            appState.settings.runtimeDefaults.mkxpZVSync = val
                        }
                    }
                ))
            } label: {
                Text("mkxp-z VSync")
            }

            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.runtimeDefaults.mkxpZFixedAspectRatio },
                    set: { val in
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 锁比例", titleEn: "Toggle mkxp-z Aspect Ratio") {
                            appState.settings.runtimeDefaults.mkxpZFixedAspectRatio = val
                        }
                    }
                ))
            } label: {
                Text(t("mkxp-z 锁定纵横比", "mkxp-z Fixed Aspect Ratio"))
            }
        }
    }

    // MARK: - 5. Backup & Reset

    @ViewBuilder
    private var backupResetPaneContent: some View {
        Section(t("配置备份与迁移", "Backup & Migration")) {
            HStack(spacing: 10) {
                Button {
                    appState.exportSettingsBackup(includeAPIKey: noticeModel.includeAPIKeyInBackup)
                } label: {
                    Label(t("导出备份...", "Export Backup..."), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    appState.importSettingsBackup()
                } label: {
                    Label(t("从备份恢复...", "Import Backup..."), systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                InfoHintButton(
                    title: t("备份包含内容", "What's Backed Up"),
                    message: t("导出语言、外观、菜单栏弹窗布局、倍速/音量、画面增强、订阅源与游戏兼容配方至 JSON，便于换机迁移。", "Exports language, appearance, popover layout, speed/audio, enhancement, feeds, and game recipes as JSON.")
                )
            }
            .id("section-backup")

            LabeledContent {
                HakuToggleSwitch(isOn: $noticeModel.includeAPIKeyInBackup, isMini: true)
            } label: {
                Text(t("导出时包含翻译 API Key", "Include API Key in Backup"))
            }
        }

        Section(t("自动检查点", "Automatic Checkpoints")) {
            HStack(spacing: 10) {
                Menu {
                    if appState.recentCheckpoints.isEmpty {
                        Text(t("暂无自动检查点", "No automatic checkpoints yet"))
                    } else {
                        ForEach(appState.recentCheckpoints) { cp in
                            Button("\(cp.formattedCreatedAt(lang)) · \(cp.reason) (\(cp.formattedSize))") {
                                appState.restoreCheckpoint(cp)
                            }
                        }
                    }
                } label: {
                    Label(
                        t("还原检查点 (\(appState.recentCheckpoints.count)/10)", "Restore Checkpoint (\(appState.recentCheckpoints.count)/10)"),
                        systemImage: "clock.arrow.circlepath"
                    )
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(t("打开备份目录", "Open Folder")) {
                    appState.revealBackupsFolderInFinder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()
            }
        }

        Section(t("快捷键速查", "Keyboard Shortcuts")) {
            shortcutRow(keys: "⌘,", label: t("打开设置", "Open Settings"))
            shortcutRow(keys: "⌥⌘U", label: t("检查应用更新", "Check for Updates"))
            shortcutRow(keys: "⇧⌘T", label: t("切换 Local OCR 悬浮翻译", "Toggle Local OCR Overlay"))
            shortcutRow(keys: "⌥⌘M", label: t("静音 / 恢复全部运行中游戏", "Mute / Unmute All Games"))
            shortcutRow(keys: "⌘O / ⇧⌘O", label: t("导入文件夹 / 压缩包", "Import Folder / Archive"))
            shortcutRow(keys: "⌘Z / ⇧⌘Z", label: t("撤回 / 重做设置变更", "Undo / Redo Settings"))
        }
    }

    // MARK: - Helpers & Sheets

    private func p12TransferSheet(mode: P12TransferMode) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(mode == .export
                ? t("导出加密签名证书 (.p12)", "Export Encrypted Signing Certificate (.p12)")
                : t("导入签名证书 (.p12)", "Import Signing Certificate (.p12)"))
                .font(.headline)

            Text(mode == .export
                ? t("为导出的 .p12 设置密码，在另一台 Mac 导入即可共享持久签名身份。", "Set a passphrase so another Mac can share this persistent signing identity.")
                : t("输入该 .p12 的密码以导入钥匙串并重签当前应用。", "Enter the passphrase to import the certificate and re-sign the app."))
                .font(.caption)
                .foregroundStyle(.secondary)

            SecureField(t("输入证书密码", "Certificate passphrase"), text: $noticeModel.p12Passphrase)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button(t("取消", "Cancel")) {
                    noticeModel.p12Passphrase = ""
                    noticeModel.p12SheetMode = nil
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(mode == .export ? t("选择保存位置...", "Choose Destination...") : t("选择 .p12 文件...", "Choose .p12 File...")) {
                    let pass = noticeModel.p12Passphrase
                    let activeMode = mode
                    noticeModel.p12Passphrase = ""
                    noticeModel.p12SheetMode = nil
                    if activeMode == .export {
                        appState.exportSigningCertificateP12(passphrase: pass)
                    } else {
                        appState.importSigningCertificateP12(passphrase: pass)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(noticeModel.p12Passphrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }

    private func permissionRow(
        title: String,
        hint: String,
        badgeText: String,
        badgeColor: Color,
        buttonTitle: String?,
        action: (() -> Void)?
    ) -> some View {
        HStack(spacing: 10) {
            SettingRowLabel(title, hint: hint)
            Text(badgeText)
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(badgeColor.opacity(0.18), in: Capsule())
                .foregroundStyle(badgeColor)
            Spacer(minLength: 8)
            if let buttonTitle, let action {
                Button(buttonTitle, action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private func shortcutRow(keys: String, label: String) -> some View {
        HStack {
            Text(label)
                .font(.callout)
            Spacer()
            Text(keys)
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
        }
    }

    @ViewBuilder
    private var signatureStatusPill: some View {
        let status = appState.localSigningManager.status
        let tint: Color = switch status {
        case .persistentLocal: .green
        case .persistentForeign, .adHoc, .readOnlyBundle: .orange
        case .developmentRun, .unknown: .secondary
        }
        Text(status.localizedBadge(lang))
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(tint.opacity(0.18), in: Capsule())
            .foregroundStyle(tint)
    }

    @ViewBuilder
    private var appUpdateStatusBar: some View {
        HStack(spacing: 10) {
            switch appState.appUpdateManager.state {
            case .idle:
                Text(t("尚未检查新版本", "Updates not checked yet"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                checkUpdateButton

            case .checking:
                ProgressView().controlSize(.small)
                Text(t("正在检查 GitHub Releases...", "Checking GitHub Releases..."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()

            case .upToDate(let ver):
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(t("已是最新版本 (v\(ver))", "Up to date (v\(ver))"))
                    .font(.caption)
                    .foregroundStyle(.green)
                Spacer()
                checkUpdateButton

            case .available(let release):
                Text(t("发现新版 v\(release.version.formatted)", "Update v\(release.version.formatted) available"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Spacer()
                Button(t("跳过", "Skip")) {
                    appState.appUpdateManager.skipVersion(release.tagName, settings: appState.settings)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(t("下载更新", "Download")) {
                    appState.downloadAndPrepareAppUpdate(release)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

            case .downloading(let release, let progress):
                VStack(alignment: .leading, spacing: 4) {
                    Text(t("正在下载 v\(release.version.formatted) (\(Int((progress * 100).rounded()))%)...", "Downloading v\(release.version.formatted) (\(Int((progress * 100).rounded()))%)..."))
                        .font(.caption)
                    ProgressView(value: progress)
                }
                Spacer()
                Button(t("取消", "Cancel")) {
                    appState.appUpdateManager.cancelUpdate()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

            case .preparingSignature:
                ProgressView().controlSize(.small)
                Text(t("正在清除隔离并重签...", "Stripping quarantine & re-signing..."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()

            case .readyToRestart(let release, _):
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                Text(t("v\(release.version.formatted) 已就绪", "v\(release.version.formatted) ready"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                Spacer()
                Button(t("重启完成更新", "Restart & Update")) {
                    appState.installAndRelaunchAppUpdate()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

            case .failed(let msg):
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
                Spacer()
                checkUpdateButton
            }

            if let repoURL = URL(string: "https://github.com/\(appState.appUpdateManager.repositorySlug)/releases") {
                Link("GitHub ↗", destination: repoURL)
                    .font(.caption.weight(.semibold))
            }
        }
    }

    private var checkUpdateButton: some View {
        Button(t("立即检查更新", "Check for Updates")) {
            appState.checkForAppUpdate(userInitiated: true)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}

private struct SettingsResetChoiceSheet: View {
    let tab: SettingsTab
    let lang: AppLanguage
    let onResetCurrentTab: () -> Void
    let onResetAll: () -> Void
    let onCancel: () -> Void

    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.counterclockwise.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text(t("恢复默认设置", "Reset Settings to Defaults"))
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(t("当前页「\(tab.localizedTitle(lang))」包含：", "Current pane \"\(tab.localizedTitle(lang))\" resets:"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(tab.resetSummaryItems(lang), id: \.self) { line in
                    HStack(spacing: 6) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 4))
                            .foregroundStyle(.secondary)
                        Text(line)
                            .font(.caption)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text(t("不会删除游戏库、存档与已安装运行时。操作前自动生成检查点，完成后可按 ⌘Z 撤回。", "Your games, saves, and runtimes are never deleted. A checkpoint is saved first and you can undo with ⌘Z."))
                .font(.caption2)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Button(t("取消", "Cancel"), action: onCancel)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button(t("恢复全部设置默认", "Reset All Settings"), role: .destructive, action: onResetAll)
                    .buttonStyle(.bordered)

                if tab != .backupReset {
                    Button(t("仅恢复「\(tab.localizedTitle(lang))」", "Reset \(tab.localizedTitle(lang)) Only"), action: onResetCurrentTab)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
