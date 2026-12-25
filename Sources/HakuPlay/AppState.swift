import AppKit
import HakuCore
import HakuOCR
import HakuWebRuntime
import SwiftUI
import UniformTypeIdentifiers

public enum SidebarSection: Hashable {
    case allGames
    case favorites
    case discover
    case engine(GameEngine)
    case runtimes
    case aiStudio
}

public enum AIStudioTab: String, CaseIterable, Identifiable, Sendable {
    case liveTranslation
    case diagnosticsLLM
    case nativeLocalization

    public var id: String { rawValue }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .liveTranslation: L10n.t("实时翻译与词典", "Live Translation & MTool", lang)
        case .diagnosticsLLM: L10n.t("AI 排障助手", "AI Troubleshooter", lang)
        case .nativeLocalization: L10n.t("原生游戏汉化", "Native Localization", lang)
        }
    }

    public var systemImage: String {
        switch self {
        case .liveTranslation: "text.viewfinder"
        case .diagnosticsLLM: "wand.and.stars"
        case .nativeLocalization: "doc.text.magnifyingglass"
        }
    }
}

public enum SettingsTab: String, CaseIterable, Identifiable, Sendable {
    case general
    case updatesAndPermissions
    case menuBarPopover
    case gameplayDisplay
    case translationOCR
    case backupReset
    case advancedRuntimes
    case diagnosticsAI

    public var id: String { rawValue }

    public static let foundationTabs: [SettingsTab] = [.general, .updatesAndPermissions, .menuBarPopover]
    public static let experienceTabs: [SettingsTab] = [.gameplayDisplay, .translationOCR, .backupReset]
    public static let advancedTabs: [SettingsTab] = [.advancedRuntimes, .diagnosticsAI]

    public static func visibleTabs(showAdvanced: Bool) -> [SettingsTab] {
        foundationTabs + experienceTabs + advancedTabs
    }

    public func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .general: L10n.t("通用", "General", lang)
        case .updatesAndPermissions: L10n.t("更新与权限", "Updates & Access", lang)
        case .menuBarPopover: L10n.t("菜单栏与弹窗", "Menu Bar & Popover", lang)
        case .gameplayDisplay: L10n.t("游玩与画质", "Gameplay & Display", lang)
        case .translationOCR: L10n.t("在线翻译", "Online Translation", lang)
        case .backupReset: L10n.t("备份与恢复", "Backup & Reset", lang)
        case .advancedRuntimes: L10n.t("引擎高级默认", "Engine Defaults", lang)
        case .diagnosticsAI: L10n.t("开发者与日志", "Developer & Logs", lang)
        }
    }

    public var systemImage: String {
        switch self {
        case .general: "gearshape.fill"
        case .updatesAndPermissions: "arrow.down.app.fill"
        case .menuBarPopover: "menubar.rectangle"
        case .gameplayDisplay: "gamecontroller.fill"
        case .translationOCR: "globe"
        case .backupReset: "externaldrive.badge.timemachine"
        case .advancedRuntimes: "cpu.fill"
        case .diagnosticsAI: "wrench.and.screwdriver.fill"
        }
    }

    public func resetSummaryItems(_ lang: AppLanguage) -> [String] {
        switch self {
        case .general:
            [
                L10n.t("界面语言（恢复跟随系统）", "Interface language (System)", lang),
                L10n.t("外观模式与按钮悬停动效", "Appearance mode & hover style", lang),
                L10n.t("关闭主窗后台常驻与退出确认", "Menu bar resident & quit confirmation", lang)
            ]
        case .updatesAndPermissions:
            [
                L10n.t("自动检查与自动下载更新开关", "Auto-check & auto-download updates", lang),
                L10n.t("清除已跳过的版本记录", "Clear skipped update version", lang)
            ]
        case .menuBarPopover:
            [
                L10n.t("弹窗组件布局、跨度与尺寸", "Popover widgets, spans & size", lang),
                L10n.t("顶部状态栏钉选指标与显示时机", "Pinned menu bar items & visibility rule", lang)
            ]
        case .gameplayDisplay:
            [
                L10n.t("新游戏默认倍速、音量与静音", "Default launch speed, volume & mute", lang),
                L10n.t("修改器前自动存档快照开关", "Auto-snapshot before Trainer edits", lang),
                L10n.t("默认画面增强模式与上限", "Default enhancement mode & limit", lang),
                L10n.t("游戏控制栏与运行态弹层布局", "Session bar & popup layout", lang)
            ]
        case .translationOCR:
            [
                L10n.t("实时 AI 备选翻译接口与开关", "Live AI fallback endpoint & toggle", lang),
                L10n.t("目标翻译语言与模型名", "Target language & model name", lang)
            ]
        case .backupReset:
            [
                L10n.t("本页仅管理外部备份与自动检查点", "This pane manages backups & checkpoints", lang),
                L10n.t("不会删除已有检查点文件", "Existing checkpoint files remain intact", lang)
            ]
        case .advancedRuntimes:
            [
                L10n.t("9 大运行时底层全局默认开关", "Global defaults across all 9 runtimes", lang)
            ]
        case .diagnosticsAI:
            [
                L10n.t("诊断日志保留策略（10 条 / 14 天 / 5 MB）", "Log retention policy (10 runs / 14d / 5 MB)", lang),
                L10n.t("隐藏单游戏配置中的自定义环境变量与注入脚本", "Hide custom env & UserJS in Game Config", lang),
                L10n.t("清除本机源码仓库路径", "Clear local source repo path", lang),
                L10n.t("关闭本地只读 MCP 服务", "Disable local read-only MCP server", lang)
            ]
        }
    }
}

/// Lock-protected read-only snapshot shared with LocalMCPServer's background queue.
private final class MCPReadSnapshotBox: @unchecked Sendable {
    private let lock = NSLock()
    private var games: [GameEntry] = []
    private var runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()
    private var language: AppLanguage = .zhHans
    private var runtimeExecutables: [RuntimeBackend: URL] = [:]

    func update(
        games: [GameEntry],
        runtimeDefaults: GlobalRuntimeDefaults,
        language: AppLanguage,
        runtimeExecutables: [RuntimeBackend: URL]
    ) {
        lock.withLock {
            self.games = games
            self.runtimeDefaults = runtimeDefaults
            self.language = language
            self.runtimeExecutables = runtimeExecutables
        }
    }

    func snapshotGames() -> [GameEntry] {
        lock.withLock { games }
    }

    func snapshotPreview(for game: GameEntry, saveManager: SaveManager, launcher: RuntimeLauncher) -> ResolvedLaunchPreview {
        let (defaults, lang, execURL) = lock.withLock {
            (runtimeDefaults, language, runtimeExecutables[game.preferredBackend])
        }
        let saveDir = (try? saveManager.saveDirectory(for: game.id)) ?? saveManager.savesRootURL
        let cfgDir = (try? saveManager.configDirectory(for: game.id)) ?? saveManager.configsRootURL
        return launcher.previewLaunchSummary(
            for: game,
            runtimeURL: execURL,
            saveDirectoryURL: saveDir,
            configDirectoryURL: cfgDir,
            runtimeDefaults: defaults,
            lang: lang
        )
    }
}

@MainActor
@Observable
public final class AppState {
    public var games: [GameEntry] = [] {
        didSet { syncMCPReadSnapshot() }
    }
    public var resolvedRuntimes: [ResolvedRuntime] = []
    private var resolvedRuntimeMap: [RuntimeBackend: ResolvedRuntime] = [:]
    public var totalManagedRuntimeBytes: Int64 = 0
    public var microWineStatus: MicroWineStatus = MicroWineStatus()
    public var dxmtInstallState: RuntimeInstallState = .idle
    public var selectedSidebar: SidebarSection = .allGames
    public var selectedAIStudioTab: AIStudioTab = .liveTranslation
    public var selectedSettingsTab: SettingsTab = .general
    public var isSettingsWindowVisible: Bool = false
    public var focusSettingsSearchTrigger: Int = 0
    public var searchText: String = ""
    public var selectedGameID: UUID?
    public var inspectingGame: GameEntry?
    public var viewingSessionLogs: RunningSession?
    public var activeDiagnostic: LaunchDiagnosticReport?
    public var sessionDiagnostics: [UUID: LaunchDiagnosticReport] = [:]
    public var showingInstallLog: Bool = false
    public var installLogText: String = ""
    public var showingOnboarding: Bool = false

    // BYOS Game Discovery & Direct URL Download
    public var discoveredItems: [DiscoveredGameItem] = []
    public var isFetchingSources: Bool = false
    public var sourceFetchError: String?
    public var directDownloadProgress: Double?
    public var directDownloadDetail: String = ""
    public var activeSessions: [RunningSession] = [] {
        didSet {
            syncTelemetrySessions()
            onSessionsChanged?()
            onMenuBarPinsChanged?()
        }
    }

    public var isBusy: Bool = false
    public var busyMessage: String = ""
    public var bannerError: String?
    public var toastMessage: String?
    public var toastActionTitle: String?
    public var toastAction: (@MainActor () -> Void)?
    public var settingsInlineNotice: String?
    public var isOCROverlayVisible: Bool = false
    public var translationAvailabilityRefreshTick: Int = 0

    public let parallaxStore = ParallaxHoverStore()
    public let appearancePreviewParallax = ParallaxHoverStore()

    public var translationSettings: TranslationSettings {
        didSet {
            persistTranslationSettings()
            ocrController?.updateTranslationSettings(translationSettings)
        }
    }

    public let settings = AppSettings(persistenceDebounceSeconds: 0.15)
    public let diagnosticsStore: SessionDiagnosticsStore
    public let checkpointManager = SettingsCheckpointManager()
    public let configUndoManager = AppConfigurationUndoManager()
    public var recentCheckpoints: [SettingsCheckpointInfo] = []
    public var recentDiagnosticSessions: [StoredDiagnosticSession] = []
    public var diagnosticStorageStats: DiagnosticStorageStats = DiagnosticStorageStats()
    public var pendingTroubleshooterGameID: UUID?
    public var pendingTroubleshooterSessionID: UUID?
    public var settingsSearchQuery: String = ""
    public var pendingSettingsScrollTarget: String?
    public var selectedAdvancedEngineID: String?
    public var localMCPStatus: LocalMCPStatus = LocalMCPStatus()
    public var localMCPAuthToken: String = ""
    public var pendingMCPFixProposal: AIFixPatchPreview?
    public let localMCPServer: LocalMCPServer
    private let mcpSnapshotBox = MCPReadSnapshotBox()
    public let popoverStudio = PopoverStudioState()
    public let saveSnapshotManager = SaveSnapshotManager()
    public let saveArchiveCodec = SaveArchiveCodec()
    public let communityFeedManager = CommunityFeedManager()
    public let nativeLocalizationEngine = NativeLocalizationEngine()
    public let hardwareProfile = HardwareProfile.current()
    public let libraryStore = GameLibraryStore()
    public let saveManager = SaveManager()
    public let runtimeRegistry = RuntimeRegistry()
    public let storageManager: RuntimeStorageManager
    public let installManager: RuntimeInstallManager
    public let updateChecker: RuntimeUpdateChecker
    public let localSigningManager = LocalSigningManager()
    public let appUpdateManager: AppUpdateManager
    public let microWineManager: MicroWineManager
    public let telemetryMonitor = GameTelemetryMonitor()
    public let permissionsManager = SystemPermissionsManager()
    public var selectedControlSessionID: UUID?

    private let fingerprinter = EngineFingerprinter()
    private let archiveExtractor = SmartArchiveExtractor()
    private let launcher: RuntimeLauncher
    public let sharedMToolDictionary = MToolDictionary()

    private var webControllers: [UUID: WebGameWindowController] = [:]
    private var ocrController: OCROverlayWindowController?
    private var dxmtInstallTask: Task<Void, Never>?
    private var directDownloadTask: Task<Void, Never>?
    private var hasBootstrapped = false

    public var openMainWindowAction: (() -> Void)?
    public var openSettingsAction: ((SettingsTab?, String?) -> Void)?
    public var onSessionsChanged: (() -> Void)?
    public var onPopoverLayoutChanged: (() -> Void)?
    public var onMenuBarPinsChanged: (() -> Void)?
    public var onLanguageChanged: (() -> Void)?
    public var onAppearanceChanged: (() -> Void)?

    public var lang: AppLanguage { settings.appLanguage }
    public func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private static let translationSettingsDefaultsKey = "HakuPlay.TranslationSettings"

