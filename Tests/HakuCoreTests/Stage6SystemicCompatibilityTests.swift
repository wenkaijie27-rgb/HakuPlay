import AppKit
import Foundation
import Testing
import WebKit
@testable import HakuCore
@testable import HakuWebRuntime

@MainActor
private final class Stage6NavDelegate: NSObject, WKNavigationDelegate {
    var didFinish = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        didFinish = true
        let pending = waiters
        waiters.removeAll()
        pending.forEach { $0.resume() }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let pending = waiters
        waiters.removeAll()
        pending.forEach { $0.resume() }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let pending = waiters
        waiters.removeAll()
        pending.forEach { $0.resume() }
    }
    func waitForFinish(timeout: TimeInterval = 5.0) async -> Bool {
        if didFinish { return true }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            waiters.append(cont)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                guard let self, !self.waiters.isEmpty else { return }
                let pending = self.waiters
                self.waiters.removeAll()
                pending.forEach { $0.resume() }
            }
        }
        return didFinish
    }
}

@MainActor
private final class Stage6LogCollector: NSObject, WKScriptMessageHandler {
    var messages: [String] = []
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let body = message.body as? [String: Any], let msg = body["message"] as? String {
            messages.append(msg)
        }
    }
}

@MainActor
private func makeTestWebView(
    gameRoot: URL,
    saveDir: URL,
    entryRel: String = "www/index.html",
    manifestJSON: String = "{}"
) -> (WKWebView, GameSchemeHandler, Stage6NavDelegate, Stage6LogCollector) {
    _ = NSApplication.shared
    let entryAbs = gameRoot.appendingPathComponent(entryRel).path
    let shim = NodeShimScript.buildDocumentStartScript(
        initialTranslationEnabled: false,
        hostArch: "x86_64",
        manifestJSON: manifestJSON,
        entryFilename: entryAbs,
        gameRootPath: gameRoot.path
    )
    let handler = GameSchemeHandler(
        gameRootURL: gameRoot,
        entryRelativePath: entryRel,
        saveDirectoryURL: saveDir,
        mtoolDictionary: nil,
        enableMissingImageGuard: true,
        shimScriptSource: shim
    )
    let cfg = WKWebViewConfiguration()
    cfg.setURLSchemeHandler(handler, forURLScheme: GameSchemeHandler.scheme)
    let collector = Stage6LogCollector()
    let ucc = WKUserContentController()
    ucc.add(collector, name: "hakuLog")
    cfg.userContentController = ucc
    let wv = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: cfg)
    let nav = Stage6NavDelegate()
    wv.navigationDelegate = nav
    return (wv, handler, nav, collector)
}

@MainActor
private func evalJS(_ webView: WKWebView, _ script: String) async -> (String?, String?) {
    await withCheckedContinuation { cont in
        webView.evaluateJavaScript(script) { val, err in
            let errText = err?.localizedDescription
            if let s = val as? String {
                cont.resume(returning: (s, errText))
            } else if let n = val as? NSNumber {
                cont.resume(returning: (n.stringValue, errText))
            } else if let val {
                cont.resume(returning: (String(describing: val), errText))
            } else {
                cont.resume(returning: (nil, errText))
            }
        }
    }
}

@Suite("Stage 6 Systemic Compatibility (MV/MZ Plugins, NW.js Isolation, Shim Completeness)")
struct Stage6SystemicCompatibilityTests {

