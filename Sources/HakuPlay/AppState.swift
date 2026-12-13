import AppKit
import HakuCore
import HakuOCR
import HakuWebRuntime
import SwiftUI
import UniformTypeIdentifiers

public enum SidebarSection: Hashable {
    case allGames
    case favorites
    case engine(GameEngine)
    case runtimes
    case translationOCR
}

@MainActor
@Observable
public final class AppState {
    public var games: [GameEntry] = []
    public var resolvedRuntimes: [ResolvedRuntime] = []
    private var resolvedRuntimeMap: [RuntimeBackend: ResolvedRuntime] = [:]
    public var totalManagedRuntimeBytes: Int64 = 0
    public var microWineStatus: MicroWineStatus = MicroWineStatus()
    public var dxmtInstallState: RuntimeInstallState = .idle
    public var selectedSidebar: SidebarSection = .allGames
    public var searchText: String = ""
    public var selectedGameID: UUID?
    public var inspectingGame: GameEntry?
    public var viewingSessionLogs: RunningSession?
    public var activeDiagnostic: LaunchDiagnosticReport?
    public var sessionDiagnostics: [UUID: LaunchDiagnosticReport] = [:]
    public var showingInstallLog: Bool = false
    public var installLogText: String = ""
    public var activeSessions: [RunningSession] = [] {
        didSet {
            onSessionsChanged?()
        }
    }

    public var isBusy: Bool = false
    public var busyMessage: String = ""
    public var bannerError: String?
    public var toastMessage: String?

    public var translationSettings: TranslationSettings {
        didSet {
            persistTranslationSettings()
            ocrController?.updateTranslationSettings(translationSettings)
        }
    }

    public let hardwareProfile = HardwareProfile.current()
    public let libraryStore = GameLibraryStore()
    public let saveManager = SaveManager()
    public let runtimeRegistry = RuntimeRegistry()
    public let storageManager: RuntimeStorageManager
    public let installManager: RuntimeInstallManager
    public let updateChecker: RuntimeUpdateChecker
    public let appUpdateChecker: AppUpdateChecker
    public let microWineManager: MicroWineManager

    private let fingerprinter = EngineFingerprinter()
    private let archiveExtractor = SmartArchiveExtractor()
    private let launcher = RuntimeLauncher()
    private let sharedMToolDictionary = MToolDictionary()

    private var webControllers: [UUID: WebGameWindowController] = [:]
    private var ocrController: OCROverlayWindowController?
    private var dxmtInstallTask: Task<Void, Never>?
    private var hasBootstrapped = false

    public var openMainWindowAction: (() -> Void)?
    public var onSessionsChanged: (() -> Void)?

    private static let translationSettingsDefaultsKey = "HakuPlay.TranslationSettings"

    public init() {
        let saveMgr = SaveManager()
        let hw = HardwareProfile.current()
        self.storageManager = RuntimeStorageManager(runtimesRootURL: saveMgr.runtimesRootURL)
        self.installManager = RuntimeInstallManager(registry: RuntimeRegistry(runtimesRootURL: saveMgr.runtimesRootURL), hardware: hw)
        self.updateChecker = RuntimeUpdateChecker(hardware: hw)
        self.appUpdateChecker = AppUpdateChecker()
        self.microWineManager = MicroWineManager(saveManager: saveMgr, hardware: hw)
        if let data = UserDefaults.standard.data(forKey: Self.translationSettingsDefaultsKey),
           let decoded = try? JSONDecoder().decode(TranslationSettings.self, from: data) {
            self.translationSettings = decoded
        } else {
            self.translationSettings = TranslationSettings()
        }
    }

    public func bootstrap() async {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        await reloadLibrary()
        await refreshRuntimes(repairPermissions: true)
    }

