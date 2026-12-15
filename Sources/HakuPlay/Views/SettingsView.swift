import AppKit
import HakuCore
import HakuUpscaler
import SwiftUI

@MainActor
private final class SettingsStudioNoticeModel: ObservableObject {
    @Published var saveNotice: String?
    @Published var includeAPIKeyInBackup: Bool = false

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

    var body: some View {
        @Bindable var state = appState

        VStack(alignment: .leading, spacing: 14) {
            // LocalOCR-style top pill sub-tab switcher
            HStack(spacing: 8) {
                ForEach(SettingsTab.allCases) { tab in
                    let isSelected = appState.selectedSettingsTab == tab
                    Button {
                        appState.selectedSettingsTab = tab
                        if tab == .popoverStudio {
                            appState.syncPopoverStudioFromSettings(force: true)
                        }
                    } label: {
                        Label(tab.localizedTitle(lang), systemImage: tab.systemImage)
                            .font(.caption.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .padding(.horizontal, 12)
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
                }

                Spacer(minLength: 8)

                if let notice = appState.settingsInlineNotice ?? noticeModel.saveNotice {
                    Label(notice, systemImage: "checkmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.14), in: Capsule())
                        .lineLimit(1)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            Divider().opacity(0.35)

            switch appState.selectedSettingsTab {
            case .general:
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        generalSettingsContent
                    }
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .macOSScrollGutter(leading: 20, trailing: 22, top: 10, bottom: 20)
            case .popoverStudio:
                ScrollView {
                    popoverStudioContent
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .macOSScrollGutter(leading: 20, trailing: 22, top: 6, bottom: 20)
            case .gameplayBoost:
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        gameplayBoostContent
                    }
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .macOSScrollGutter(leading: 20, trailing: 22, top: 10, bottom: 20)
            }
        }
        .onAppear {
            appState.syncPopoverStudioFromSettings()
        }
    }

    // MARK: - Tab 1: General & Lifecycle

    private var generalSettingsContent: some View {
        @Bindable var settings = appState.settings

        return VStack(alignment: .leading, spacing: 14) {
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
                        set: { appState.setAppLanguage($0) }
                    )) {
                        ForEach(AppLanguage.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 190)
                }
            }

            settingsCard(title: t("后台常驻与窗口生命周期", "Resident & Lifecycle Behavior"), symbol: "menubar.rectangle") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("关闭主窗口后保持菜单栏后台常驻", "Keep HakuPlay resident in Menu Bar when closed"))
                                .font(.callout.weight(.medium))
                            Text(t("符合 macOS 菜单栏工具体验：点击红点关闭窗口后继续托管运行中游戏与 ⇧⌘T 全局热键。", "Closing the main window keeps active game sessions, drop target, and global ⇧⌘T OCR alive."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $settings.keepResidentInMenuBar)
                            .labelsHidden()
                            .toggleStyle(.switch)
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

            settingsCard(title: t("自动更新与权限持久化", "Auto-Update & Persistent Permissions"), symbol: "arrow.down.app.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) {
                                    Text("HakuPlay \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
                                        .font(.callout.weight(.semibold))
                                        .fixedSize(horizontal: true, vertical: false)
                                    signatureStatusPill
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("HakuPlay \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
                                        .font(.callout.weight(.semibold))
                                    signatureStatusPill
                                }
                            }
                            Text(t(
                                "通过本机钥匙串证书持久签名后，自动更新替换应用将永久保留「屏幕录制」与「辅助功能」权限，且无 Gatekeeper 拦截。",
                                "Signing once with a local keychain certificate preserves Screen Recording & Accessibility permissions across every seamless update.",
                            ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if case .adHoc = appState.localSigningManager.status {
                            Button {
                                appState.applyPersistentLocalSigning()
                            } label: {
                                if appState.localSigningManager.isSigning {
                                    HStack(spacing: 5) {
                                        ProgressView().controlSize(.mini)
                                        Text(t("签名中...", "Signing..."))
                                    }
                                } else {
                                    Text(t("启用本地持久签名", "Enable Persistent Signing"))
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(appState.localSigningManager.isSigning)
                        } else if appState.localSigningManager.status.isPersistent {
                            Button(t("重新校验签名", "Re-verify Signature")) {
                                appState.localSigningManager.refreshSignatureStatus()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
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
                        Toggle("", isOn: $settings.autoCheckAppUpdates)
                            .labelsHidden()
                            .toggleStyle(.switch)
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
                        Toggle("", isOn: $settings.autoDownloadAppUpdates)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .disabled(!settings.autoCheckAppUpdates)
                    }
                    .opacity(settings.autoCheckAppUpdates ? 1.0 : 0.45)

                    Divider().opacity(0.35)

                    appUpdateStatusBar
                }
            }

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

                        Toggle(t("备份包含翻译 API Key", "Include API Key"), isOn: $noticeModel.includeAPIKeyInBackup)
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                    }
                }
            }
        }
    }

    // MARK: - Tab 2: Appearance, Hover Effects & WYSIWYG Menu Bar Popover Studio

    private var popoverStudioContent: some View {
        @Bindable var settings = appState.settings

        return VStack(alignment: .leading, spacing: 12) {
            settingsCard(title: t("外观主题与按钮交互动效", "Theme Appearance & Button Hover Effects"), symbol: "paintpalette.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(t("外观模式", "Appearance Mode"))
                            .font(.callout.weight(.medium))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { appState.settings.appAppearanceMode },
                            set: { newMode in
                                appState.settings.appAppearanceMode = newMode
                                appState.applyAppearanceAndHoverStyle()
                            }
                        )) {
                            ForEach(AppAppearanceMode.allCases) { mode in
                                Label(mode.localizedTitle(lang), systemImage: mode.systemImage).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 290)
                    }

                    Divider().opacity(0.25)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(t("按钮悬停动效", "Button Hover Style"))
                                .font(.callout.weight(.medium))
                            Spacer()
                            Picker("", selection: Binding(
                                get: { appState.settings.buttonHoverStyle },
                                set: { newStyle in
                                    appState.settings.buttonHoverStyle = newStyle
                                    appState.applyAppearanceAndHoverStyle()
                                }
                            )) {
                                ForEach(ButtonHoverStyle.allCases) { style in
                                    Text(style.localizedTitle(lang)).tag(style)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 340)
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
                            .frame(height: 54)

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
                            .frame(height: 54)
                        }
                        .padding(.top, 2)
                    }
                }
            }

