import AppKit
import HakuCore
import SwiftUI
import WebKit

@MainActor
@Observable
public final class WebHUDState {
    public var speedMultiplier: Int = 1
    public var translationEnabled: Bool = false
    public var mtoolLoadedCount: Int = 0
    public var mtoolPendingCount: Int = 0
    public var goldDisplay: String = "—"
    public var trainerSupported: Bool = false
    public var statusNote: String = ""
    public var showTrainerPopover: Bool = false
    public var customGoldText: String = "99999"
    public var variableIDText: String = "1"
    public var variableValueText: String = "0"
    public var switchIDText: String = "1"
    public var switchState: Bool = false
}

@MainActor
public final class WebGameWindowController: NSWindowController, NSWindowDelegate, WKNavigationDelegate {
    public let game: GameEntry
    private let schemeHandler: GameSchemeHandler
    private let webView: WKWebView
    private let hudState = WebHUDState()
    private let mtoolDictionary: MToolDictionary
    private let onOpenOCROverlay: (NSWindow?) -> Void
    private let onWindowClosed: (TimeInterval) -> Void
    private let startedAt = Date()

    public init(
        game: GameEntry,
        saveDirectoryURL: URL,
        mtoolDictionary: MToolDictionary,
        onOpenOCROverlay: @escaping (NSWindow?) -> Void,
        onWindowClosed: @escaping (TimeInterval) -> Void
    ) {
        self.game = game
        self.mtoolDictionary = mtoolDictionary
        self.onOpenOCROverlay = onOpenOCROverlay
        self.onWindowClosed = onWindowClosed

        self.schemeHandler = GameSchemeHandler(
            gameRootURL: game.rootURL,
            entryRelativePath: game.entryRelativePath,
            saveDirectoryURL: saveDirectoryURL,
            mtoolDictionary: mtoolDictionary
        )

        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(schemeHandler, forURLScheme: GameSchemeHandler.scheme)
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        let userContent = WKUserContentController()
        let shimScript = WKUserScript(
            source: NodeShimScript.buildDocumentStartScript(initialTranslationEnabled: false),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        userContent.addUserScript(shimScript)
        config.userContentController = userContent

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isInspectable = true
        self.webView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1040, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "\(game.title) — Haku WebRuntime"
        window.minSize = NSSize(width: 760, height: 500)
        window.center()

        super.init(window: window)
        window.delegate = self
        webView.navigationDelegate = self

        let rootView = WebRuntimeContainerView(
            title: game.title,
            webView: webView,
            hudState: hudState,
            onSpeedChange: { [weak self] mult in
                self?.setSpeed(mult)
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
            }
        )
        window.contentView = NSHostingView(rootView: rootView)

        Task {
            await preloadGameMToolDictionaryIfAvailable()
            loadEntry()
        }
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        syncRuntimeStateToWebView()
    }

    private func syncRuntimeStateToWebView() {
        let speed = hudState.speedMultiplier
        let translate = hudState.translationEnabled
        webView.evaluateJavaScript("""
        if (window.__HAKU__) {
            window.__HAKU__.setSpeed(\(speed));
            window.__HAKU__.setTranslationEnabled(\(translate ? "true" : "false"));
        }
        """) { [weak self] _, _ in
            Task { @MainActor in
                self?.refreshTrainer()
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func showAndFocus() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func windowWillClose(_ notification: Notification) {
        let elapsed = Date().timeIntervalSince(startedAt)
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
                hudState.statusNote = "MTool: \(count) entries"
                break
            } catch {
                hudState.statusNote = "MTool load error: \(error.localizedDescription)"
            }
        }
    }

    private func setSpeed(_ multiplier: Int) {
        hudState.speedMultiplier = multiplier
        webView.evaluateJavaScript("window.__HAKU__ && window.__HAKU__.setSpeed(\(multiplier));")
    }

    private func setTranslationEnabled(_ enabled: Bool) {
        hudState.translationEnabled = enabled
        webView.evaluateJavaScript("window.__HAKU__ && window.__HAKU__.setTranslationEnabled(\(enabled ? "true" : "false"));")
        Task {
            hudState.mtoolPendingCount = await mtoolDictionary.untranslatedCount
        }
    }

    private func refreshTrainer() {
        let varId = Int(hudState.variableIDText) ?? 1
        let switchId = Int(hudState.switchIDText) ?? 1
        webView.evaluateJavaScript("window.__HAKU__ && window.__HAKU__.getTrainerState(\(varId), \(switchId));") { [weak self] result, _ in
            guard let self, let dict = result as? [String: Any] else { return }
            let supported = (dict["supported"] as? Bool) ?? false
            let gold = (dict["gold"] as? NSNumber)?.intValue ?? 0
            let varVal = (dict["varValue"] as? NSNumber)?.doubleValue ?? 0
            let switchVal = (dict["switchValue"] as? Bool) ?? false
            Task { @MainActor in
                self.hudState.trainerSupported = supported
                self.hudState.goldDisplay = supported ? "\(gold) G" : "N/A"
                self.hudState.variableValueText = varVal.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(varVal))" : "\(varVal)"
                self.hudState.switchState = switchVal
            }
        }
    }

    private func setGold(_ amount: Int) {
        webView.evaluateJavaScript("window.__HAKU__ && window.__HAKU__.setGold(\(amount));") { [weak self] _, _ in
            Task { @MainActor in
                self?.refreshTrainer()
            }
        }
    }

    private func setVariable(id: Int, value: Double) {
        webView.evaluateJavaScript("window.__HAKU__ && window.__HAKU__.setVariable(\(id), \(value));") { [weak self] _, _ in
            Task { @MainActor in
                self?.refreshTrainer()
            }
        }
    }

    private func setSwitch(id: Int, value: Bool) {
        webView.evaluateJavaScript("window.__HAKU__ && window.__HAKU__.setSwitch(\(id), \(value ? "true" : "false"));") { [weak self] _, _ in
            Task { @MainActor in
                self?.refreshTrainer()
            }
        }
    }

    private func pickMToolDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Select MTool ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await self.mtoolDictionary.load(from: url)
                    await self.schemeHandler.refreshSyncTranslationCache()
                    let count = await self.mtoolDictionary.count
                    self.hudState.mtoolLoadedCount = count
                    self.hudState.statusNote = "Loaded \(count) entries"
                    self.setTranslationEnabled(true)
                } catch {
                    self.hudState.statusNote = "Failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func exportMissingMToolKeys() {
        let panel = NSSavePanel()
        panel.title = "Export MTool ManualTransFile.json (with untranslated lines)"
        panel.nameFieldStringValue = "ManualTransFile.json"
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await self.mtoolDictionary.save(to: url, includePendingUntranslated: true)
                    let pending = await self.mtoolDictionary.untranslatedCount
                    self.hudState.mtoolPendingCount = pending
                    self.hudState.statusNote = "Exported \(url.lastPathComponent)"
                } catch {
                    self.hudState.statusNote = "Export error: \(error.localizedDescription)"
                }
            }
        }
    }
}