    public func showMainWindow(section: SidebarSection? = nil) {
        if let section {
            selectedSidebar = section
        }
        if let existing = NSApp.windows.first(where: {
            $0.identifier?.rawValue.contains("main") == true || $0.title == "HakuPlay"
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
        case .runtimes, .translationOCR:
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
        games = await libraryStore.games()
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
            storageManager.appendInstallLog("HakuPlay runtime installer log initialized.")
        }
        installLogText = (try? String(contentsOf: logURL, encoding: .utf8)) ?? "Unable to read installer log."
    }

    public func revealInstallLogInFinder() {
        let logURL = storageManager.installLogURL
        let fm = FileManager.default
        if !fm.fileExists(atPath: logURL.path) {
            storageManager.appendInstallLog("HakuPlay runtime installer log initialized.")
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
            self.showToast("Installed \(backend.shortBadgeName)")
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
            showToast("Found \(updates) runtime update(s)")
        } else {
            showToast("Checked all runtimes · Up to date")
        }
    }

    public func checkSingleRuntimeUpdate(for backend: RuntimeBackend) async {
        if resolvedRuntimes.isEmpty {
            await refreshRuntimes()
        }
        guard let resolved = resolvedRuntime(for: backend) else { return }
        await updateChecker.checkSingle(resolvedRuntime: resolved)
        if case .updateAvailable(_, let latest) = updateChecker.status(for: backend) {
            showToast("Update available for \(backend.shortBadgeName): \(latest)")
        } else if case .upToDate(let latest) = updateChecker.status(for: backend) {
            showToast("\(backend.shortBadgeName) is up to date (\(latest))")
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
            let verb = result.movedToTrash ? "Moved to Trash" : "Removed"
            showToast("\(verb) \(backend.shortBadgeName) (reclaimed \(result.formattedReclaimedSize))")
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
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            let urls = panel.urls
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
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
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
                    showToast("Imported \"\(last.title)\" (\(last.engine.shortBadge) · \(hint))")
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
                    showToast("Extracted \(extractResult.extractedFileCount) files (\(extractResult.detectedFilenameEncoding)) → \"\(last.title)\"")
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
            let saveDir = try saveManager.saveDirectory(for: game.id)
            let configDir = try saveManager.configDirectory(for: game.id)
            let customPaths = await libraryStore.customRuntimePaths()
            let resolved = runtimeRegistry.resolve(
                game.preferredBackend,
                customPath: customPaths[game.preferredBackend],
                includeDiskSize: false
            )

            let plan = try launcher.buildLaunchPlan(
                for: game,
                runtimeURL: resolved.executableURL,
                saveDirectoryURL: saveDir,
                configDirectoryURL: configDir,
                hardware: hardwareProfile,
                saveManager: saveManager
            )

            if plan.backend == .microWine, let wineExe = resolved.executableURL {
                let prefixURL = microWineManager.prefixURL(for: game)
                let alreadyBooted = microWineManager.isPrefixProvisioned(at: prefixURL)
                let needsUpgrade = microWineManager.needsPrefixUpgrade(at: prefixURL)
                if !alreadyBooted || needsUpgrade {
                    isBusy = true
                    busyMessage = alreadyBooted
                        ? "Upgrading Micro-Wine CJK fonts & registry..."
                        : "Initializing Micro-Wine container (CJK fonts & Shift-JIS)..."
                    defer { isBusy = false; busyMessage = "" }
                    let cfg = game.wineConfig ?? WineGameConfig()
                    try await microWineManager.provisionPrefixIfNeeded(
                        prefixURL: prefixURL,
                        wineExecutable: wineExe,
                        config: cfg,
                        useDXMT: microWineManager.shouldUseDXMT(config: cfg, game: game)
                    )
                    await refreshRuntimes()
                }
            }

            if plan.usesEmbeddedWebRuntime {
                if let existing = webControllers[game.id] {
                    existing.showAndFocus()
                    return
                }

                let dict = MToolDictionary()
                let session = RunningSession(game: game, backend: .wkWebView)
                activeSessions.append(session)

                let controller = WebGameWindowController(
                    game: game,
                    saveDirectoryURL: saveDir,
                    mtoolDictionary: dict,
                    onOpenOCROverlay: { [weak self] anchorWindow in
                        self?.toggleOCROverlay(anchorWindow: anchorWindow)
                    },
                    onWindowClosed: { [weak self] elapsed in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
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

            let session = RunningSession(game: game, backend: plan.backend)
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
            activeSessions.append(session)
            try session.startProcess(plan: plan) { [weak self] elapsed in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.onSessionsChanged?()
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
            showToast("Launched \(game.title) via \(plan.backend.shortBadgeName)")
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
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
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
                translationSettings: translationSettings
            )
        }
        let targetAnchor = anchorWindow ?? NSApp.keyWindow ?? NSApp.mainWindow
        ocrController?.toggleVisibility(relativeTo: targetAnchor)
    }

    public func loadSharedMToolDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Load Global MTool ManualTransFile.json for OCR"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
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
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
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

    public func checkForAppUpdate() async {
        await appUpdateChecker.checkForAppUpdate()
        switch appUpdateChecker.status {
        case .upToDate(let current):
            showToast("HakuPlay v\(current) is up to date")
        case .updateAvailable(_, let latest, _):
            showToast("HakuPlay v\(latest) is available on GitHub")
        case .failed(let msg):
            bannerError = "App update check failed: \(msg)"
        case .idle, .checking:
            break
        }
    }

    public func mergeSharedMToolDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Merge Community / Patch ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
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

    public func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }

    private func persistTranslationSettings() {
        if let data = try? JSONEncoder().encode(translationSettings) {
            UserDefaults.standard.set(data, forKey: Self.translationSettingsDefaultsKey)
        }
    }
}