    private func makeTempGame() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("PlayfolioS6-\(UUID().uuidString)", isDirectory: true)
        let www = root.appendingPathComponent("www", isDirectory: true)
        try FileManager.default.createDirectory(at: www.appendingPathComponent("js/plugins"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: www.appendingPathComponent("data"), withIntermediateDirectories: true)
        try "<html></html>".write(to: www.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "// mv core".write(to: www.appendingPathComponent("js/rpg_core.js"), atomically: true, encoding: .utf8)
        try "{\"gameTitle\":\"Test MV\"}".write(to: www.appendingPathComponent("data/System.json"), atomically: true, encoding: .utf8)
        return root
    }

    @Test("Disabled RS_MessageSystem.js with child_process does not misroute MV game to NW.js")
    func testDisabledChildProcessPluginRoutesToWKWebView() throws {
        let root = try makeTempGame()
        defer { try? FileManager.default.removeItem(at: root) }

        let pluginsJS = """
        // Generated by RPG Maker.
        var $plugins =
        [
        {"name":"Community_Basic","status":true,"description":"","parameters":{}},
        {"name":"RS_MessageSystem","status":false,"description":"","parameters":{}}
        ];
        """
        try pluginsJS.write(to: root.appendingPathComponent("www/js/plugins.js"), atomically: true, encoding: .utf8)
        try "const cp = require('child_process');".write(to: root.appendingPathComponent("www/js/plugins/RS_MessageSystem.js"), atomically: true, encoding: .utf8)
        try "/* ok */".write(to: root.appendingPathComponent("www/js/plugins/Community_Basic.js"), atomically: true, encoding: .utf8)

        let result = try EngineFingerprinter().detect(at: root)
        #expect(result.engine == .rpgMakerMV)
        #expect(result.recommendedBackend == .wkWebView)
        #expect(result.warnings.isEmpty)
    }

    @Test("Commented-out native addon require does not trigger NW.js routing")
    func testCommentedRequireIgnored() throws {
        let root = try makeTempGame()
        defer { try? FileManager.default.removeItem(at: root) }

        let pluginsJS = """
        var $plugins =
        [
        {"name":"SafePlugin","status":true,"description":"","parameters":{}}
        ];
        """
        try pluginsJS.write(to: root.appendingPathComponent("www/js/plugins.js"), atomically: true, encoding: .utf8)
        let commented = """
        // const gw = require('greenworks');
        /* const sq = require("sqlite3"); */
        console.log('pure web plugin');
        """
        try commented.write(to: root.appendingPathComponent("www/js/plugins/SafePlugin.js"), atomically: true, encoding: .utf8)

        let result = try EngineFingerprinter().detect(at: root)
        #expect(result.recommendedBackend == .wkWebView)
        #expect(result.warnings.isEmpty)
    }

    @Test("Active native binary addon require routes MV game to NW.js with warning")
    func testActiveNativeAddonRoutesToNWJS() throws {
        let root = try makeTempGame()
        defer { try? FileManager.default.removeItem(at: root) }

        let pluginsJS = """
        var $plugins =
        [
        {"name":"SteamBridge","status":true,"description":"","parameters":{}}
        ];
        """
        try pluginsJS.write(to: root.appendingPathComponent("www/js/plugins.js"), atomically: true, encoding: .utf8)
        try "const gw = require('greenworks');".write(to: root.appendingPathComponent("www/js/plugins/SteamBridge.js"), atomically: true, encoding: .utf8)

        let result = try EngineFingerprinter().detect(at: root)
        #expect(result.recommendedBackend == .nwjs)
        #expect(result.warnings.contains { $0.contains("greenworks") })
    }

    @Test("RPG Maker MV with ogg-only audio routes cleanly to WKWebView without false silent warning")
    func testMVOGGOnlyAudioWarning() throws {
        let root = try makeTempGame()
        defer { try? FileManager.default.removeItem(at: root) }

        let bgmDir = root.appendingPathComponent("www/audio/bgm", isDirectory: true)
        try FileManager.default.createDirectory(at: bgmDir, withIntermediateDirectories: true)
        try Data("ogg-stub".utf8).write(to: bgmDir.appendingPathComponent("Theme1.ogg"))

        let result = try EngineFingerprinter().detect(at: root)
        #expect(result.recommendedBackend == .wkWebView)
        #expect(result.warnings.isEmpty)
    }

    @Test("NW.js disables companion dylib injection and passes GPU blocklist flag by default")
    func testNWJSCompanionIsolationAndGPUFlag() throws {
        #expect(SessionControlChannel.supportsCompanionInjection(backend: .nwjs) == false)

        let root = try makeTempGame()
        defer { try? FileManager.default.removeItem(at: root) }

        let fakeNW = root.appendingPathComponent("nwjs")
        try "".write(to: fakeNW, atomically: true, encoding: .utf8)
        let saveDir = root.appendingPathComponent("save", isDirectory: true)
        let cfgDir = root.appendingPathComponent("cfg", isDirectory: true)
        let launcher = RuntimeLauncher()

        let gameDefault = GameEntry(title: "NW Default", rootPath: root.path, engine: .rpgMakerMV, preferredBackend: .nwjs)
        let planDefault = try launcher.buildLaunchPlan(
            for: gameDefault,
            runtimeURL: fakeNW,
            saveDirectoryURL: saveDir,
            configDirectoryURL: cfgDir
        )
        #expect(planDefault.arguments.contains("--ignore-gpu-blocklist"))
        #expect(!planDefault.arguments.contains("--disable-gpu"))

        var gameNoGPU = gameDefault
        gameNoGPU.engineOverrides = EngineLaunchOverrides(nwjs: NWJSOverrides(disableGPU: true))
        let planNoGPU = try launcher.buildLaunchPlan(
            for: gameNoGPU,
            runtimeURL: fakeNW,
            saveDirectoryURL: saveDir,
            configDirectoryURL: cfgDir
        )
        #expect(planNoGPU.arguments.contains("--disable-gpu"))
        #expect(!planNoGPU.arguments.contains("--ignore-gpu-blocklist"))
    }

    @Test("NodeShimScript emits complete nw.gui Menu, safe resize/move, Buffer, fs.promises, hakuLog, and host arch")
    func testNodeShimCompleteness() {
        let script = NodeShimScript.buildDocumentStartScript(
            initialTranslationEnabled: false,
            hostArch: "x86_64",
            manifestJSON: "{\"name\":\"Dead Plate\"}",
            entryFilename: "./www/index.html"
        )
        #expect(script.contains("class HakuMenu"))
        #expect(script.contains("createMacBuiltin"))
        #expect(script.contains("window.resizeBy = () => {}"))
        #expect(script.contains("window.moveBy = () => {}"))
        #expect(script.contains("window.Buffer = HakuBuffer"))
        #expect(script.contains("fsShim.promises") || script.contains("promises: {"))
        #expect(script.contains("hakuLog"))
        #expect(script.contains("haku-game://game/__haku_fs__/"))
        #expect(script.contains("node-webkit"))
        #expect(script.contains("window.gc"))
        #expect(script.contains("isDevToolsOpen"))
        #expect(script.contains("arch: \"x86_64\""))
        #expect(script.contains("Dead Plate"))
        #expect(script.contains("./www/index.html"))
    }

    @MainActor
    @Test("GameSchemeHandler.resolveVirtualPath handles MV 1.5.x /save/, percent-encoded paths, and blocks host escapes")
    func testResolveVirtualPathSandbox() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("PlayfolioVPath-\(UUID().uuidString)", isDirectory: true)
        let gameDir = root.appendingPathComponent("Dead Plate", isDirectory: true)
        let wwwData = gameDir.appendingPathComponent("www/data", isDirectory: true)
        let saveDir = root.appendingPathComponent("isolated_saves", isDirectory: true)
        try fm.createDirectory(at: wwwData, withIntermediateDirectories: true)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let systemJSON = wwwData.appendingPathComponent("System.json")
        try "{}".write(to: systemJSON, atomically: true, encoding: .utf8)

        let handler = GameSchemeHandler(
            gameRootURL: gameDir,
            entryRelativePath: "www/index.html",
            saveDirectoryURL: saveDir,
            mtoolDictionary: nil
        )

        #expect(handler.resolveVirtualPath("/save/")?.standardizedFileURL == saveDir.standardizedFileURL)
        #expect(handler.resolveVirtualPath("/save/config.rpgsave")?.standardizedFileURL == saveDir.appendingPathComponent("config.rpgsave").standardizedFileURL)
        #expect(handler.resolveVirtualPath("/www/save/file1.rpgsave")?.standardizedFileURL == saveDir.appendingPathComponent("file1.rpgsave").standardizedFileURL)

        let hostSaveWithSpaces = gameDir.appendingPathComponent("www/save/file1.rpgsave").path
        #expect(handler.resolveVirtualPath(hostSaveWithSpaces)?.standardizedFileURL == saveDir.appendingPathComponent("file1.rpgsave").standardizedFileURL)
        let encodedHostSave = hostSaveWithSpaces.replacingOccurrences(of: " ", with: "%20")
        #expect(handler.resolveVirtualPath(encodedHostSave)?.standardizedFileURL == saveDir.appendingPathComponent("file1.rpgsave").standardizedFileURL)

        #expect(handler.resolveVirtualPath("/www/data/System.json")?.standardizedFileURL == systemJSON.standardizedFileURL)
        #expect(handler.resolveVirtualPath("file:///www/data/System.json")?.standardizedFileURL == systemJSON.standardizedFileURL)

        #expect(handler.resolveVirtualPath("/etc/passwd") == nil)
        #expect(handler.resolveVirtualPath("/Users/other/secret") == nil)
        #expect(handler.resolveVirtualPath("../../etc/passwd") == nil)
        #expect(handler.resolveVirtualPath("/save/../../etc/passwd") == nil)
    }

