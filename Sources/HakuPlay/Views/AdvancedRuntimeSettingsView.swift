import HakuCore
import SwiftUI

private enum AdvancedEngineSelection: String, CaseIterable, Identifiable {
    case wkWebView
    case microWine
    case mkxpZ
    case easyRPG
    case kirikiriSDL2
    case onscripterYuri
    case ruffle
    case renpySDK
    case nwjs

    var id: String { rawValue }

    var label: String {
        switch self {
        case .wkWebView: return "WebRuntime"
        case .microWine: return "Micro-Wine"
        case .mkxpZ: return "mkxp-z"
        case .easyRPG: return "EasyRPG"
        case .kirikiriSDL2: return "KirikiriSDL2"
        case .onscripterYuri: return "ONScripter"
        case .ruffle: return "Ruffle"
        case .renpySDK: return "Ren'Py"
        case .nwjs: return "NW.js"
        }
    }

    var scope: RuntimeSettingScope {
        switch self {
        case .microWine: return .containerPrefix
        default: return .perGameProcess
        }
    }

    func concurrencySummary(_ lang: AppLanguage) -> String {
        switch self {
        case .wkWebView:
            return L10n.t("每个游戏使用独立 WKWebView 实例与独立存档目录，双开完全隔离。", "Each game runs in its own WKWebView instance & isolated save directory.", lang)
        case .microWine:
            return L10n.t("独立容器 (game-<UUID>) 100% 隔离；共享容器下并发运行会共享注册表。", "Isolated prefix (game-<UUID>) is 100% isolated; shared prefix shares registry.", lang)
        case .mkxpZ:
            return L10n.t("已启用 APFS CoW 每游戏独立启动代理与专属 mkxp.json，双开零竞态。", "Uses per-game APFS CoW launcher & isolated mkxp.json with zero race.", lang)
        case .easyRPG:
            return L10n.t("全部参数为进程级 CLI 标志，多游戏并发互不影响。", "All settings are process-level CLI flags with full concurrency isolation.", lang)
        case .kirikiriSDL2:
            return L10n.t("全部参数为进程级 SDL 环境变量，多游戏并发互不影响。", "All settings are process-level SDL environment variables.", lang)
        case .onscripterYuri:
            return L10n.t("全部参数为进程级 CLI 标志，多游戏并发互不影响。", "All settings are process-level CLI flags with full concurrency isolation.", lang)
        case .ruffle:
            return L10n.t("全部参数为进程级 CLI 标志，多游戏并发互不影响。", "All settings are process-level CLI flags with full concurrency isolation.", lang)
        case .renpySDK:
            return L10n.t("全部参数为进程级 RENPY_* 环境变量，多游戏并发互不影响。", "All settings are process-level RENPY_* environment variables.", lang)
        case .nwjs:
            return L10n.t("默认自动分配每游戏独立 --user-data-dir，防止 Chromium Profile 锁冲突。", "Assigns isolated --user-data-dir per game by default to avoid profile locks.", lang)
        }
    }
}

@MainActor
private final class AdvancedEngineUIModel: ObservableObject {
    @Published var selected: AdvancedEngineSelection = .wkWebView
}

