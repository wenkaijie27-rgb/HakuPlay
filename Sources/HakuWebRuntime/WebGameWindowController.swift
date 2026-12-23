import AppKit
import HakuCore
import SwiftUI
import WebKit

@MainActor
@Observable
public final class WebHUDState {
    public var speedMultiplier: Double = 1.0
    public var volume: Double = 1.0
    public var isMuted: Bool = false
    public var upscaleFactor: HDUpscaleFactor = .off1x
    public var upscaleStyle: HDUpscaleStyle = .artworkAndText
    public var translationEnabled: Bool = false
    public var mtoolLoadedCount: Int = 0
    public var mtoolPendingCount: Int = 0
    public var goldDisplay: String = "—"
    public var partyHPDisplay: String = "—"
    public var noClipEnabled: Bool = false
    public var trainerSupported: Bool = false
    public var statusNote: String = ""
    public var showSpeedPopover: Bool = false
    public var showVolumePopover: Bool = false
    public var showSnapshotsPopover: Bool = false
    public var showTrainerPopover: Bool = false
    public var customGoldText: String = "99999"
    public var variableIDText: String = "1"
    public var variableValueText: String = "0"
    public var switchIDText: String = "1"
    public var switchState: Bool = false
    public var snapshots: [SaveSnapshot] = []
    public var newSnapshotLabel: String = ""
    public var language: AppLanguage = .system
}

@MainActor
private final class TelemetryScriptHandler: NSObject, WKScriptMessageHandler {
    var onFPS: ((Double) -> Void)?
    var onReport: ((PresentationInfo) -> Void)?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let data = message.body as? [Int], data.count == 9,
           data.allSatisfy({ (0...65535).contains($0) }),
           let state = PresentationInfo.State(rawValue: data[0]) {
            onReport?(PresentationInfo(state: state, mode: data[1], limit: data[2],
                sourceWidth: data[3], sourceHeight: data[4], workWidth: data[5],
                workHeight: data[6], displayWidth: data[7], displayHeight: data[8]))
            return
        }
        guard let body = message.body as? [String: Any],
              let fps = (body["fps"] as? NSNumber)?.doubleValue,
              fps.isFinite, fps >= 0 else {
            return
        }
        onFPS?(fps)
    }
}

@MainActor
private final class LogScriptHandler: NSObject, WKScriptMessageHandler {
    var onLog: ((String) -> Void)?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let text = body["message"] as? String else {
            return
        }
        let level = (body["level"] as? String)?.uppercased() ?? "LOG"
        onLog?("[JS \(level)] \(text)\n")
    }
}