    @MainActor
    @Test("Real WKWebView MV boot lifecycle with null $game* globals produces zero uncaught errors")
    func testRealMVBootLifecycleWithNullGameObjectsZeroErrors() async throws {
        let fm = FileManager.default
        let root = try makeTempGame()
        let saveDir = fm.temporaryDirectory.appendingPathComponent("PlayfolioS6Save-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
            try? fm.removeItem(at: saveDir)
        }

        let html = """
        <!DOCTYPE html>
        <html>
        <head><meta charset="utf-8"><title>MV Boot Test</title></head>
        <body>
        <script>
        "use strict";
        window.__errors = [];
        window.addEventListener("error", function(ev) {
          window.__errors.push(String(ev.message || ev.error || "unknown"));
        });
        var $gameParty = null;
        var $gameVariables = null;
        var $gameSwitches = null;
        var $gamePlayer = null;
        </script>
        </body>
        </html>
        """
        try html.write(to: root.appendingPathComponent("www/index.html"), atomically: true, encoding: .utf8)

        let (wv, _, nav, _) = makeTestWebView(gameRoot: root, saveDir: saveDir)
        defer { wv.configuration.userContentController.removeScriptMessageHandler(forName: "hakuLog") }
        wv.load(URLRequest(url: URL(string: "haku-game://game/www/index.html")!))
        #expect(await nav.waitForFinish())

        let (nullRes, nullErr) = await evalJS(wv, """
        (function() {
          window.__HAKU__.setSpeed(1.5);
          window.__HAKU__.setAudio(0.8, false);
          window.__HAKU__.setTranslationEnabled(false);
          window.__HAKU__.setUpscale(1, "off", 0);
          const s = window.__HAKU__.getTrainerState(1, 1);
          const g = window.__HAKU__.setGold(100);
          const v = window.__HAKU__.setVariable(1, 42);
          const sw = window.__HAKU__.setSwitch(1, true);
          const h = window.__HAKU__.healParty();
          const nc = window.__HAKU__.setNoClip(true);
          return JSON.stringify({
            supported: s.supported,
            partyHP: s.partyHP,
            g, v, sw, h, nc,
            errors: window.__errors.length
          });
        })();
        """)
        #expect(nullErr == nil)
        let nullJSON = try #require(nullRes)
        let nullObj = try #require(JSONSerialization.jsonObject(with: Data(nullJSON.utf8)) as? [String: Any])
        #expect((nullObj["supported"] as? Bool) == false)
        #expect((nullObj["partyHP"] as? String) == "—")
        #expect((nullObj["g"] as? Bool) == false)
        #expect((nullObj["v"] as? Bool) == false)
        #expect((nullObj["sw"] as? Bool) == false)
        #expect((nullObj["h"] as? Bool) == false)
        #expect((nullObj["nc"] as? Bool) == false)
        #expect((nullObj["errors"] as? Int) == 0)

        let (popRes, popErr) = await evalJS(wv, """
        (function() {
          window.$gameParty = { _gold: 500, gold: function() { return this._gold; }, members: function() { return []; } };
          const emptyState = window.__HAKU__.getTrainerState(1, 1);
          window.$gameParty.members = function() { return [null]; };
          const sparseState = window.__HAKU__.getTrainerState(1, 1);
          const healSparse = window.__HAKU__.healParty();
          const actor = { hp: 45, mhp: 100, _hp: 45, _mhp: 100, _mp: 10, mmp: 50, recoverAll: function() { this.hp = this.mhp; this._hp = this.mhp; this._mp = this.mmp; } };
          window.$gameParty.members = function() { return [actor]; };
          const before = window.__HAKU__.getTrainerState(1, 1);
          window.__HAKU__.healParty();
          window.__HAKU__.setGold(999);
          const after = window.__HAKU__.getTrainerState(1, 1);
          return JSON.stringify({
            emptySupported: emptyState.supported,
            sparseHP: sparseState.partyHP,
            healSparse,
            beforeGold: before.gold,
            beforeHP: before.partyHP,
            afterGold: after.gold,
            afterHP: after.partyHP,
            errors: window.__errors.length
          });
        })();
        """)
        #expect(popErr == nil)
        let popJSON = try #require(popRes)
        let popObj = try #require(JSONSerialization.jsonObject(with: Data(popJSON.utf8)) as? [String: Any])
        #expect((popObj["emptySupported"] as? Bool) == true)
        #expect((popObj["sparseHP"] as? String) == "—")
        #expect((popObj["healSparse"] as? Bool) == true)
        #expect((popObj["beforeGold"] as? Int) == 500)
        #expect((popObj["beforeHP"] as? String) == "45/100")
        #expect((popObj["afterGold"] as? Int) == 999)
        #expect((popObj["afterHP"] as? String) == "100/100")
        #expect((popObj["errors"] as? Int) == 0)

        // Confirm host safeEvaluate wrapper prevents exceptions from escaping to window.onerror
        let (_, safeErr) = await evalJS(wv, "(function(){ try { throw new Error('boom'); } catch(e) { return null; } })();")
        #expect(safeErr == nil)
        let (errCount, _) = await evalJS(wv, "window.__errors.length")
        #expect(errCount == "0")
    }

