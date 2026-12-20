import Foundation

/// Builds a self-contained RPG Maker MV-compatible interactive demo game so users can immediately
/// test WKWebView runtime, synchronous Node `fs` saving, speed multiplier, trainer controls, MTool hooks, and Local OCR.
public struct DemoGameBuilder: Sendable {
    public static let currentDemoVersion = 3
    public static let versionMarkerFile = ".haku_demo_version"

    public init() {}

    @discardableResult
    public func upgradeDemoGameIfNeeded(at rootURL: URL) -> Bool {
        let systemJSON = rootURL.appendingPathComponent("www/data/System.json")
        let system = try? String(contentsOf: systemJSON, encoding: .utf8)
        let isDemoDir = rootURL.lastPathComponent == "HakuPlay-Demo-RPG"
            || system?.contains("HakuPlay Demo") == true || system?.contains("Playfolio Demo") == true
        guard isDemoDir else { return false }

        let markerURL = rootURL.appendingPathComponent(Self.versionMarkerFile)
        if let raw = try? String(contentsOf: markerURL, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
           let ver = Int(raw), ver >= Self.currentDemoVersion {
            return false
        }

        return (try? createDemoGame(at: rootURL)) != nil
    }

    public func createDemoGame(at rootURL: URL) throws -> URL {
        let fm = FileManager.default
        let wwwURL = rootURL.appendingPathComponent("www", isDirectory: true)
        let jsURL = wwwURL.appendingPathComponent("js", isDirectory: true)
        let dataURL = wwwURL.appendingPathComponent("data", isDirectory: true)

        try fm.createDirectory(at: jsURL, withIntermediateDirectories: true)
        try fm.createDirectory(at: dataURL, withIntermediateDirectories: true)

        let packageJSON = """
        {
          "name": "Playfolio Sample RPG",
          "main": "www/index.html",
          "window": { "title": "Playfolio Sample RPG" }
        }
        """
        try packageJSON.write(to: rootURL.appendingPathComponent("package.json"), atomically: true, encoding: .utf8)

        let systemJSON = """
        {
          "gameTitle": "星屑の冒険者 (Playfolio Demo)"
        }
        """
        try systemJSON.write(to: dataURL.appendingPathComponent("System.json"), atomically: true, encoding: .utf8)

        // Minimal marker file so EngineFingerprinter classifies as RPG Maker MV
        let rpgCoreJS = """
        // Playfolio MV Demo Core Stub
        window.$gameParty = {
            _gold: 500,
            _actors: [{
                name: "Hero",
                _hp: 45,
                mhp: 100,
                _mp: 12,
                mmp: 50,
                get hp() { return this._hp; },
                get mp() { return this._mp; },
                recoverAll: function() { this._hp = this.mhp; this._mp = this.mmp; }
            }],
            gold: function() { return this._gold; },
            gainGold: function(n) { this._gold = Math.max(0, this._gold + n); },
            members: function() { return this._actors; }
        };
        window.$gamePlayer = { _through: false };
        window.$gameVariables = {
            _data: { 1: 1, 2: 100 },
            value: function(id) { return this._data[id] || 0; },
            setValue: function(id, v) { this._data[id] = v; }
        };
        window.$gameSwitches = {
            _data: { 1: true },
            value: function(id) { return !!this._data[id]; },
            setValue: function(id, v) { this._data[id] = !!v; }
        };
        window.Game_Message = function() {};
        window.Game_Message.prototype.add = function(text) {
            return text;
        };
        """
        try rpgCoreJS.write(to: jsURL.appendingPathComponent("rpg_core.js"), atomically: true, encoding: .utf8)

        let mtoolJSON = """
        {
          "ようこそ、冒険者さん！ここはプレイフォリオのテスト村です。": "欢迎，冒险者！这里是 Playfolio 的测试村庄。",
          "上の「MTool」スイッチをオンにすると、MTool辞書でリアルタイム翻訳されます！": "打开上方的「MTool」开关，即可通过 MTool 词典实时翻译！",
          "「Local OCR」を使えば、どんなゲーム画面でも文字認識して翻訳できます。": "使用「Local OCR」功能，任何游戏画面都可以直接识别文字并翻译。",
          "セーブ完了！macOS のサンドボックス外でも安全に保存されました。": "存档完成！已安全保存至隔离的存档目录。"
        }
        """
        try mtoolJSON.write(to: rootURL.appendingPathComponent("ManualTransFile.json"), atomically: true, encoding: .utf8)

        let indexHTML = """
        <!DOCTYPE html>
        <html lang="ja">
        <head>
          <meta charset="utf-8" />
          <title>星屑の冒険者 (Playfolio Demo)</title>
          <style>
            * { box-sizing: border-box; user-select: none; }
            body {
              margin: 0; height: 100vh; overflow: hidden;
              background: radial-gradient(circle at top, #1f2947 0%, #0d111a 75%);
              color: #eef2ff; font-family: -apple-system, "Hiragino Sans", sans-serif;
              display: flex; flex-direction: column; justify-content: space-between; padding: 24px;
            }
            .hud {
              display: flex; justify-content: space-between; align-items: center;
              background: rgba(255,255,255,0.06); border: 1px solid rgba(255,255,255,0.12);
              border-radius: 12px; padding: 12px 18px; backdrop-filter: blur(12px);
            }
            .stage {
              flex: 1; display: flex; align-items: center; justify-content: center; flex-direction: column; gap: 14px;
            }
            canvas {
              border-radius: 14px; border: 1px solid rgba(255,255,255,0.15);
              background: rgba(10,14,24,0.8); box-shadow: 0 18px 40px rgba(0,0,0,0.45);
            }
            .dialog {
              background: rgba(12, 16, 28, 0.92); border: 1.5px solid rgba(139, 168, 255, 0.45);
              border-radius: 14px; padding: 18px 22px; min-height: 112px;
              display: flex; flex-direction: column; justify-content: space-between; gap: 12px;
            }
            .line { font-size: 18px; line-height: 1.5; }
            .controls { display: flex; gap: 10px; flex-wrap: wrap; }
            button {
              background: #4f6ef7; color: white; border: none; border-radius: 8px;
              padding: 8px 14px; font-size: 13px; font-weight: 600; cursor: pointer;
            }
            button.secondary { background: rgba(255,255,255,0.12); }
            button:hover { filter: brightness(1.12); }
          </style>
        </head>
        <body>
          <div class="hud">
            <div><strong>星屑の冒険者</strong> · Playfolio Demo</div>
            <div id="stats">Gold: 500 G · Var[1]: 1 · Frame: 0</div>
          </div>

          <div class="stage">
            <canvas id="scene" width="640" height="220"></canvas>
          </div>

          <div class="dialog">
            <div id="dialogue" class="line"></div>
            <div class="controls">
              <button onclick="nextLine()">Next Dialogue (Space)</button>
              <button class="secondary" onclick="earnGold()">+100 Gold</button>
              <button class="secondary" onclick="playTestChime()">Test Audio Chime</button>
              <button class="secondary" onclick="saveProgress()">Test Sync fs.writeFileSync Save</button>
              <button class="secondary" onclick="loadProgress()">Test Sync fs.readFileSync Load</button>
            </div>
          </div>

          <script src="js/rpg_core.js"></script>
          <script>
            const lines = [
              "ようこそ、冒険者さん！ここはプレイフォリオのテスト村です。",
              "上の「MTool」スイッチをオンにすると、MTool辞書でリアルタイム翻訳されます！",
              "「Local OCR」を使えば、どんなゲーム画面でも文字認識して翻訳できます。"
            ];
            let idx = 0;
            let frame = 0;

            function renderDialogue(raw) {
              const el = document.getElementById("dialogue");
              el.setAttribute("data-haku-orig", raw);
              const translated = window.Game_Message.prototype.add(raw);
              el.textContent = translated;
            }

            window.addEventListener("haku-translation-toggled", () => {
              const el = document.getElementById("dialogue");
              const raw = el.getAttribute("data-haku-orig");
              if (raw) {
                el.textContent = window.Game_Message.prototype.add(raw);
              }
            });

            function nextLine() {
              idx = (idx + 1) % lines.length;
              renderDialogue(lines[idx]);
            }

            function earnGold() {
              $gameParty.gainGold(100);
              updateStats();
            }

            function saveProgress() {
              try {
                const fs = require("fs");
                if (!fs.existsSync("save")) fs.mkdirSync("save");
                fs.writeFileSync("save/demo_save.json", JSON.stringify({
                  gold: $gameParty.gold(),
                  var1: $gameVariables.value(1),
                  idx: idx
                }));
                renderDialogue("セーブ完了！macOS のサンドボックス外でも安全に保存されました。");
              } catch (e) {
                document.getElementById("dialogue").textContent = "Save Error: " + e;
              }
            }

            function loadProgress() {
              try {
                const fs = require("fs");
                if (!fs.existsSync("save/demo_save.json")) {
                  document.getElementById("dialogue").textContent = "No save file yet. Click Save first!";
                  return;
                }
                const data = JSON.parse(fs.readFileSync("save/demo_save.json", "utf8"));
                $gameParty._gold = data.gold;
                $gameVariables.setValue(1, data.var1);
                idx = data.idx || 0;
                updateStats();
                renderDialogue(lines[idx]);
              } catch (e) {
                document.getElementById("dialogue").textContent = "Load Error: " + e;
              }
            }

            function updateStats() {
              const hero = $gameParty.members()[0];
              const clip = $gamePlayer._through ? " · NoClip" : "";
              document.getElementById("stats").textContent =
                `Gold: ${$gameParty.gold()} G · HP: ${hero.hp}/${hero.mhp}${clip} · Var[1]: ${$gameVariables.value(1)} · Frame: ${frame}`;
            }

            let sharedAudioCtx = null;
            function playTestChime() {
              try {
                const Ctx = window.AudioContext || window.webkitAudioContext;
                if (!sharedAudioCtx) sharedAudioCtx = new Ctx();
                const now = sharedAudioCtx.currentTime;
                const osc = sharedAudioCtx.createOscillator();
                const gain = sharedAudioCtx.createGain();
                osc.type = "sine";
                osc.frequency.setValueAtTime(523.25, now);
                osc.frequency.exponentialRampToValueAtTime(783.99, now + 0.16);
                gain.gain.setValueAtTime(0.18, now);
                gain.gain.exponentialRampToValueAtTime(0.001, now + 0.28);
                osc.connect(gain);
                gain.connect(sharedAudioCtx.destination);
                osc.start(now);
                osc.stop(now + 0.30);
              } catch (e) {}
            }

            window.addEventListener("haku-trainer-updated", updateStats);

            const canvas = document.getElementById("scene");
            const ctx = canvas.getContext("2d");
            function tick() {
              frame++;
              ctx.clearRect(0, 0, canvas.width, canvas.height);
              const t = frame * 0.03;
              for (let i = 0; i < 18; i++) {
                const x = ((i * 73 + frame * 1.4) % (canvas.width + 20)) - 10;
                const y = 30 + ((i * 47) % 160);
                ctx.fillStyle = `rgba(147, 197, 253, ${0.25 + 0.5 * Math.abs(Math.sin(t + i))})`;
                ctx.beginPath();
                ctx.arc(x, y, 2.5, 0, Math.PI * 2);
                ctx.fill();
              }
              const cx = 320 + Math.sin(t) * 140;
              const cy = 110 + Math.cos(t * 1.5) * 32;
              ctx.fillStyle = "#4f8df7";
              ctx.beginPath();
              ctx.arc(cx, cy, 36, 0, Math.PI * 2);
              ctx.fill();
              ctx.fillStyle = "#ffffff";
              ctx.font = "600 12px -apple-system";
              ctx.textAlign = "center";
              ctx.textBaseline = "middle";
              ctx.fillText("Playfolio", cx, cy);
              if (frame % 10 === 0) updateStats();
              requestAnimationFrame(tick);
            }

            window.addEventListener("keydown", (e) => {
              if (e.code === "Space" || e.code === "Enter") nextLine();
            });

            renderDialogue(lines[0]);
            requestAnimationFrame(tick);
          </script>
        </body>
        </html>
        """
        try indexHTML.write(to: wwwURL.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "\(Self.currentDemoVersion)".write(
            to: rootURL.appendingPathComponent(Self.versionMarkerFile),
            atomically: true,
            encoding: .utf8
        )

        return rootURL
    }
}