    public init() {
        let saveMgr = SaveManager()
        let hw = HardwareProfile.current()
        let initialPolicy = DiagnosticRetentionPolicy(
            maxSessionsPerGame: settings.diagnosticLogMaxSessionsPerGame,
            maxAgeDays: settings.diagnosticLogMaxAgeDays,
            maxLogSizeMB: settings.diagnosticLogMaxSizeMB
        )
        let diagStore = SessionDiagnosticsStore(rootURL: saveMgr.diagnosticsRootURL, policy: initialPolicy)
        let localLauncher = RuntimeLauncher()
        let snapBox = self.mcpSnapshotBox
        let updateMgr = AppUpdateManager()
        self.storageManager = RuntimeStorageManager(runtimesRootURL: saveMgr.runtimesRootURL)
        self.installManager = RuntimeInstallManager(registry: RuntimeRegistry(runtimesRootURL: saveMgr.runtimesRootURL), hardware: hw)
        self.updateChecker = RuntimeUpdateChecker(hardware: hw)
        self.microWineManager = MicroWineManager(saveManager: saveMgr, hardware: hw)
        self.diagnosticsStore = diagStore
        self.launcher = localLauncher
        self.appUpdateManager = updateMgr
        self.localMCPServer = LocalMCPServer(
            appVersion: updateMgr.currentVersion.formatted,
            diagnosticsStore: diagStore,
            gamesProvider: { snapBox.snapshotGames() },
            previewBuilder: { game in
                snapBox.snapshotPreview(for: game, saveManager: saveMgr, launcher: localLauncher)
            }
        )
        self.localMCPAuthToken = self.localMCPServer.authToken
        if let data = UserDefaults.standard.data(forKey: Self.translationSettingsDefaultsKey),
           let decoded = try? JSONDecoder().decode(TranslationSettings.self, from: data) {
            self.translationSettings = decoded
        } else {
            self.translationSettings = TranslationSettings()
        }
        self.parallaxStore.hoverStyle = settings.buttonHoverStyle
        self.appearancePreviewParallax.hoverStyle = settings.buttonHoverStyle
        self.telemetryMonitor.onTelemetryUpdated = { [weak self] in
            self?.onMenuBarPinsChanged?()
        }
        self.localMCPServer.setCallbacks(
            onProposalReceived: { [weak self] proposal in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.pendingMCPFixProposal = proposal
                    self.showToast(self.t(
                        "收到来自本地 MCP 的修复提案：\(proposal.targetGameTitle)（待审查）",
                        "Received fix proposal from Local MCP for \(proposal.targetGameTitle) (review required)"
                    ))
                }
            },
            onStatusChanged: { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.localMCPStatus = status
                }
            }
        )
        syncMCPReadSnapshot()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.permissionsManager.refresh()
                self?.translationAvailabilityRefreshTick &+= 1
            }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.settings.flushPersistence()
                self?.diagnosticsStore.flushSync()
            }
        }
    }

    public var selectedControlSession: RunningSession? {
        let running = activeSessions.filter(\.isRunning)
        if let id = selectedControlSessionID,
           let matched = running.first(where: { $0.id == id }) {
            return matched
        }
        return running.first
    }

    public func selectControlSession(_ sessionID: UUID) {
        selectedControlSessionID = sessionID
        onMenuBarPinsChanged?()
    }

    public func cycleSelectedControlSession() {
        let running = activeSessions.filter(\.isRunning)
        guard !running.isEmpty else {
            selectedControlSessionID = nil
            return
        }
        if let currentID = selectedControlSessionID,
           let idx = running.firstIndex(where: { $0.id == currentID }) {
            let nextIdx = (idx + 1) % running.count
            selectedControlSessionID = running[nextIdx].id
        } else {
            selectedControlSessionID = running[0].id
        }
        onMenuBarPinsChanged?()
    }

    public func toggleMuteAllRunningSessions() {
        let audioSessions = activeSessions.filter { $0.isRunning && $0.supportsLiveAudio }
        guard !audioSessions.isEmpty else {
            applyLiveWebBoost(muted: !settings.defaultStartMuted)
            return
        }
        let targetMuted = audioSessions.contains { !$0.isMuted }
        for s in audioSessions {
            updateSessionControl(s, muted: targetMuted)
        }
    }

    public func syncTelemetrySessions() {
        let running = activeSessions.filter(\.isRunning)
        if let sid = selectedControlSessionID, !running.contains(where: { $0.id == sid }) {
            selectedControlSessionID = running.first?.id
        } else if selectedControlSessionID == nil {
            selectedControlSessionID = running.first?.id
        }
        let tracked = running
            .map { session in
                GameTelemetryMonitor.TrackedSession(
                    id: session.id,
                    title: session.game.displayTitle,
                    backend: session.backend,
                    pid: session.processIdentifier,
                    controlChannel: session.controlChannel
                )
            }
        telemetryMonitor.syncRunningSessions(tracked)
    }

    public func notifyMenuBarPinsChanged() {
        syncPopoverStudioFromSettings(force: true)
        onMenuBarPinsChanged?()
    }

    public func applyAppearanceAndHoverStyle() {
        AppearanceManager.apply(settings.appAppearanceMode)
        parallaxStore.hoverStyle = settings.buttonHoverStyle
        appearancePreviewParallax.hoverStyle = settings.buttonHoverStyle
        ocrController?.updateAppearance(settings.appAppearanceMode.nsAppearance)
        onAppearanceChanged?()
    }

    public func runningSession(for gameID: UUID) -> RunningSession? {
        activeSessions.first { $0.isRunning && $0.game.id == gameID }
    }

    public func isGameRunning(_ gameID: UUID) -> Bool {
        runningSession(for: gameID) != nil
    }

    public func bootstrap() async {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        syncPopoverStudioFromSettings(force: true)
        if !settings.hasCompletedOnboarding {
            showingOnboarding = true
        }
        await reloadLibrary()
        await refreshRuntimes(repairPermissions: true)
        localSigningManager.refreshSignatureStatus()
        refreshCheckpoints()
        appUpdateManager.checkIfDue(settings: settings)
    }

    public func syncPopoverStudioFromSettings(force: Bool = false) {
        popoverStudio.syncFromSettings(
            widgets: settings.popoverWidgets,
            spans: settings.resolvedWidgetSpansMap(),
            pinnedItems: settings.pinnedMenuBarItems,
            width: settings.popoverCustomWidth,
            height: settings.popoverCustomHeight,
            force: force
        )
    }

    public func setAppLanguage(_ newLang: AppLanguage) {
        settings.appLanguage = newLang
        for controller in webControllers.values {
            controller.updateLanguage(newLang)
        }
        ocrController?.updateLanguage(newLang)
        onLanguageChanged?()
    }

    public func notifyPopoverLayoutChanged() {
        onPopoverLayoutChanged?()
        onMenuBarPinsChanged?()
    }

    public func openSettings(_ tab: SettingsTab? = nil, scrollTo anchor: String? = nil, focusSearch: Bool = false) {
        if let tab {
            selectedSettingsTab = tab
            if tab == .menuBarPopover {
                syncPopoverStudioFromSettings(force: true)
            }
        }
        if let anchor {
            pendingSettingsScrollTarget = anchor
        }
        if focusSearch {
            focusSettingsSearchTrigger &+= 1
        } else {
            settingsSearchQuery = ""
        }
        openSettingsAction?(tab, anchor)
    }

    public func openAIStudio(_ tab: AIStudioTab = .liveTranslation) {
        selectedAIStudioTab = tab
        showMainWindow(section: .aiStudio)
    }

    public func openAITroubleshooter(gameID: UUID? = nil, sessionID: UUID? = nil) {
        pendingTroubleshooterGameID = gameID
        pendingTroubleshooterSessionID = sessionID
        selectedAIStudioTab = .diagnosticsLLM
        refreshDiagnosticSessions()
        showMainWindow(section: .aiStudio)
    }

    public func activeGameWindowHints() -> (pids: Set<pid_t>, webWindowNumbers: Set<Int>) {
        var pids: Set<pid_t> = []
        for session in activeSessions where session.isRunning {
            if let pid = session.processIdentifier, pid > 0 {
                pids.insert(pid)
            }
            if let gamePID = session.controlChannel?.readTelemetry().gamePID, gamePID > 0 {
                pids.insert(gamePID)
            }
        }
        let webWinNums = Set(webControllers.values.compactMap { $0.window?.windowNumber })
        return (pids, webWinNums)
    }

    public func checkForAppUpdatesInteractive() {
        openSettings(.updatesAndPermissions, scrollTo: "section-updates")
        checkForAppUpdate(userInitiated: true)
    }

    public func showMainWindow(section: SidebarSection? = nil) {
        if let section {
            selectedSidebar = section
        }
        if let existing = NSApp.windows.first(where: {
            $0.identifier?.rawValue.contains("main") == true || $0.title == PlayfolioBrand.name
        }) {
            if existing.isMiniaturized { existing.deminiaturize(nil) }
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        openMainWindowAction?()
        NSApp.activate(ignoringOtherApps: true)
    }

    public var filteredGames: [GameEntry] {
        let base: [GameEntry]
        switch selectedSidebar {
        case .allGames:
            base = games
        case .favorites:
            base = games.filter(\.isFavorite)
        case .engine(let engine):
            base = games.filter { $0.engine == engine }
        case .runtimes, .aiStudio, .discover:
            base = games
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return base }
        return base.filter {
            $0.title.lowercased().contains(query) ||
            $0.engine.displayName.lowercased().contains(query) ||
            ($0.subEngineDetail?.lowercased().contains(query) ?? false)
        }
    }

    public func reloadLibrary() async {
        var loaded = await libraryStore.games()
        var healedAny = false
        let scanner = fingerprinter
        for idx in loaded.indices {
            let game = loaded[idx]
            guard (game.engine == .rpgMakerMV || game.engine == .rpgMakerMZ),
                  game.preferredBackend == .nwjs,
                  game.warnings.contains(where: { $0.contains("Detected native Node.js plugin reference (child_process)") }) else {
                continue
            }
            if let fresh = try? await Task.detached(priority: .utility, operation: {
                try scanner.detect(at: game.rootURL)
            }).value, fresh.recommendedBackend == .wkWebView {
                var updated = game
                updated.preferredBackend = .wkWebView
                updated.warnings = fresh.warnings
                loaded[idx] = updated
                try? await libraryStore.addOrUpdate(updated)
                healedAny = true
            }
        }
        games = loaded
        if healedAny {
            onMenuBarPinsChanged?()
        }
    }

    public func refreshRuntimes(repairPermissions: Bool = false, forceRecalculateSizes: Bool = false) async {
        let custom = await libraryStore.customRuntimePaths()
        let storage = self.storageManager
        let registry = self.runtimeRegistry
        let wineMgr = self.microWineManager

        let snapshot = await Task.detached(priority: .userInitiated) {
            if repairPermissions {
                storage.repairAllManagedRuntimes()
            }
            let resolved = registry.resolveAll(customPaths: custom, forceRecalculateSizes: forceRecalculateSizes)
            let wineExe = resolved.first(where: { $0.descriptor.id == .microWine })?.executableURL
            let wineStatus = wineMgr.inspectStatus(wineExecutableURL: wineExe)
            let managedBytes = resolved
                .filter(\.isManagedByHakuPlay)
                .reduce(Int64(0)) { $0 + $1.diskSizeBytes } + wineStatus.dxmtBytes
            return (resolved, wineStatus, managedBytes)
        }.value

        resolvedRuntimes = snapshot.0
        resolvedRuntimeMap = Dictionary(uniqueKeysWithValues: snapshot.0.map { ($0.descriptor.id, $0) })
        microWineStatus = snapshot.1
        totalManagedRuntimeBytes = snapshot.2
    }

    public func openInstallLog() {
        reloadInstallLog()
        showingInstallLog = true
    }

    public func reloadInstallLog() {
        let logURL = storageManager.installLogURL
        let fm = FileManager.default
        if !fm.fileExists(atPath: logURL.path) {
            storageManager.appendInstallLog("\(PlayfolioBrand.name) runtime installer log initialized.")
        }
        installLogText = (try? String(contentsOf: logURL, encoding: .utf8)) ?? "Unable to read installer log."
    }

    public func revealInstallLogInFinder() {
        let logURL = storageManager.installLogURL
        let fm = FileManager.default
        if !fm.fileExists(atPath: logURL.path) {
            storageManager.appendInstallLog("\(PlayfolioBrand.name) runtime installer log initialized.")
        }
        NSWorkspace.shared.activateFileViewerSelecting([logURL])
    }

    public func resolvedRuntime(for backend: RuntimeBackend) -> ResolvedRuntime? {
        resolvedRuntimeMap[backend] ?? resolvedRuntimes.first { $0.descriptor.id == backend }
    }

    // MARK: - Runtime Governance (Install, Update Check, Reveal, Uninstall)

    public func installRuntime(_ backend: RuntimeBackend, autoLaunchGame: GameEntry? = nil) {
        installManager.install(backend: backend) { [weak self] in
            guard let self else { return }
            await self.refreshRuntimes()
            await self.updateChecker.checkAll(resolvedRuntimes: self.resolvedRuntimes)
            self.showToast(self.t("已安装 \(backend.shortBadgeName)", "Installed \(backend.shortBadgeName)"))
            if let game = autoLaunchGame {
                await self.launch(game)
            }
        }
    }

    public func cancelRuntimeInstall(_ backend: RuntimeBackend) {
        installManager.cancelInstall(for: backend)
    }

    public func checkForRuntimeUpdates() async {
        if resolvedRuntimes.isEmpty {
            await refreshRuntimes()
        }
        await updateChecker.checkAll(resolvedRuntimes: resolvedRuntimes)
        let updates = updateChecker.availableUpdateCount
        if updates > 0 {
            showToast(t("发现 \(updates) 个运行时可更新", "Found \(updates) runtime update(s)"))
        } else {
            showToast(t("已检测全部运行时 · 均为最新版", "Checked all runtimes · Up to date"))
        }
    }

    public func checkSingleRuntimeUpdate(for backend: RuntimeBackend) async {
        if resolvedRuntimes.isEmpty {
            await refreshRuntimes()
        }
        guard let resolved = resolvedRuntime(for: backend) else { return }
        await updateChecker.checkSingle(resolvedRuntime: resolved)
        if case .updateAvailable(_, let latest) = updateChecker.status(for: backend) {
            showToast(t("\(backend.shortBadgeName) 有新版本: \(latest)", "Update available for \(backend.shortBadgeName): \(latest)"))
        } else if case .upToDate(let latest) = updateChecker.status(for: backend) {
            showToast(t("\(backend.shortBadgeName) 已是最新版 (\(latest))", "\(backend.shortBadgeName) is up to date (\(latest))"))
        } else if case .failed(let raw) = updateChecker.status(for: backend) {
            let reason = RuntimeUpdateChecker.localizedFailureSummary(for: raw, lang: lang)
            showToast(t("\(backend.shortBadgeName) 检查失败：\(reason)", "\(backend.shortBadgeName) check failed: \(reason)"))
        }
    }

    public func revealRuntimeInFinder(_ resolved: ResolvedRuntime) {
        if let url = resolved.revealURL ?? storageManager.revealURL(for: resolved) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            openRuntimesFolder()
        }
    }

    public func uninstallRuntime(_ backend: RuntimeBackend, moveToTrash: Bool) async {
        do {
            let result = try storageManager.uninstall(backend: backend, moveToTrash: moveToTrash)
            await refreshRuntimes()
            await updateChecker.checkAll(resolvedRuntimes: resolvedRuntimes)
            let verb = result.movedToTrash ? t("已移至废纸篓：", "Moved to Trash: ") : t("已彻底卸载：", "Removed: ")
            let suffix = t("（释放 \(result.formattedReclaimedSize)）", " (reclaimed \(result.formattedReclaimedSize))")
            showToast("\(verb)\(backend.shortBadgeName)\(suffix)")
        } catch {
            bannerError = error.localizedDescription
        }
    }

    // MARK: - Tier 3 Micro-Wine Container & DXMT Actions

    public func installDXMT() {
        guard dxmtInstallTask == nil else { return }
        dxmtInstallState = .fetchingMetadata
        let wineMgr = microWineManager

        dxmtInstallTask = Task { [weak self] in
            guard let self else { return }
            defer { self.dxmtInstallTask = nil }
            do {
                let version = try await wineMgr.installDXMT { [weak self] progress, detail in
                    Task { @MainActor [weak self] in
                        guard let self, self.dxmtInstallTask != nil else { return }
                        self.dxmtInstallState = .downloading(progress: progress, detail: detail)
                    }
                }
                self.dxmtInstallState = .installed(wineMgr.dxmtRootURL)
                await self.refreshRuntimes()
                self.showToast("Installed DXMT \(version) (Direct3D 10/11 → Metal)")
            } catch {
                let nsError = error as NSError
                let isCancel = error is CancellationError
                    || Task.isCancelled
                    || (error as? URLError)?.code == .cancelled
                    || (nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled)
                if isCancel {
                    self.dxmtInstallState = .idle
                } else {
                    self.dxmtInstallState = .failed(error.localizedDescription)
                }
            }
        }
    }

    public func cancelDXMTInstall() {
        dxmtInstallTask?.cancel()
        dxmtInstallTask = nil
        dxmtInstallState = .idle
    }

    public func uninstallDXMT(moveToTrash: Bool = true) async {
        do {
            let reclaimed = try microWineManager.uninstallDXMT(moveToTrash: moveToTrash)
            dxmtInstallState = .idle
            await refreshRuntimes()
            showToast("Removed DXMT (reclaimed \(RuntimeStorageManager.formatBytes(reclaimed)))")
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func initializeDefaultWinePrefix() async {
        guard let wineExe = resolvedRuntime(for: .microWine)?.executableURL else {
            bannerError = LaunchError.runtimeNotInstalled(.microWine).localizedDescription
            return
        }
        isBusy = true
        busyMessage = "Initializing Micro-Wine container (CJK fonts & Shift-JIS)..."
        defer { isBusy = false; busyMessage = "" }
        do {
            let cfg = WineGameConfig()
            try await microWineManager.provisionPrefixIfNeeded(
                prefixURL: microWineManager.defaultPrefixURL,
                wineExecutable: wineExe,
                config: cfg,
                useDXMT: microWineManager.shouldUseDXMT(config: cfg),
                forceReapply: true
            )
            await refreshRuntimes()
            showToast("Micro-Wine container & CJK fonts verified")
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func resetDefaultWinePrefix() async {
        let wineExe = resolvedRuntime(for: .microWine)?.executableURL
        do {
            try microWineManager.resetPrefix(at: microWineManager.defaultPrefixURL, wineExecutable: wineExe)
            await refreshRuntimes()
            showToast("Reset Micro-Wine container prefix")
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func openWinePrefixDriveC(for game: GameEntry? = nil) {
        let prefixURL = game.map { microWineManager.prefixURL(for: $0) } ?? microWineManager.defaultPrefixURL
        let driveC = prefixURL.appendingPathComponent("drive_c", isDirectory: true)
        let target = FileManager.default.fileExists(atPath: driveC.path) ? driveC : prefixURL
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([target])
    }

    public func openWineConfig(for game: GameEntry? = nil) {
        guard let wineExe = resolvedRuntime(for: .microWine)?.executableURL else {
            bannerError = LaunchError.runtimeNotInstalled(.microWine).localizedDescription
            return
        }
        let prefixURL = game.map { microWineManager.prefixURL(for: $0) } ?? microWineManager.defaultPrefixURL
        do {
            try microWineManager.launchWinecfg(prefixURL: prefixURL, wineExecutable: wineExe)
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func killWineServer(for game: GameEntry? = nil) {
        guard let wineExe = resolvedRuntime(for: .microWine)?.executableURL else { return }
        let prefixURL = game.map { microWineManager.prefixURL(for: $0) } ?? microWineManager.defaultPrefixURL
        microWineManager.killWineserver(prefixURL: prefixURL, wineExecutable: wineExe)
        showToast("Stopped wineserver for \(prefixURL.lastPathComponent)")
    }

    // MARK: - Import Workflows (Single Game & Batch Folder Scan)

    public func pickAndImportFolder() {
        let panel = NSOpenPanel()
        panel.title = "Import Game Folder(s), .exe, or .swf"
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        var types: [UTType] = [.folder]
        if let swfType = UTType(filenameExtension: "swf") { types.append(swfType) }
        if let exeType = UTType(filenameExtension: "exe") { types.append(exeType) }
        panel.allowedContentTypes = types
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                for url in urls {
                    await self.importURL(url)
                }
            }
        }
    }

    public func pickAndImportArchive() {
        let panel = NSOpenPanel()
        panel.title = "Import Game Archive (Auto Shift-JIS/GBK Decoding)"
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        var types: [UTType] = [.zip]
        if let sevenZ = UTType(filenameExtension: "7z") { types.append(sevenZ) }
        if let rar = UTType(filenameExtension: "rar") { types.append(rar) }
        panel.allowedContentTypes = types
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                await self?.importURL(url)
            }
        }
    }

    public func importURL(_ url: URL) async {
        let ext = url.pathExtension.lowercased()
        if ["zip", "7z", "rar"].contains(ext) {
            await importArchive(at: url)
            return
        }

        isBusy = true
        busyMessage = "Scanning \(url.lastPathComponent)..."
        defer { isBusy = false; busyMessage = "" }

        do {
            let scanner = fingerprinter
            let results = try await Task.detached(priority: .userInitiated) {
                try scanner.scanBatch(at: url)
            }.value
            var lastImported: GameEntry?
            for result in results {
                let entry = makeGameEntry(from: result)
                try await libraryStore.addOrUpdate(entry)
                lastImported = entry
            }
            await reloadLibrary()
            if let last = lastImported {
                selectedGameID = last.id
                if results.count == 1 {
                    let ready = resolvedRuntime(for: last.preferredBackend)?.isAvailable ?? false
                    let hint = ready ? "\(last.preferredBackend.shortBadgeName) ready" : "Install \(last.preferredBackend.shortBadgeName) in 1 click"
                    showToast("Imported \"\(last.displayTitle)\" (\(last.engine.shortBadge) · \(hint))")
                } else {
                    showToast("Imported \(results.count) games from \"\(url.lastPathComponent)\"")
                }
            }
        } catch {
            bannerError = error.localizedDescription
        }
    }

    private func importArchive(at archiveURL: URL) async {
        isBusy = true
        busyMessage = "Extracting \(archiveURL.lastPathComponent) (detecting Shift-JIS/GBK/UTF-8)..."
        defer { isBusy = false; busyMessage = "" }

        let baseName = archiveURL.deletingPathExtension().lastPathComponent
        let dest = saveManager.importedGamesRootURL.appendingPathComponent("\(baseName)-\(UUID().uuidString.prefix(6))", isDirectory: true)

        do {
            let extractor = archiveExtractor
            let extractResult = try await Task.detached(priority: .userInitiated) {
                try extractor.extract(archiveURL: archiveURL, to: dest)
            }.value

            let scanner = fingerprinter
            let results = try await Task.detached(priority: .userInitiated) {
                try scanner.scanBatch(at: extractResult.destinationURL)
            }.value
            var lastEntry: GameEntry?
            for fingerprint in results {
                let entry = makeGameEntry(from: fingerprint)
                try await libraryStore.addOrUpdate(entry)
                lastEntry = entry
            }
            await reloadLibrary()
            if let last = lastEntry {
                selectedGameID = last.id
                if results.count == 1 {
                    showToast("Extracted \(extractResult.extractedFileCount) files (\(extractResult.detectedFilenameEncoding)) → \"\(last.displayTitle)\"")
                } else {
                    showToast("Extracted & imported \(results.count) games (\(extractResult.detectedFilenameEncoding))")
                }
            }
        } catch {
            bannerError = error.localizedDescription
        }
    }

    private func makeGameEntry(from result: FingerprintResult) -> GameEntry {
        let mtoolPath = result.resolvedRootURL.appendingPathComponent("ManualTransFile.json")
        let hasMTool = FileManager.default.fileExists(atPath: mtoolPath.path)
        return GameEntry(
            title: result.suggestedTitle,
            rootPath: result.resolvedRootURL.path,
            engine: result.engine,
            subEngineDetail: result.subEngineDetail,
            preferredBackend: result.recommendedBackend,
            entryRelativePath: result.entryRelativePath,
            iconRelativePath: result.iconRelativePath,
            encodingPreference: result.suggestedEncoding,
            mtoolDictionaryPath: hasMTool ? mtoolPath.path : nil,
            warnings: result.warnings
        )
    }

    public func createAndImportDemoGame() async {
        let demoDir = saveManager.importedGamesRootURL.appendingPathComponent("HakuPlay-Demo-RPG", isDirectory: true)
        do {
            _ = try DemoGameBuilder().createDemoGame(at: demoDir)
            await importURL(demoDir)
        } catch {
            bannerError = error.localizedDescription
        }
    }

    // MARK: - Launch & Session Management

    public func launch(_ game: GameEntry) async {
        do {
            // Silently refresh built-in Demo RPG assets (e.g. HP / Audio / NoClip) if upgraded from an older build
            _ = DemoGameBuilder().upgradeDemoGameIfNeeded(at: game.rootURL)

            let saveDir = try saveManager.saveDirectory(for: game.id)
            let configDir = try saveManager.configDirectory(for: game.id)
            let customPaths = await libraryStore.customRuntimePaths()
            let resolved = runtimeRegistry.resolve(
                game.preferredBackend,
                customPath: customPaths[game.preferredBackend],
                includeDiskSize: false
            )

            let sessionID = UUID()
            let companionDylibURL = SessionControlChannel.locateCompanionDylib()
            let controlChannel: SessionControlChannel? = (
                SessionControlChannel.supportsCompanionInjection(backend: game.preferredBackend) && companionDylibURL != nil
            ) ? SessionControlChannel(sessionID: sessionID, renderEnabled: !game.usesNativeWineWindow) : nil

            let activeWinePrefixes = Set(
                activeSessions
                    .filter { $0.isRunning && $0.backend == .microWine }
                    .compactMap(\.activeWinePrefixPath)
            )
            let resolvedConfig = GameLaunchConfigResolver.resolve(
                game: game,
                globalEnhancementMode: settings.enhancementMode ?? .original,
                globalEnhancementLimit: settings.enhancementLimit,
                globalSpeed: settings.defaultGameSpeed,
                globalVolume: settings.defaultGameVolume,
                globalStartMuted: settings.defaultStartMuted,
                runtimeDefaults: settings.runtimeDefaults
            )
            let containerInspection: WineContainerInspection? = (game.preferredBackend == .microWine)
                ? microWineManager.inspectContainer(
                    for: game,
                    allGames: games,
                    activePrefixPaths: activeWinePrefixes,
                    runtimeDefaults: settings.runtimeDefaults
                )
                : nil
            let effectivePrefixURL = containerInspection?.resolvedPrefixURL

            let plan: LaunchPlan
            do {
                plan = try launcher.buildLaunchPlan(
                    for: game,
                    runtimeURL: resolved.executableURL,
                    saveDirectoryURL: saveDir,
                    configDirectoryURL: configDir,
                    hardware: hardwareProfile,
                    saveManager: saveManager,
                    sessionID: sessionID,
                    controlSHMPath: controlChannel?.fileURL.path,
                    companionDylibURL: companionDylibURL,
                    winePrefixOverrideURL: effectivePrefixURL,
                    runtimeDefaults: settings.runtimeDefaults
                )
            } catch {
                controlChannel?.closeAndCleanup()
                throw error
            }

            let dxmtInspection: MicroWineManager.DXMTConfigInspection? = (plan.backend == .microWine)
                ? microWineManager.inspectDXMTConfig(
                    config: resolvedConfig.wineConfig,
                    gameRootURL: game.rootURL,
                    useDXMT: microWineManager.shouldUseDXMT(config: resolvedConfig.wineConfig, game: game)
                )
                : nil
            let dxmtSwapchainFactor: Double? = (dxmtInspection?.isSwapchainUpscalingActive == true)
                ? dxmtInspection?.effectiveFactor
                : nil

            let initialSpeed = resolvedConfig.speed
            let initialVolume = resolvedConfig.volume
            let initialMuted = resolvedConfig.startMuted
            let hasGameDisplayOverride = game.enhancementModeOverride != nil || game.enhancementLimitOverride != nil
            let initialHDFactor: HDUpscaleFactor
            let initialHDStyle: HDUpscaleStyle
            let initialLimit = resolvedConfig.enhancementLimit
            if game.usesNativeWineWindow || dxmtSwapchainFactor != nil {
                initialHDFactor = .off1x
                initialHDStyle = resolvedConfig.enhancementMode.style
            } else if !hasGameDisplayOverride && settings.enhancementMode == nil {
                initialHDFactor = settings.defaultUpscaleFactor
                initialHDStyle = settings.upscaleStyle
            } else {
                initialHDFactor = resolvedConfig.enhancementMode.factor
                initialHDStyle = resolvedConfig.enhancementMode.style
            }
            controlChannel?.updateControl(
                speed: initialSpeed,
                volume: initialVolume,
                muted: initialMuted,
                upscaleMode: initialHDStyle.companionModeCode(factor: initialHDFactor),
                upscaleScaleFactor: initialHDFactor.floatScale,
                limitWidth: UInt32(dxmtSwapchainFactor != nil ? 0 : initialLimit.rawValue)
            )

            if plan.backend == .microWine, let wineExe = resolved.executableURL {
                let prefixURL = effectivePrefixURL ?? microWineManager.prefixURL(for: game)
                if !microWineManager.isPrefixProvisioned(at: prefixURL) {
                    _ = microWineManager.cloneDefaultPrefixIfPossible(to: prefixURL, activePrefixPaths: activeWinePrefixes)
                }
                let alreadyBooted = microWineManager.isPrefixProvisioned(at: prefixURL)
                let needsUpgrade = microWineManager.needsPrefixUpgrade(at: prefixURL)
                let needsRegistrySync = alreadyBooted && microWineManager.needsManagedRegistrySync(at: prefixURL, config: resolvedConfig.wineConfig)
                let sharedIsBusy = (prefixURL == microWineManager.defaultPrefixURL) && activeWinePrefixes.contains(prefixURL.path)
                if (!alreadyBooted || needsUpgrade || needsRegistrySync) && !sharedIsBusy {
                    isBusy = true
                    busyMessage = alreadyBooted
                        ? "Upgrading Micro-Wine CJK fonts & registry..."
                        : "Initializing Micro-Wine container (CJK fonts & Shift-JIS)..."
                    defer { isBusy = false; busyMessage = "" }
                    try await microWineManager.provisionPrefixIfNeeded(
                        prefixURL: prefixURL,
                        wineExecutable: wineExe,
                        config: resolvedConfig.wineConfig,
                        useDXMT: microWineManager.shouldUseDXMT(config: resolvedConfig.wineConfig, game: game)
                    )
                    await refreshRuntimes()
                }
            }

            if plan.usesEmbeddedWebRuntime {
                controlChannel?.closeAndCleanup()
                if let existing = webControllers[game.id] {
                    existing.showAndFocus()
                    return
                }

                let dict = MToolDictionary()
                let session = RunningSession(id: sessionID, game: game, backend: .wkWebView)
                session.speedMultiplier = initialSpeed
                session.volume = initialVolume
                session.isMuted = initialMuted
                session.upscaleFactor = initialHDFactor
                session.upscaleStyle = initialHDStyle
                session.enhancementLimit = initialLimit
                session.supportsLiveSpeed = true
                session.supportsLiveAudio = true
                let webManifest = SessionDiagnosticManifest(
                    sessionID: sessionID,
                    appVersion: appUpdateManager.currentVersion.formatted,
                    appEdition: hardwareProfile.editionLabel,
                    hardware: hardwareProfile,
                    gameID: game.id,
                    gameTitle: game.displayTitle,
                    gameEngine: game.engine.rawValue,
                    gameRootPath: game.rootURL.path,
                    saveDirectoryPath: saveDir.path,
                    backend: RuntimeBackend.wkWebView.rawValue,
                    executablePath: nil,
                    arguments: [],
                    workingDirectoryPath: game.rootURL.path,
                    environment: [:],
                    launchNotes: ["Embedded WKWebView runtime"]
                )
                diagnosticsStore.beginSession(manifest: webManifest)
                let diagStore = diagnosticsStore
                session.onRawLogChunk = { chunk in
                    diagStore.appendLog(sessionID: sessionID, chunk: chunk)
                }
                activeSessions.append(session)

                let controller = WebGameWindowController(
                    game: game,
                    saveDirectoryURL: saveDir,
                    mtoolDictionary: dict,
                    initialSpeed: initialSpeed,
                    initialVolume: initialVolume,
                    initialMuted: initialMuted,
                    initialUpscaleFactor: initialHDFactor,
                    initialUpscaleStyle: initialHDStyle,
                    initialLimit: initialLimit,
                    onEnhancement: { [weak self, weak session] mode in
                        guard let session else { return }
                        self?.updateSessionControl(session, upscaleFactor: mode.factor, upscaleStyle: mode.style)
                    },
                    onPresentation: { [weak session] info in
                        guard let session, info.mode == session.enhancement.rawValue,
                              info.limit == session.enhancementLimit.rawValue else { return }
                        session.webPresentation = info
                    },
                    language: settings.appLanguage,
                    autoSnapshotBeforeTrainer: settings.autoSnapshotBeforeTrainer,
                    enableMissingImageGuard: resolvedConfig.webEnableMissingImageGuard,
                    enableAudioSiblingFallback: resolvedConfig.webEnableAudioSiblingFallback,
                    customUserScript: resolvedConfig.webCustomUserScript,
                    onOpenOCROverlay: { [weak self] anchorWindow in
                        self?.toggleOCROverlay(anchorWindow: anchorWindow)
                    },
                    onAudioSpeedChanged: { [weak self] speed, volume, muted in
                        session.speedMultiplier = speed
                        session.volume = volume
                        session.isMuted = muted
                        self?.onPopoverLayoutChanged?()
                        self?.onMenuBarPinsChanged?()
                    },
                    onFPSMeasured: { [weak self] fps in
                        self?.telemetryMonitor.reportLiveFPS(sessionID: session.id, fps: fps, source: .webRuntimeRAF)
                    },
                    onDiagnosticLog: { [weak session] line in
                        Task { @MainActor in
                            session?.appendLog(line)
                        }
                    },
                    onWindowClosed: { [weak self] elapsed in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            let errors = LaunchDiagnosticsAnalyzer.filterLogNoise(session.logs)
                                .filter { $0.lowercased().contains("error") || $0.lowercased().contains("failed") || $0.lowercased().contains("blocked") }
                            self.diagnosticsStore.finishSession(
                                sessionID: session.id,
                                exitCode: 0,
                                wasTerminatedByUser: true,
                                filteredErrors: errors
                            )
                            session.markEmbeddedClosed()
                            self.webControllers.removeValue(forKey: game.id)
                            self.activeSessions.removeAll { $0.id == session.id }
                            try? await self.libraryStore.recordSessionPlayTime(id: game.id, elapsed: elapsed)
                            await self.reloadLibrary()
                        }
                    }
                )
                webControllers[game.id] = controller
                controller.showAndFocus()
                return
            }

            // Auto-prune stale exited sessions for the same game on relaunch
            let staleIDs = activeSessions.filter { !$0.isRunning && $0.game.id == game.id }.map(\.id)
            activeSessions.removeAll { !$0.isRunning && $0.game.id == game.id }
            for sid in staleIDs { sessionDiagnostics.removeValue(forKey: sid) }

            let session = RunningSession(id: sessionID, game: game, backend: plan.backend)
            session.controlChannel = controlChannel
            session.activeWinePrefixPath = effectivePrefixURL?.path
            session.dxmtSwapchainUpscalingFactor = dxmtSwapchainFactor
            session.speedMultiplier = initialSpeed
            session.volume = initialVolume
            session.isMuted = initialMuted
            session.upscaleFactor = initialHDFactor
            session.upscaleStyle = initialHDStyle
            session.enhancementLimit = initialLimit
            session.supportsLiveSpeed = (controlChannel != nil)
            session.supportsLiveAudio = (controlChannel != nil)
            session.onProcessStarted = { [weak self] _ in
                self?.syncTelemetrySessions()
            }
            let resolvedExe = resolved.executableURL
            session.onLogsAppended = { [weak self] currentLogs in
                guard let self,
                      !session.wasTerminatedByUser,
                      self.sessionDiagnostics[session.id] == nil else { return }
                if let report = LaunchDiagnosticsAnalyzer.analyze(
                    game: game,
                    backend: plan.backend,
                    exitCode: nil,
                    logs: currentLogs,
                    wineExecutableURL: resolvedExe,
                    sessionID: session.id
                ) {
                    self.sessionDiagnostics[session.id] = report
                    if self.activeDiagnostic == nil {
                        self.activeDiagnostic = report
                    }
                }
            }
            let extManifest = SessionDiagnosticManifest(
                sessionID: sessionID,
                appVersion: appUpdateManager.currentVersion.formatted,
                appEdition: hardwareProfile.editionLabel,
                hardware: hardwareProfile,
                gameID: game.id,
                gameTitle: game.displayTitle,
                gameEngine: game.engine.rawValue,
                gameRootPath: game.rootURL.path,
                saveDirectoryPath: saveDir.path,
                backend: plan.backend.rawValue,
                executablePath: plan.executableURL?.path,
                arguments: plan.arguments,
                workingDirectoryPath: plan.workingDirectoryURL.path,
                environment: plan.environment,
                winePrefixPath: effectivePrefixURL?.path,
                generatedConfigPath: plan.generatedConfigURL?.path,
                launchNotes: plan.notes
            )
            diagnosticsStore.beginSession(manifest: extManifest)
            let extDiagStore = diagnosticsStore
            session.onRawLogChunk = { chunk in
                extDiagStore.appendLog(sessionID: sessionID, chunk: chunk)
            }
            activeSessions.append(session)

            do {
                try session.startProcess(plan: plan) { [weak self] elapsed in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.syncTelemetrySessions()
                        self.onSessionsChanged?()
                        self.onMenuBarPinsChanged?()
                        let filteredErrs = LaunchDiagnosticsAnalyzer.filterLogNoise(session.logs)
                            .filter { $0.lowercased().contains("error") || $0.lowercased().contains("err:") || $0.lowercased().contains("failed") || $0.lowercased().contains("exception") || $0.lowercased().contains("dyld") }
                        self.diagnosticsStore.finishSession(
                            sessionID: session.id,
                            exitCode: session.exitCode,
                            wasTerminatedByUser: session.wasTerminatedByUser,
                            filteredErrors: filteredErrs
                        )
                        if !session.wasTerminatedByUser, let code = session.exitCode, code != 0 {
                            if let report = LaunchDiagnosticsAnalyzer.analyze(
                                game: game,
                                backend: plan.backend,
                                exitCode: code,
                                logs: session.logs,
                                wineExecutableURL: resolvedExe,
                                sessionID: session.id
                            ) {
                                self.sessionDiagnostics[session.id] = report
                                self.activeDiagnostic = report
                            }
                        }
                        try? await self.libraryStore.recordSessionPlayTime(id: game.id, elapsed: elapsed)
                        await self.reloadLibrary()
                    }
                }
                syncTelemetrySessions()
            } catch {
                controlChannel?.closeAndCleanup()
                session.controlChannel = nil
                activeSessions.removeAll { $0.id == session.id }
                throw error
            }

            showToast(t("已通过 \(plan.backend.shortBadgeName) 启动「\(game.displayTitle)」", "Launched \(game.displayTitle) via \(plan.backend.shortBadgeName)"))
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func performDiagnosticAction(_ action: DiagnosticQuickAction, for report: LaunchDiagnosticReport) async {
        let currentGame = games.first(where: { $0.id == report.game.id }) ?? report.game

        switch action {
        case .switchBackendAndRelaunch(let newBackend):
            activeDiagnostic = nil
            if let sid = report.sessionID,
               let running = activeSessions.first(where: { $0.id == sid && $0.isRunning }) {
                running.terminate()
            }
            var updated = currentGame
            updated.preferredBackend = newBackend
            await updateGame(updated)
            if resolvedRuntime(for: newBackend)?.isAvailable == true {
                await launch(updated)
            } else if RuntimeInstallCatalog.canAutoInstall(newBackend) {
                selectedSidebar = .runtimes
                installRuntime(newBackend, autoLaunchGame: updated)
            } else {
                selectedSidebar = .runtimes
            }

        case .upgradeMicroWineToCX:
            activeDiagnostic = nil
            if let sid = report.sessionID,
               let running = activeSessions.first(where: { $0.id == sid && $0.isRunning }) {
                running.terminate()
            }
            var updated = currentGame
            updated.preferredBackend = .microWine
            await updateGame(updated)
            selectedSidebar = .runtimes
            installRuntime(.microWine, autoLaunchGame: updated)

        case .switchLocaleAndRelaunch(let locale):
            activeDiagnostic = nil
            if let sid = report.sessionID,
               let running = activeSessions.first(where: { $0.id == sid && $0.isRunning }) {
                running.terminate()
            }
            var updated = currentGame
            updated.localePreset = locale
            await updateGame(updated)
            await launch(updated)

        case .switchWineGraphicsAndRelaunch(let gfx):
            activeDiagnostic = nil
            if let sid = report.sessionID,
               let running = activeSessions.first(where: { $0.id == sid && $0.isRunning }) {
                running.terminate()
            }
            var updated = currentGame
            var wineCfg = updated.wineConfig ?? WineGameConfig()
            wineCfg.graphicsBackend = gfx
            updated.wineConfig = wineCfg
            await updateGame(updated)
            await launch(updated)

        case .openGameSettings:
            activeDiagnostic = nil
            inspectingGame = currentGame

        case .openRuntimeManager:
            activeDiagnostic = nil
            selectedSidebar = .runtimes

        case .viewFullLogs:
            activeDiagnostic = nil
            if let sid = report.sessionID,
               let session = activeSessions.first(where: { $0.id == sid }) {
                viewingSessionLogs = session
            } else if let latest = activeSessions.last(where: { $0.game.id == currentGame.id }) {
                viewingSessionLogs = latest
            }

        case .revealGameFolder:
            NSWorkspace.shared.activateFileViewerSelecting([currentGame.rootURL])
        }
    }

    public func stopSession(_ session: RunningSession) {
        if session.backend == .wkWebView {
            if let wc = webControllers[session.game.id] {
                wc.window?.close()
            } else {
                session.markEmbeddedClosed()
                activeSessions.removeAll { $0.id == session.id }
            }
        } else {
            session.terminate()
        }
    }

    public func focusSession(_ session: RunningSession) {
        selectedControlSessionID = session.id
        if session.backend == .wkWebView {
            webControllers[session.game.id]?.showAndFocus()
        } else {
            let pid = session.controlChannel?.readTelemetry().gamePID ?? session.processIdentifier
            if let pid, let app = NSRunningApplication(processIdentifier: pid) {
                app.activate(options: [.activateAllWindows])
            }
        }
    }

    public func dismissSession(_ session: RunningSession) {
        activeSessions.removeAll { $0.id == session.id }
        sessionDiagnostics.removeValue(forKey: session.id)
    }

    public func clearExitedSessions() {
        let exitedIDs = activeSessions.filter { !$0.isRunning }.map(\.id)
        activeSessions.removeAll { !$0.isRunning }
        for sid in exitedIDs { sessionDiagnostics.removeValue(forKey: sid) }
    }

    public func terminateAllRunningProcesses() {
        for session in activeSessions where session.isRunning && session.backend != .wkWebView {
            session.terminate()
        }
    }

    public func updateGame(_ updated: GameEntry) async {
        do {
            try await libraryStore.addOrUpdate(updated)
            await reloadLibrary()
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func saveSessionEnhancementAsGameDefault(_ session: RunningSession) async {
        var updated = games.first(where: { $0.id == session.game.id }) ?? session.game
        updated.enhancementModeOverride = session.enhancement
        updated.enhancementLimitOverride = session.enhancementLimit
        await updateGame(updated)
        showToast(t(
            "已将「\(session.enhancement.title(lang))」保存为本游戏默认",
            "Saved \"\(session.enhancement.title(lang))\" as default for this game"
        ))
    }

    public func toggleFavorite(_ game: GameEntry) async {
        var copy = game
        copy.isFavorite.toggle()
        await updateGame(copy)
    }

    public func removeGame(_ game: GameEntry) async {
        do {
            try await libraryStore.remove(id: game.id)
            await reloadLibrary()
            if selectedGameID == game.id { selectedGameID = nil }
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func locateRuntimeBinary(for backend: RuntimeBackend) {
        let panel = NSOpenPanel()
        panel.title = "Locate \(backend.displayName) (.app or executable)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                try? await self.libraryStore.setCustomRuntimePath(url.path, for: backend)
                await self.refreshRuntimes()
                self.showToast("Updated path for \(backend.shortBadgeName)")
            }
        }
    }

    public func clearRuntimeBinary(for backend: RuntimeBackend) {
        Task {
            try? await libraryStore.setCustomRuntimePath(nil, for: backend)
            await refreshRuntimes()
        }
    }

    public func openRuntimesFolder() {
        try? FileManager.default.createDirectory(at: saveManager.runtimesRootURL, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([saveManager.runtimesRootURL])
    }

    public func toggleOCROverlay(anchorWindow: NSWindow? = nil) {
        if ocrController == nil {
            ocrController = OCROverlayWindowController(
                mtoolDictionary: sharedMToolDictionary,
                translationSettings: translationSettings,
                language: settings.appLanguage,
                activeGameWindowHintsProvider: { [weak self] in
                    self?.activeGameWindowHints() ?? ([], [])
                }
            )
            ocrController?.onVisibilityChanged = { [weak self] visible in
                self?.isOCROverlayVisible = visible
                self?.onMenuBarPinsChanged?()
            }
            ocrController?.onSettingsMutated = { [weak self] updated in
                self?.translationSettings = updated
            }
            ocrController?.updateAppearance(settings.appAppearanceMode.nsAppearance)
        } else {
            ocrController?.updateLanguage(settings.appLanguage)
        }
        let targetAnchor = anchorWindow ?? NSApp.keyWindow ?? NSApp.mainWindow
        ocrController?.toggleVisibility(relativeTo: targetAnchor)
    }

    public func loadSharedMToolDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Load Global MTool ManualTransFile.json for OCR"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await self.sharedMToolDictionary.load(from: url)
                    let count = await self.sharedMToolDictionary.count
                    self.showToast("Loaded \(count) MTool dictionary entries for OCR")
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func exportSharedMToolDictionary() {
        let panel = NSSavePanel()
        panel.title = "Export Shared MTool ManualTransFile.json"
        panel.nameFieldStringValue = "ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        FilePanelPresenter.presentSave(panel) { [weak self] response, url in
            guard response == .OK, let url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await self.sharedMToolDictionary.save(to: url, includePendingUntranslated: true)
                    self.showToast("Exported \(url.lastPathComponent)")
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func checkForAppUpdate(userInitiated: Bool = true) {
        appUpdateManager.checkForUpdates(settings: settings, userInitiated: userInitiated)
    }

    public func downloadAndPrepareAppUpdate(_ release: AppReleaseInfo) {
        appUpdateManager.downloadAndPrepareUpdate(release: release, settings: settings)
    }

    public func installAndRelaunchAppUpdate() {
        appUpdateManager.installAndRelaunch(language: lang)
    }

    public func applyPersistentLocalSigning() {
        localSigningManager.applyPersistentLocalSignature(language: lang) { [weak self] success in
            guard let self, success else { return }
            self.showToast(self.t(
                "持久化签名已就绪，以后自动更新不再需要重新授权录屏权限",
                "Persistent signing enabled — Screen Recording & Accessibility stay granted across updates",
            ))
        }
    }

    public func exportSigningCertificateP12(passphrase: String) {
        let panel = NSSavePanel()
        panel.title = t("导出加密签名证书 (.p12)", "Export Encrypted Signing Certificate (.p12)")
        panel.nameFieldStringValue = "Playfolio-Local-Signing.p12"
        panel.allowedContentTypes = [UTType(filenameExtension: "p12") ?? .data]
        FilePanelPresenter.presentSave(panel) { [weak self] response, url in
            guard response == .OK, let url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.localSigningManager.exportSigningIdentityP12(to: url, passphrase: passphrase, language: self.lang) { success in
                    if success {
                        self.flashSettingsNotice(self.t("已导出 .p12 签名证书", "Exported .p12 signing cert"))
                    }
                }
            }
        }
    }

    public func importSigningCertificateP12(passphrase: String) {
        let panel = NSOpenPanel()
        panel.title = t("导入签名证书 (.p12)", "Import Signing Certificate (.p12)")
        panel.allowedContentTypes = [UTType(filenameExtension: "p12") ?? .data]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.localSigningManager.importSigningIdentityP12(from: url, passphrase: passphrase, language: self.lang) { success in
                    if success {
                        self.flashSettingsNotice(self.t("已导入 .p12 并重签", "Imported .p12 & re-signed"))
                    }
                }
            }
        }
    }

    // MARK: - Transactional Configuration Undo/Redo, Checkpoints & Undoable Resets

    public func currentConfigurationState() -> AppConfigurationState {
        AppConfigurationState(settings: settings.makeSnapshot(), translation: translationSettings)
    }

    public func applyConfigurationState(_ state: AppConfigurationState) {
        settings.applySnapshot(state.settings)
        settings.flushPersistence()
        translationSettings = state.translation
        if let restoredGames = state.gameEntrySnapshots, !restoredGames.isEmpty {
            for restored in restoredGames {
                if let idx = games.firstIndex(where: { $0.id == restored.id }) {
                    games[idx] = restored
                }
                Task { try? await libraryStore.addOrUpdate(restored) }
            }
        }
        for controller in webControllers.values {
            controller.updateLanguage(settings.appLanguage)
        }
        ocrController?.updateLanguage(settings.appLanguage)
        applyAppearanceAndHoverStyle()
        syncPopoverStudioFromSettings(force: true)
        syncDiagnosticRetentionPolicy()
        syncMCPReadSnapshot()
        syncLocalMCPServerState()
        notifyPopoverLayoutChanged()
        onLanguageChanged?()
    }

    public func recordSettingsChange(
        scope: ConfigUndoScope,
        coalesceKey: String? = nil,
        titleZh: String,
        titleEn: String,
        notifyInline: Bool = false,
        mutate: () -> Void
    ) {
        let before = currentConfigurationState()
        mutate()
        let after = currentConfigurationState()
        configUndoManager.record(
            scope: scope,
            coalesceKey: coalesceKey,
            titleZh: titleZh,
            titleEn: titleEn,
            before: before,
            after: after
        )
        if notifyInline && before != after {
            flashSettingsNotice(t("已更新：\(titleZh) · 可按 ⌘Z 撤回", "Updated: \(titleEn) · Undo with ⌘Z"))
            if !settingsSearchQuery.isEmpty {
                DispatchQueue.main.async {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                }
            }
        }
    }

    public func undoConfigurationChange() {
        guard let entry = configUndoManager.undo() else { return }
        applyConfigurationState(entry.before)
        let msg = t("已撤回：\(entry.titleZh)", "Undid: \(entry.titleEn)")
        if isSettingsWindowVisible {
            flashSettingsNotice(msg)
        } else {
            showToast(msg)
        }
    }

    public func redoConfigurationChange() {
        guard let entry = configUndoManager.redo() else { return }
        applyConfigurationState(entry.after)
        let msg = t("已重做：\(entry.titleZh)", "Redid: \(entry.titleEn)")
        if isSettingsWindowVisible {
            flashSettingsNotice(msg)
        } else {
            showToast(msg)
        }
    }

    public func refreshCheckpoints() {
        recentCheckpoints = checkpointManager.listCheckpoints()
    }

    private func createAutoCheckpoint(reason: String) {
        let envelope = HakuPlayBackupEnvelope(
            appEdition: hardwareProfile.editionLabel,
            appVersion: appUpdateManager.currentVersion.formatted,
            settings: settings.makeSnapshot(),
            translation: TranslationBackupSnapshot(from: translationSettings, includeAPIKey: false),
            gameRecipes: games.isEmpty ? nil : games.map(GameRecipeBackup.init(from:))
        )
        _ = try? checkpointManager.saveCheckpoint(reason: reason, envelope: envelope)
        refreshCheckpoints()
    }

    public func restoreCheckpoint(_ info: SettingsCheckpointInfo) {
        do {
            createAutoCheckpoint(reason: t("恢复检查点前自动保存", "Auto-backup before checkpoint restore"))
            let envelope = try checkpointManager.loadCheckpoint(info)
            let before = currentConfigurationState()
            settings.applySnapshot(envelope.settings)
            settings.flushPersistence()
            if let trans = envelope.translation {
                translationSettings = trans.applying(to: translationSettings)
            }
            let after = currentConfigurationState()
            configUndoManager.record(
                scope: .allSettings,
                titleZh: "恢复检查点「\(info.reason)」",
                titleEn: "Restore checkpoint \"\(info.reason)\"",
                before: before,
                after: after
            )
            applyConfigurationState(after)
            flashSettingsNotice(t("已恢复检查点（可 ⌘Z 撤回）", "Checkpoint restored (undo with ⌘Z)"))
        } catch {
            bannerError = error.localizedDescription
        }
    }

    public func resetSettingsTabToDefaults(_ tab: SettingsTab) {
        let scope: ConfigUndoScope
        let zhLabel: String
        let enLabel: String
        switch tab {
        case .general:
            scope = .general
            zhLabel = "恢复「通用」默认设置"
            enLabel = "Reset General settings to defaults"
        case .updatesAndPermissions:
            scope = .general
            zhLabel = "恢复「更新与权限」默认设置"
            enLabel = "Reset Updates & Access to defaults"
        case .menuBarPopover:
            scope = .appearanceAndPopover
            zhLabel = "恢复「菜单栏与弹窗」默认设置"
            enLabel = "Reset Menu Bar & Popover to defaults"
        case .gameplayDisplay:
            scope = .gameplayAndBoost
            zhLabel = "恢复「游玩与画质」默认设置"
            enLabel = "Reset Gameplay & Display defaults"
        case .translationOCR:
            scope = .general
            zhLabel = "恢复「翻译与 OCR」默认设置"
            enLabel = "Reset Translation & OCR defaults"
        case .backupReset:
            flashSettingsNotice(t("请使用「恢复全部默认设置」或从自动检查点还原", "Use Reset All Settings or restore a checkpoint"))
            return
        case .advancedRuntimes:
            scope = .advancedRuntime
            zhLabel = "恢复「引擎高级默认」设置"
            enLabel = "Reset Engine Defaults"
        case .diagnosticsAI:
            scope = .advancedRuntime
            zhLabel = "恢复「开发者与日志」默认设置"
            enLabel = "Reset Developer & Logs defaults"
        }
        createAutoCheckpoint(reason: zhLabel)
        recordSettingsChange(scope: scope, titleZh: zhLabel, titleEn: enLabel) {
            switch tab {
            case .general:
                settings.resetGeneralCoreToDefaults(preservingOnboarding: true)
            case .updatesAndPermissions:
                settings.resetUpdatesToDefaults()
            case .menuBarPopover:
                settings.resetMenuBarPopoverToDefaults()
            case .gameplayDisplay:
                settings.resetGameplayDisplayOnlyToDefaults()
            case .translationOCR:
                translationSettings = TranslationSettings()
            case .backupReset:
                break
            case .advancedRuntimes:
                settings.runtimeDefaults = GlobalRuntimeDefaults()
                settings.flushPersistence()
            case .diagnosticsAI:
                settings.resetDeveloperAndLogsToDefaults()
            }
        }
        applyConfigurationState(currentConfigurationState())
        flashSettingsNotice(t("已恢复「\(tab.localizedTitle(lang))」默认设置 · 可按 ⌘Z 撤回", "Reset \(tab.localizedTitle(lang)) to defaults · Undo with ⌘Z"))
    }

    public func resetAllSettingsToDefaults() {
        createAutoCheckpoint(reason: "一键恢复全部默认设置前")
        recordSettingsChange(
            scope: .allSettings,
            titleZh: "一键恢复全部默认设置",
            titleEn: "Reset all settings to defaults"
        ) {
            settings.resetAllToDefaults(preservingOnboarding: true)
            translationSettings = TranslationSettings()
        }
        applyConfigurationState(currentConfigurationState())
        flashSettingsNotice(t("已恢复全部默认设置（游戏与存档已保留）· 可按 ⌘Z 撤回", "All settings reset (games & saves kept) · Undo with ⌘Z"))
    }

    public func previewLaunchSummary(for game: GameEntry) -> ResolvedLaunchPreview {
        let saveDir = (try? saveManager.saveDirectory(for: game.id)) ?? saveManager.savesRootURL
        let cfgDir = (try? saveManager.configDirectory(for: game.id)) ?? saveManager.configsRootURL
        return launcher.previewLaunchSummary(
            for: game,
            runtimeURL: resolvedRuntime(for: game.preferredBackend)?.executableURL,
            saveDirectoryURL: saveDir,
            configDirectoryURL: cfgDir,
            runtimeDefaults: settings.runtimeDefaults,
            lang: lang
        )
    }

    public func revealDiagnosticsFolderInFinder() {
        try? FileManager.default.createDirectory(at: diagnosticsStore.rootURL, withIntermediateDirectories: true)
        NSWorkspace.shared.open(diagnosticsStore.rootURL)
    }

    public func revealTranslatedGamesFolder() {
        try? FileManager.default.createDirectory(at: saveManager.translatedGamesRootURL, withIntermediateDirectories: true)
        NSWorkspace.shared.open(saveManager.translatedGamesRootURL)
    }

    @discardableResult
    public func registerTranslatedGameClone(
        from sourceGame: GameEntry,
        clonedURL: URL,
        targetLanguage: TranslationLanguageCode
    ) async -> GameEntry? {
        var cloned = GameEntry(
            title: "\(sourceGame.displayTitle) [\(targetLanguage.localizedName(lang))]",
            rootPath: clonedURL.path,
            engine: sourceGame.engine,
            subEngineDetail: sourceGame.subEngineDetail,
            preferredBackend: sourceGame.preferredBackend,
            entryRelativePath: sourceGame.entryRelativePath,
            iconRelativePath: sourceGame.iconRelativePath,
            localePreset: sourceGame.localePreset,
            encodingPreference: sourceGame.encodingPreference,
            customArguments: sourceGame.customArguments,
            customEnvironment: sourceGame.customEnvironment,
            mtoolDictionaryPath: sourceGame.mtoolDictionaryPath.map { _ in
                let dictURL = clonedURL.appendingPathComponent("ManualTransFile.json")
                return FileManager.default.fileExists(atPath: dictURL.path) ? dictURL.path : ""
            }.flatMap { $0.isEmpty ? nil : $0 },
            warnings: [],
            wineConfig: sourceGame.wineConfig,
            defaultSpeed: sourceGame.defaultSpeed,
            defaultVolume: sourceGame.defaultVolume,
            startMuted: sourceGame.startMuted,
            enhancementModeOverride: sourceGame.enhancementModeOverride,
            enhancementLimitOverride: sourceGame.enhancementLimitOverride,
            engineOverrides: sourceGame.engineOverrides,
            isFavorite: false
        )
        let manualURL = clonedURL.appendingPathComponent("ManualTransFile.json")
        if cloned.mtoolDictionaryPath == nil && FileManager.default.fileExists(atPath: manualURL.path) {
            cloned.mtoolDictionaryPath = manualURL.path
        }
        do {
            try await libraryStore.addOrUpdate(cloned)
            await reloadLibrary()
            showToast(t("已生成无损汉化副本并加入游戏库：\(cloned.displayTitle)", "Created translated clone in Library: \(cloned.displayTitle)"))
            return cloned
        } catch {
            bannerError = error.localizedDescription
            return nil
        }
    }

    // MARK: - Phase 14D: Diagnostics, AI Prompt Studio, Fix Patches & Local MCP

    public func syncMCPReadSnapshot() {
        var execMap: [RuntimeBackend: URL] = [:]
        for (backend, resolved) in resolvedRuntimeMap {
            if let url = resolved.executableURL {
                execMap[backend] = url
            }
        }
        mcpSnapshotBox.update(
            games: games,
            runtimeDefaults: settings.runtimeDefaults,
            language: lang,
            runtimeExecutables: execMap
        )
    }

    public func refreshDiagnosticSessions() {
        recentDiagnosticSessions = diagnosticsStore.listRecentSessions(limit: 200)
        diagnosticStorageStats = diagnosticsStore.storageStats()
    }

    public func syncDiagnosticRetentionPolicy() {
        let policy = DiagnosticRetentionPolicy(
            maxSessionsPerGame: settings.diagnosticLogMaxSessionsPerGame,
            maxAgeDays: settings.diagnosticLogMaxAgeDays,
            maxLogSizeMB: settings.diagnosticLogMaxSizeMB
        )
        diagnosticsStore.updateRetentionPolicy(policy, pruneImmediately: true)
        refreshDiagnosticSessions()
    }

    public func deleteDiagnosticSession(_ session: StoredDiagnosticSession) {
        if diagnosticsStore.deleteSession(session) {
            refreshDiagnosticSessions()
            showToast(t("已删除该条运行日志", "Deleted diagnostic log"))
        } else {
            showToast(t("运行中的会话日志无法删除", "Cannot delete an active session log"))
        }
    }

    public func pruneExpiredDiagnosticLogs() {
        let policy = DiagnosticRetentionPolicy(
            maxSessionsPerGame: settings.diagnosticLogMaxSessionsPerGame,
            maxAgeDays: settings.diagnosticLogMaxAgeDays,
            maxLogSizeMB: settings.diagnosticLogMaxSizeMB
        )
        diagnosticsStore.updateRetentionPolicy(policy, pruneImmediately: false)
        let removed = diagnosticsStore.pruneNow()
        refreshDiagnosticSessions()
        flashSettingsNotice(removed > 0
            ? t("已清理 \(removed) 条过期或超额日志", "Cleaned up \(removed) expired or excess log(s)")
            : t("当前没有需要清理的旧日志", "No old logs need cleanup"))
    }

    public func clearAllDiagnosticLogs() {
        let removed = diagnosticsStore.clearAllSessions()
        refreshDiagnosticSessions()
        flashSettingsNotice(t("已清空 \(removed) 条历史日志（运行中游戏不受影响）", "Cleared \(removed) archived log(s) (active games untouched)"))
    }

    public func syncLocalMCPServerState() {
        syncMCPReadSnapshot()
        let shouldRun = settings.enableLocalMCPServer
        if shouldRun {
            localMCPServer.start()
        } else {
            localMCPServer.stop()
        }
        localMCPStatus = localMCPServer.status
        localMCPAuthToken = localMCPServer.authToken
    }

    @discardableResult
    public func rotateLocalMCPToken() -> String {
        let token = localMCPServer.rotateToken()
        localMCPAuthToken = token
        flashSettingsNotice(t("已重置 MCP 访问令牌", "Rotated MCP bearer token"))
        return token
    }

    public func buildAIDiagnosticPrompt(
        template: AIDiagnosticPromptTemplate,
        game: GameEntry? = nil,
        session: StoredDiagnosticSession? = nil,
        liveLogs: String? = nil,
        filteredErrors: [String] = [],
        userSymptoms: [DiagnosticSymptom] = [],
        userDescription: String = "",
        allowFallbackToLatestSession: Bool = true
    ) -> AIDiagnosticPromptResult {
        let resolvedSession: StoredDiagnosticSession? = session ?? (allowFallbackToLatestSession ? (recentDiagnosticSessions.first ?? diagnosticsStore.latestSession()) : nil)
        let resolvedGame: GameEntry? = game ?? resolvedSession.flatMap { s in
            games.first(where: { $0.id == s.manifest.gameID })
        } ?? (allowFallbackToLatestSession ? games.first : nil)
        let preview = resolvedGame.map { previewLaunchSummary(for: $0) }
        let localRepo = settings.localSourceRepoPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let ctx = AIDiagnosticContext(
            game: resolvedGame,
            session: resolvedSession,
            liveLogText: liveLogs,
            filteredErrors: filteredErrors,
            resolvedPreview: preview,
            hardware: hardwareProfile,
            appVersion: appUpdateManager.currentVersion.formatted,
            appBuild: PlayfolioBrand.buildNumber,
            gitCommit: PlayfolioBrand.gitCommit,
            gitRepoURL: PlayfolioBrand.gitRepoURL,
            appBundlePath: Bundle.main.bundlePath,
            diagnosticsRootPath: diagnosticsStore.rootURL.path,
            runtimesRootPath: saveManager.runtimesRootURL.path,
            savesRootPath: saveManager.savesRootURL.path,
            localSourceRepoPath: localRepo.isEmpty ? nil : localRepo,
            userSymptoms: userSymptoms,
            userDescription: userDescription,
            language: lang
        )
        return AIDiagnosticPromptBuilder.build(template: template, context: ctx)
    }

    public func copyAIDiagnosticPrompt(
        template: AIDiagnosticPromptTemplate,
        game: GameEntry? = nil,
        session: StoredDiagnosticSession? = nil,
        liveLogs: String? = nil,
        filteredErrors: [String] = [],
        userSymptoms: [DiagnosticSymptom] = [],
        userDescription: String = "",
        allowFallbackToLatestSession: Bool = true
    ) {
        let result = buildAIDiagnosticPrompt(
            template: template,
            game: game,
            session: session,
            liveLogs: liveLogs,
            filteredErrors: filteredErrors,
            userSymptoms: userSymptoms,
            userDescription: userDescription,
            allowFallbackToLatestSession: allowFallbackToLatestSession
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(result.prompt, forType: .string)
        let msg = t(
            "已复制 AI 排障 Prompt（~\(result.estimatedTokens) tokens · 已脱敏）",
            "Copied AI diagnostic prompt (~\(result.estimatedTokens) tokens · redacted)"
        )
        if isSettingsWindowVisible {
            flashSettingsNotice(msg)
        } else {
            showToast(msg)
        }
    }

    public func exportDiagnosticBundle(
        game: GameEntry? = nil,
        session: StoredDiagnosticSession? = nil,
        liveLogs: String? = nil,
        userSymptoms: [DiagnosticSymptom] = [],
        userDescription: String = "",
        allowFallbackToLatestSession: Bool = true
    ) {
        let panel = NSSavePanel()
        panel.title = t("导出脱敏诊断包 (.zip)", "Export Redacted Diagnostic Bundle (.zip)")
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd-HHmm"
        panel.nameFieldStringValue = "Playfolio-Diagnostics-\(df.string(from: Date())).zip"
        panel.allowedContentTypes = [.zip]
        FilePanelPresenter.presentSave(panel) { [weak self] response, url in
            guard response == .OK, let url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                let resolvedSession = session ?? (allowFallbackToLatestSession ? (self.recentDiagnosticSessions.first ?? self.diagnosticsStore.latestSession()) : nil)
                let resolvedGame: GameEntry? = game ?? resolvedSession.flatMap { s in
                    self.games.first(where: { $0.id == s.manifest.gameID })
                } ?? (allowFallbackToLatestSession ? self.games.first : nil)
                let preview = resolvedGame.map { self.previewLaunchSummary(for: $0) }
                let localRepo = self.settings.localSourceRepoPath.trimmingCharacters(in: .whitespacesAndNewlines)
                let ctx = AIDiagnosticContext(
                    game: resolvedGame,
                    session: resolvedSession,
                    liveLogText: liveLogs,
                    filteredErrors: [],
                    resolvedPreview: preview,
                    hardware: self.hardwareProfile,
                    appVersion: self.appUpdateManager.currentVersion.formatted,
                    appBuild: PlayfolioBrand.buildNumber,
                    gitCommit: PlayfolioBrand.gitCommit,
                    gitRepoURL: PlayfolioBrand.gitRepoURL,
                    appBundlePath: Bundle.main.bundlePath,
                    diagnosticsRootPath: self.diagnosticsStore.rootURL.path,
                    runtimesRootPath: self.saveManager.runtimesRootURL.path,
                    savesRootPath: self.saveManager.savesRootURL.path,
                    localSourceRepoPath: localRepo.isEmpty ? nil : localRepo,
                    userSymptoms: userSymptoms,
                    userDescription: userDescription,
                    language: self.lang
                )
                do {
                    try AIDiagnosticPromptBuilder.exportDiagnosticBundle(context: ctx, store: self.diagnosticsStore, to: url)
                    self.showToast(self.t("已导出诊断包：\(url.lastPathComponent)", "Exported bundle: \(url.lastPathComponent)"))
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func previewAIFixPatch(
        rawInput: String,
        fallbackGameID: UUID? = nil,
        sourceLabel: String = "Manual Paste"
    ) throws -> AIFixPatchPreview {
        try AIFixPatchCodec.parseAndPreview(
            rawInput: rawInput,
            games: games,
            fallbackGameID: fallbackGameID,
            sourceLabel: sourceLabel
        )
    }

    public func applyAIFixPatch(_ preview: AIFixPatchPreview) {
        guard let idx = games.firstIndex(where: { $0.id == preview.targetGameID }) else {
            bannerError = t("未找到目标游戏：\(preview.targetGameTitle)", "Target game not found: \(preview.targetGameTitle)")
            return
        }
        let oldGame = games[idx]
        let updatedGame = AIFixPatchCodec.apply(preview: preview, to: oldGame)
        createAutoCheckpoint(reason: "应用 AI 修复方案前 (\(oldGame.displayTitle))")
        let before = AppConfigurationState(
            settings: settings.makeSnapshot(),
            translation: translationSettings,
            gameEntrySnapshots: [oldGame]
        )
        games[idx] = updatedGame
        Task { try? await libraryStore.addOrUpdate(updatedGame) }
        let after = AppConfigurationState(
            settings: settings.makeSnapshot(),
            translation: translationSettings,
            gameEntrySnapshots: [updatedGame]
        )
        configUndoManager.record(
            scope: .advancedRuntime,
            titleZh: "应用 AI 修复「\(oldGame.displayTitle)」(\(preview.diffs.count) 项)",
            titleEn: "Apply AI fix to \"\(oldGame.displayTitle)\" (\(preview.diffs.count) changes)",
            before: before,
            after: after
        )
        if pendingMCPFixProposal?.id == preview.id {
            pendingMCPFixProposal = nil
        }
        syncMCPReadSnapshot()
        let fixMessage = t(
            "已应用 \(preview.diffs.count) 项安全修复 · 可按 ⌘Z 撤回",
            "Applied \(preview.diffs.count) safe fix(es) · Undo with ⌘Z"
        )
        flashSettingsNotice(fixMessage)
        showToast(
            fixMessage,
            duration: 6.5,
            actionTitle: t("撤回", "Undo")
        ) { [weak self] in
            self?.undoConfigurationChange()
        }
    }

    public func revealBackupsFolderInFinder() {
        try? FileManager.default.createDirectory(at: checkpointManager.directoryURL, withIntermediateDirectories: true)
        NSWorkspace.shared.open(checkpointManager.directoryURL)
    }

    public func flashSettingsNotice(_ message: String) {
        settingsInlineNotice = message
        Task {
            try? await Task.sleep(for: .seconds(4.5))
            if settingsInlineNotice == message {
                settingsInlineNotice = nil
            }
        }
    }

    public func exportSettingsBackup(includeAPIKey: Bool = false) {
        let panel = NSSavePanel()
        panel.title = t("导出 \(PlayfolioBrand.name) 配置备份", "Export \(PlayfolioBrand.name) Settings Backup")
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd"
        panel.nameFieldStringValue = "\(PlayfolioBrand.name)-Backup-\(df.string(from: Date())).json"
        panel.allowedContentTypes = [.json]
        FilePanelPresenter.presentSave(panel) { [weak self] response, url in
            guard response == .OK, let url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let data = try self.settings.exportBackupData(
                        edition: self.hardwareProfile.editionLabel,
                        appVersion: self.appUpdateManager.currentVersion.formatted,
                        translationSettings: self.translationSettings,
                        includeAPIKey: includeAPIKey,
                        games: self.games
                    )
                    try data.write(to: url, options: .atomic)
                    let msg = self.t("已导出配置备份：\(url.lastPathComponent)", "Exported settings backup: \(url.lastPathComponent)")
                    if self.isSettingsWindowVisible {
                        self.flashSettingsNotice(msg)
                    } else {
                        self.showToast(msg)
                    }
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func importSettingsBackup() {
        let panel = NSOpenPanel()
        panel.title = t("从备份文件恢复 \(PlayfolioBrand.name) 设置", "Import \(PlayfolioBrand.name) Settings Backup")
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    self.createAutoCheckpoint(reason: self.t("导入外部备份前自动保存", "Auto-backup before importing settings backup"))
                    let beforeState = self.currentConfigurationState()
                    let data = try Data(contentsOf: url)
                    var updatedTranslation = self.translationSettings
                    let importOut = try self.settings.importBackupData(
                        data,
                        translationSettings: &updatedTranslation,
                        existingGames: self.games
                    )
                    self.translationSettings = updatedTranslation
                    let afterState = self.currentConfigurationState()
                    self.configUndoManager.record(
                        scope: .allSettings,
                        titleZh: "导入设置备份「\(url.lastPathComponent)」",
                        titleEn: "Import backup \"\(url.lastPathComponent)\"",
                        before: beforeState,
                        after: afterState
                    )
                    for game in importOut.updatedGames {
                        try? await self.libraryStore.addOrUpdate(game)
                    }
                    await self.reloadLibrary()
                    self.syncPopoverStudioFromSettings(force: true)
                    self.notifyPopoverLayoutChanged()
                    self.setAppLanguage(self.settings.appLanguage)
                    self.applyAppearanceAndHoverStyle()
                    let msg = importOut.result.summaryText(lang: self.lang)
                    if self.isSettingsWindowVisible {
                        self.flashSettingsNotice(msg)
                    } else {
                        self.showToast(msg)
                    }
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func mergeSharedMToolDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Merge Community / Patch ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let added = try await self.sharedMToolDictionary.mergeFromFile(at: url, overwriteExisting: false)
                    let total = await self.sharedMToolDictionary.count
                    self.showToast("Merged +\(added) entries (total \(total)) into OCR dictionary")
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func commitCommunityDictionaryMerge(
        _ entries: [String: String],
        strategy: MToolMergeStrategy
    ) async -> MToolMergeResult {
        let result = await sharedMToolDictionary.applyMerge(incoming: entries, strategy: strategy)
        showToast(t(
            "已合并词典：新增 \(result.addedCount) 条，覆盖 \(result.overwrittenCount) 条，跳过冲突 \(result.skippedConflictCount) 条（共 \(result.totalCountAfter) 条）",
            "Merged dictionary: +\(result.addedCount) added, \(result.overwrittenCount) updated, \(result.skippedConflictCount) skipped (\(result.totalCountAfter) total)"
        ))
        return result
    }

    public func applyCommunityRecipe(
        _ recipe: CommunityCompatibilityRecipe,
        toGameID gameID: UUID,
        overwriteExisting: Bool
    ) async -> [String] {
        guard var game = games.first(where: { $0.id == gameID }) else { return [] }
        let applied = communityFeedManager.applyRecipe(recipe, to: &game, overwriteExistingOverrides: overwriteExisting)
        guard !applied.isEmpty else {
            showToast(t("没有需要变更的安全字段（保留了现有覆盖设置）", "No safe fields changed (existing overrides preserved)"))
            return []
        }
        await updateGame(game)
        showToast(t(
            "已向「\(game.displayTitle)」应用 \(applied.count) 项兼容设置",
            "Applied \(applied.count) safe setting(s) to \"\(game.displayTitle)\""
        ))
        return applied
    }

    public func pickLocalCommunityFeedFile(onPicked: @escaping @MainActor (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.title = t("选择本地 JSON 订阅文件", "Select Local JSON Feed File")
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        FilePanelPresenter.presentOpen(panel) { response, urls in
            guard response == .OK, let url = urls.first else { return }
            onPicked(url)
        }
    }

    public func showToast(
        _ message: String,
        duration: Double = 3.5,
        actionTitle: String? = nil,
        action: (@MainActor () -> Void)? = nil
    ) {
        toastMessage = message
        toastActionTitle = actionTitle
        toastAction = action
        Task {
            try? await Task.sleep(for: .seconds(duration))
            if toastMessage == message {
                toastMessage = nil
                toastActionTitle = nil
                toastAction = nil
            }
        }
    }

    public func dismissToast() {
        toastMessage = nil
        toastActionTitle = nil
        toastAction = nil
    }

    // MARK: - Live Gameplay Boost & Save Snapshots

    public func updateSessionControl(
        _ session: RunningSession,
        speed: Double? = nil,
        volume: Double? = nil,
        muted: Bool? = nil,
        upscaleFactor: HDUpscaleFactor? = nil,
        upscaleStyle: HDUpscaleStyle? = nil,
        limit: EnhancementLimit? = nil
    ) {
        selectedControlSessionID = session.id
        if let speed {
            session.speedMultiplier = AppSettings.clampSpeed(speed)
        }
        if let volume {
            session.volume = AppSettings.clampVolume(volume)
        }
        if let muted {
            session.isMuted = muted
        }
        if let limit { session.enhancementLimit = limit }
        if session.isDXMTSwapchainUpscalingActive {
            session.upscaleFactor = .off1x
        } else if let upscaleFactor, session.allowsEnhancement {
            session.upscaleFactor = upscaleFactor
        }
        if let upscaleStyle {
            session.upscaleStyle = upscaleStyle
        }

        if session.backend == .wkWebView, let controller = webControllers[session.game.id] {
            if speed != nil {
                controller.applySpeed(session.speedMultiplier)
            }
            if volume != nil || muted != nil {
                controller.applyAudio(volume: session.volume, muted: session.isMuted)
            }
            if upscaleFactor != nil || upscaleStyle != nil || limit != nil {
                session.webPresentation = nil
                controller.applyHDUpscaling(factor: session.upscaleFactor, style: session.upscaleStyle, limit: session.enhancementLimit)
            }
        } else if let channel = session.controlChannel {
            channel.updateControl(
                speed: session.speedMultiplier,
                volume: session.volume,
                muted: session.isMuted,
                upscaleMode: session.upscaleStyle.companionModeCode(factor: session.upscaleFactor),
                upscaleScaleFactor: session.upscaleFactor.floatScale, limitWidth: UInt32(session.enhancementLimit.rawValue)
            )
        }
        onMenuBarPinsChanged?()
    }

    public func applyLiveWebBoost(speed: Double? = nil, volume: Double? = nil, muted: Bool? = nil) {
        if let speed {
            settings.defaultGameSpeed = speed
        }
        if let volume {
            settings.defaultGameVolume = volume
        }
        if let muted {
            settings.defaultStartMuted = muted
        }
        onMenuBarPinsChanged?()
    }

    public func listSaveSnapshots(for game: GameEntry) -> [SaveSnapshot] {
        guard let dir = try? saveManager.saveDirectory(for: game.id) else { return [] }
        return saveSnapshotManager.listSnapshots(in: dir)
    }

    public func exportSaveArchive(for game: GameEntry, includeSnapshots: Bool = true) {
        guard let saveDir = try? saveManager.saveDirectory(for: game.id) else {
            bannerError = t("无法定位该游戏的隔离存档目录。", "Unable to locate isolated save directory.")
            return
        }
        let panel = NSSavePanel()
        panel.title = t("导出便携存档归档", "Export Portable Save Archive")
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd"
        let safeTitle = game.displayTitle
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        panel.nameFieldStringValue = "\(safeTitle.isEmpty ? "Game" : safeTitle)-Saves-\(df.string(from: Date())).\(SaveArchiveCodec.fileExtension)"
        panel.allowedContentTypes = [.zip]
        FilePanelPresenter.presentSave(panel) { [weak self] response, url in
            guard response == .OK, let url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let manifest = try self.saveArchiveCodec.exportArchive(
                        from: saveDir,
                        game: game,
                        appVersion: self.appUpdateManager.currentVersion.formatted,
                        includeSnapshots: includeSnapshots,
                        to: url
                    )
                    self.showToast(self.t(
                        "已导出归档：\(url.lastPathComponent)（\(manifest.saveFileCount) 个存档，\(manifest.snapshotCount) 个快照）",
                        "Exported \(url.lastPathComponent) (\(manifest.saveFileCount) save files, \(manifest.snapshotCount) snapshots)"
                    ))
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func inspectSaveArchiveForImport(
        for game: GameEntry,
        onInspected: @escaping @MainActor (SaveArchiveInspection) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.title = t("选择便携存档归档 (.playfolio-save.zip)", "Select Portable Save Archive (.playfolio-save.zip)")
        panel.allowedContentTypes = [.zip]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        FilePanelPresenter.presentOpen(panel) { [weak self] response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let inspection = try self.saveArchiveCodec.inspectArchive(at: url, targetGame: game)
                    onInspected(inspection)
                } catch {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func commitSaveArchiveImport(
        _ inspection: SaveArchiveInspection,
        for game: GameEntry,
        mode: SaveArchiveImportMode
    ) -> [SaveSnapshot] {
        guard let dir = try? saveManager.saveDirectory(for: game.id) else {
            return []
        }
        do {
            let result = try saveArchiveCodec.importArchive(
                at: inspection.archiveURL,
                into: dir,
                mode: mode,
                snapshotManager: saveSnapshotManager
            )
            if mode == .replaceCurrentSaves {
                showToast(t(
                    "已导入 \(result.importedSaveFiles) 个存档文件并合并 \(result.importedSnapshots) 个历史快照（已自动备份原存档）",
                    "Imported \(result.importedSaveFiles) save file(s) & merged \(result.importedSnapshots) snapshot(s) (auto-backup created)"
                ))
            } else {
                showToast(t(
                    "已将归档存为新快照（不改动当前存档），并合并 \(result.importedSnapshots) 个历史快照",
                    "Saved archive as a new snapshot (live saves untouched) & merged \(result.importedSnapshots) snapshot(s)"
                ))
            }
        } catch {
            bannerError = error.localizedDescription
        }
        return saveSnapshotManager.listSnapshots(in: dir)
    }

    public func createSaveSnapshot(for game: GameEntry, label: String) -> [SaveSnapshot] {
        guard let dir = try? saveManager.saveDirectory(for: game.id) else { return [] }
        do {
            _ = try saveSnapshotManager.createSnapshot(in: dir, label: label, allowEmpty: true)
            showToast(t("已创建存档快照", "Created save snapshot"))
        } catch {
            bannerError = error.localizedDescription
        }
        return saveSnapshotManager.listSnapshots(in: dir)
    }

    public func restoreSaveSnapshot(_ snapshot: SaveSnapshot, for game: GameEntry) -> [SaveSnapshot] {
        guard let dir = try? saveManager.saveDirectory(for: game.id) else { return [] }
        do {
            try saveSnapshotManager.restoreSnapshot(snapshot, into: dir)
            let name = snapshot.localizedLabel(lang)
            showToast(t("已还原存档快照「\(name)」", "Restored snapshot \"\(name)\""))
        } catch {
            bannerError = error.localizedDescription
        }
        return saveSnapshotManager.listSnapshots(in: dir)
    }

    public func deleteSaveSnapshot(_ snapshot: SaveSnapshot, for game: GameEntry) -> [SaveSnapshot] {
        guard let dir = try? saveManager.saveDirectory(for: game.id) else { return [] }
        do {
            try saveSnapshotManager.deleteSnapshot(snapshot, in: dir)
        } catch {
            bannerError = error.localizedDescription
        }
        return saveSnapshotManager.listSnapshots(in: dir)
    }

    // MARK: - BYOS Game Discovery & Direct URL Import

    public func toggleCatalogSource(id: String) {
        guard let idx = settings.catalogSources.firstIndex(where: { $0.id == id }) else { return }
        settings.catalogSources[idx].isEnabled.toggle()
        if !settings.catalogSources.contains(where: { $0.isEnabled && $0.kind != .webPortal }) {
            discoveredItems.removeAll()
        }
    }

    public func addCustomCatalogSource(name: String, kind: GameSourceKind, urlString: String, tag: String) {
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URL(string: trimmedURL) != nil, !trimmedURL.isEmpty else {
            bannerError = t("请输入有效的 HTTP/HTTPS 地址", "Please enter a valid HTTP/HTTPS URL.")
            return
        }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = GameCatalogSource(
            name: cleanName.isEmpty ? (URL(string: trimmedURL)?.host ?? "Custom Source") : cleanName,
            kind: kind,
            urlString: trimmedURL,
            summary: trimmedURL,
            tag: tag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Custom" : tag,
            isBuiltInPreset: false,
            isEnabled: true
        )
        settings.catalogSources.append(source)
        showToast(t("已添加自定义源「\(source.name)」", "Added source \"\(source.name)\""))
    }

    public func removeCatalogSource(id: String) {
        settings.catalogSources.removeAll { $0.id == id && !$0.isBuiltInPreset }
        discoveredItems.removeAll { $0.sourceID == id }
    }

    public func refreshEnabledSources() async {
        let feedSources = settings.catalogSources.filter { $0.isEnabled && $0.kind != .webPortal }
        guard !feedSources.isEmpty else {
            discoveredItems = []
            sourceFetchError = nil
            return
        }

        isFetchingSources = true
        sourceFetchError = nil
        defer { isFetchingSources = false }

        var collected: [DiscoveredGameItem] = []
        var errors: [String] = []

        await withTaskGroup(of: (String, Result<[DiscoveredGameItem], Error>).self) { group in
            for src in feedSources {
                group.addTask {
                    do {
                        let items = try await GameSourceParser.fetchItems(for: src)
                        return (src.name, .success(items))
                    } catch {
                        return (src.name, .failure(error))
                    }
                }
            }
            for await (name, result) in group {
                switch result {
                case .success(let items):
                    collected.append(contentsOf: items)
                case .failure(let err):
                    errors.append("\(name): \(err.localizedDescription)")
                }
            }
        }

        discoveredItems = collected
        if !errors.isEmpty {
            sourceFetchError = errors.joined(separator: " · ")
        }
    }

    public func downloadAndImportDirectURL(_ urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            bannerError = t("请输入以 http:// 或 https:// 开头的直链 URL", "Please enter a valid http:// or https:// download URL.")
            return
        }
        guard directDownloadTask == nil else { return }

        directDownloadProgress = 0.0
        directDownloadDetail = t("正在连接服务器...", "Connecting...")

        directDownloadTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.directDownloadTask = nil
                self.directDownloadProgress = nil
                self.directDownloadDetail = ""
            }
            do {
                let tempFile = try await GameDirectDownloader.download(from: url) { [weak self] ratio, detail in
                    Task { @MainActor [weak self] in
                        self?.directDownloadProgress = ratio
                        self?.directDownloadDetail = detail
                    }
                }
                await self.importURL(tempFile)
                try? FileManager.default.removeItem(at: tempFile)
                self.selectedSidebar = .allGames
            } catch {
                let nsError = error as NSError
                let isCancel = error is CancellationError
                    || Task.isCancelled
                    || (error as? URLError)?.code == .cancelled
                    || (nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled)
                if !isCancel {
                    self.bannerError = error.localizedDescription
                }
            }
        }
    }

    public func cancelDirectDownload() {
        directDownloadTask?.cancel()
        directDownloadTask = nil
        directDownloadProgress = nil
        directDownloadDetail = ""
    }

    private func persistTranslationSettings() {
        if let data = try? JSONEncoder().encode(translationSettings) {
            UserDefaults.standard.set(data, forKey: Self.translationSettingsDefaultsKey)
        }
    }
}