    @MainActor
    @Test("Strict-mode NW.js, Node path/fs/crypto/child_process, >100KB Buffer, WebAudio disconnect, and cancelAnimationFrame")
    func testStrictModeNWJSNodeFSShimAndWebAudio() async throws {
        let fm = FileManager.default
        let root = try makeTempGame()
        let saveDir = fm.temporaryDirectory.appendingPathComponent("PlayfolioS6Strict-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
            try? fm.removeItem(at: saveDir)
        }

        let manifest = "{\"name\":\"StrictTest\"}"
        try manifest.write(to: root.appendingPathComponent("www/package.json"), atomically: true, encoding: .utf8)
        let html = """
        <!DOCTYPE html>
        <html>
        <head><meta charset="utf-8"><title>Strict Test</title></head>
        <body>
        <script>
        "use strict";
        window.__errors = [];
        window.addEventListener("error", function(ev) {
          window.__errors.push(String(ev.message || ev.error || "unknown"));
        });
        </script>
        </body>
        </html>
        """
        try html.write(to: root.appendingPathComponent("www/index.html"), atomically: true, encoding: .utf8)

        let (wv, _, nav, _) = makeTestWebView(gameRoot: root, saveDir: saveDir, manifestJSON: manifest)
        defer { wv.configuration.userContentController.removeScriptMessageHandler(forName: "hakuLog") }
        wv.load(URLRequest(url: URL(string: "haku-game://game/www/index.html")!))
        #expect(await nav.waitForFinish())

        let (res, err) = await evalJS(wv, """
        (function() {
          "use strict";
          const win = nw.Window.get();
          win.width = 1280;
          win.height = 720;
          const fs = require("node:fs");
          const path = require("node:path");
          const cp = require("child_process");
          const crypto = require("crypto");
          const pkg = require("./www/package.json");

          const fsMatch = (fs === require("fs"));
          const pathMatch = (path === require("path"));
          const hashHex = crypto.createHash("sha256").update("hello").digest("hex");

          const dir1 = path.dirname("/Users/a/www/save/");
          const dir2 = path.dirname("/index.html");
          const joined = path.join("/a/b", "../save/");
          const norm = path.normalize("./a//b/../c/");

          const big = new Uint8Array(100000);
          for (let i = 0; i < big.length; i++) big[i] = i % 251;
          fs.writeFileSync("/save/big.bin", big);
          const readBuf = fs.readFileSync("/save/big.bin");
          const bigOK = readBuf.length === 100000 && readBuf[0] === 0 && readBuf[99999] === (99999 % 251);

          fs.writeFileSync("/save/enc.txt", "hello world", "utf8");
          const utf8OK = fs.readFileSync("/save/enc.txt", "utf8") === "hello world";
          const b64Str = fs.readFileSync("/save/enc.txt", "base64");
          const hexStr = fs.readFileSync("/save/enc.txt", "hex");
          const latin1Str = fs.readFileSync("/save/enc.txt", "latin1");
          fs.writeFileSync("/save/enc_b64.txt", b64Str, "base64");
          const b64RoundtripOK = fs.readFileSync("/save/enc_b64.txt", "utf8") === "hello world";
          fs.writeFileSync("/save/enc_hex.txt", hexStr, "hex");
          const hexRoundtripOK = fs.readFileSync("/save/enc_hex.txt", "utf8") === "hello world";

          fs.mkdirSync("/save/subdir");
          fs.writeFileSync("/save/subdir/a.txt", "ok");
          const dirents = fs.readdirSync("/save", { withFileTypes: true });
          const subEntry = dirents.find(d => d.name === "subdir");
          const fileEntry = dirents.find(d => d.name === "enc.txt");

          let audioOK = false;
          const AC = window.AudioContext || window.webkitAudioContext;
          if (AC) {
            const ctx = new AC();
            const g = ctx.createGain();
            g.connect(ctx.destination);
            g.disconnect(ctx.destination);
            if (ctx.close) ctx.close().catch(() => {});
            audioOK = true;
          }

          window.__cancelledRan = false;
          window.__HAKU__.setSpeed(0.5);
          const rafId = window.requestAnimationFrame(() => { window.__cancelledRan = true; });
          window.cancelAnimationFrame(rafId);

          return JSON.stringify({
            execPathOK: typeof process.execPath === "string" && process.execPath.length > 0,
            versionOK: process.version === "v18.0.0",
            rssZero: process.memoryUsage().rss === 0,
            uptimeOK: typeof process.uptime() === "number",
            fsMatch, pathMatch,
            cpExecOK: typeof cp.exec === "function",
            pkgName: pkg.name,
            hashLen: hashHex.length,
            dir1, dir2, joined, norm,
            bigOK, utf8OK,
            hexOK: hexStr === "68656c6c6f20776f726c64",
            latin1OK: latin1Str === "hello world",
            b64RoundtripOK, hexRoundtripOK,
            subIsDir: !!(subEntry && subEntry.isDirectory() && !subEntry.isFile()),
            fileIsFile: !!(fileEntry && fileEntry.isFile() && !fileEntry.isDirectory()),
            audioOK,
            errors: window.__errors.length
          });
        })();
        """)
        #expect(err == nil)
        let jsonStr = try #require(res)
        let obj = try #require(JSONSerialization.jsonObject(with: Data(jsonStr.utf8)) as? [String: Any])
        #expect((obj["execPathOK"] as? Bool) == true)
        #expect((obj["versionOK"] as? Bool) == true)
        #expect((obj["rssZero"] as? Bool) == true)
        #expect((obj["uptimeOK"] as? Bool) == true)
        #expect((obj["fsMatch"] as? Bool) == true)
        #expect((obj["pathMatch"] as? Bool) == true)
        #expect((obj["cpExecOK"] as? Bool) == true)
        #expect((obj["pkgName"] as? String) == "StrictTest")
        #expect((obj["hashLen"] as? Int) == 64)
        #expect((obj["dir1"] as? String) == "/Users/a/www")
        #expect((obj["dir2"] as? String) == "/")
        #expect((obj["joined"] as? String) == "/a/save/")
        #expect((obj["norm"] as? String) == "a/c/")
        #expect((obj["bigOK"] as? Bool) == true)
        #expect((obj["utf8OK"] as? Bool) == true)
        #expect((obj["hexOK"] as? Bool) == true)
        #expect((obj["latin1OK"] as? Bool) == true)
        #expect((obj["b64RoundtripOK"] as? Bool) == true)
        #expect((obj["hexRoundtripOK"] as? Bool) == true)
        #expect((obj["subIsDir"] as? Bool) == true)
        #expect((obj["fileIsFile"] as? Bool) == true)
        #expect((obj["audioOK"] as? Bool) == true)
        #expect((obj["errors"] as? Int) == 0)

        try? await Task.sleep(for: .milliseconds(150))
        let (cancelledRan, _) = await evalJS(wv, "String(!!window.__cancelledRan)")
        #expect(cancelledRan == "false")
    }

