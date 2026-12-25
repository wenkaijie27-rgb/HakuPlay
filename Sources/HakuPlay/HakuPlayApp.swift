import AppKit
import HakuCore
import HakuOCR
import SwiftUI

@MainActor
final class HakuAppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()
    private var statusBarController: StatusBarController?
    private var settingsWindowController: SettingsWindowController?
    private let hotKeyManager = GlobalHotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        let settingsController = SettingsWindowController(appState: appState)
        self.settingsWindowController = settingsController
        appState.openSettingsAction = { [weak settingsController] tab, anchor in
            settingsController?.show(tab: tab, scrollTo: anchor)
        }

        let controller = StatusBarController(appState: appState)
        self.statusBarController = controller
        appState.applyAppearanceAndHoverStyle()
        controller.syncPinnedMenuBarItems()
        appState.onSessionsChanged = { [weak controller] in
            controller?.updateBadge()
            controller?.syncPinnedMenuBarItems()
        }
        appState.onPopoverLayoutChanged = { [weak controller] in
            controller?.applyLayoutFromSettings()
        }
        appState.onMenuBarPinsChanged = { [weak controller] in
            controller?.syncPinnedMenuBarItems()
        }
        appState.onLanguageChanged = { [weak self, weak controller, weak settingsController] in
            controller?.updateBadge()
            controller?.applyLayoutFromSettings()
            controller?.syncPinnedMenuBarItems()
            settingsController?.syncLanguage()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.syncStandardMainMenuTitles(for: self.appState.lang)
            }
        }
        appState.onAppearanceChanged = { [weak controller, weak settingsController] in
            controller?.syncAppearance()
            controller?.syncPinnedMenuBarItems()
            settingsController?.syncAppearance()
        }

        _ = hotKeyManager.registerDefaultOCRHotKey { [weak self] in
            self?.appState.toggleOCROverlay()
        }

        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.syncStandardMainMenuTitles(for: self.appState.lang)
        }
    }

    private func syncStandardMainMenuTitles(for lang: AppLanguage) {
        guard let items = NSApp.mainMenu?.items, items.count > 1 else { return }
        let isZh = L10n.t("zh", "en", lang) == "zh"
        let mappings: [(en: String, zh: String)] = [
            ("File", "文件"),
            ("Edit", "编辑"),
            ("View", "显示"),
            ("Window", "窗口"),
            ("Help", "帮助")
        ]
        for item in items.dropFirst() {
            let current = item.title
            for pair in mappings {
                if current == pair.en || current == pair.zh {
                    let target = isZh ? pair.zh : pair.en
                    item.title = target
                    item.submenu?.title = target
                    break
                }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            appState.showMainWindow()
            return false
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregisterAll()
        appState.localMCPServer.stop()
        appState.settings.flushPersistence()
        appState.diagnosticsStore.flushSync()
        appState.terminateAllRunningProcesses()
    }
}

@main
@MainActor
enum PlayfolioEntryPoint {
    static func main() {
        if PlayfolioCLIRunner.shouldHandle(arguments: CommandLine.arguments) {
            let code = PlayfolioCLIRunner.run(arguments: CommandLine.arguments)
            Foundation.exit(code)
        }
        PlayfolioApp.main()
    }
}

struct PlayfolioApp: App {
    @NSApplicationDelegateAdaptor(HakuAppDelegate.self) private var appDelegate

    private var appState: AppState { appDelegate.appState }
    private func t(_ zh: String, _ en: String) -> String { appState.t(zh, en) }

    private var checkUpdatesLabel: String {
        if case .available(let release) = appState.appUpdateManager.state {
            return t("检查更新...（v\(release.version.formatted)）", "Check for Updates... (v\(release.version.formatted))")
        }
        return t("检查更新...", "Check for Updates...")
    }

    var body: some Scene {
        Window(PlayfolioBrand.name, id: "main") {
            MainWindowHost(appState: appState)
                .frame(minWidth: 840, minHeight: 580)
        }
        .defaultSize(width: 1060, height: 700)
        .windowResizability(.contentMinSize)
        .windowStyle(.automatic)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(checkUpdatesLabel) {
                    appState.checkForAppUpdatesInteractive()
                }
                .keyboardShortcut("u", modifiers: [.command, .option])
            }

            CommandGroup(replacing: .appSettings) {
                Button(t("设置...", "Settings...")) {
                    appState.openSettings(.general)
                }
                .keyboardShortcut(",", modifiers: [.command])

                Button(t("自定义菜单栏弹窗...", "Customize Menu Bar Popover...")) {
                    appState.openSettings(.menuBarPopover)
                }
                .keyboardShortcut(",", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .newItem) {
                Button(t("导入游戏文件夹...", "Import Game Folder...")) {
                    appState.pickAndImportFolder()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button(t("导入游戏压缩包 (.zip / .7z / .rar)...", "Import Game Archive (.zip / .7z / .rar)...")) {
                    appState.pickAndImportArchive()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button(t("发现免费游戏 / URL 导入", "Discover Games & URL Import")) {
                    appState.showMainWindow(section: .discover)
                }
                .keyboardShortcut("d", modifiers: [.command])

                Divider()

                Button(t("导出设置备份...", "Export Settings Backup...")) {
                    appState.exportSettingsBackup(includeAPIKey: false)
                }

                Button(t("从备份恢复设置...", "Import Settings Backup...")) {
                    appState.importSettingsBackup()
                }

                Divider()

                Button(t("创建内置试玩 Demo 游戏", "Create Built-in Playable Demo Game")) {
                    Task { await appState.createAndImportDemoGame() }
                }
            }

            CommandGroup(replacing: .undoRedo) {
                Button(
                    appState.configUndoManager.nextUndoTitle(appState.lang).map {
                        t("撤回：\($0)", "Undo: \($0)")
                    } ?? t("撤回", "Undo")
                ) {
                    if NSApp.keyWindow?.firstResponder is NSTextView {
                        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    } else {
                        appState.undoConfigurationChange()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command])

                Button(
                    appState.configUndoManager.nextRedoTitle(appState.lang).map {
                        t("重做：\($0)", "Redo: \($0)")
                    } ?? t("重做", "Redo")
                ) {
                    if NSApp.keyWindow?.firstResponder is NSTextView {
                        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                    } else {
                        appState.redoConfigurationChange()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }

            CommandGroup(after: .textEditing) {
                Divider()
                Button(t("在设置中搜索...", "Search Settings...")) {
                    appState.openSettings(focusSearch: true)
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }

            CommandMenu(t("前往", "Go")) {
                Button(t("全部游戏", "All Games")) {
                    appState.showMainWindow(section: .allGames)
                }
                .keyboardShortcut("1", modifiers: [.command])

                Button(t("收藏夹", "Favorites")) {
                    appState.showMainWindow(section: .favorites)
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button(t("发现 / 下载", "Discover")) {
                    appState.showMainWindow(section: .discover)
                }
                .keyboardShortcut("3", modifiers: [.command])

                Button(t("AI 与翻译工作台", "AI & Translation")) {
                    appState.showMainWindow(section: .aiStudio)
                }
                .keyboardShortcut("4", modifiers: [.command])

                Button(t("运行时管理", "Runtime Manager")) {
                    appState.showMainWindow(section: .runtimes)
                }
                .keyboardShortcut("5", modifiers: [.command])

                Divider()

                Menu(t("外观模式", "Appearance")) {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        let selected = appState.settings.appAppearanceMode == mode
                        Button((selected ? "✓  " : "    ") + mode.localizedTitle(appState.lang)) {
                            appState.recordSettingsChange(scope: .appearanceAndPopover, titleZh: "切换外观模式", titleEn: "Change Appearance Mode") {
                                appState.settings.appAppearanceMode = mode
                                appState.applyAppearanceAndHoverStyle()
                            }
                        }
                    }
                }
            }

            CommandMenu(t("工具", "Tools")) {
                Button(t("切换 Local OCR 悬浮窗", "Toggle Local OCR Overlay")) {
                    appState.toggleOCROverlay()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button(t("原生游戏汉化工坊...", "Native Localization Studio...")) {
                    appState.openAIStudio(.nativeLocalization)
                }

                Button(t("AI 排障助手...", "AI Troubleshooter...")) {
                    appState.openAITroubleshooter()
                }

                Button(t("全部运行中游戏静音 / 恢复", "Mute / Unmute All Games")) {
                    appState.toggleMuteAllRunningSessions()
                }
                .keyboardShortcut("m", modifiers: [.command, .option])

                Button(t("检查运行时组件更新...", "Check Runtime Updates...")) {
                    appState.showMainWindow(section: .runtimes)
                    Task { await appState.checkForRuntimeUpdates() }
                }

                Divider()

                Button(t("打开诊断日志目录", "Open Diagnostics Folder")) {
                    appState.revealDiagnosticsFolderInFinder()
                }

                Button(t("欢迎引导向导...", "Welcome Guide...")) {
                    appState.showingOnboarding = true
                    appState.showMainWindow()
                }

                if let repoURL = URL(string: "https://github.com/\(appState.appUpdateManager.repositorySlug)/releases") {
                    Button(t("访问 GitHub 发布页...", "Open GitHub Releases...")) {
                        NSWorkspace.shared.open(repoURL)
                    }
                }
            }
        }
    }
}

private struct MainWindowHost: View {
    @Environment(\.openWindow) private var openWindow
    let appState: AppState

    var body: some View {
        ContentView()
            .environment(appState)
            .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
            .onAppear {
                appState.openMainWindowAction = {
                    openWindow(id: "main")
                }
            }
            .task {
                await appState.bootstrap()
            }
    }
}