@MainActor
public final class WebGameWindowController: NSWindowController, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    public let game: GameEntry
    private let saveDirectoryURL: URL
    private let snapshotManager = SaveSnapshotManager()
    private let schemeHandler: GameSchemeHandler
    private let webView: WKWebView
    private let hudState = WebHUDState()
    private let mtoolDictionary: MToolDictionary
    private let autoSnapshotBeforeTrainer: Bool
    private var didAutoSnapshotThisSession = false
    private let onOpenOCROverlay: (NSWindow?) -> Void
    private let onAudioSpeedChanged: ((Double, Double, Bool) -> Void)?
    private let onFPSMeasured: ((Double) -> Void)?
    private let onDiagnosticLog: (@Sendable (String) -> Void)?
    private let onWindowClosed: (TimeInterval) -> Void
    private let startedAt = Date()

    private var processingLimit: EnhancementLimit = .window
    private weak var activeFilePanel: NSSavePanel?
    public var currentSpeed: Double { hudState.speedMultiplier }
    public var currentVolume: Double { hudState.volume }
    public var currentMuted: Bool { hudState.isMuted }

    public init(
        game: GameEntry,
        saveDirectoryURL: URL,
        mtoolDictionary: MToolDictionary,
        initialSpeed: Double = 1.0,
        initialVolume: Double = 1.0,
        initialMuted: Bool = false,
        initialUpscaleFactor: HDUpscaleFactor = .off1x,
        initialUpscaleStyle: HDUpscaleStyle = .artworkAndText,
        initialLimit: EnhancementLimit = .window,
        onEnhancement: ((EnhancementMode) -> Void)? = nil,
        onPresentation: ((PresentationInfo) -> Void)? = nil,
        language: AppLanguage = .system,
        autoSnapshotBeforeTrainer: Bool = true,
        enableMissingImageGuard: Bool = true,
        enableAudioSiblingFallback: Bool = true,
        customUserScript: String? = nil,
        onOpenOCROverlay: @escaping (NSWindow?) -> Void,
        onAudioSpeedChanged: ((Double, Double, Bool) -> Void)? = nil,
        onFPSMeasured: ((Double) -> Void)? = nil,
        onDiagnosticLog: (@Sendable (String) -> Void)? = nil,
        onWindowClosed: @escaping (TimeInterval) -> Void
    ) {
        self.processingLimit = initialLimit
        self.game = game
        self.saveDirectoryURL = saveDirectoryURL
        self.mtoolDictionary = mtoolDictionary
        self.autoSnapshotBeforeTrainer = autoSnapshotBeforeTrainer
        self.onOpenOCROverlay = onOpenOCROverlay
        self.onAudioSpeedChanged = onAudioSpeedChanged
        self.onFPSMeasured = onFPSMeasured
        self.onDiagnosticLog = onDiagnosticLog
        self.onWindowClosed = onWindowClosed

        self.hudState.speedMultiplier = min(5.0, max(0.5, initialSpeed))
        self.hudState.volume = min(1.0, max(0.0, initialVolume))
        self.hudState.isMuted = initialMuted
        self.hudState.upscaleFactor = initialUpscaleFactor
        self.hudState.upscaleStyle = initialUpscaleStyle
        self.hudState.language = language

        let hostArch = HardwareProfile.current().isAppleSilicon ? "arm64" : "x86_64"
        let manifestJSON: String = {
            let candidates = [
                game.rootURL.appendingPathComponent("www/package.json"),
                game.rootURL.appendingPathComponent("package.json")
            ]
            for url in candidates {
                if let raw = try? String(contentsOf: url, encoding: .utf8),
                   !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return raw
                }
            }
            return "{}"
        }()
        let entryRel = game.entryRelativePath ?? "index.html"
        let entryAbsPath = game.rootURL.appendingPathComponent(entryRel).path
        let shimSource = NodeShimScript.buildDocumentStartScript(
            initialTranslationEnabled: false,
            initialSpeed: self.hudState.speedMultiplier,
            initialVolume: self.hudState.volume,
            initialMuted: self.hudState.isMuted,
            initialUpscaleFactor: self.hudState.upscaleFactor.rawValue,
            initialUpscaleFilter: UpscalePlanner.webFilterToken(
                factor: self.hudState.upscaleFactor,
                style: self.hudState.upscaleStyle
            ),
            hostArch: hostArch,
            manifestJSON: manifestJSON,
            entryFilename: entryAbsPath,
            gameRootPath: game.rootURL.path,
            customUserScript: customUserScript
        )

        self.schemeHandler = GameSchemeHandler(
            gameRootURL: game.rootURL,
            entryRelativePath: game.entryRelativePath,
            saveDirectoryURL: saveDirectoryURL,
            mtoolDictionary: mtoolDictionary,
            enableMissingImageGuard: enableMissingImageGuard,
            enableAudioSiblingFallback: enableAudioSiblingFallback,
            shimScriptSource: shimSource,
            onDiagnosticLog: onDiagnosticLog
        )

        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(schemeHandler, forURLScheme: GameSchemeHandler.scheme)
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.preferences.isElementFullscreenEnabled = true

        let userContent = WKUserContentController()
        let telemetryHandler = TelemetryScriptHandler()
        telemetryHandler.onFPS = onFPSMeasured
        telemetryHandler.onReport = onPresentation
        userContent.add(telemetryHandler, name: "hakuTelemetry")
        let logHandler = LogScriptHandler()
        logHandler.onLog = { line in
            onDiagnosticLog?(line)
        }
        userContent.add(logHandler, name: "hakuLog")
        config.userContentController = userContent
        onDiagnosticLog?("[WebRuntime] Loaded \(game.displayTitle) (entry: \(entryRel), arch: \(hostArch), missing-image guard: on, same-origin shim: on)\n")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isInspectable = true
        self.webView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1060, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "\(game.displayTitle) — \(PlayfolioBrand.name)"
        window.minSize = NSSize(width: 760, height: 500)
        window.center()

        super.init(window: window)
        window.delegate = self
        webView.navigationDelegate = self
        webView.uiDelegate = self
        reloadSnapshots()

        let rootView = WebRuntimeContainerView(
            title: game.displayTitle,
            webView: webView,
            hudState: hudState,
            onSpeedChange: { [weak self] mult in
                self?.applySpeed(mult)
            },
            onAudioChange: { [weak self] vol, muted in
                self?.applyAudio(volume: vol, muted: muted)
            },
            onToggleTranslation: { [weak self] enabled in
                self?.setTranslationEnabled(enabled)
            },
            onRefreshTrainer: { [weak self] in
                self?.refreshTrainer()
            },
            onSetGold: { [weak self] gold in
                self?.setGold(gold)
            },
            onSetVariable: { [weak self] id, val in
                self?.setVariable(id: id, value: val)
            },
            onSetSwitch: { [weak self] id, val in
                self?.setSwitch(id: id, value: val)
            },
            onHealParty: { [weak self] in
                self?.healParty()
            },
            onSetNoClip: { [weak self] enabled in
                self?.setNoClip(enabled)
            },
            onCreateSnapshot: { [weak self] label in
                self?.createSnapshot(label: label)
            },
            onRestoreSnapshot: { [weak self] snap in
                self?.restoreSnapshot(snap)
            },
            onDeleteSnapshot: { [weak self] snap in
                self?.deleteSnapshot(snap)
            },
            onRevealSaves: { [weak self] in
                guard let self else { return }
                NSWorkspace.shared.activateFileViewerSelecting([self.saveDirectoryURL])
            },
            onLoadMToolDict: { [weak self] in
                self?.pickMToolDictionary()
            },
            onExportMissingKeys: { [weak self] in
                self?.exportMissingMToolKeys()
            },
            onReload: { [weak self] in
                self?.loadEntry()
            },
            onToggleOCR: { [weak self] in
                self?.onOpenOCROverlay(self?.window)
            },
            onHDUpscalingChange: { [weak self] factor, style in
                if let onEnhancement { onEnhancement(EnhancementMode(factor, style)) }
                else { self?.applyHDUpscaling(factor: factor, style: style) }
            }
        )
        window.contentView = NSHostingView(rootView: rootView)

        Task {
            await preloadGameMToolDictionaryIfAvailable()
            loadEntry()
        }
    }

    public func updateLanguage(_ lang: AppLanguage) {
        hudState.language = lang
        if hudState.mtoolLoadedCount > 0 {
            hudState.statusNote = L10n.t("MTool 词典: \(hudState.mtoolLoadedCount) 条", "MTool: \(hudState.mtoolLoadedCount) entries", lang)
        }
    }

    private func safeEvaluate(_ body: String, completion: (@MainActor (Any?, Error?) -> Void)? = nil) {
        let wrapped = "(function(){ try { \(body) } catch(e) { return null; } })();"
        if let completion {
            webView.evaluateJavaScript(wrapped) { result, error in
                Task { @MainActor in
                    completion(result, error)
                }
            }
        } else {
            webView.evaluateJavaScript(wrapped, completionHandler: nil)
        }
    }

    public func applySpeed(_ multiplier: Double) {
        let clamped = (min(5.0, max(0.5, multiplier)) * 10.0).rounded() / 10.0
        hudState.speedMultiplier = clamped
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setSpeed(\(clamped));")
        onAudioSpeedChanged?(hudState.speedMultiplier, hudState.volume, hudState.isMuted)
    }

    public func applyAudio(volume: Double, muted: Bool) {
        let clampedVol = min(1.0, max(0.0, volume))
        hudState.volume = clampedVol
        hudState.isMuted = muted
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setAudio(\(clampedVol), \(muted ? "true" : "false"));")
        onAudioSpeedChanged?(hudState.speedMultiplier, hudState.volume, hudState.isMuted)
    }

    public func applyHDUpscaling(factor: HDUpscaleFactor, style: HDUpscaleStyle, limit: EnhancementLimit? = nil) {
        if let limit { processingLimit = limit }
        hudState.upscaleFactor = factor
        hudState.upscaleStyle = style
        let token = UpscalePlanner.webFilterToken(factor: factor, style: style)
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setUpscale(\(factor.rawValue), '\(token)', \(processingLimit.rawValue));")
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        syncRuntimeStateToWebView()
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsErr = error as NSError
        if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled { return }
        onDiagnosticLog?("[WebRuntime] Navigation failed (provisional): \(error.localizedDescription)\n")
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsErr = error as NSError
        if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled { return }
        onDiagnosticLog?("[WebRuntime] Navigation failed: \(error.localizedDescription)\n")
    }

    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        onDiagnosticLog?("[WebRuntime] WebContent process terminated unexpectedly — reloading...\n")
        loadEntry()
    }

    // MARK: - WKUIDelegate (Non-Modal Sheets)

    public func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url?.absoluteString {
            onDiagnosticLog?("[WebRuntime] Blocked popup window request: \(url)\n")
        }
        return nil
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor () -> Void
    ) {
        guard let window, window.isVisible else {
            completionHandler()
            return
        }
        let alert = NSAlert()
        alert.messageText = game.displayTitle
        alert.informativeText = message
        alert.addButton(withTitle: L10n.t("确定", "OK", hudState.language))
        alert.beginSheetModal(for: window) { _ in
            completionHandler()
        }
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor (Bool) -> Void
    ) {
        guard let window, window.isVisible else {
            completionHandler(false)
            return
        }
        let alert = NSAlert()
        alert.messageText = game.displayTitle
        alert.informativeText = message
        alert.addButton(withTitle: L10n.t("确定", "OK", hudState.language))
        alert.addButton(withTitle: L10n.t("取消", "Cancel", hudState.language))
        alert.beginSheetModal(for: window) { response in
            completionHandler(response == .alertFirstButtonReturn)
        }
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor (String?) -> Void
    ) {
        guard let window, window.isVisible else {
            completionHandler(defaultText)
            return
        }
        let alert = NSAlert()
        alert.messageText = game.displayTitle
        alert.informativeText = prompt
        alert.addButton(withTitle: L10n.t("确定", "OK", hudState.language))
        alert.addButton(withTitle: L10n.t("取消", "Cancel", hudState.language))
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = defaultText ?? ""
        alert.accessoryView = field
        alert.beginSheetModal(for: window) { response in
            completionHandler(response == .alertFirstButtonReturn ? field.stringValue : nil)
        }
    }

    private func syncRuntimeStateToWebView() {
        let speed = hudState.speedMultiplier
        let vol = hudState.volume
        let muted = hudState.isMuted
        let translate = hudState.translationEnabled
        let factor = hudState.upscaleFactor.rawValue
        let filter = UpscalePlanner.webFilterToken(
            factor: hudState.upscaleFactor,
            style: hudState.upscaleStyle
        )
        safeEvaluate("""
        if (window.__HAKU__) {
            window.__HAKU__.setSpeed(\(speed));
            window.__HAKU__.setAudio(\(vol), \(muted ? "true" : "false"));
            window.__HAKU__.setTranslationEnabled(\(translate ? "true" : "false"));
            window.__HAKU__.setUpscale(\(factor), "\(filter)", \(processingLimit.rawValue));
        }
        """) { [weak self] _, _ in
            self?.refreshTrainer()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func showAndFocus() {
        guard let window else {
            showWindow(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    public func windowWillClose(_ notification: Notification) {
        let elapsed = Date().timeIntervalSince(startedAt)
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "hakuTelemetry")
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "hakuLog")
        webView.stopLoading()
        onWindowClosed(elapsed)
    }

    private func loadEntry() {
        let entry = game.entryRelativePath ?? "index.html"
        let encoded = entry.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? entry
        if let url = URL(string: "\(GameSchemeHandler.scheme)://game/\(encoded)") {
            webView.load(URLRequest(url: url))
        }
    }

    private func preloadGameMToolDictionaryIfAvailable() async {
        let candidatePaths: [String] = [
            game.mtoolDictionaryPath,
            game.rootURL.appendingPathComponent("ManualTransFile.json").path
        ].compactMap { $0 }

        for path in candidatePaths where FileManager.default.fileExists(atPath: path) {
            do {
                try await mtoolDictionary.load(from: URL(fileURLWithPath: path))
                await schemeHandler.refreshSyncTranslationCache()
                let count = await mtoolDictionary.count
                hudState.mtoolLoadedCount = count
                hudState.statusNote = L10n.t("MTool 词典: \(count) 条", "MTool: \(count) entries", hudState.language)
                break
            } catch {
                hudState.statusNote = L10n.t("MTool 加载失败: \(error.localizedDescription)", "MTool load error: \(error.localizedDescription)", hudState.language)
            }
        }
    }

    private func setTranslationEnabled(_ enabled: Bool) {
        hudState.translationEnabled = enabled
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setTranslationEnabled(\(enabled ? "true" : "false"));")
        Task {
            hudState.mtoolPendingCount = await mtoolDictionary.untranslatedCount
        }
    }

    private func createPreTrainerBackupIfNeeded() {
        guard autoSnapshotBeforeTrainer, !didAutoSnapshotThisSession else { return }
        didAutoSnapshotThisSession = true
        _ = try? snapshotManager.createSnapshot(in: saveDirectoryURL, label: "Pre-Trainer Auto Backup", allowEmpty: false)
        reloadSnapshots()
    }

    private func reloadSnapshots() {
        hudState.snapshots = snapshotManager.listSnapshots(in: saveDirectoryURL)
    }

    private func createSnapshot(label: String) {
        let fallbackLabel = L10n.t("手动存档快照", "Manual Snapshot", hudState.language)
        let effective = label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackLabel : label
        do {
            _ = try snapshotManager.createSnapshot(in: saveDirectoryURL, label: effective, allowEmpty: true)
            hudState.newSnapshotLabel = ""
            reloadSnapshots()
            hudState.statusNote = L10n.t("已创建存档快照", "Snapshot created", hudState.language)
        } catch {
            hudState.statusNote = error.localizedDescription
        }
    }

    private func restoreSnapshot(_ snapshot: SaveSnapshot) {
        do {
            try snapshotManager.restoreSnapshot(snapshot, into: saveDirectoryURL)
            reloadSnapshots()
            let name = snapshot.localizedLabel(hudState.language)
            hudState.statusNote = L10n.t("已还原快照「\(name)」", "Restored \"\(name)\"", hudState.language)
        } catch {
            hudState.statusNote = error.localizedDescription
        }
    }

    private func deleteSnapshot(_ snapshot: SaveSnapshot) {
        try? snapshotManager.deleteSnapshot(snapshot, in: saveDirectoryURL)
        reloadSnapshots()
    }

    private func refreshTrainer() {
        let varId = Int(hudState.variableIDText) ?? 1
        let switchId = Int(hudState.switchIDText) ?? 1
        safeEvaluate("return (window.__HAKU__ && window.__HAKU__.getTrainerState(\(varId), \(switchId))) || null;") { [weak self] result, _ in
            guard let self, let dict = result as? [String: Any] else { return }
            let supported = (dict["supported"] as? Bool) ?? false
            let gold = (dict["gold"] as? NSNumber)?.intValue ?? 0
            let varVal = (dict["varValue"] as? NSNumber)?.doubleValue ?? 0
            let switchVal = (dict["switchValue"] as? Bool) ?? false
            let noClip = (dict["noClip"] as? Bool) ?? false
            let hpText = (dict["partyHP"] as? String) ?? "—"
            self.hudState.trainerSupported = supported
            self.hudState.goldDisplay = supported ? "\(gold) G" : "N/A"
            self.hudState.variableValueText = varVal.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(varVal))" : "\(varVal)"
            self.hudState.switchState = switchVal
            self.hudState.noClipEnabled = noClip
            self.hudState.partyHPDisplay = hpText
        }
    }

    private func setGold(_ amount: Int) {
        createPreTrainerBackupIfNeeded()
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setGold(\(amount));") { [weak self] _, _ in
            self?.refreshTrainer()
        }
    }

    private func setVariable(id: Int, value: Double) {
        createPreTrainerBackupIfNeeded()
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setVariable(\(id), \(value));") { [weak self] _, _ in
            self?.refreshTrainer()
        }
    }

    private func setSwitch(id: Int, value: Bool) {
        createPreTrainerBackupIfNeeded()
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setSwitch(\(id), \(value ? "true" : "false"));") { [weak self] _, _ in
            self?.refreshTrainer()
        }
    }

    private func healParty() {
        createPreTrainerBackupIfNeeded()
        safeEvaluate("window.__HAKU__ && window.__HAKU__.healParty();") { [weak self] _, _ in
            self?.refreshTrainer()
        }
    }

    private func setNoClip(_ enabled: Bool) {
        createPreTrainerBackupIfNeeded()
        safeEvaluate("window.__HAKU__ && window.__HAKU__.setNoClip(\(enabled ? "true" : "false"));") { [weak self] _, _ in
            self?.refreshTrainer()
        }
    }

    private func presentFilePanel(
        _ panel: NSSavePanel,
        completion: @escaping @MainActor (NSApplication.ModalResponse) -> Void
    ) {
        if let existing = activeFilePanel {
            activeFilePanel = nil
            existing.cancel(nil)
            existing.orderOut(nil)
        }
        activeFilePanel = panel
        NSApp.activate(ignoringOtherApps: true)

        let finish: @MainActor (NSApplication.ModalResponse) -> Void = { [weak self] response in
            panel.orderOut(nil)
            if self?.activeFilePanel === panel {
                self?.activeFilePanel = nil
            }
            completion(response)
        }

        if let window, window.isVisible {
            panel.beginSheetModal(for: window) { response in
                Task { @MainActor in
                    finish(response)
                }
            }
        } else {
            panel.begin { response in
                Task { @MainActor in
                    finish(response)
                }
            }
        }
    }

    private func pickMToolDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Select MTool ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        presentFilePanel(panel) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await self.mtoolDictionary.load(from: url)
                    await self.schemeHandler.refreshSyncTranslationCache()
                    let count = await self.mtoolDictionary.count
                    self.hudState.mtoolLoadedCount = count
                    self.hudState.statusNote = L10n.t("已加载 \(count) 条词典", "Loaded \(count) entries", self.hudState.language)
                    self.setTranslationEnabled(true)
                } catch {
                    self.hudState.statusNote = L10n.t("加载失败: \(error.localizedDescription)", "Failed: \(error.localizedDescription)", self.hudState.language)
                }
            }
        }
    }

    private func exportMissingMToolKeys() {
        let panel = NSSavePanel()
        panel.title = "Export MTool ManualTransFile.json (with untranslated lines)"
        panel.nameFieldStringValue = "ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        presentFilePanel(panel) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await self.mtoolDictionary.save(to: url, includePendingUntranslated: true)
                    let pending = await self.mtoolDictionary.untranslatedCount
                    self.hudState.mtoolPendingCount = pending
                    self.hudState.statusNote = L10n.t("已导出 \(url.lastPathComponent)", "Exported \(url.lastPathComponent)", self.hudState.language)
                } catch {
                    self.hudState.statusNote = L10n.t("导出失败: \(error.localizedDescription)", "Export error: \(error.localizedDescription)", self.hudState.language)
                }
            }
        }
    }
}