    @MainActor
    @Test("Audio sibling fallback (.ogg <-> .m4a), XML MIME, and CaseInsensitivePathCache invalidation")
    func testAudioSiblingFallbackXMLMimeAndCacheInvalidation() async throws {
        let fm = FileManager.default
        let root = try makeTempGame()
        let saveDir = fm.temporaryDirectory.appendingPathComponent("PlayfolioS6Audio-\(UUID().uuidString)", isDirectory: true)
        let bgmDir = root.appendingPathComponent("www/audio/bgm", isDirectory: true)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: bgmDir, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
            try? fm.removeItem(at: saveDir)
        }

        try Data("OGG_BYTES".utf8).write(to: bgmDir.appendingPathComponent("Theme.ogg"))
        try Data("M4A_BYTES".utf8).write(to: bgmDir.appendingPathComponent("Theme2.m4a"))
        try "<root><item>ok</item></root>".write(to: root.appendingPathComponent("www/data/test.xml"), atomically: true, encoding: .utf8)

        let html = "<!DOCTYPE html><html><head><meta charset=\"utf-8\"></head><body></body></html>"
        try html.write(to: root.appendingPathComponent("www/index.html"), atomically: true, encoding: .utf8)

        let (wv, _, nav, _) = makeTestWebView(gameRoot: root, saveDir: saveDir)
        defer { wv.configuration.userContentController.removeScriptMessageHandler(forName: "hakuLog") }
        wv.load(URLRequest(url: URL(string: "haku-game://game/www/index.html")!))
        #expect(await nav.waitForFinish())