struct AdvancedRuntimeSettingsView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var ui = AdvancedEngineUIModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(t("高级引擎默认设置（Safari 模式）", "Advanced Engine Defaults"))
                    .font(.headline)
                Text(t(
                    "像 Safari 的高级设置一样，普通玩家无需调整即可流畅游玩。这里修改的是全局默认基线；单款游戏可在「游戏配置」中使用三态覆盖（继承全局 / 强制开启 / 明确关闭），所有改动均可按 ⌘Z 撤回。",
                    "Like Safari's Advanced tab, most players never need to touch these. Changes set the global baseline; individual games can override them with tri-state controls, and every edit is undoable with ⌘Z."
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            // Runtime pill selector with visible selection marker
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(AdvancedEngineSelection.allCases) { item in
                        let selected = ui.selected == item
                        Button {
                            ui.selected = item
                        } label: {
                            HStack(spacing: 5) {
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 10))
                                }
                                Text(item.label)
                                    .font(.caption.weight(selected ? .semibold : .medium))
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 28)
                            .foregroundStyle(selected ? .black : .primary)
                            .background(
                                selected ? Color.accentColor : Color.primary.opacity(0.06),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }

            // Selected runtime card
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(ui.selected.label)
                        .font(.title3.weight(.semibold))
                    Text(ui.selected.scope.localizedBadge(lang))
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((ui.selected.scope == .containerPrefix ? Color.orange : Color.green).opacity(0.16), in: Capsule())
                        .foregroundStyle(ui.selected.scope == .containerPrefix ? .orange : .green)
                    Spacer()
                    Button(t("恢复本引擎默认", "Reset Engine Defaults")) {
                        resetCurrentEngineDefaults(ui.selected)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Text(ui.selected.concurrencySummary(lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Divider().opacity(0.35)

                engineControls(for: ui.selected)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .id("engine-\(ui.selected.rawValue)")
        }
        .onAppear {
            applyPendingEngineSelection()
        }
        .onChange(of: appState.selectedAdvancedEngineID) { _, _ in
            applyPendingEngineSelection()
        }
    }

    private func applyPendingEngineSelection() {
        if let raw = appState.selectedAdvancedEngineID,
           let matched = AdvancedEngineSelection(rawValue: raw) {
            ui.selected = matched
            appState.selectedAdvancedEngineID = nil
        }
    }

    @ViewBuilder
    private func engineControls(for engine: AdvancedEngineSelection) -> some View {
        switch engine {
        case .wkWebView:
            toggleRow(
                title: t("缺失图片透明守卫 (Asset Guard)", "Missing-Image Guard (1×1 Transparent PNG)"),
                subtitle: t("当老插件引用了不存在的 img/*.png 时自动返回透明占位图，避免 Loading Error 阻断启动。", "Substitutes a 1×1 transparent PNG for missing img/ references so stale preloaders never halt boot."),
                get: { appState.settings.runtimeDefaults.webEnableMissingImageGuard },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 WebRuntime 缺失图守卫", titleEn: "Toggle Missing-Image Guard") {
                        appState.settings.runtimeDefaults.webEnableMissingImageGuard = val
                    }
                }
            )
            Divider().opacity(0.25)
            toggleRow(
                title: t("音频格式双向回退 (.ogg ↔ .m4a)", "Bidirectional Audio Fallback (.ogg ↔ .m4a)"),
                subtitle: t("请求 .m4a 或 .ogg 缺失时自动查找同目录兼容音频文件，保证 MV/MZ 音乐正常播放。", "Automatically serves sibling .ogg/.m4a/.mp3/.wav/.opus audio when the requested extension is missing."),
                get: { appState.settings.runtimeDefaults.webEnableAudioSiblingFallback },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 WebRuntime 音频回退", titleEn: "Toggle Audio Sibling Fallback") {
                        appState.settings.runtimeDefaults.webEnableAudioSiblingFallback = val
                    }
                }
            )

        case .microWine:
            menuRow(
                title: t("默认图形后端", "Default Graphics Backend"),
                currentLabel: appState.settings.runtimeDefaults.wineGraphicsBackend.localizedDisplayName(lang)
            ) {
                ForEach(WineGraphicsBackend.allCases) { opt in
                    let active = appState.settings.runtimeDefaults.wineGraphicsBackend == opt
                    Button((active ? "✓  " : "    ") + opt.localizedDisplayName(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Wine 图形后端", titleEn: "Change Wine Graphics Backend") {
                            appState.settings.runtimeDefaults.wineGraphicsBackend = opt
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            menuRow(
                title: t("默认容器模式", "Default Container Mode"),
                currentLabel: appState.settings.runtimeDefaults.winePrefixMode.localizedDisplayName(lang)
            ) {
                ForEach(WinePrefixMode.allCases) { opt in
                    let active = appState.settings.runtimeDefaults.winePrefixMode == opt
                    Button((active ? "✓  " : "    ") + opt.localizedDisplayName(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Wine 容器模式", titleEn: "Change Wine Container Mode") {
                            appState.settings.runtimeDefaults.winePrefixMode = opt
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            menuRow(
                title: t("默认 Windows 版本", "Default Windows Version"),
                currentLabel: appState.settings.runtimeDefaults.wineWindowsVersion.localizedDisplayName(lang)
            ) {
                ForEach(WineWindowsVersion.allCases) { ver in
                    let active = appState.settings.runtimeDefaults.wineWindowsVersion == ver
                    Button((active ? "✓  " : "    ") + ver.localizedDisplayName(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认 Windows 版本", titleEn: "Change Windows Version") {
                            appState.settings.runtimeDefaults.wineWindowsVersion = ver
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            menuRow(
                title: t("默认指针回中 (MouseWarpOverride)", "Default Mouse Warp"),
                currentLabel: appState.settings.runtimeDefaults.wineMouseWarpOverride.localizedTitle(lang)
            ) {
                ForEach([WineMouseWarpOverride.disable, .force], id: \.self) { warp in
                    let active = appState.settings.runtimeDefaults.wineMouseWarpOverride == warp
                    Button((active ? "✓  " : "    ") + warp.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改默认指针回中", titleEn: "Change Mouse Warp") {
                            appState.settings.runtimeDefaults.wineMouseWarpOverride = warp
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            Divider().opacity(0.25)
            toggleRow(
                title: "ESync (WINEESYNC)",
                subtitle: t("提升多线程游戏性能；如个别老游戏卡死可关闭。", "Boosts multithreaded games; disable if an older title deadlocks."),
                get: { appState.settings.runtimeDefaults.wineEnableESync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 ESync", titleEn: "Toggle ESync") {
                        appState.settings.runtimeDefaults.wineEnableESync = val
                    }
                }
            )
            toggleRow(
                title: "Retina HiDPI",
                subtitle: t("开启高分屏渲染（容器级注册表设置）。", "Enable high-DPI Retina scaling (container registry setting)."),
                get: { appState.settings.runtimeDefaults.wineEnableRetinaMode },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换默认 Retina HiDPI", titleEn: "Toggle Retina HiDPI") {
                        appState.settings.runtimeDefaults.wineEnableRetinaMode = val
                    }
                }
            )

        case .mkxpZ:
            toggleRow(
                title: t("平滑缩放采样 (smoothScaling)", "Smooth Scaling (smoothScaling)"),
                subtitle: t("启用双线性过滤让低分像素立绘更柔顺。", "Applies bilinear smoothing when scaling RGSS games."),
                get: { appState.settings.runtimeDefaults.mkxpZSmoothScaling },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 平滑采样", titleEn: "Toggle mkxp-z Smooth") {
                        appState.settings.runtimeDefaults.mkxpZSmoothScaling = val
                    }
                }
            )
            toggleRow(
                title: t("垂直同步 (vsync)", "VSync (vsync)"),
                subtitle: t("减少画面撕裂。", "Prevents frame tearing."),
                get: { appState.settings.runtimeDefaults.mkxpZVSync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z VSync", titleEn: "Toggle mkxp-z VSync") {
                        appState.settings.runtimeDefaults.mkxpZVSync = val
                    }
                }
            )
            toggleRow(
                title: t("锁定纵横比 (fixedAspectRatio)", "Fixed Aspect Ratio"),
                subtitle: t("窗口缩放时保持原始比例不拉伸。", "Preserves aspect ratio when resizing the window."),
                get: { appState.settings.runtimeDefaults.mkxpZFixedAspectRatio },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 锁比例", titleEn: "Toggle mkxp-z Aspect") {
                        appState.settings.runtimeDefaults.mkxpZFixedAspectRatio = val
                    }
                }
            )
            toggleRow(
                title: t("允许跳帧 (frameSkip)", "Frame Skip (frameSkip)"),
                subtitle: t("在低性能设备上优先保证逻辑速度不拖慢。", "Skips rendering frames under heavy load to keep timing smooth."),
                get: { appState.settings.runtimeDefaults.mkxpZFrameSkip },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 跳帧", titleEn: "Toggle mkxp-z Frame Skip") {
                        appState.settings.runtimeDefaults.mkxpZFrameSkip = val
                    }
                }
            )
            toggleRow(
                title: t("实心字体渲染 (solidFonts)", "Solid Fonts (solidFonts)"),
                subtitle: t("关闭字体边缘半透明抗锯齿，提升部分老中文像素字体锐度。", "Disables font alpha smoothing for sharper bitmap-style text."),
                get: { appState.settings.runtimeDefaults.mkxpZSolidFonts },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 mkxp-z 实心字体", titleEn: "Toggle mkxp-z Solid Fonts") {
                        appState.settings.runtimeDefaults.mkxpZSolidFonts = val
                    }
                }
            )

        case .easyRPG:
            toggleRow(
                title: t("失焦自动暂停 (--pause-focus-lost)", "Pause on Focus Lost (--pause-focus-lost)"),
                subtitle: t("切换窗口后自动暂停游戏。", "Pauses RPG Maker 2000/2003 when window loses focus."),
                get: { appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG 失焦暂停", titleEn: "Toggle EasyRPG Pause") {
                        appState.settings.runtimeDefaults.easyRPGPauseOnFocusLost = val
                    }
                }
            )
            toggleRow(
                title: t("垂直同步 (VSync)", "VSync"),
                subtitle: t("默认开启避免撕裂。", "Enabled by default to prevent tearing."),
                get: { appState.settings.runtimeDefaults.easyRPGVSync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG VSync", titleEn: "Toggle EasyRPG VSync") {
                        appState.settings.runtimeDefaults.easyRPGVSync = val
                    }
                }
            )
            toggleRow(
                title: t("静音排障模式 (--no-audio)", "Troubleshooting: Disable Audio (--no-audio)"),
                subtitle: t("仅在排查音频驱动崩溃时临时启用。", "Use only when troubleshooting audio crashes."),
                get: { appState.settings.runtimeDefaults.easyRPGDisableAudio },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 EasyRPG 禁用音频", titleEn: "Toggle EasyRPG No-Audio") {
                        appState.settings.runtimeDefaults.easyRPGDisableAudio = val
                    }
                }
            )

        case .kirikiriSDL2:
            menuRow(
                title: t("SDL 渲染后端 (SDL_RENDER_DRIVER)", "SDL Renderer Driver"),
                currentLabel: appState.settings.runtimeDefaults.kirikiriRenderer.isEmpty ? t("自动 (Auto)", "Auto") : appState.settings.runtimeDefaults.kirikiriRenderer
            ) {
                ForEach(["", "metal", "opengl", "software"], id: \.self) { drv in
                    let active = appState.settings.runtimeDefaults.kirikiriRenderer == drv
                    let label = drv.isEmpty ? t("自动 (Auto)", "Auto") : drv
                    Button((active ? "✓  " : "    ") + label) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 KirikiriSDL2 渲染器", titleEn: "Change KirikiriSDL2 Renderer") {
                            appState.settings.runtimeDefaults.kirikiriRenderer = drv
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            toggleRow(
                title: t("启用 Retina HiDPI 缩放", "Enable Retina HiDPI Scaling"),
                subtitle: t("关闭时会向 SDL 注入 SDL_VIDEO_HIGHDPI_DISABLED=1（适合部分 2D 位图发虚情况）。", "When off, sets SDL_VIDEO_HIGHDPI_DISABLED=1."),
                get: { appState.settings.runtimeDefaults.kirikiriHighDPI },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 KirikiriSDL2 HiDPI", titleEn: "Toggle KirikiriSDL2 HiDPI") {
                        appState.settings.runtimeDefaults.kirikiriHighDPI = val
                    }
                }
            )

        case .onscripterYuri:
            toggleRow(
                title: t("字体描边 (--render-font-outline)", "Font Outline (--render-font-outline)"),
                subtitle: t("改善浅色背景上的对白文字可读性。", "Improves text readability over bright scenes."),
                get: { appState.settings.runtimeDefaults.onscripterRenderFontOutline },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 ONScripter 字体描边", titleEn: "Toggle ONScripter Outline") {
                        appState.settings.runtimeDefaults.onscripterRenderFontOutline = val
                    }
                }
            )
            toggleRow(
                title: t("滚轮向下推进剧情 (--enable-wheeldown-advance)", "Wheel-down Advance"),
                subtitle: t("向下滚动鼠标滚轮等同于点击推进文本。", "Allows advancing dialogue with mouse wheel down."),
                get: { appState.settings.runtimeDefaults.onscripterWheelDownAdvance },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 ONScripter 滚轮推进", titleEn: "Toggle ONScripter Wheel") {
                        appState.settings.runtimeDefaults.onscripterWheelDownAdvance = val
                    }
                }
            )
            toggleRow(
                title: t("排障：默认跳过视频 (--no-video)", "Troubleshooting: Skip Video (--no-video)"),
                subtitle: t("若遇视频解码崩溃可在单游戏或此处开启。", "Skips video playback to bypass decoder crashes."),
                get: { appState.settings.runtimeDefaults.onscripterDisableVideo },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 ONScripter 跳过视频", titleEn: "Toggle ONScripter Skip Video") {
                        appState.settings.runtimeDefaults.onscripterDisableVideo = val
                    }
                }
            )

        case .ruffle:
            menuRow(
                title: t("默认舞台画质 (--quality)", "Default Stage Quality"),
                currentLabel: appState.settings.runtimeDefaults.ruffleQuality?.localizedTitle(lang) ?? t("默认 (Auto)", "Auto")
            ) {
                Button((appState.settings.runtimeDefaults.ruffleQuality == nil ? "✓  " : "    ") + t("默认 (Auto)", "Auto")) {
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ruffle 画质", titleEn: "Change Ruffle Quality") {
                        appState.settings.runtimeDefaults.ruffleQuality = nil
                    }
                }
                ForEach(RuffleQuality.allCases) { q in
                    let active = appState.settings.runtimeDefaults.ruffleQuality == q
                    Button((active ? "✓  " : "    ") + q.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ruffle 画质", titleEn: "Change Ruffle Quality") {
                            appState.settings.runtimeDefaults.ruffleQuality = q
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            menuRow(
                title: t("默认缩放方式 (--scale)", "Default Scale Mode"),
                currentLabel: appState.settings.runtimeDefaults.ruffleScaleMode?.localizedTitle(lang) ?? t("默认 (Auto)", "Auto")
            ) {
                Button((appState.settings.runtimeDefaults.ruffleScaleMode == nil ? "✓  " : "    ") + t("默认 (Auto)", "Auto")) {
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ruffle 缩放方式", titleEn: "Change Ruffle Scale") {
                        appState.settings.runtimeDefaults.ruffleScaleMode = nil
                    }
                }
                ForEach(RuffleScaleMode.allCases) { s in
                    let active = appState.settings.runtimeDefaults.ruffleScaleMode == s
                    Button((active ? "✓  " : "    ") + s.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ruffle 缩放方式", titleEn: "Change Ruffle Scale") {
                            appState.settings.runtimeDefaults.ruffleScaleMode = s
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            menuRow(
                title: t("默认 GPU 偏好 (--power)", "Default GPU Power"),
                currentLabel: appState.settings.runtimeDefaults.rufflePowerPreference?.localizedTitle(lang) ?? t("默认 (Auto)", "Auto")
            ) {
                Button((appState.settings.runtimeDefaults.rufflePowerPreference == nil ? "✓  " : "    ") + t("默认 (Auto)", "Auto")) {
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ruffle GPU 偏好", titleEn: "Change Ruffle Power") {
                        appState.settings.runtimeDefaults.rufflePowerPreference = nil
                    }
                }
                ForEach(RufflePowerPreference.allCases) { p in
                    let active = appState.settings.runtimeDefaults.rufflePowerPreference == p
                    Button((active ? "✓  " : "    ") + p.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ruffle GPU 偏好", titleEn: "Change Ruffle Power") {
                            appState.settings.runtimeDefaults.rufflePowerPreference = p
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }

        case .renpySDK:
            menuRow(
                title: t("默认渲染器 (RENPY_RENDERER)", "Default Renderer"),
                currentLabel: appState.settings.runtimeDefaults.renpyRenderer?.localizedTitle(lang) ?? t("自动默认 (Auto)", "Auto")
            ) {
                Button((appState.settings.runtimeDefaults.renpyRenderer == nil ? "✓  " : "    ") + t("自动默认 (Auto)", "Auto")) {
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ren'Py 渲染器", titleEn: "Change Ren'Py Renderer") {
                        appState.settings.runtimeDefaults.renpyRenderer = nil
                    }
                }
                ForEach(RenpyRenderer.allCases) { r in
                    let active = appState.settings.runtimeDefaults.renpyRenderer == r
                    Button((active ? "✓  " : "    ") + r.localizedTitle(lang)) {
                        appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "修改 Ren'Py 渲染器", titleEn: "Change Ren'Py Renderer") {
                            appState.settings.runtimeDefaults.renpyRenderer = r
                        }
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            toggleRow(
                title: t("OpenGL 垂直同步 (RENPY_GL_VSYNC)", "OpenGL VSync (RENPY_GL_VSYNC)"),
                subtitle: t("关闭后可减少部分高刷屏或虚拟机下的输入延迟。", "Disabling may reduce latency on some high-refresh displays."),
                get: { appState.settings.runtimeDefaults.renpyGLVSync },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 Ren'Py VSync", titleEn: "Toggle Ren'Py VSync") {
                        appState.settings.runtimeDefaults.renpyGLVSync = val
                    }
                }
            )

        case .nwjs:
            toggleRow(
                title: t("每游戏独立 Profile (--user-data-dir)", "Isolate Profile per Game (--user-data-dir)"),
                subtitle: t("强烈建议开启：防止双开两款 NW.js 游戏时互相抢锁崩溃。", "Strongly recommended: prevents profile lock conflicts when running two NW.js games."),
                get: { appState.settings.runtimeDefaults.nwjsIsolateUserDataDir },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 NW.js Profile 隔离", titleEn: "Toggle NW.js Isolation") {
                        appState.settings.runtimeDefaults.nwjsIsolateUserDataDir = val
                    }
                }
            )
            toggleRow(
                title: t("忽略 GPU 黑名单 (--ignore-gpu-blocklist)", "Ignore GPU Blocklist"),
                subtitle: t("帮助旧款 Intel 核显正常启用 WebGL 硬件加速。", "Enables WebGL acceleration on older Intel GPUs."),
                get: { appState.settings.runtimeDefaults.nwjsIgnoreGPUBlocklist },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 NW.js GPU 黑名单策略", titleEn: "Toggle NW.js GPU Blocklist") {
                        appState.settings.runtimeDefaults.nwjsIgnoreGPUBlocklist = val
                    }
                }
            )
            toggleRow(
                title: t("禁用硬件 GPU (--disable-gpu)", "Disable Hardware GPU (--disable-gpu)"),
                subtitle: t("仅在黑屏/花屏排障时开启，优先级高于忽略黑名单。", "Use only for black-screen or artifact troubleshooting."),
                get: { appState.settings.runtimeDefaults.nwjsDisableGPU },
                set: { val in
                    appState.recordSettingsChange(scope: .advancedRuntime, titleZh: "切换 NW.js 禁用 GPU", titleEn: "Toggle NW.js Disable GPU") {
                        appState.settings.runtimeDefaults.nwjsDisableGPU = val
                    }
                }
            )
        }
    }

    private func resetCurrentEngineDefaults(_ engine: AdvancedEngineSelection) {
        let base = GlobalRuntimeDefaults()
        appState.recordSettingsChange(
            scope: .advancedRuntime,
            titleZh: "恢复 \(engine.label) 默认设置",
            titleEn: "Reset \(engine.label) defaults"
        ) {
            var d = appState.settings.runtimeDefaults
            switch engine {
            case .wkWebView:
                d.webEnableMissingImageGuard = base.webEnableMissingImageGuard
                d.webEnableAudioSiblingFallback = base.webEnableAudioSiblingFallback
            case .microWine:
                d.wineGraphicsBackend = base.wineGraphicsBackend
                d.winePrefixMode = base.winePrefixMode
                d.wineWindowsVersion = base.wineWindowsVersion
                d.wineMouseWarpOverride = base.wineMouseWarpOverride
                d.wineEnableESync = base.wineEnableESync
                d.wineEnableRetinaMode = base.wineEnableRetinaMode
            case .mkxpZ:
                d.mkxpZSmoothScaling = base.mkxpZSmoothScaling
                d.mkxpZVSync = base.mkxpZVSync
                d.mkxpZFixedAspectRatio = base.mkxpZFixedAspectRatio
                d.mkxpZFrameSkip = base.mkxpZFrameSkip
                d.mkxpZSolidFonts = base.mkxpZSolidFonts
            case .easyRPG:
                d.easyRPGPauseOnFocusLost = base.easyRPGPauseOnFocusLost
                d.easyRPGVSync = base.easyRPGVSync
                d.easyRPGDisableAudio = base.easyRPGDisableAudio
            case .kirikiriSDL2:
                d.kirikiriRenderer = base.kirikiriRenderer
                d.kirikiriHighDPI = base.kirikiriHighDPI
            case .onscripterYuri:
                d.onscripterRenderFontOutline = base.onscripterRenderFontOutline
                d.onscripterWheelDownAdvance = base.onscripterWheelDownAdvance
                d.onscripterDisableVideo = base.onscripterDisableVideo
            case .ruffle:
                d.ruffleQuality = base.ruffleQuality
                d.ruffleScaleMode = base.ruffleScaleMode
                d.rufflePowerPreference = base.rufflePowerPreference
            case .renpySDK:
                d.renpyRenderer = base.renpyRenderer
                d.renpyGLVSync = base.renpyGLVSync
            case .nwjs:
                d.nwjsDisableGPU = base.nwjsDisableGPU
                d.nwjsIsolateUserDataDir = base.nwjsIsolateUserDataDir
                d.nwjsIgnoreGPUBlocklist = base.nwjsIgnoreGPUBlocklist
            }
            appState.settings.runtimeDefaults = d
        }
        appState.flashSettingsNotice(t("已恢复 \(engine.label) 默认设置 · 可按 ⌘Z 撤回", "Reset \(engine.label) defaults · Undo with ⌘Z"))
    }

    private func toggleRow(title: String, subtitle: String, get: @escaping @MainActor @Sendable () -> Bool, set: @escaping @MainActor @Sendable (Bool) -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            HakuToggleSwitch(isOn: Binding(get: get, set: set))
        }
    }

    private func menuRow<Content: View>(title: String, currentLabel: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title).font(.callout.weight(.medium))
            Spacer()
            Menu {
                content()
            } label: {
                Text(currentLabel)
            }
            .fixedSize()
        }
    }
}