            // Top Presets & Dimensions Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(t("预设布局：", "Layout Presets:"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ForEach(HakuPopoverLayoutPreset.allCases) { preset in
                        Button(preset.localizedTitle(lang)) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                settings.popoverWidgets = preset.widgets
                                appState.syncPopoverStudioFromSettings(force: true)
                            }
                            appState.notifyPopoverLayoutChanged()
                            noticeModel.flashNotice(t("已套用「\(preset.localizedTitle(lang))」并同步菜单栏 ✓", "Synced \"\(preset.localizedTitle(lang))\" to Menu Bar ✓"))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Spacer()

                    Button(t("恢复默认布局", "Reset Default")) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                            settings.resetPopoverLayout()
                            appState.syncPopoverStudioFromSettings(force: true)
                        }
                        appState.notifyPopoverLayoutChanged()
                        noticeModel.flashNotice(t("已恢复默认弹窗布局与尺寸 ✓", "Restored default layout ✓"))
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
                        settings.popoverCustomWidth = 0
                        settings.popoverCustomHeight = 0
                        appState.syncPopoverStudioFromSettings(force: true)
                        appState.notifyPopoverLayoutChanged()
                        noticeModel.flashNotice(t("已切回自动弹窗尺寸 ✓", "Reset to auto dimensions ✓"))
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

            // Split Workspace: WYSIWYG Live Popover Stage + Component Library
            HStack(alignment: .top, spacing: 14) {
                GeometryReader { stageGeo in
                    ScrollView(.vertical, showsIndicators: true) {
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
                                availableWidth: stageGeo.size.width,
                                lang: lang,
                                onCommitResize: { w, h in
                                    settings.popoverCustomWidth = w
                                    settings.popoverCustomHeight = h
                                    appState.notifyPopoverLayoutChanged()
                                    noticeModel.flashNotice(t("已更新弹窗尺寸 \(Int(w))×\(Int(h)) ✓", "Saved size \(Int(w))×\(Int(h)) ✓"))
                                }
                            ) {
                                StatusPopoverView(
                                    appState: appState,
                                    isEditMode: true,
                                    studioState: appState.popoverStudio
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .top)
                        .padding(14)
                    }
                    .clipped()
                }
                .frame(maxWidth: .infinity, minHeight: 500)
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

                    ScrollView(.vertical) {
                        VStack(spacing: 7) {
                            ForEach(HakuPopoverWidgetID.allCases) { widget in
                                libraryWidgetRow(widget)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .macOSInnerTextScrollGutter(trailing: 10, indicatorTrailing: 2)
                }
                .frame(width: 272)
                .frame(minHeight: 500, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, minHeight: 500)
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
            noticeModel.flashNotice(t("已切换尺寸 \(Int(w))×\(Int(h)) ✓", "Set size \(Int(w))×\(Int(h)) ✓"))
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
                            : t("已固定「\(pinID.localizedTitle(lang))」到顶部菜单栏 ✓", "Pinned \(pinID.localizedTitle(lang)) to Menu Bar ✓")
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
                        noticeModel.flashNotice(t("已固定「\(targetPin.localizedTitle(lang))」到顶部菜单栏 ✓", "Pinned \(targetPin.localizedTitle(lang)) to Menu Bar ✓"))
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
                Toggle(
                    t("仅在游戏运行时在菜单栏显示性能指标", "Only show telemetry in Menu Bar while gaming"),
                    isOn: Binding(
                        get: { appState.settings.showTelemetryInMenuBarOnlyWhenGaming },
                        set: { newVal in
                            appState.settings.showTelemetryInMenuBarOnlyWhenGaming = newVal
                            appState.notifyMenuBarPinsChanged()
                        }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.mini)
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
        @Bindable var settings = appState.settings
        let presets: [Double] = [0.5, 1.0, 1.2, 1.5, 2.0, 3.0]

        return VStack(alignment: .leading, spacing: 14) {
            settingsCard(title: t("默认游戏倍速与音量策略 (WebRuntime)", "Default Speed & Audio Policy (WebRuntime)"), symbol: "gauge.with.needle.fill") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("默认运行倍速", "Default Game Speed"))
                                .font(.callout.weight(.medium))
                            Text(t("支持 1.2x / 1.5x / 2.0x 细粒度加速与实时滑块调节；安全上限锁在 5.0x 以防止音频与事件循环失真。", "Supports fine-grained 1.2x / 1.5x / 2.0x presets and live slider; safely capped at 5.0x to prevent timer/audio drift."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(String(format: "%.1fx", settings.defaultGameSpeed))
                            .font(.system(.title3, design: .monospaced).weight(.bold))
                            .foregroundStyle(Color.accentColor)
                    }

                    HStack(spacing: 8) {
                        ForEach(presets, id: \.self) { mult in
                            let selected = abs(settings.defaultGameSpeed - mult) < 0.05
                            Button(mult == 1.0 ? "1.0x" : String(format: "%.1fx", mult)) {
                                appState.applyLiveWebBoost(speed: mult)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(selected ? Color.accentColor : .primary)
                        }
                        Spacer()
                    }

                    Slider(
                        value: Binding(
                            get: { settings.defaultGameSpeed },
                            set: { appState.applyLiveWebBoost(speed: $0) }
                        ),
                        in: 0.5...5.0,
                        step: 0.1
                    )

                    Divider().opacity(0.35)

                    HStack {
                        Text(t("默认游戏音量", "Default Game Volume"))
                            .font(.callout.weight(.medium))
                        Spacer()
                        Text(settings.defaultStartMuted ? t("默认静音", "Muted") : "\(Int((settings.defaultGameVolume * 100).rounded()))%")
                            .font(.caption.monospaced())
                            .foregroundStyle(settings.defaultStartMuted ? .red : .secondary)
                    }

                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { settings.defaultGameVolume },
                                set: { appState.applyLiveWebBoost(volume: $0) }
                            ),
                            in: 0.0...1.0,
                            step: 0.05
                        )
                        Toggle(t("启动即静音", "Start Muted"), isOn: Binding(
                            get: { settings.defaultStartMuted },
                            set: { appState.applyLiveWebBoost(muted: $0) }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }
                }
            }

            settingsCard(title: t("画质超清增强 (HD Upscaling)", "HD Upscaling (Retina Crisp Display)"), symbol: "sparkles.tv") {
                let cap = MetalFXCapability.detect()
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text(cap.supportsMetalFXSpatial
                             ? t("Apple Silicon · MetalFX 硬件超分就绪", "Apple Silicon · MetalFX Hardware Ready")
                             : t("Intel · Metal FSR 1.0 硬件超分就绪", "Intel · Metal FSR 1.0 Hardware Ready"))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((cap.supportsMetalFXSpatial ? Color.green : Color.blue).opacity(0.18), in: Capsule())
                            .foregroundStyle(cap.supportsMetalFXSpatial ? .green : .blue)
                        Spacer()
                        Button {
                            appState.toggleHDUpscaler()
                        } label: {
                            Label(
                                appState.isUpscalerVisible
                                    ? t("关闭超清放大视口", "Close HD Upscale Viewport")
                                    : t("打开超清放大视口...", "Open HD Upscale Viewport..."),
                                systemImage: appState.isUpscalerVisible ? "checkmark.circle.fill" : "sparkles.tv"
                            )
                            .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(appState.isUpscalerVisible ? .accentColor : .primary)
                        .controlSize(.small)
                    }

                    Text(t(
                        "只需选择画面风格与视口大小，HakuPlay 会自动匹配最佳硬件管线：静止对白画面近 0% GPU 占用，超过 2 倍自动启用两级级联防伪影。",
                        "Zero-jargon HD scaling: automatically routes artwork or pixel games to the optimal Metal pipeline with ~0% idle GPU on static dialogue."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("开启画质超清增强", "Enable HD Upscaling"))
                                .font(.callout.weight(.medium))
                            Text(t("为所有内置引擎与独立超清视口 (⌥⌘U) 自动套用下方偏好设置。", "Applies your preferred visual style to built-in games and the standalone HD viewport (⌥⌘U)."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { settings.enableHDUpscaling },
                            set: { appState.applyHDUpscalingSettings(enabled: $0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider().opacity(0.35)

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(t("画面风格", "Visual Style"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 140, alignment: .leading)
                            Picker("", selection: Binding(
                                get: { settings.upscaleStyle },
                                set: { appState.applyHDUpscalingSettings(style: $0) }
                            )) {
                                ForEach(HDUpscaleStyle.allCases) { style in
                                    Text(style.localizedTitle(lang)).tag(style)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 220)
                        }
                        GridRow {
                            Text(t("超清视口默认尺寸", "Default Viewport Size"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Picker("", selection: Binding(
                                get: { settings.upscaleWindowPreset },
                                set: { appState.applyHDUpscalingSettings(preset: $0) }
                            )) {
                                ForEach(UpscaleWindowPreset.allCases) { preset in
                                    Text(preset.localizedTitle(lang)).tag(preset)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 220)
                        }
                    }

                    Text(settings.upscaleStyle.localizedDescription(lang))
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Divider().opacity(0.35)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t("启动外置游戏时自动打开超清放大视口", "Auto-open HD Viewport for external games"))
                                .font(.callout.weight(.medium))
                            Text(t("启动 Micro-Wine / KiriKiri / RPG Maker 等外置游戏窗口后自动捕捉并套用硬件超分（需屏幕录制权限）。", "Automatically attaches the hardware HD Upscale Viewport when launching Micro-Wine or native external game windows."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $settings.autoAttachUpscalerOnLaunch)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .disabled(!settings.enableHDUpscaling)
                    }
                    .opacity(settings.enableHDUpscaling ? 1.0 : 0.45)
                }
            }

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
                    Toggle("", isOn: $settings.autoSnapshotBeforeTrainer)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            settingsCard(title: t("全局快捷键与翻译中心", "Global Shortcuts & Translation"), symbol: "keyboard") {
                VStack(alignment: .leading, spacing: 10) {
                    shortcutRow(keys: "⇧⌘T", label: t("开关 Local OCR 悬浮翻译取景框", "Toggle Floating Local OCR Translation Overlay"))
                    shortcutRow(keys: "⌥⌘U", label: t("打开画质超清放大视口", "Open HD Upscale Viewport"))
                    shortcutRow(keys: "⌘O / ⇧⌘O", label: t("导入游戏文件夹或加密编码压缩包 (.zip/.7z/.rar)", "Import Game Folder or Shift-JIS/GBK Archive"))
                    shortcutRow(keys: "⌘,", label: t("打开 HakuPlay 设置中心", "Open HakuPlay Settings"))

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
        case .adHoc, .readOnlyBundle: .orange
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
