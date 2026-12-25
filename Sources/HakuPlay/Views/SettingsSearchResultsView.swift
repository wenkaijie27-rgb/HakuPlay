import HakuCore
import SwiftUI

struct SettingsSearchResultsView: View {
    @Environment(AppState.self) private var appState
    let query: String
    let onRequestResetAll: () -> Void
    let onRequestP12Export: () -> Void
    let onRequestP12Import: () -> Void

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        let visibleResults = SettingsSearchCatalog.search(query, includeAdvanced: true)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(t("搜索结果：\(visibleResults.count) 项（可直接在此处修改，支持 ⌘Z 撤回）", "\(visibleResults.count) matching setting(s) (edit inline · undo with ⌘Z)"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(t("清除搜索", "Clear Search")) {
                    appState.settingsSearchQuery = ""
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            if visibleResults.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text(t("未找到匹配的设置项", "No matching settings found"))
                        .font(.callout.weight(.medium))
                    Text(t("可尝试搜索：语言、签名、p12、权限、备份、恢复默认、倍速、静音、超清、Wine、DXMT、EasyRPG、mkxp、高级、日志", "Try: language, signing, p12, permission, backup, reset, speed, mute, upscale, Wine, DXMT, EasyRPG, mkxp, advanced, log"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ForEach(visibleResults) { item in
                    resultRow(for: item)
                }
            }
        }
        .background(
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                }
        )
    }

    @ViewBuilder
    private func resultRow(for item: SettingsSearchDescriptor) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.localizedTitle(lang))
                        .font(.callout.weight(.semibold))
                    Text(item.localizedCategory(lang))
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                        .foregroundStyle(.secondary)
                    if item.isAdvanced {
                        Text(t("高级", "Advanced"))
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.18), in: Capsule())
                            .foregroundStyle(.orange)
                    }
                }
                Text(item.localizedSubtitle(lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 10)

            inlineControl(for: item.id)

            Button {
                jumpTo(item: item)
            } label: {
                Image(systemName: "arrow.up.right.square")
                    .font(.callout)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(t("前往所在页面", "Go to containing view"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func inlineControl(for id: SettingsSearchItemID) -> some View {
        switch id {
        case .appLanguage:
            Menu {
                ForEach(AppLanguage.allCases) { option in
                    let active = appState.settings.appLanguage == option
                    Button((active ? "✓  " : "    ") + option.displayName) {
                        appState.recordSettingsChange(scope: .general, titleZh: "切换界面语言", titleEn: "Change Language", notifyInline: true) {
                            appState.setAppLanguage(option)
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.appLanguage.displayName)
            }
            .fixedSize()

        case .keepResidentInMenuBar:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.keepResidentInMenuBar },
                set: { val in
                    appState.recordSettingsChange(scope: .general, titleZh: "切换菜单栏常驻", titleEn: "Toggle Menu Bar Resident", notifyInline: true) {
                        appState.settings.keepResidentInMenuBar = val
                    }
                }
            ))

        case .autoCheckAppUpdates:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.autoCheckAppUpdates },
                set: { val in
                    appState.recordSettingsChange(scope: .general, titleZh: "切换自动检查更新", titleEn: "Toggle Auto-Check Updates", notifyInline: true) {
                        appState.settings.autoCheckAppUpdates = val
                    }
                }
            ))

        case .autoDownloadAppUpdates:
            HakuToggleSwitch(
                isOn: Binding(
                    get: { appState.settings.autoDownloadAppUpdates },
                    set: { val in
                        appState.recordSettingsChange(scope: .general, titleZh: "切换自动下载更新", titleEn: "Toggle Auto-Download Updates", notifyInline: true) {
                            appState.settings.autoDownloadAppUpdates = val
                        }
                    }
                ),
                isDisabled: !appState.settings.autoCheckAppUpdates
            )

        case .persistentSigning:
            if appState.localSigningManager.status.isPersistent {
                Button(t("重新校验", "Re-verify")) {
                    appState.localSigningManager.refreshSignatureStatus()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } else {
                Button(t("启用持久签名", "Enable Signing")) {
                    appState.applyPersistentLocalSigning()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

        case .signingP12Transfer:
            HStack(spacing: 6) {
                Button(t("导出 .p12...", "Export .p12..."), action: onRequestP12Export)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button(t("导入 .p12...", "Import .p12..."), action: onRequestP12Import)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

        case .screenRecordingPermission:
            Button(t("申请 / 打开", "Grant / Open")) {
                appState.permissionsManager.requestScreenRecording()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

        case .accessibilityPermission:
            Button(t("打开设置", "Open Settings")) {
                appState.permissionsManager.openAccessibilitySettings()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

        case .settingsBackup:
            HStack(spacing: 6) {
                Button(t("导出...", "Export...")) { appState.exportSettingsBackup(includeAPIKey: false) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button(t("恢复...", "Import...")) { appState.importSettingsBackup() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

        case .restoreAllDefaults:
            Button(t("恢复默认...", "Reset All..."), role: .destructive, action: onRequestResetAll)
                .buttonStyle(.bordered)
                .controlSize(.small)

        case .appearanceMode:
            Menu {
                ForEach(AppAppearanceMode.allCases) { mode in
                    let active = appState.settings.appAppearanceMode == mode
                    Button((active ? "✓  " : "    ") + mode.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换外观模式", titleEn: "Change Appearance", notifyInline: true) {
                            appState.settings.appAppearanceMode = mode
                            appState.applyAppearanceAndHoverStyle()
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.appAppearanceMode.localizedTitle(lang))
            }
            .fixedSize()

        case .buttonHoverStyle:
            Menu {
                ForEach(ButtonHoverStyle.allCases) { style in
                    let active = appState.settings.buttonHoverStyle == style
                    Button((active ? "✓  " : "    ") + style.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换按钮动效", titleEn: "Change Hover Style", notifyInline: true) {
                            appState.settings.buttonHoverStyle = style
                            appState.applyAppearanceAndHoverStyle()
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.buttonHoverStyle.localizedTitle(lang))
            }
            .fixedSize()

        case .telemetryOnlyWhenGaming:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.showTelemetryInMenuBarOnlyWhenGaming },
                set: { val in
                    appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换菜单栏指标显示策略", titleEn: "Toggle Gaming-Only Telemetry", notifyInline: true) {
                        appState.settings.showTelemetryInMenuBarOnlyWhenGaming = val
                        appState.notifyMenuBarPinsChanged()
                    }
                }
            ))

        case .popoverStudioJump, .sessionLayoutJump, .translationPageJump:
            Button(t("打开配置", "Open")) {
                jumpTo(item: SettingsSearchCatalog.allItems.first(where: { $0.id == id }))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

        case .defaultGameSpeed:
            HStack(spacing: 8) {
                Text(String(format: "%.1fx", appState.settings.defaultGameSpeed))
                    .font(.caption.monospaced().weight(.semibold))
                    .frame(width: 34)
                Slider(
                    value: Binding(
                        get: { appState.settings.defaultGameSpeed },
                        set: { val in
                            appState.recordSettingsChange(scope: .gameplayAndBoost, coalesceKey: "defaultSpeed", titleZh: "调整默认倍速", titleEn: "Adjust Default Speed", notifyInline: true) {
                                appState.applyLiveWebBoost(speed: val)
                            }
                        }
                    ),
                    in: 0.5...5.0,
                    step: 0.1
                )
                .frame(width: 120)
            }

        case .defaultGameVolume:
            HStack(spacing: 8) {
                Text("\(Int((appState.settings.defaultGameVolume * 100).rounded()))%")
                    .font(.caption.monospaced().weight(.semibold))
                    .frame(width: 36)
                Slider(
                    value: Binding(
                        get: { appState.settings.defaultGameVolume },
                        set: { val in
                            appState.recordSettingsChange(scope: .gameplayAndBoost, coalesceKey: "defaultVolume", titleZh: "调整默认音量", titleEn: "Adjust Default Volume", notifyInline: true) {
                                appState.applyLiveWebBoost(volume: val)
                            }
                        }
                    ),
                    in: 0.0...1.0,
                    step: 0.05
                )
                .frame(width: 120)
            }

        case .defaultStartMuted:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.defaultStartMuted },
                set: { val in
                    appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认静音", titleEn: "Toggle Default Mute", notifyInline: true) {
                        appState.applyLiveWebBoost(muted: val)
                    }
                }
            ))

        case .enhancementMode:
            Menu {
                let current = appState.settings.enhancementMode ?? .original
                ForEach(EnhancementMode.allCases) { mode in
                    let active = current == mode
                    Button((active ? "✓  " : "    ") + mode.title(lang)) {
                        appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换默认画面增强", titleEn: "Change Enhancement Mode", notifyInline: true) {
                            appState.settings.enhancementMode = mode
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text((appState.settings.enhancementMode ?? .original).title(lang, short: true))
            }
            .fixedSize()

        case .enhancementLimit:
            Menu {
                ForEach(EnhancementLimit.allCases, id: \.self) { lim in
                    let active = appState.settings.enhancementLimit == lim
                    Button((active ? "✓  " : "    ") + lim.title(lang)) {
                        appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "调整增强处理上限", titleEn: "Change Enhancement Limit", notifyInline: true) {
                            appState.settings.enhancementLimit = lim
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.enhancementLimit.title(lang))
            }
            .fixedSize()

        case .autoSnapshotBeforeTrainer:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.autoSnapshotBeforeTrainer },
                set: { val in
                    appState.recordSettingsChange(scope: .gameplayAndBoost, titleZh: "切换修改器自动快照", titleEn: "Toggle Auto-Snapshot", notifyInline: true) {
                        appState.settings.autoSnapshotBeforeTrainer = val
                    }
                }
            ))

        case .wineGraphicsBackend:
            Menu {
                ForEach(WineGraphicsBackend.allCases) { opt in
                    let active = appState.settings.runtimeDefaults.wineGraphicsBackend == opt
                    Button((active ? "✓  " : "    ") + opt.localizedDisplayName(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Wine 图形后端", titleEn: "Change Default Wine Graphics", notifyInline: true) {
                            appState.settings.runtimeDefaults.wineGraphicsBackend = opt
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.runtimeDefaults.wineGraphicsBackend.localizedDisplayName(lang))
            }
            .fixedSize()

        case .winePrefixMode:
            Menu {
                ForEach(WinePrefixMode.allCases) { opt in
                    let active = appState.settings.runtimeDefaults.winePrefixMode == opt
                    Button((active ? "✓  " : "    ") + opt.localizedDisplayName(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Wine 容器模式", titleEn: "Change Default Wine Prefix", notifyInline: true) {
                            appState.settings.runtimeDefaults.winePrefixMode = opt
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.runtimeDefaults.winePrefixMode.localizedDisplayName(lang))
            }
            .fixedSize()

        case .wineWindowsVersion:
            Menu {
                ForEach(WineWindowsVersion.allCases) { ver in
                    let active = appState.settings.runtimeDefaults.wineWindowsVersion == ver
                    Button((active ? "✓  " : "    ") + ver.localizedDisplayName(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Windows 版本", titleEn: "Change Default Windows Version", notifyInline: true) {
                            appState.settings.runtimeDefaults.wineWindowsVersion = ver
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.runtimeDefaults.wineWindowsVersion.localizedDisplayName(lang))
            }
            .fixedSize()

        case .wineMouseWarpOverride:
            Menu {
                ForEach([WineMouseWarpOverride.disable, .force], id: \.self) { warp in
                    let active = appState.settings.runtimeDefaults.wineMouseWarpOverride == warp
                    Button((active ? "✓  " : "    ") + warp.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认指针回中", titleEn: "Change Default Mouse Warp", notifyInline: true) {
                            appState.settings.runtimeDefaults.wineMouseWarpOverride = warp
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.settings.runtimeDefaults.wineMouseWarpOverride.localizedTitle(lang))
            }
            .fixedSize()

        case .wineEnableESync:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.wineEnableESync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 ESync", titleEn: "Toggle Default ESync", notifyInline: true) {
                        appState.settings.runtimeDefaults.wineEnableESync = val
                    }
                }
            ))

        case .wineEnableRetinaMode:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.wineEnableRetinaMode },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 Retina HiDPI", titleEn: "Toggle Default Retina", notifyInline: true) {
                        appState.settings.runtimeDefaults.wineEnableRetinaMode = val
                    }
                }
            ))

        case .easyRPGPauseOnFocusLost:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG 失焦暂停", titleEn: "Toggle EasyRPG Pause Unfocused", notifyInline: true) {
                        appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost = val
                    }
                }
            ))

        case .easyRPGVSync:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.easyRPGVSync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG VSync", titleEn: "Toggle EasyRPG VSync", notifyInline: true) {
                        appState.settings.runtimeDefaults.easyRPGVSync = val
                    }
                }
            ))

        case .mkxpZSmoothScaling:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.mkxpZSmoothScaling },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 平滑采样", titleEn: "Toggle mkxp-z Smooth", notifyInline: true) {
                        appState.settings.runtimeDefaults.mkxpZSmoothScaling = val
                    }
                }
            ))

        case .mkxpZVSync:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.mkxpZVSync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z VSync", titleEn: "Toggle mkxp-z VSync", notifyInline: true) {
                        appState.settings.runtimeDefaults.mkxpZVSync = val
                    }
                }
            ))

        case .mkxpZFixedAspectRatio:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.mkxpZFixedAspectRatio },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 锁比例", titleEn: "Toggle mkxp-z Aspect Ratio", notifyInline: true) {
                        appState.settings.runtimeDefaults.mkxpZFixedAspectRatio = val
                    }
                }
            ))

        case .onlineTranslationEngine:
            Menu {
                ForEach(OnlineTranslationEngine.allCases) { eng in
                    let active = appState.translationSettings.engine == eng
                    Button((active ? "✓  " : "    ") + eng.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .translationAndOCR, titleZh: "切换在线实时翻译引擎", titleEn: "Change Live Translation Engine", notifyInline: true) {
                            appState.translationSettings.engine = eng
                        }
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(appState.translationSettings.engine.localizedShortBadge(lang))
            }
            .fixedSize()

        case .liveTranslationFallback:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.translationSettings.enableLiveOCRTranslation },
                set: { val in
                    appState.recordSettingsChange(scope: .translationAndOCR, titleZh: "切换 OCR 自动实时翻译", titleEn: "Toggle Live OCR Translation", notifyInline: true) {
                        appState.translationSettings.enableLiveOCRTranslation = val
                        if appState.translationSettings.engine == .customOpenAI {
                            appState.translationSettings.enableLiveFallback = val
                        }
                    }
                }
            ))

        case .showAdvancedDeveloperTools:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.showAdvancedDeveloperTools },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换单游戏开发者字段显示", titleEn: "Toggle Custom Env & UserJS", notifyInline: true) {
                        appState.settings.showAdvancedDeveloperTools = val
                    }
                }
            ))

        case .diagnosticsFolder:
            Button(t("打开目录", "Open Folder")) {
                appState.revealDiagnosticsFolderInFinder()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

        case .diagnosticLogRetention:
            Menu {
                ForEach([3, 5, 10, 20, 50], id: \.self) { count in
                    let active = appState.settings.diagnosticLogMaxSessionsPerGame == count
                    Button((active ? "✓  " : "    ") + t("每款游戏 \(count) 条", "\(count) per game")) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改每游戏日志保留条数", titleEn: "Change Per-Game Log Limit", notifyInline: true) {
                            appState.settings.diagnosticLogMaxSessionsPerGame = count
                        }
                        appState.syncDiagnosticRetentionPolicy()
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            } label: {
                Text(t("\(appState.settings.diagnosticLogMaxSessionsPerGame) 条/游戏", "\(appState.settings.diagnosticLogMaxSessionsPerGame)/game"))
            }
            .fixedSize()

        case .webMissingImageGuard:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.webEnableMissingImageGuard },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 WebRuntime 缺失图守卫", titleEn: "Toggle Missing-Image Guard", notifyInline: true) {
                        appState.settings.runtimeDefaults.webEnableMissingImageGuard = val
                    }
                }
            ))

        case .webAudioSiblingFallback:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.webEnableAudioSiblingFallback },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 WebRuntime 音频回退", titleEn: "Toggle Audio Fallback", notifyInline: true) {
                        appState.settings.runtimeDefaults.webEnableAudioSiblingFallback = val
                    }
                }
            ))

        case .easyRPGDisableAudio:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.easyRPGDisableAudio },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG 禁用音频", titleEn: "Toggle EasyRPG No-Audio", notifyInline: true) {
                        appState.settings.runtimeDefaults.easyRPGDisableAudio = val
                    }
                }
            ))

        case .mkxpZFrameSkip:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.mkxpZFrameSkip },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 跳帧", titleEn: "Toggle mkxp-z Frame Skip", notifyInline: true) {
                        appState.settings.runtimeDefaults.mkxpZFrameSkip = val
                    }
                }
            ))

        case .mkxpZSolidFonts:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.mkxpZSolidFonts },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 实心字体", titleEn: "Toggle mkxp-z Solid Fonts", notifyInline: true) {
                        appState.settings.runtimeDefaults.mkxpZSolidFonts = val
                    }
                }
            ))

        case .kirikiriHighDPI:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.kirikiriHighDPI },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 KirikiriSDL2 HiDPI", titleEn: "Toggle KirikiriSDL2 HiDPI", notifyInline: true) {
                        appState.settings.runtimeDefaults.kirikiriHighDPI = val
                    }
                }
            ))

        case .onscripterFontOutline:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.onscripterRenderFontOutline },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 ONScripter 字体描边", titleEn: "Toggle ONScripter Outline", notifyInline: true) {
                        appState.settings.runtimeDefaults.onscripterRenderFontOutline = val
                    }
                }
            ))

        case .nwjsIsolateProfile:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.nwjsIsolateUserDataDir },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 NW.js Profile 隔离", titleEn: "Toggle NW.js Isolation", notifyInline: true) {
                        appState.settings.runtimeDefaults.nwjsIsolateUserDataDir = val
                    }
                }
            ))

        case .nwjsDisableGPU:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.runtimeDefaults.nwjsDisableGPU },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 NW.js 禁用 GPU", titleEn: "Toggle NW.js Disable GPU", notifyInline: true) {
                        appState.settings.runtimeDefaults.nwjsDisableGPU = val
                    }
                }
            ))

        case .aiPromptStudio:
            Button(t("打开 AI 排障助手", "Open Troubleshooter")) {
                appState.openAIStudio(.diagnosticsLLM)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

        case .aiFixPatchImport:
            Button(t("前往导入...", "Open Troubleshooter...")) {
                appState.openAIStudio(.diagnosticsLLM)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

        case .localMCPServer:
            HakuToggleSwitch(isOn: Binding(
                get: { appState.settings.enableLocalMCPServer },
                set: { val in
                    appState.recordSettingsChange(scope: .general, titleZh: "切换本地 MCP 调试服务", titleEn: "Toggle Local MCP Server", notifyInline: true) {
                        appState.settings.enableLocalMCPServer = val
                    }
                    appState.syncLocalMCPServerState()
                }
            ))
        }
    }

    private func jumpTo(item: SettingsSearchDescriptor?) {
        guard let item else { return }
        appState.settingsSearchQuery = ""
        if item.id == .aiPromptStudio || item.id == .aiFixPatchImport {
            appState.openAIStudio(.diagnosticsLLM)
            return
        }
        if let tab = SettingsTab(rawValue: item.targetSection) {
            let anchor = item.id.scrollAnchorID
            if tab == .advancedRuntimes && anchor.hasPrefix("engine-") {
                appState.selectedAdvancedEngineID = String(anchor.dropFirst("engine-".count))
            }
            appState.pendingSettingsScrollTarget = anchor
            appState.selectedSettingsTab = tab
            if tab == .menuBarPopover {
                appState.syncPopoverStudioFromSettings(force: true)
            }
        }
    }
}