private struct WebRuntimeContainerView: View {
    let title: String
    let webView: WKWebView
    @Bindable var hudState: WebHUDState
    let onSpeedChange: (Int) -> Void
    let onToggleTranslation: (Bool) -> Void
    let onRefreshTrainer: () -> Void
    let onSetGold: (Int) -> Void
    let onSetVariable: (Int, Double) -> Void
    let onSetSwitch: (Int, Bool) -> Void
    let onLoadMToolDict: () -> Void
    let onExportMissingKeys: () -> Void
    let onReload: () -> Void
    let onToggleOCR: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                    .padding(.trailing, 4)

                Menu {
                    ForEach([1, 2, 3, 5], id: \.self) { mult in
                        Button("\(mult)x Speed") { onSpeedChange(mult) }
                    }
                } label: {
                    Label("\(hudState.speedMultiplier)x", systemImage: "gauge.with.needle")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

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
                    Button("Load ManualTransFile.json...") { onLoadMToolDict() }
                    Button("Export Missing Keys JSON...") { onExportMissingKeys() }
                } label: {
                    Label("Dict", systemImage: "doc.text")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    onRefreshTrainer()
                    hudState.showTrainerPopover.toggle()
                } label: {
                    Label("Trainer", systemImage: "slider.horizontal.3")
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
                        onSetSwitch: onSetSwitch
                    )
                }

                Spacer(minLength: 6)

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
                .help("Reload game")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.04))

            Divider()

            WebViewRepresentable(webView: webView)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(.dark)
    }
}

private struct TrainerPopoverView: View {
    @Bindable var hudState: WebHUDState
    let onRefresh: () -> Void
    let onSetGold: (Int) -> Void
    let onSetVariable: (Int, Double) -> Void
    let onSetSwitch: (Int, Bool) -> Void

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("RPG Maker MV / MZ Trainer")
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
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Gold · Current: \(hudState.goldDisplay)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack {
                            TextField("Gold", text: $hudState.customGoldText)
                                .textFieldStyle(.roundedBorder)
                            Button("Set Gold") {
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
                            Button("Set") {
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
                            Button("Apply") {
                                if let id = Int(hudState.switchIDText) {
                                    onSetSwitch(id, hudState.switchState)
                                }
                            }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                        }
                    }
                } else {
                    Text("No active $gameParty / $gameVariables detected in this scene.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(width: 300)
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
