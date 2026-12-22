import AppKit
import HakuCore
import HakuOCR
import SwiftUI

@MainActor
final class HakuAppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()
    private var statusBarController: StatusBarController?
    private let hotKeyManager = GlobalHotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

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
        appState.onLanguageChanged = { [weak controller] in
            controller?.updateBadge()
            controller?.applyLayoutFromSettings()
            controller?.syncPinnedMenuBarItems()
        }
        appState.onAppearanceChanged = { [weak controller] in
            controller?.syncAppearance()
            controller?.syncPinnedMenuBarItems()
        }

        _ = hotKeyManager.registerDefaultOCRHotKey { [weak self] in
            self?.appState.toggleOCROverlay()
        }

        NSApp.activate(ignoringOtherApps: true)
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

    var body: some Scene {
        Window(PlayfolioBrand.name, id: "main") {
            MainWindowHost(appState: appDelegate.appState)
                .frame(minWidth: 840, minHeight: 580)
        }
        .defaultSize(width: 1040, height: 700)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Import Game Folder...") {
                    appDelegate.appState.pickAndImportFolder()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Import Game Archive (.zip / .7z / .rar)...") {
                    appDelegate.appState.pickAndImportArchive()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Create Built-in Playable Demo Game") {
                    Task { await appDelegate.appState.createAndImportDemoGame() }
                }
            }

            CommandGroup(replacing: .undoRedo) {
                Button(
                    appDelegate.appState.configUndoManager.nextUndoTitle(appDelegate.appState.lang).map {
                        appDelegate.appState.t("撤回：\($0)", "Undo: \($0)")
                    } ?? appDelegate.appState.t("撤回", "Undo")
                ) {
                    if NSApp.keyWindow?.firstResponder is NSTextView {
                        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    } else {
                        appDelegate.appState.undoConfigurationChange()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command])

                Button(
                    appDelegate.appState.configUndoManager.nextRedoTitle(appDelegate.appState.lang).map {
                        appDelegate.appState.t("重做：\($0)", "Redo: \($0)")
                    } ?? appDelegate.appState.t("重做", "Redo")
                ) {
                    if NSApp.keyWindow?.firstResponder is NSTextView {
                        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                    } else {
                        appDelegate.appState.redoConfigurationChange()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .appSettings) {
                Button(appDelegate.appState.t("设置...", "Settings...")) {
                    appDelegate.appState.selectedSettingsTab = .general
                    appDelegate.appState.showMainWindow(section: .settings)
                }
                .keyboardShortcut(",", modifiers: [.command])

                Button(appDelegate.appState.t("自定义菜单栏弹窗...", "Customize Menu Bar Popover...")) {
                    appDelegate.appState.selectedSettingsTab = .popoverStudio
                    appDelegate.appState.showMainWindow(section: .settings)
                }
            }

            CommandMenu("Tools") {
                Button("Toggle Local OCR Overlay") {
                    appDelegate.appState.toggleOCROverlay()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("Open Main Window") {
                    appDelegate.appState.showMainWindow()
                }
                .keyboardShortcut("1", modifiers: [.command])

                Button("Runtime Manager") {
                    appDelegate.appState.showMainWindow(section: .runtimes)
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button(appDelegate.appState.t("发现免费游戏 / URL 导入", "Discover Games & URL Import")) {
                    appDelegate.appState.showMainWindow(section: .discover)
                }
                .keyboardShortcut("3", modifiers: [.command])

                Divider()

                Button(appDelegate.appState.t("重新打开欢迎向导...", "Welcome Guide...")) {
                    appDelegate.appState.showingOnboarding = true
                    appDelegate.appState.showMainWindow()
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