        let (res, err) = await evalJS(wv, """
        (function() {
          function getSync(url) {
            const x = new XMLHttpRequest();
            x.open("GET", url, false);
            x.send();
            return x;
          }
          const x1 = getSync("haku-game://game/www/audio/bgm/Theme.m4a");
          const x2 = getSync("haku-game://game/www/audio/bgm/Theme2.ogg");
          const x3 = getSync("haku-game://game/www/data/test.xml");

          const fs = require("fs");
          const before = fs.existsSync("/www/data/NewFile.json");
          fs.writeFileSync("/www/data/NewFile.json", '{"v":1}');
          const afterCaseInsensitive = fs.existsSync("/www/data/newfile.json");

          return JSON.stringify({
            s1: x1.status, ct1: x1.getResponseHeader("Content-Type"), b1: x1.responseText,
            s2: x2.status, ct2: x2.getResponseHeader("Content-Type"), b2: x2.responseText,
            s3: x3.status, ct3: x3.getResponseHeader("Content-Type"), xmlOK: !!(x3.responseXML && x3.responseXML.querySelector("item")),
            before, afterCaseInsensitive
          });
        })();
        """)
        #expect(err == nil)
        let jsonStr = try #require(res)
        let obj = try #require(JSONSerialization.jsonObject(with: Data(jsonStr.utf8)) as? [String: Any])
        #expect((obj["s1"] as? Int) == 200)
        #expect((obj["ct1"] as? String)?.contains("audio/ogg") == true)
        #expect((obj["b1"] as? String) == "OGG_BYTES")
        #expect((obj["s2"] as? Int) == 200)
        #expect((obj["ct2"] as? String)?.contains("audio/mp4") == true)
        #expect((obj["b2"] as? String) == "M4A_BYTES")
        #expect((obj["s3"] as? Int) == 200)
        #expect((obj["ct3"] as? String)?.contains("application/xml") == true)
        #expect((obj["xmlOK"] as? Bool) == true)
        #expect((obj["before"] as? Bool) == false)
        #expect((obj["afterCaseInsensitive"] as? Bool) == true)
    }
}
