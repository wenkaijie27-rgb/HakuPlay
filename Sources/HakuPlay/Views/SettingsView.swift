import AppKit
import HakuCore
import SwiftUI

private enum P12TransferMode: Identifiable {
    case export
    case importCert
    var id: Self { self }
}

private enum SettingsResetTarget: Identifiable {
    case currentTab
    case allSettings
    var id: Self { self }
}

@MainActor
private final class SettingsStudioNoticeModel: ObservableObject {
    @Published var saveNotice: String?
    @Published var includeAPIKeyInBackup: Bool = false
    @Published var studioStageWidth: CGFloat = 560
    @Published var pendingResetTarget: SettingsResetTarget?
    @Published var p12SheetMode: P12TransferMode?
    @Published var p12Passphrase: String = ""

    func flashNotice(_ text: String) {
        saveNotice = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.0))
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
        VStack(alignment: .leading, spacing: 10) {
            // LocalOCR-style top pill sub-tab switcher (scrollable on narrow widths) + pinned Undo/Redo/Reset chrome
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SettingsTab.visibleTabs(showAdvanced: appState.settings.showAdvancedDeveloperTools)) { tab in
                            let isSelected = !isSearching && appState.selectedSettingsTab == tab
                            Button {
                                appState.settingsSearchQuery = ""
                                appState.selectedSettingsTab = tab
                                if tab == .popoverStudio {
                                    appState.syncPopoverStudioFromSettings(force: true)
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 11, weight: .bold))
                                    }
                                    Image(systemName: tab.systemImage)
                                        .font(.system(size: 11))
                                    Text(tab.localizedTitle(lang))
                                        .font(.caption.weight(isSelected ? .semibold : .medium))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 11)
                                .frame(height: 30)
                                .foregroundStyle(isSelected ? .black : .primary)
                                .background(
                                    isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(isSelected ? Color.clear : Color.primary.opacity(0.08), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .fixedSize(horizontal: true, vertical: false)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                            .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                        }
                    }
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 4) {
                    Button {
                        appState.undoConfigurationChange()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!appState.configUndoManager.canUndo)
                    .help(appState.configUndoManager.nextUndoTitle(lang).map { t("撤回：\($0) (⌘Z)", "Undo: \($0) (⌘Z)") } ?? t("暂无可撤回操作 (⌘Z)", "Nothing to undo (⌘Z)"))

                    Button {
                        appState.redoConfigurationChange()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!appState.configUndoManager.canRedo)
                    .help(appState.configUndoManager.nextRedoTitle(lang).map { t("重做：\($0) (⇧⌘Z)", "Redo: \($0) (⇧⌘Z)") } ?? t("暂无可重做操作 (⇧⌘Z)", "Nothing to redo (⇧⌘Z)"))

                    Menu {
                        Button(t("恢复本页默认设置...", "Reset Current Tab to Defaults...")) {
                            noticeModel.pendingResetTarget = .currentTab
                        }
                        Divider()
                        Button(t("一键恢复全部默认设置...", "Reset All Settings to Defaults..."), role: .destructive) {
                            noticeModel.pendingResetTarget = .allSettings
                        }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(t("恢复默认设置（可 ⌘Z 撤回）", "Reset to defaults (undoable with ⌘Z)"))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            // Global Settings Search bar + inline confirmation pill
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(
                        t("搜索设置（语言、签名、备份、倍速、高级、MCP）...", "Search settings (language, signing, backup, speed, MCP)..."),
                        text: Binding(
                            get: { appState.settingsSearchQuery },
                            set: { appState.settingsSearchQuery = $0 }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.caption)
                    if isSearching {
                        Button {
                            appState.settingsSearchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .frame(maxWidth: 460)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                )

                Spacer(minLength: 8)

                if let notice = appState.settingsInlineNotice ?? noticeModel.saveNotice {
                    Label(notice, systemImage: "checkmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.14), in: Capsule())
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(notice)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 20)

            Divider().opacity(0.35)

            if isSearching {
                ScrollView {
                    SettingsSearchResultsView(
                        query: appState.settingsSearchQuery,
                        onRequestResetAll: { noticeModel.pendingResetTarget = .allSettings },
                        onRequestP12Export: {
                            noticeModel.p12Passphrase = ""
                            noticeModel.p12SheetMode = .export
                        },
                        onRequestP12Import: {
                            noticeModel.p12Passphrase = ""
                            noticeModel.p12SheetMode = .importCert
                        }
                    )
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .macOSScrollGutter(leading: 20, trailing: 22, top: 8, bottom: 28)
            } else {
                switch appState.selectedSettingsTab {
                case .general:
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                generalSettingsContent
                            }
                            .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .macOSScrollGutter(leading: 20, trailing: 22, top: 10, bottom: 28)
                        .onAppear { handlePendingScroll(with: proxy) }
                        .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                            handlePendingScroll(with: proxy)
                        }
                    }
                case .popoverStudio:
                    ScrollViewReader { proxy in
                        ScrollView(.vertical) {
                            popoverStudioContent
                                .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
                        }
                        .scrollIndicators(.visible)
                        .macOSScrollGutter(leading: 20, trailing: 22, top: 6, bottom: 36)
                        .mask {
                            VStack(spacing: 0) {
                                Rectangle()
                                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 16)
                            }
                        }
                        .onAppear { handlePendingScroll(with: proxy) }
                        .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                            handlePendingScroll(with: proxy)
                        }
                    }
                case .gameplayBoost:
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                gameplayBoostContent
                            }
                            .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .macOSScrollGutter(leading: 20, trailing: 22, top: 10, bottom: 20)
                        .onAppear { handlePendingScroll(with: proxy) }
                        .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                            handlePendingScroll(with: proxy)
                        }
                    }
                case .advancedRuntimes:
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                AdvancedRuntimeSettingsView()
                            }
                            .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .macOSScrollGutter(leading: 20, trailing: 22, top: 10, bottom: 28)
                        .onAppear { handlePendingScroll(with: proxy) }
                        .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                            handlePendingScroll(with: proxy)
                        }
                    }
                case .diagnosticsAI:
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                DiagnosticsAIView()
                            }
                            .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .macOSScrollGutter(leading: 20, trailing: 22, top: 10, bottom: 28)
                        .onAppear { handlePendingScroll(with: proxy) }
                        .onChange(of: appState.pendingSettingsScrollTarget) { _, _ in
                            handlePendingScroll(with: proxy)
                        }
                    }
                }
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        .onChange(of: appState.settings.showAdvancedDeveloperTools) { _, isOn in
            if !isOn && (appState.selectedSettingsTab == .advancedRuntimes || appState.selectedSettingsTab == .diagnosticsAI) {
                appState.selectedSettingsTab = .general
            }
            appState.syncLocalMCPServerState()
        }
        .onAppear {
            appState.syncPopoverStudioFromSettings()
            appState.refreshCheckpoints()
        }
        .alert(item: $noticeModel.pendingResetTarget) { target in
            let isAll = (target == .allSettings)
            return Alert(
                title: Text(isAll
                    ? t("确定一键恢复全部默认设置？", "Reset All Settings to Defaults?")
                    : t("确定恢复本页默认设置？", "Reset Current Tab to Defaults?")),
                message: Text(isAll
                    ? t("将重置全部外观、弹窗布局、默认倍速/音量、画面增强、运行组件默认值与高级开关。\n\n• 您的游戏库、隔离存档、存档快照与已下载运行时不会被删除。\n• 重置前会自动留存本地检查点，且完成后仍可随时按 ⌘Z 一键撤回。",
                        "Resets appearance, popover layout, default speed/volume, enhancement, runtime defaults, and advanced flags.\n\n• Your game library, saves, snapshots, and downloaded runtimes are kept safe.\n• A local checkpoint is created automatically and you can undo anytime with ⌘Z.")
                    : t("将重置当前标签页的所有配置项。操作前会自动保存检查点，完成后仍可按 ⌘Z 立即撤回。",
                        "Resets all settings in the current tab. A local checkpoint is saved and you can undo immediately with ⌘Z.")),
                primaryButton: .destructive(Text(isAll ? t("恢复全部默认", "Reset All") : t("恢复本页默认", "Reset Tab"))) {
                    if isAll {
                        appState.resetAllSettingsToDefaults()
                    } else {
                        appState.resetSettingsTabToDefaults(appState.selectedSettingsTab)
                    }
                },
                secondaryButton: .cancel(Text(t("取消", "Cancel")))
            )
        }
        .sheet(item: $noticeModel.p12SheetMode) { mode in
            VStack(alignment: .leading, spacing: 14) {
                Text(mode == .export
                    ? t("导出加密签名证书 (.p12)", "Export Encrypted Signing Certificate (.p12)")
                    : t("导入签名证书 (.p12)", "Import Signing Certificate (.p12)"))
                    .font(.headline)

                Text(mode == .export
                    ? t("请为导出的 .p12 证书设置加密密码。在另一台 Mac 导入该证书后，两台设备即可共享同一持久签名身份（更新后无需重复授权权限）。",
                        "Set a passphrase for the exported .p12 file. Importing it on another Mac lets both machines share the same persistent signing identity.")
                    : t("请输入该 .p12 证书的加密密码。导入后将自动写入本机钥匙串并重签当前应用。",
                        "Enter the passphrase for the .p12 certificate. It will be imported into your login keychain and used to re-sign the app."))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                SecureField(t("输入证书加密密码", "Certificate passphrase"), text: $noticeModel.p12Passphrase)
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

    // MARK: - Tab 1: General & Lifecycle

    private var generalSettingsContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsCard(title: t("界面语言 (Interface Language)", "Interface Language"), symbol: "globe") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t("实时切换简体中文 / English", "Switch Simplified Chinese / English live"))
                            .font(.callout.weight(.medium))
                        Text(t("菜单栏、主库、内置 WebRuntime 工具栏同步立即生效，无需重启应用。", "Applies instantly across Menu Bar popover, Main Library, and WebRuntime HUD without restarting."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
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
                }
            }
            .id("section-language")

            settingsCard(title: t("后台常驻与窗口生命周期", "Resident & Lifecycle Behavior"), symbol: "menubar.rectangle") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("关闭主窗口后保持菜单栏后台常驻", "Keep \(PlayfolioBrand.name) resident in Menu Bar when closed"))
                                .font(.callout.weight(.medium))
                            Text(t("符合 macOS 菜单栏工具体验：点击红点关闭窗口后继续托管运行中游戏与 ⇧⌘T 全局热键。", "Closing the main window keeps active game sessions, drop target, and global ⇧⌘T OCR alive."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        HakuToggleSwitch(isOn: Binding(
                            get: { appState.settings.keepResidentInMenuBar },
                            set: { val in
                                appState.recordSettingsChange(scope: .general, titleZh: "切换菜单栏常驻", titleEn: "Toggle Menu Bar Resident") {
                                    appState.settings.keepResidentInMenuBar = val
                                }
                            }
                        ))
                    }

                    Divider().opacity(0.35)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("退出前保留引导与版本检测", "First-Launch Onboarding & Updates"))
                                .font(.callout.weight(.medium))
                            Text(t("随时重新打开欢迎向导，快速查看三层兼容引擎、MTool 翻译与快捷键说明。", "Re-open the 4-step welcome guide anytime to review engines, MTool, OCR, and shortcuts."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(t("重新打开欢迎向导...", "Open Welcome Guide...")) {
                            appState.showingOnboarding = true
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            .id("section-resident")

            settingsCard(title: t("自动更新与权限持久化", "Auto-Update & Persistent Permissions"), symbol: "arrow.down.app.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) {
                                    Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
                                        .font(.callout.weight(.semibold))
                                        .fixedSize(horizontal: true, vertical: false)
                                    signatureStatusPill
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
                                        .font(.callout.weight(.semibold))
                                    signatureStatusPill
                                }
                            }
                            Text(t(
                                "更新时沿用本机签名有助于保留授权。若系统提示，请在隐私与安全性中核对屏幕录制和辅助功能权限。",
                                "Keeping the same local signature helps preserve permissions. Review Screen Recording and Accessibility if macOS asks.",
                            ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        HStack(spacing: 6) {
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
                                    .font(.caption.weight(.medium))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            switch appState.localSigningManager.status {
                            case .adHoc, .persistentForeign:
                                Button {
                                    appState.applyPersistentLocalSigning()
                                } label: {
                                    if appState.localSigningManager.isSigning {
                                        HStack(spacing: 5) {
                                            ProgressView().controlSize(.mini)
                                            Text(t("签名中...", "Signing..."))
                                        }
                                    } else {
                                        Text(t("转为本机持久签名", "Enable Local Signing"))
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(appState.localSigningManager.isSigning)
                            case .persistentLocal:
                                Button(t("重新校验签名", "Re-verify Signature")) {
                                    appState.localSigningManager.refreshSignatureStatus()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            default:
                                EmptyView()
                            }
                        }
                    }

                    if !appState.localSigningManager.statusMessage.isEmpty {
                        Text(appState.localSigningManager.statusMessage)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Divider().opacity(0.35)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("启动时自动检查新版本", "Automatically check for updates on launch"))
                                .font(.callout.weight(.medium))
                            Text(t("每 12 小时静默检查 GitHub Releases 最新版本；可随时取消勾选关闭自动更新。", "Checks GitHub Releases silently every 12 hours. Uncheck anytime to opt out."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        HakuToggleSwitch(isOn: Binding(
                            get: { appState.settings.autoCheckAppUpdates },
                            set: { val in
                                appState.recordSettingsChange(scope: .general, titleZh: "切换自动检查更新", titleEn: "Toggle Auto-Check Updates") {
                                    appState.settings.autoCheckAppUpdates = val
                                }
                            }
                        ))
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("发现新版后自动下载并持久重签", "Auto-download & re-sign updates seamlessly"))
                                .font(.callout.weight(.medium))
                            Text(t("后台自动下载并写入持久签名，准备就绪后只需点击一次即可原地无损重启升级。", "Stages updates in the background and strips quarantine + re-signs automatically."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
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
                    }
                    .opacity(appState.settings.autoCheckAppUpdates ? 1.0 : 0.45)

                    Divider().opacity(0.35)

                    appUpdateStatusBar
                }
            }
            .id("section-updates")

            settingsCard(title: t("系统权限清单", "System Permissions Checklist"), symbol: "checkmark.shield.fill") {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Text(t(
                            "日常游玩、单窗口等比缩放、画面增强、倍速与独立静音全程零权限；仅可选的悬浮 Local OCR (⇧⌘T) 需要以下系统授权。",
                            "Gameplay, aspect-locked resizing, native upscaling, speedhack, and per-game mute need zero permissions. Only the optional floating Local OCR tool (⇧⌘T) requires system access."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button {
                            appState.permissionsManager.refresh()
                        } label: {
                            Label(t("刷新状态", "Refresh"), systemImage: "arrow.clockwise")
                                .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Divider().opacity(0.30)

                    if !appState.localSigningManager.status.isPersistent,
                       appState.localSigningManager.status != .developmentRun {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .foregroundStyle(.orange)
                            Text(t(
                                "建议按 2 步完成授权：① 先点右侧将应用转为本机持久签名 → ② 再授予下方权限。此后自动更新永不重置权限。",
                                "Recommended 2-step setup: ① Switch to Local Persistent Signing first → ② Grant permissions below once. Future updates keep permissions."
                            ))
                            .font(.caption)
                            .foregroundStyle(.primary)
                            Spacer(minLength: 6)
                            Button(t("第 1 步：持久签名", "Step 1: Sign")) {
                                appState.applyPersistentLocalSigning()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(appState.localSigningManager.isSigning)
                        }
                        .padding(10)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    permissionRow(
                        title: t("单窗口自由缩放 / 画面增强 / 游戏变速 / 独立静音", "Aspect Resize / Enhancement / Speedhack / Per-Game Mute"),
                        subtitle: t(
                            "由 \(PlayfolioBrand.name) 内置原生伴生组件在游戏进程内直接执行，全程零录屏、零第二窗口、零隐私弹窗。",
                            "Runs natively inside the game window via \(PlayfolioBrand.name)'s built-in companion with zero Screen Recording and zero privacy prompts."
                        ),
                        badgeText: t("无需权限 ✓", "No Permission Needed ✓"),
                        badgeColor: .green,
                        buttonTitle: nil,
                        action: nil
                    )

                    Divider().opacity(0.22)

                    permissionRow(
                        title: t("屏幕录制权限", "Screen Recording Permission"),
                        subtitle: t("仅在使用可选工具「Local OCR 悬浮翻译 (⇧⌘T)」框选识别文字时需要。", "Only required when using the optional floating Local OCR viewfinder (⇧⌘T)."),
                        badgeText: appState.permissionsManager.hasScreenRecording
                            ? t("已授权 ✓", "Granted ✓")
                            : t("按需开启", "Optional / On Demand"),
                        badgeColor: appState.permissionsManager.hasScreenRecording ? .green : .secondary,
                        buttonTitle: t("申请 / 打开设置", "Grant / Open Settings"),
                        action: { appState.permissionsManager.requestScreenRecording() }
                    )

                    Divider().opacity(0.22)

                    permissionRow(
                        title: t("辅助功能权限", "Accessibility Permission"),
                        subtitle: t("仅用于后台全局热键 (⇧⌘T) 唤起 Local OCR 悬浮窗。", "Only needed for background global hotkey (⇧⌘T) to toggle Local OCR."),
                        badgeText: appState.permissionsManager.hasAccessibility
                            ? t("已授权 ✓", "Granted ✓")
                            : t("按需开启", "Optional / On Demand"),
                        badgeColor: appState.permissionsManager.hasAccessibility ? .green : .secondary,
                        buttonTitle: t("打开设置", "Open Settings"),
                        action: { appState.permissionsManager.openAccessibilitySettings() }
                    )
                }
            }
            .id("section-permissions")

            settingsCard(title: t("配置备份与换机迁移", "Settings Backup & Migration"), symbol: "externaldrive.badge.timemachine") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(t(
                        "一键导出界面语言、控制台弹窗布局、画质增强、变速/音量策略、发现源与游戏兼容配方至 JSON；更换新 Mac 时可一键恢复。",
                        "Export language, Control Center popover layout, HD upscaling, speed/audio presets, BYOS feeds, and per-game compatibility recipes to JSON for effortless Mac migration."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        Button {
                            appState.exportSettingsBackup(includeAPIKey: noticeModel.includeAPIKeyInBackup)
                        } label: {
                            Label(t("导出设置备份...", "Export Settings Backup..."), systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            appState.importSettingsBackup()
                        } label: {
                            Label(t("从备份恢复...", "Import Settings Backup..."), systemImage: "square.and.arrow.down")
                                .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Spacer()

                        HStack(spacing: 8) {
                            Text(t("备份包含翻译 API Key", "Include API Key"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HakuToggleSwitch(isOn: $noticeModel.includeAPIKeyInBackup, isMini: true)
                        }
                    }

                    Divider().opacity(0.28)

                    HStack(spacing: 10) {
                        Menu {
                            if appState.recentCheckpoints.isEmpty {
                                Text(t("暂无自动检查点（导入/重置前自动生成）", "No automatic checkpoints yet"))
                            } else {
                                ForEach(appState.recentCheckpoints) { cp in
                                    Button("\(cp.formattedCreatedAt(lang)) · \(cp.reason) (\(cp.formattedSize))") {
                                        appState.restoreCheckpoint(cp)
                                    }
                                }
                            }
                        } label: {
                            Label(
                                t("自动检查点 (\(appState.recentCheckpoints.count)/10)", "Checkpoints (\(appState.recentCheckpoints.count)/10)"),
                                systemImage: "clock.arrow.circlepath"
                            )
                            .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(t("打开备份目录", "Open Backups")) {
                            appState.revealBackupsFolderInFinder()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Spacer()

                        Button(t("一键恢复全部默认设置...", "Reset All Settings..."), role: .destructive) {
                            noticeModel.pendingResetTarget = .allSettings
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            .id("section-backup")

            settingsCard(title: t("高级设置与开发者工具 (Safari 模式)", "Advanced & Developer Tools"), symbol: "wrench.and.screwdriver.fill") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("显示高级设置与开发者工具", "Show Advanced & Developer Tools"))
                                .font(.callout.weight(.medium))
                            Text(t("默认隐藏以保持界面简洁；开启后展开持久化黑匣子诊断目录、构建元数据，以及后续的高级引擎调优与 AI 排障接口。", "Hidden by default for a clean experience. Reveals persistent diagnostics black-box, build metadata, and upcoming engine/AI tooling."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        HakuToggleSwitch(isOn: Binding(
                            get: { appState.settings.showAdvancedDeveloperTools },
                            set: { val in
                                appState.recordSettingsChange(scope: .general, titleZh: "显示高级设置与开发者工具", titleEn: "Show Advanced & Developer Tools") {
                                    appState.settings.showAdvancedDeveloperTools = val
                                }
                            }
                        ))
                    }

                    if appState.settings.showAdvancedDeveloperTools {
                        Divider().opacity(0.30)
                        let latest = appState.diagnosticsStore.latestSession()
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                Text("\(t("构建提交", "Commit")): \(PlayfolioBrand.gitCommit)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Text("Build \(PlayfolioBrand.buildNumber)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    appState.revealDiagnosticsFolderInFinder()
                                } label: {
                                    Label(t("打开诊断黑匣子目录", "Open Diagnostics Folder"), systemImage: "folder")
                                        .font(.caption.weight(.medium))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            if let latest {
                                Text("\(t("最近记录会话", "Latest Session")): \(latest.manifest.gameTitle) · \(latest.manifest.backend) · \(latest.manifest.exitCode.map { "exit \($0)" } ?? t("运行中", "running"))")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            } else {
                                Text(t("启动任意游戏后将自动在 Diagnostics/sessions/ 记录脱敏后的 manifest.json、runtime.log 与 errors.json（保留最近 30 次）。", "Launching any game automatically records redacted manifest.json, runtime.log, and errors.json (retains last 30 sessions)."))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .id("section-advanced-toggle")
        }
    }

    // MARK: - Tab 2: Appearance, Hover Effects & WYSIWYG Menu Bar Popover Studio

    private var popoverStudioContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            settingsCard(title: t("外观主题与按钮交互动效", "Theme Appearance & Button Hover Effects"), symbol: "paintpalette.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t("外观模式", "Appearance Mode"))
                            .font(.callout.weight(.medium))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(AppAppearanceMode.allCases) { mode in
                                let isSelected = appState.settings.appAppearanceMode == mode
                                Button {
                                    appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换外观模式", titleEn: "Change Appearance Mode") {
                                        appState.settings.appAppearanceMode = mode
                                        appState.applyAppearanceAndHoverStyle()
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .font(.caption)
                                            .foregroundStyle(isSelected ? Color.black : Color.secondary)
                                        Image(systemName: mode.systemImage)
                                            .font(.caption2)
                                        Text(mode.localizedTitle(lang))
                                            .font(.caption.weight(isSelected ? .semibold : .medium))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(isSelected ? .black : .primary)
                                    .background(
                                        isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(isSelected ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                                .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                            }
                        }
                    }

                    Divider().opacity(0.25)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(t("按钮悬停动效", "Button Hover Style"))
                            .font(.callout.weight(.medium))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(ButtonHoverStyle.allCases) { style in
                                let isSelected = appState.settings.buttonHoverStyle == style
                                Button {
                                    appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换按钮悬停动效", titleEn: "Change Hover Style") {
                                        appState.settings.buttonHoverStyle = style
                                        appState.applyAppearanceAndHoverStyle()
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .font(.caption)
                                            .foregroundStyle(isSelected ? Color.black : Color.secondary)
                                        Text(style.localizedTitle(lang))
                                            .font(.caption.weight(isSelected ? .semibold : .medium))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(isSelected ? .black : .primary)
                                    .background(
                                        isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(isSelected ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                                .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                            }
                        }

                        Text("\(appState.settings.buttonHoverStyle.localizedDescription(lang)) · \(t("仅应用于独立动作按钮磁贴，多按钮游戏卡片与列表保持沉稳静止。", "Applied only to single-action button tiles; multi-control cards and game lists stay steady."))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            AppleTVParallaxButton(
                                id: "settings-preview-accent",
                                store: appState.appearancePreviewParallax,
                                maxTiltDegrees: 6.5,
                                maxOffset: 5.5,
                                cornerRadius: 14,
                                accentGlow: .accentColor,
                                action: {}
                            ) { parallax, hovered in
                                HStack(spacing: 8) {
                                    Image(systemName: "gamecontroller.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .offset(x: parallax.width * 0.7, y: parallax.height * 0.7)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(t("主强调磁贴预览", "Accent Tile Preview"))
                                            .font(.caption.weight(.bold))
                                        Text(hovered ? t("悬停触发中 · 移开立即复位", "Hovered · Instant Reset on Exit") : t("快速滑过测试 3D 视差质感", "Sweep cursor across to test parallax"))
                                            .font(.caption2)
                                            .opacity(0.85)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(.black)
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.accentColor.opacity(hovered ? 0.96 : 0.86), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .frame(height: 46)

                            AppleTVParallaxButton(
                                id: "settings-preview-glass",
                                store: appState.appearancePreviewParallax,
                                maxTiltDegrees: 6.5,
                                maxOffset: 5.5,
                                cornerRadius: 14,
                                accentGlow: .cyan,
                                action: {}
                            ) { parallax, hovered in
                                HStack(spacing: 8) {
                                    Image(systemName: "text.viewfinder")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Color.accentColor)
                                        .offset(x: parallax.width * 0.7, y: parallax.height * 0.7)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(t("快捷按钮磁贴预览", "Action Tile Preview"))
                                            .font(.caption.weight(.semibold))
                                        Text(hovered ? t("当前：\(appState.settings.buttonHoverStyle.localizedTitle(lang))", "Active: \(appState.settings.buttonHoverStyle.localizedTitle(lang))") : t("双按钮交替划过绝不卡滞", "Zero stuck hover between action tiles"))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.primary.opacity(hovered ? 0.10 : 0.055), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .frame(height: 46)
                        }
                        .padding(.top, 2)
                    }
                }
            }
            .frame(minWidth: 0, maxWidth: 860, alignment: .leading)
            .id("section-appearance")

            // Top Presets & Dimensions Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(t("预设布局：", "Layout Presets:"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ForEach(HakuPopoverLayoutPreset.allCases) { preset in
                        Button(preset.localizedTitle(lang)) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                appState.settings.popoverWidgets = preset.widgets
                                appState.syncPopoverStudioFromSettings(force: true)
                            }
                            appState.notifyPopoverLayoutChanged()
                            noticeModel.flashNotice(t("已套用「\(preset.localizedTitle(lang))」并同步菜单栏", "Synced \"\(preset.localizedTitle(lang))\" to Menu Bar"))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Spacer()

                    Button(t("恢复默认布局", "Reset Default")) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                            appState.settings.resetPopoverLayout()
                            appState.syncPopoverStudioFromSettings(force: true)
                        }
                        appState.notifyPopoverLayoutChanged()
                        noticeModel.flashNotice(t("已恢复默认弹窗布局与尺寸", "Restored default layout"))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                HStack(spacing: 6) {
                    Text(t("快捷尺寸：", "Quick Dimensions:"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    dimensionButton(title: t("纤细 320×500", "Slender 320×500"), w: 320, h: 500)
                    dimensionButton(title: t("标准 384×520", "Standard 384×520"), w: 384, h: 520)
                    dimensionButton(title: t("宽屏 520×560", "Wide 520×560"), w: 520, h: 560)
                    Button(t("自动尺寸", "Auto Size")) {
                        appState.settings.popoverCustomWidth = 0
                        appState.settings.popoverCustomHeight = 0
                        appState.syncPopoverStudioFromSettings(force: true)
                        appState.notifyPopoverLayoutChanged()
                        noticeModel.flashNotice(t("已切回自动弹窗尺寸", "Reset to auto dimensions"))
                    }
                    .controlSize(.mini)

                    Spacer()

                    Text(t("所有修改实时同步至顶部菜单栏浮窗", "Changes sync live with the Menu Bar popover"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .id("section-popover-studio")

            // Split Workspace: WYSIWYG Live Popover Stage + Component Library
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    simulatedMenuBarStrip

                    Text(t("拖拽组件到上方菜单栏可常驻状态栏 · 弹窗内拖拽卡片换位或角弧改跨度 · 外框蓝条改列数", "Drag pinnable widgets to the Menu Bar above · Drag tiles to reorder · Corner arc resizes span"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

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
                        colors: [Color.primary.opacity(0.05), Color.accentColor.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                }

                // Right Column: Widget Library
                VStack(alignment: .leading, spacing: 8) {
                    Text(t("控制台组件库（拖入左侧或一键增减）", "Widget Library (Drag or Toggle)"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 6) {
                        ForEach(HakuPopoverWidgetID.allCases) { widget in
                            libraryWidgetRow(widget)
                        }
                    }
                }
                .frame(width: 272, alignment: .topLeading)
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
                Text(widget.localizedSubtitle(lang))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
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
                            : t("已固定「\(pinID.localizedTitle(lang))」到顶部菜单栏", "Pinned \(pinID.localizedTitle(lang)) to Menu Bar")
                    )
                } label: {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isPinned ? Color.orange : Color.secondary)
                        .frame(width: 22, height: 22)
                        .background(isPinned ? Color.orange.opacity(0.14) : Color.primary.opacity(0.05), in: Circle())
                }
                .buttonStyle(.plain)
                .help(isPinned
                    ? t("从顶部菜单栏取消固定", "Unpin from macOS Menu Bar")
                    : t("固定到顶部 macOS 菜单栏（Control Center 风格）", "Pin directly to macOS Menu Bar"))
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
        .padding(9)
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
                        noticeModel.flashNotice(t("已固定「\(targetPin.localizedTitle(lang))」到顶部菜单栏", "Pinned \(targetPin.localizedTitle(lang)) to Menu Bar"))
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
                    Text(t("macOS 菜单栏预览", "macOS Menu Bar Preview"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if displayedPins.isEmpty {
                    Text(t("拖入指标 / 按钮，或点击右侧图钉 📌", "Drag metrics/actions here or click 📌 on right"))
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
                Text(t("仅在游戏运行时在菜单栏显示性能指标", "Only show telemetry in Menu Bar while gaming"))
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
            isDraggingThis
                ? Color.accentColor.opacity(0.22)
                : Color.primary.opacity(0.08),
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

    // MARK: - Tab 3: Gameplay Boost & Shortcuts

    private var gameplayBoostContent: some View {
        let presets: [Double] = [0.5, 1.0, 1.2, 1.5, 2.0, 3.0]
        let cap = MetalFXCapability.current

        return VStack(alignment: .leading, spacing: 14) {
            settingsCard(title: t("新游戏启动默认倍速与音量策略", "New-Game Default Speed & Audio Policy"), symbol: "gauge.with.needle.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("新游戏默认运行倍速", "Default Launch Speed"))
                                .font(.callout.weight(.medium))
                            Text(t("仅作为新启动游戏的初始默认值；已运行中的每款游戏可在控制栏或菜单栏弹窗中彼此独立调节。", "Sets the initial speed for newly launched games only. Each running game keeps its own independent speed & mute controls."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(String(format: "%.1fx", appState.settings.defaultGameSpeed))
                            .font(.system(.title3, design: .monospaced).weight(.bold))
                            .foregroundStyle(Color.accentColor)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], alignment: .leading, spacing: 8) {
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
                                        .foregroundStyle(selected ? Color.black : Color.secondary)
                                    Text(label)
                                        .font(.caption.monospacedDigit().weight(selected ? .bold : .medium))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .foregroundStyle(selected ? Color.black : Color.primary)
                                .background(
                                    selected ? Color.accentColor : Color.primary.opacity(0.06),
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(selected ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1)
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

                    Divider().opacity(0.35)

                    HStack {
                        Text(t("新游戏默认音量", "Default Launch Volume"))
                            .font(.callout.weight(.medium))
                        Spacer()
                        Text(appState.settings.defaultStartMuted ? t("默认静音", "Muted") : "\(Int((appState.settings.defaultGameVolume * 100).rounded()))%")
                            .font(.caption.monospaced())
                            .foregroundStyle(appState.settings.defaultStartMuted ? .red : .secondary)
                    }

                    HStack(spacing: 10) {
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
                        Text(t("启动即静音", "Start Muted"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HakuToggleSwitch(
                            isOn: Binding(
                                get: { appState.settings.defaultStartMuted },
                                set: { val in
                                    appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认静音", titleEn: "Toggle Default Mute") {
                                        appState.applyLiveWebBoost(muted: val)
                                    }
                                }
                            )
                        )
                    }
                }
            }
            .id("section-speed-audio")

            settingsCard(title: t("画面增强", "Image enhancement"), symbol: "sparkles") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text(cap.deviceName == "Unavailable" ? t("未检测到 Metal 设备", "No Metal device detected") :
                             cap.supportsMetalFXSpatial
                             ? t("支持 MetalFX 空间缩放", "MetalFX spatial supported")
                             : t("未检测到 MetalFX 支持，运行时尝试 FSR 1.0", "MetalFX unavailable · Will try FSR 1.0"))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((cap.supportsMetalFXSpatial ? Color.green : Color.blue).opacity(0.18), in: Capsule())
                            .foregroundStyle(cap.supportsMetalFXSpatial ? .green : .blue)
                        if cap.deviceName != "Unavailable" {
                            let memKind = cap.hasUnifiedMemory
                                ? t("统一内存", "Unified Memory")
                                : (cap.isLowPower ? t("集显", "Integrated GPU") : t("独立显卡", "Discrete GPU"))
                            let budgetGB = cap.recommendedMaxWorkingSetBytes > 0
                                ? String(format: "%.1f GB", Double(cap.recommendedMaxWorkingSetBytes) / 1_073_741_824.0)
                                : nil
                            let detail = [cap.deviceName, memKind, budgetGB].compactMap { $0 }.joined(separator: " · ")
                            Text(detail)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                    }

                    Text(t("新游戏默认使用原画。运行中调整只影响当前会话。", "Original by default. Live changes only affect the current session."))
                        .font(.caption).foregroundStyle(.secondary)
                    let settings = appState.settings
                    let legacy = settings.enhancementMode == nil && settings.defaultUpscaleFactor.isEnabled
                    if legacy {
                        Text(t("✓ 已沿用旧版处理。选择下方任一模式即可切换。", "✓ Legacy processing retained. Choose a mode to switch."))
                    } else if settings.defaultUpscaleFactor.isEnabled {
                        Button(t("恢复升级前的处理方式", "Restore pre-upgrade processing")) {
                            settings.enhancementMode = nil
                        }
                    }
                    EnhancementChoices(lang: lang, selection: legacy ? nil : (settings.enhancementMode ?? .original)) { mode in
                        appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认画面增强", titleEn: "Change Enhancement Mode") {
                            settings.enhancementMode = mode
                        }
                    }
                    if settings.enhancementMode == .automatic {
                        EnhancementLimitPicker(lang: lang, limit: Binding(get: { settings.enhancementLimit },
                                                                         set: { val in
                                                                             appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "修改增强处理上限", titleEn: "Change Enhancement Limit") {
                                                                                 settings.enhancementLimit = val
                                                                             }
                                                                         }))
                        Text(t("只限制处理开销，不限制窗口。FSR 兼容路径每边最多增强至两倍，其余等比缩放。",
                               "This limits processing, not the window. FSR-compatible scaling enhances up to twice each dimension."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .id("section-enhancement")

            settingsCard(title: t("运行组件默认兼容设置 (Runtime Component Defaults)", "Runtime Component Defaults"), symbol: "slider.horizontal.below.rectangle") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(t("作为所有游戏的默认继承基线；在具体游戏的「游戏配置」中可按单款游戏覆盖。", "Inherited baseline for all games unless overridden per game in Game Configuration."))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text("Micro-Wine (Tier 3)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Text(t("默认图形后端", "Default Graphics"))
                            .lineLimit(1)
                        Spacer(minLength: 8)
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
                        .frame(minWidth: 120, maxWidth: 250, alignment: .trailing)
                    }

                    HStack(spacing: 8) {
                        Text(t("默认容器模式", "Default Container"))
                            .lineLimit(1)
                        Spacer(minLength: 8)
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
                        .frame(minWidth: 120, maxWidth: 250, alignment: .trailing)
                    }

                    HStack(spacing: 8) {
                        Text(t("默认 Windows 版本", "Default Windows Version"))
                            .lineLimit(1)
                        Spacer(minLength: 8)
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
                        .frame(minWidth: 120, maxWidth: 250, alignment: .trailing)
                    }

                    HStack(spacing: 8) {
                        Text(t("默认指针回中 (MouseWarp)", "Default Mouse Warp"))
                            .lineLimit(1)
                        Spacer(minLength: 8)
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
                        .frame(minWidth: 120, maxWidth: 250, alignment: .trailing)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 12)], alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(t("默认 ESync", "Default ESync")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.wineEnableESync },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 ESync", titleEn: "Toggle Default ESync") {
                                        appState.settings.runtimeDefaults.wineEnableESync = val
                                    }
                                }
                            ))
                        }
                        HStack(spacing: 8) {
                            Text(t("默认 Retina HiDPI", "Default Retina")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.wineEnableRetinaMode },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 Retina HiDPI", titleEn: "Toggle Default Retina") {
                                        appState.settings.runtimeDefaults.wineEnableRetinaMode = val
                                    }
                                }
                            ))
                        }
                    }

                    Divider().opacity(0.35)

                    Text("EasyRPG & mkxp-z")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 12)], alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(t("EasyRPG 失焦暂停", "EasyRPG Pause")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG 失焦暂停", titleEn: "Toggle EasyRPG Pause Unfocused") {
                                        appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost = val
                                    }
                                }
                            ))
                        }
                        HStack(spacing: 8) {
                            Text(t("EasyRPG VSync", "EasyRPG VSync")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.easyRPGVSync },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG VSync", titleEn: "Toggle EasyRPG VSync") {
                                        appState.settings.runtimeDefaults.easyRPGVSync = val
                                    }
                                }
                            ))
                        }
                        HStack(spacing: 8) {
                            Text(t("mkxp-z 平滑采样", "mkxp-z Smooth")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.mkxpZSmoothScaling },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 平滑采样", titleEn: "Toggle mkxp-z Smooth") {
                                        appState.settings.runtimeDefaults.mkxpZSmoothScaling = val
                                    }
                                }
                            ))
                        }
                        HStack(spacing: 8) {
                            Text(t("mkxp-z VSync", "mkxp-z VSync")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.mkxpZVSync },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z VSync", titleEn: "Toggle mkxp-z VSync") {
                                        appState.settings.runtimeDefaults.mkxpZVSync = val
                                    }
                                }
                            ))
                        }
                        HStack(spacing: 8) {
                            Text(t("mkxp-z 锁比例", "mkxp-z Aspect")).font(.callout).lineLimit(1)
                            HakuToggleSwitch(isOn: Binding(
                                get: { appState.settings.runtimeDefaults.mkxpZFixedAspectRatio },
                                set: { val in
                                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 锁比例", titleEn: "Toggle mkxp-z Aspect Ratio") {
                                        appState.settings.runtimeDefaults.mkxpZFixedAspectRatio = val
                                    }
                                }
                            ))
                        }
                    }
                }
            }
            .id("section-runtime-defaults")

            settingsCard(title: t("游戏控制布局", "Game control layouts"), symbol: "rectangle.grid.2x2") {
                SessionLayoutEditor(appState: appState)
            }
            .id("section-session-layout")

            settingsCard(title: t("存档快照安全保护", "Save Snapshot Safety"), symbol: "clock.arrow.circlepath") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t("使用修改器 (Trainer) 前自动创建存档快照", "Auto-create Save Snapshot before Trainer edits"))
                            .font(.callout.weight(.medium))
                        Text(t("在每次游戏会话首次修改金币、变量、开关或开启穿墙前，自动备份隔离存档目录，随时可在设置或游戏工具栏还原。", "Backs up isolated save files once per session before first Trainer write so you can roll back cleanly."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HakuToggleSwitch(isOn: Binding(
                        get: { appState.settings.autoSnapshotBeforeTrainer },
                        set: { val in
                            appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换修改器自动快照", titleEn: "Toggle Auto-Snapshot") {
                                appState.settings.autoSnapshotBeforeTrainer = val
                            }
                        }
                    ))
                }
            }
            .id("section-snapshot-safety")

            settingsCard(title: t("全局快捷键与翻译中心", "Global Shortcuts & Translation"), symbol: "keyboard") {
                VStack(alignment: .leading, spacing: 10) {
                    shortcutRow(keys: "⇧⌘T", label: t("开关 Local OCR 悬浮翻译取景框", "Toggle Floating Local OCR Translation Overlay"))
                    shortcutRow(keys: "⌘O / ⇧⌘O", label: t("导入游戏文件夹或加密编码压缩包 (.zip/.7z/.rar)", "Import Game Folder or Shift-JIS/GBK Archive"))
                    shortcutRow(keys: "⌘,", label: t("打开 \(PlayfolioBrand.name) 设置中心", "Open \(PlayfolioBrand.name) Settings"))

                    HStack {
                        Spacer()
                        Button(t("前往「翻译与 OCR」配置 AI 接口...", "Open Translation & OCR Settings...")) {
                            appState.selectedSidebar = .translationOCR
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private func permissionRow(
        title: String,
        subtitle: String,
        badgeText: String,
        badgeColor: Color,
        buttonTitle: String?,
        action: (() -> Void)?
    ) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.callout.weight(.medium))
                    Text(badgeText)
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(badgeColor.opacity(0.18), in: Capsule())
                        .foregroundStyle(badgeColor)
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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

    private func settingsCard<Content: View>(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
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
                Text(t("正在检查 GitHub Releases 新版本...", "Checking GitHub Releases..."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()

            case .upToDate(let ver):
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(t("当前已是最新版本 (v\(ver))", "Up to date (v\(ver))"))
                    .font(.caption)
                    .foregroundStyle(.green)
                Spacer()
                checkUpdateButton

            case .available(let release):
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("发现新版本 v\(release.version.formatted) \(release.formattedSize.isEmpty ? "" : "(\(release.formattedSize))")", "Update available: v\(release.version.formatted) \(release.formattedSize)"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    if !release.releaseNotes.isEmpty {
                        Text(release.releaseNotes)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button(t("跳过此版", "Skip")) {
                    appState.appUpdateManager.skipVersion(release.tagName, settings: appState.settings)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(t("下载并准备更新", "Download Update")) {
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
                Text(t("正在清除隔离标记并写入持久代码签名...", "Stripping quarantine & applying persistent signature..."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()

            case .readyToRestart(let release, _):
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                Text(t("v\(release.version.formatted) 已签名就绪，重启即可完成无缝更新", "v\(release.version.formatted) signed & ready to install"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                Spacer()
                Button(t("立即重启完成更新", "Restart & Update")) {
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