private struct WebRuntimeContainerView: View {
    let title: String
    let webView: WKWebView
    @Bindable var hudState: WebHUDState
    let onSpeedChange: (Double) -> Void
    let onAudioChange: (Double, Bool) -> Void
    let onToggleTranslation: (Bool) -> Void
    let onRefreshTrainer: () -> Void
    let onSetGold: (Int) -> Void
    let onSetVariable: (Int, Double) -> Void
    let onSetSwitch: (Int, Bool) -> Void
    let onHealParty: () -> Void
    let onSetNoClip: (Bool) -> Void
    let onCreateSnapshot: (String) -> Void
    let onRestoreSnapshot: (SaveSnapshot) -> Void
    let onDeleteSnapshot: (SaveSnapshot) -> Void
    let onRevealSaves: () -> Void
    let onLoadMToolDict: () -> Void
    let onExportMissingKeys: () -> Void
    let onReload: () -> Void
    let onToggleOCR: () -> Void
    let onHDUpscalingChange: (HDUpscaleFactor, HDUpscaleStyle) -> Void

    private var lang: AppLanguage { hudState.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private var speedText: String {
        if abs(hudState.speedMultiplier - hudState.speedMultiplier.rounded()) < 0.05 {
            return "\(Int(hudState.speedMultiplier.rounded()))x"
        }
        return String(format: "%.1fx", hudState.speedMultiplier)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                    .padding(.trailing, 2)

                // Fractional Speed Control Popover
                Button {
                    hudState.showSpeedPopover.toggle()
                } label: {
                    Label(speedText, systemImage: "gauge.with.needle")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(hudState.speedMultiplier != 1.0 ? Color.accentColor : .primary)
                .popover(isPresented: $hudState.showSpeedPopover) {
                    SpeedControlPopoverView(hudState: hudState, onSpeedChange: onSpeedChange)
                }

                // Volume / Mute Control Popover
                Button {
                    hudState.showVolumePopover.toggle()
                } label: {
                    Label(
                        hudState.isMuted ? t("静音", "Muted") : "\(Int((hudState.volume * 100).rounded()))%",
                        systemImage: hudState.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
                    )
                    .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(hudState.isMuted ? .red : .primary)
                .popover(isPresented: $hudState.showVolumePopover) {
                    AudioControlPopoverView(hudState: hudState, onAudioChange: onAudioChange)
                }

                Toggle(isOn: Binding(
                    get: { hudState.translationEnabled },
                    set: { onToggleTranslation($0) }
                )) {
                    Label(
                        hudState.mtoolLoadedCount > 0 ? "MTool (\(hudState.mtoolLoadedCount))" : "MTool",
                        systemImage: "character.book.closed"
                    )
                    .font(.caption.weight(.medium))
                }
                .toggleStyle(.switch)
                .controlSize(.mini)

                Menu {
                    Button(t("加载 ManualTransFile.json...", "Load ManualTransFile.json...")) { onLoadMToolDict() }
                    Button(t("导出未翻译词条 JSON...", "Export Missing Keys JSON...")) { onExportMissingKeys() }
                } label: {
                    Label(t("词典", "Dict"), systemImage: "doc.text")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    onRefreshTrainer()
                    hudState.showTrainerPopover.toggle()
                } label: {
                    Label(t("修改器", "Trainer"), systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .popover(isPresented: $hudState.showTrainerPopover) {
                    TrainerPopoverView(
                        hudState: hudState,
                        onRefresh: onRefreshTrainer,
                        onSetGold: onSetGold,
                        onSetVariable: onSetVariable,
                        onSetSwitch: onSetSwitch,
                        onHealParty: onHealParty,
                        onSetNoClip: onSetNoClip
                    )
                }

                Button {
                    hudState.showSnapshotsPopover.toggle()
                } label: {
                    Label(t("快照", "Snapshots"), systemImage: "clock.arrow.circlepath")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .popover(isPresented: $hudState.showSnapshotsPopover) {
                    SaveSnapshotsPopoverView(
                        hudState: hudState,
                        onCreate: onCreateSnapshot,
                        onRestore: onRestoreSnapshot,
                        onDelete: onDeleteSnapshot,
                        onRevealFolder: onRevealSaves
                    )
                }

                Menu {
                    let selected = EnhancementMode(hudState.upscaleFactor, hudState.upscaleStyle)
                    ForEach(EnhancementMode.allCases) { mode in
                        Button((selected == mode ? "✓  " : "    ") + mode.title(lang)) {
                            onHDUpscalingChange(mode.factor, mode.style)
                        }.accessibilityAddTraits(selected == mode ? .isSelected : [])
                    }
                } label: {
                    Label(
                        EnhancementMode(hudState.upscaleFactor, hudState.upscaleStyle).title(lang, short: true),
                        systemImage: hudState.upscaleFactor.isEnabled ? "sparkles" : "sparkles.tv"
                    )
                    .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(hudState.upscaleFactor.isEnabled ? Color.accentColor : .primary)

                Spacer(minLength: 4)

                if !hudState.statusNote.isEmpty {
                    Text(hudState.statusNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Button {
                    onToggleOCR()
                } label: {
                    Label("Local OCR", systemImage: "text.viewfinder")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    onReload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(t("重新加载游戏", "Reload game"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.04))

            Divider()

            WebViewRepresentable(webView: webView)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct SpeedControlPopoverView: View {
    @Bindable var hudState: WebHUDState
    let onSpeedChange: (Double) -> Void

    private var lang: AppLanguage { hudState.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private let presets: [Double] = [0.5, 1.0, 1.2, 1.5, 2.0, 3.0]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(t("游戏倍速调节", "Game Speed Multiplier"))
                    .font(.headline)
                Spacer()
                Text(String(format: "%.1fx", hudState.speedMultiplier))
                    .font(.system(.callout, design: .monospaced).weight(.bold))
                    .foregroundStyle(Color.accentColor)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(presets, id: \.self) { mult in
                    let active = abs(hudState.speedMultiplier - mult) < 0.05
                    let label = mult == 1.0 ? "1.0x" : String(format: "%.1fx", mult)
                    Button {
                        onSpeedChange(mult)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 10))
                                .foregroundStyle(active ? Color.black : Color.secondary)
                            Text(label)
                                .font(.caption.monospacedDigit().weight(active ? .bold : .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .foregroundStyle(active ? Color.black : Color.primary)
                        .background(
                            active ? Color.accentColor : Color.primary.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(active ? Color.clear : Color.primary.opacity(0.10), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityValue(active ? t("已选中", "Selected") : "")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Slider(
                    value: Binding(
                        get: { hudState.speedMultiplier },
                        set: { onSpeedChange($0) }
                    ),
                    in: 0.5...5.0,
                    step: 0.1
                )
                HStack {
                    Text("0.5x")
                    Spacer()
                    Text(t("安全上限 5.0x · 防止音画/定时器漂移", "Safe cap 5.0x · keeps timers stable"))
                    Spacer()
                    Text("5.0x")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            HStack {
                Spacer()
                Button(t("重置为 1.0x", "Reset 1.0x")) {
                    onSpeedChange(1.0)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 316)
    }
}

private struct AudioControlPopoverView: View {
    @Bindable var hudState: WebHUDState
    let onAudioChange: (Double, Bool) -> Void

    private var lang: AppLanguage { hudState.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(t("游戏音量与静音", "Game Audio & Mute"))
                    .font(.headline)
                Spacer()
                Text(hudState.isMuted ? t("已静音", "Muted") : "\(Int((hudState.volume * 100).rounded()))%")
                    .font(.system(.callout, design: .monospaced).weight(.semibold))
                    .foregroundStyle(hudState.isMuted ? .red : .secondary)
            }

            Toggle(t("游戏窗口静音", "Mute Game Audio"), isOn: Binding(
                get: { hudState.isMuted },
                set: { onAudioChange(hudState.volume, $0) }
            ))
            .toggleStyle(.switch)

            HStack(spacing: 8) {
                Image(systemName: "speaker.fill")
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { hudState.volume },
                        set: { onAudioChange($0, false) }
                    ),
                    in: 0.0...1.0,
                    step: 0.05
                )
                Image(systemName: "speaker.wave.3.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 280)
    }
}

private struct SaveSnapshotsPopoverView: View {
    @Bindable var hudState: WebHUDState
    let onCreate: (String) -> Void
    let onRestore: (SaveSnapshot) -> Void
    let onDelete: (SaveSnapshot) -> Void
    let onRevealFolder: () -> Void

    private var lang: AppLanguage { hudState.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(t("存档时间线快照", "Save Snapshots"))
                    .font(.headline)
                Spacer()
                Button(t("打开存档目录", "Open Saves")) {
                    onRevealFolder()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            HStack(spacing: 6) {
                TextField(t("快照备注（可选）", "Snapshot label..."), text: $hudState.newSnapshotLabel)
                    .textFieldStyle(.roundedBorder)
                Button(t("创建快照", "Snapshot")) {
                    onCreate(hudState.newSnapshotLabel)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Divider()

            if hudState.snapshots.isEmpty {
                Text(t("暂无存档快照。在游戏内存档后点击“创建快照”，即可随时回档。", "No snapshots yet. Save in-game and create a snapshot to roll back anytime."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(hudState.snapshots) { snap in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(snap.localizedLabel(lang))
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                    Text("\(snap.localizedFileCount(lang)) · \(snap.formattedSize) · \(snap.formattedCreatedAt(lang))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(t("还原", "Restore")) {
                                    onRestore(snap)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                Button {
                                    onDelete(snap)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(8)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .frame(minHeight: 165, maxHeight: 280)
            }
        }
        .padding(14)
        .frame(width: 356)
    }
}

private struct TrainerPopoverView: View {
    @Bindable var hudState: WebHUDState
    let onRefresh: () -> Void
    let onSetGold: (Int) -> Void
    let onSetVariable: (Int, Double) -> Void
    let onSetSwitch: (Int, Bool) -> Void
    let onHealParty: () -> Void
    let onSetNoClip: (Bool) -> Void

    private var lang: AppLanguage { hudState.language }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(t("RPG Maker 修改器", "RPG Maker MV / MZ Trainer"))
                        .font(.headline)
                    Spacer()
                    Button {
                        onRefresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.glass)
                    .controlSize(.mini)
                }

                if hudState.trainerSupported {
                    HStack(spacing: 8) {
                        Button {
                            onHealParty()
                        } label: {
                            Label(t("全队满状态 (\(hudState.partyHPDisplay))", "Heal Party (\(hudState.partyHPDisplay))"), systemImage: "heart.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .tint(.green)

                        Spacer()

                        Toggle(t("穿墙", "No-Clip"), isOn: Binding(
                            get: { hudState.noClipEnabled },
                            set: { onSetNoClip($0) }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(t("金币 · 当前", "Gold · Current")): \(hudState.goldDisplay)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack {
                            TextField("Gold", text: $hudState.customGoldText)
                                .textFieldStyle(.roundedBorder)
                            Button(t("设置金币", "Set Gold")) {
                                if let val = Int(hudState.customGoldText) {
                                    onSetGold(val)
                                }
                            }
                            .buttonStyle(.glassProminent)
                            .controlSize(.small)
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Variable ($gameVariables)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack {
                            TextField("ID", text: $hudState.variableIDText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 56)
                            TextField("Value", text: $hudState.variableValueText)
                                .textFieldStyle(.roundedBorder)
                            Button(t("写入", "Set")) {
                                if let id = Int(hudState.variableIDText),
                                   let val = Double(hudState.variableValueText) {
                                    onSetVariable(id, val)
                                }
                            }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Switch ($gameSwitches)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack {
                            TextField("ID", text: $hudState.switchIDText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 56)
                            Toggle("ON", isOn: $hudState.switchState)
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                            Spacer()
                            Button(t("应用", "Apply")) {
                                if let id = Int(hudState.switchIDText) {
                                    onSetSwitch(id, hudState.switchState)
                                }
                            }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                        }
                    }
                } else {
                    Text(t("当前画面未检测到 $gameParty / $gameVariables 对象。", "No active $gameParty / $gameVariables detected in this scene."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(width: 320)
        }
    }
}

private struct WebViewRepresentable: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView {
        webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
