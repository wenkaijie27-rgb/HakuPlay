import HakuCore
import SwiftUI

private enum OnboardingStep: Int, CaseIterable, Identifiable {
    case welcome = 0
    case architecture = 1
    case toolsAndOCR = 2
    case getStarted = 3

    var id: Int { rawValue }

    func shortTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .welcome: L10n.t("1. 欢迎", "1. Welcome", lang)
        case .architecture: L10n.t("2. 三层引擎", "2. Engines", lang)
        case .toolsAndOCR: L10n.t("3. 增强工具", "3. Boost & OCR", lang)
        case .getStarted: L10n.t("4. 开始使用", "4. Ready", lang)
        }
    }

    func headline(_ lang: AppLanguage) -> String {
        switch self {
        case .welcome: L10n.t("欢迎来到 \(PlayfolioBrand.name)", "Welcome to \(PlayfolioBrand.name)", lang)
        case .architecture: L10n.t("三层 All-in-One 原生架构", "3-Tier All-in-One Architecture", lang)
        case .toolsAndOCR: L10n.t("翻译、倍速、音量与存档保护", "Translation, Speed, Audio & Snapshots", lang)
        case .getStarted: L10n.t("一切就绪，立即开启游戏", "Ready to Play", lang)
        }
    }

    func subtitle(_ lang: AppLanguage) -> String {
        switch self {
        case .welcome:
            L10n.t(
                "把经典游戏和视觉小说放进同一个游戏库，随时接着上次的进度玩。",
                "Keep your classic games and visual novels together and pick up where you left off.",
                lang
            )
        case .architecture:
            L10n.t(
                "内置 WKWebView 零体积起步；外置开源引擎与 Micro-Wine 在独立进程与沙盒中按需一键安装。",
                "Built-in WKWebView works immediately; GPL/LGPL native engines and Micro-Wine install on demand into isolated runtimes.",
                lang
            )
        case .toolsAndOCR:
            L10n.t(
                "无需繁琐补丁：自带 MTool 词典、⇧⌘T Apple Vision 屏幕取景翻译、0.5x–5.0x 变速与存档快照回档。",
                "Built-in MTool dictionary hooks, global ⇧⌘T Apple Vision OCR overlay, 0.5x–5.0x speed control, and save snapshots.",
                lang
            )
        case .getStarted:
            L10n.t(
                "选择体验内置 RPG Demo、导入本地游戏文件夹/压缩包，或立即定制你的菜单栏控制台。",
                "Try the built-in Demo RPG, drop a local folder or archive, or customize your Control Center menu bar popover.",
                lang
            )
        }
    }

    var symbolName: String {
        switch self {
        case .welcome: "gamecontroller.fill"
        case .architecture: "cpu"
        case .toolsAndOCR: "sparkles"
        case .getStarted: "play.circle.fill"
        }
    }
}

@MainActor
private final class OnboardingViewModel: ObservableObject {
    @Published var step: OnboardingStep = .welcome
}

struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = OnboardingViewModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            stepperBar
            headerSection

            Divider().opacity(0.35)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    stepBody
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }

            Divider().opacity(0.35)

            footerBar
        }
        .padding(22)
        .frame(width: 720, height: 540)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }

    private var stepperBar: some View {
        HStack(spacing: 8) {
            ForEach(OnboardingStep.allCases) { item in
                let isCurrent = item == vm.step
                let isPast = item.rawValue < vm.step.rawValue
                Button {
                    vm.step = item
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: isPast ? "checkmark.circle.fill" : "\(item.rawValue + 1).circle.fill")
                            .font(.caption2)
                            .foregroundStyle(isCurrent ? .black : (isPast ? .green : .secondary))
                        Text(item.shortTitle(lang))
                            .font(.caption2.weight(isCurrent ? .bold : .medium))
                            .foregroundStyle(isCurrent ? .black : .primary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(
                        isCurrent ? Color.accentColor : Color.primary.opacity(0.07),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var headerSection: some View {
        HStack(spacing: 14) {
            if vm.step == .welcome {
                PlayfolioIcon(size: 64)
            } else {
                Image(systemName: vm.step.symbolName)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 48, height: 48)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(vm.step.headline(lang))
                        .font(.title3.weight(.bold))
                    Spacer()
                    if vm.step == .welcome {
                        Picker("", selection: Binding(
                            get: { appState.settings.appLanguage },
                            set: { appState.setAppLanguage($0) }
                        )) {
                            ForEach(AppLanguage.allCases) { l in
                                Text(l.displayName).tag(l)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 175)
                    }
                }
                Text(vm.step.subtitle(lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var stepBody: some View {
        switch vm.step {
        case .welcome:
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "desktopcomputer")
                        .foregroundStyle(Color.accentColor)
                    Text("\(t("当前设备", "Hardware")): \(appState.hardwareProfile.editionLabel)")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    Text(appState.hardwareProfile.isAppleSilicon ? (appState.hardwareProfile.isRosettaInstalled ? "Rosetta 2 Ready" : "Native Only") : "x86_64")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.18), in: Capsule())
                        .foregroundStyle(.green)
                }
                .padding(11)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    featureCard(
                        icon: "folder.badge.plus", tint: .orange,
                        title: t("导入本地游戏", "Add your games"),
                        detail: t("拖入文件夹或压缩包，自动识别游戏引擎。缺少的组件可以按需安装。", "Drop a folder or archive to identify the engine. Install missing components as needed.")
                    )
                    featureCard(
                        icon: "text.viewfinder", tint: Color.accentColor,
                        title: t("读懂游戏对白", "Translate dialogue"),
                        detail: t("按 ⇧⌘T 框选屏幕上的对白进行翻译。网页游戏还可使用 MTool 词典。", "Press ⇧⌘T to select and translate dialogue. Web games also support MTool dictionaries.")
                    )
                    featureCard(
                        icon: "sparkles", tint: .teal,
                        title: t("按游戏调节画面和声音", "Tune each game"),
                        detail: t("自由缩放窗口，分别调整音量和倍速。画面增强默认关闭，开启后可选插画或像素风格。", "Resize the window, change volume and speed, or try optional artwork and pixel filters.")
                    )
                    featureCard(
                        icon: "menubar.rectangle", tint: .indigo,
                        title: t("从菜单栏切换游戏", "Switch from the menu bar"),
                        detail: t("点编号切换控制目标，点名称回到游戏。底栏和弹窗可以分别定制。", "Select a number to target controls or a title to return to the game. Customize both layouts independently.")
                    )
                }
            }

        case .architecture:
            let external = appState.resolvedRuntimes.filter { !$0.descriptor.isBuiltIn }
            let installed = external.filter(\.isAvailable).count
            VStack(alignment: .leading, spacing: 10) {
                tierRow(
                    badge: "Tier 1",
                    tint: .green,
                    title: t("内置 WKWebView 与原生解析器", "Built-in WKWebView & Native Interpreters"),
                    detail: t("RPG Maker MV/MZ、TyranoScript、HTML5 直接通过内置 Playfolio WebRuntime 运行（零额外体积）；EasyRPG、mkxp-z、KirikiriSDL2、ONScripter-Yuri、Ruffle 按需一键安装。", "MV/MZ/Tyrano/HTML5 launch immediately via built-in WKWebView; EasyRPG, mkxp-z, KirikiriSDL2, ONS-Yuri & Ruffle install in 1 click.")
                )
                tierRow(
                    badge: "Tier 2",
                    tint: .teal,
                    title: t("模块化运行环境 (Ren'Py SDK & NW.js)", "Modular Runtimes (Ren'Py SDK & NW.js)"),
                    detail: t("完整支持 Ren'Py 视觉小说 SDK 与 NW.js 桌面回退，统一收纳于 Application Support/HakuPlay/Runtimes，支持版本巡检与安全卸载。", "Official Ren'Py SDK & NW.js managed cleanly with update checks, Finder reveal, and Trash uninstall.")
                )
                tierRow(
                    badge: "Tier 3",
                    tint: .purple,
                    title: t("Micro-Wine (CrossOver wine32on64 + DXMT Metal)", "Micro-Wine (CrossOver wine32on64 + DXMT)"),
                    detail: t("兼容 Wolf RPG、BGI、Artemis、Siglus、Yu-Ris 及含 Windows DLL 的 KiriKiri2/RGSS 游戏，内置真 CJK 字体迁移告别方框乱码。", "Runs Win32 visual novels, Wolf RPG, and DLL-heavy KiriKiri/RGSS titles with pre-configured CJK font linking and Metal DXMT.")
                )
                HStack {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(Color.accentColor)
                    Text(t("当前已安装外置运行时：\(installed) / \(external.count)（可在左侧 Runtime Manager 随时管理）", "Currently installed external runtimes: \(installed) / \(external.count) (manage anytime in Runtime Manager)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }

        case .toolsAndOCR:
            VStack(alignment: .leading, spacing: 10) {
                tierRow(
                    badge: "MTool",
                    tint: .blue,
                    title: t("MTool 词典与原生游戏汉化工坊", "MTool Dictionaries & Native Localization Studio"),
                    detail: t("支持导入游戏自带 ManualTransFile.json，或在「AI 与翻译工作台」导出上下文 Markdown + 提示词并一键生成无损汉化副本。", "Auto-load ManualTransFile.json or export context-preserving Markdown + LLM prompts to build non-destructive translated clones.")
                )
                tierRow(
                    badge: "⇧⌘T",
                    tint: Color.accentColor,
                    title: t("Apple Vision + ScreenCaptureKit 屏幕 OCR", "Apple Vision + ScreenCaptureKit Floating OCR"),
                    detail: t("绑定任意游戏窗口后自动切焦并共进退，默认识别全窗口且支持按需直接框选区域（随缩放同步），配合 Apple 原生 / Google / 自定义接口实时翻译。", "Bind any game window to focus and follow together. Defaults to full window with optional drag-select region, powered by Apple Native / Google / custom API.")
                )
                tierRow(
                    badge: "HD / 5x",
                    tint: .teal,
                    title: t("单窗口画面增强、倍速、静音与存档快照", "Single-Window HD Upscaling, Speed, Audio & Snapshots"),
                    detail: t("老游戏窗口自由等比缩放，按设备能力增强画面（默认关闭）、0.5x–5.0x 变速、独立静音与全引擎存档快照。", "Resize any game window freely with aspect lock, enable device-aware enhancement (off by default), 0.5x–5.0x speed, per-game mute & save snapshots.")
                )
                tierRow(
                    badge: "Auto",
                    tint: .green,
                    title: t("无缝自动更新与本地持久签名", "Seamless Updates & Persistent Permissions"),
                    detail: t("支持自动检查下载 GitHub 新版本并通过本机钥匙串证书持久签名，更新后不再重复请求录屏或辅助功能权限。", "Checks GitHub Releases automatically and signs updates locally so macOS permissions never reset.")
                )
            }

        case .getStarted:
            VStack(alignment: .leading, spacing: 12) {
                Text(t("选择一个动作立即开始（此向导可在 设置 → 常规 中随时重新打开）：", "Pick an action to start right away (you can reopen this guide anytime in Settings):"))
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    launchActionCard(
                        icon: "sparkles",
                        tint: Color.accentColor,
                        title: t("体验内置 Demo RPG", "Try Built-in Demo RPG"),
                        detail: t("1 秒体验 MTool 实时中文、倍速、声音静音、Trainer 与存档快照。", "Instantly test MTool, fractional speed, audio mute, Trainer & snapshots.")
                    ) {
                        finishOnboarding()
                        Task { await appState.createAndImportDemoGame() }
                    }

                    launchActionCard(
                        icon: "folder.badge.plus",
                        tint: .teal,
                        title: t("导入本地游戏", "Import Local Game"),
                        detail: t("选取电脑中的游戏文件夹、.exe、.swf 或防乱码压缩包。", "Import a game folder, .exe, .swf, or Shift-JIS/GBK archive.")
                    ) {
                        finishOnboarding()
                        appState.pickAndImportFolder()
                    }

                    launchActionCard(
                        icon: "slider.horizontal.3",
                        tint: .purple,
                        title: t("定制菜单栏弹窗", "Customize Popover"),
                        detail: t("前往设置中心按控制中心风格自由编排菜单栏组件。", "Arrange widgets and dimensions in the WYSIWYG Popover Studio.")
                    ) {
                        finishOnboarding()
                        appState.openSettings(.menuBarPopover)
                    }
                }

                if case .adHoc = appState.localSigningManager.status {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.shield")
                            .foregroundStyle(Color.accentColor)
                        Text(t(
                            "建议开启本地持久签名，以后自动更新将永久保留系统录屏权限。",
                            "Enable persistent signing once so future updates keep Screen Recording permissions automatically."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Spacer()
                        Button(t("一键开启持久签名", "Enable Now")) {
                            appState.applyPersistentLocalSigning()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(appState.localSigningManager.isSigning)
                    }
                    .padding(11)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                }
            }
        }
    }

    private func featureCard(icon: String, tint: Color, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.callout.weight(.semibold))
            }
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func tierRow(badge: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(badge)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
                .frame(width: 64)
                .padding(.vertical, 5)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.callout.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func launchActionCard(icon: String, tint: Color, title: String, detail: String, action: @escaping () -> Void) -> some View {
        AppleTVParallaxButton(
            id: "onboarding.action.\(icon)",
            store: appState.parallaxStore,
            maxTiltDegrees: 6.5,
            maxOffset: 5.0,
            cornerRadius: 13,
            accentGlow: tint,
            action: action
        ) { parallax, hovered in
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tint)
                    .offset(x: parallax.width * 0.75, y: parallax.height * 0.75)
                Text(title)
                    .font(.callout.weight(.semibold))
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
            .background(Color.primary.opacity(hovered ? 0.085 : 0.05), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
    }

    private var footerBar: some View {
        HStack {
            if vm.step.rawValue > 0 {
                Button(t("上一步", "Back")) {
                    if let prev = OnboardingStep(rawValue: vm.step.rawValue - 1) {
                        vm.step = prev
                    }
                }
                .buttonStyle(.bordered)
            }

            Button(t("跳过向导", "Skip")) {
                finishOnboarding()
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .padding(.leading, 6)

            Spacer()

            if vm.step.rawValue < OnboardingStep.allCases.count - 1 {
                Button(t("下一步", "Next")) {
                    if let next = OnboardingStep(rawValue: vm.step.rawValue + 1) {
                        vm.step = next
                    }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button(t("进入 \(PlayfolioBrand.name)", "Get Started")) {
                    finishOnboarding()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func finishOnboarding() {
        appState.settings.hasCompletedOnboarding = true
        appState.showingOnboarding = false
        dismiss()
    }
}
