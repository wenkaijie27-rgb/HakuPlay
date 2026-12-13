import Foundation

public enum NodeShimScript {
    public static func buildDocumentStartScript(initialTranslationEnabled: Bool) -> String {
        let escapedInit = initialTranslationEnabled ? "true" : "false"
        return """
        (function() {
          if (window.__HAKU_INITIALIZED__) return;
          window.__HAKU_INITIALIZED__ = true;

          const callSyncFS = (op, payload) => {
            const xhr = new XMLHttpRequest();
            xhr.open("POST", "haku-game://__haku_fs__/" + op, false);
            xhr.setRequestHeader("Content-Type", "application/json");
            xhr.send(JSON.stringify(payload || {}));
            if (xhr.status >= 200 && xhr.status < 300) {
              return JSON.parse(xhr.responseText || "{}");
            }
            throw new Error("HakuFS RPC HTTP " + xhr.status);
          };

          const base64ToUint8 = (b64) => {
            const bin = atob(b64);
            const arr = new Uint8Array(bin.length);
            for (let i = 0; i < bin.length; i++) arr[i] = bin.charCodeAt(i);
            return arr;
          };

          const uint8ToBase64 = (bytes) => {
            let bin = "";
            for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
            return btoa(bin);
          };

          const pathShim = {
            sep: "/",
            delimiter: ":",
            dirname: (p) => {
              const s = String(p || "").replace(/\\\\/g, "/");
              const idx = s.lastIndexOf("/");
              return idx <= 0 ? "." : s.slice(0, idx);
            },
            basename: (p, ext) => {
              const s = String(p || "").replace(/\\\\/g, "/");
              const base = s.slice(s.lastIndexOf("/") + 1);
              if (ext && base.endsWith(ext)) return base.slice(0, -ext.length);
              return base;
            },
            extname: (p) => {
              const base = pathShim.basename(p);
              const idx = base.lastIndexOf(".");
              return idx > 0 ? base.slice(idx) : "";
            },
            join: (...parts) => parts.filter(Boolean).join("/").replace(/\\/+/g, "/"),
            resolve: (...parts) => pathShim.join(...parts),
            normalize: (p) => String(p || "").replace(/\\\\/g, "/").replace(/\\/+/g, "/")
          };

          const fsShim = {
            existsSync: (p) => !!callSyncFS("existsSync", { path: String(p) }).exists,
            mkdirSync: (p) => {
              const res = callSyncFS("mkdirSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "mkdirSync failed");
            },
            readdirSync: (p) => {
              const res = callSyncFS("readdirSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "readdirSync failed");
              return res.entries || [];
            },
            statSync: (p) => {
              const res = callSyncFS("statSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "statSync failed");
              return {
                size: res.size || 0,
                isDirectory: () => !!res.isDirectory,
                isFile: () => !res.isDirectory
              };
            },
            readFileSync: (p, opts) => {
              const enc = typeof opts === "string" ? opts : (opts && opts.encoding) || null;
              const res = callSyncFS("readFileSync", { path: String(p), encoding: enc });
              if (!res.ok) throw new Error(res.error || "readFileSync failed");
              if (enc) return res.text || "";
              return base64ToUint8(res.base64 || "");
            },
            writeFileSync: (p, data) => {
              const payload = { path: String(p) };
              if (typeof data === "string") {
                payload.text = data;
              } else if (data instanceof Uint8Array || ArrayBuffer.isView(data)) {
                payload.base64 = uint8ToBase64(new Uint8Array(data.buffer, data.byteOffset, data.byteLength));
              } else {
                payload.text = String(data ?? "");
              }
              const res = callSyncFS("writeFileSync", payload);
              if (!res.ok) throw new Error(res.error || "writeFileSync failed");
            },
            unlinkSync: (p) => {
              const res = callSyncFS("unlinkSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "unlinkSync failed");
            }
          };

          const processShim = {
            platform: "darwin",
            arch: "arm64",
            cwd: () => ".",
            mainModule: { filename: "./index.html" },
            versions: { node: "18.0.0", nw: "0.70.0" },
            env: {}
          };

          const nwWin = {
            showDevTools: () => {},
            enterFullscreen: () => document.documentElement.requestFullscreen?.(),
            leaveFullscreen: () => document.exitFullscreen?.(),
            close: () => window.close(),
            on: () => {},
            setMinimumSize: () => {},
            resizeTo: () => {},
            moveTo: () => {}
          };

          window.process = window.process || processShim;
          window.nw = window.nw || {
            App: { dataPath: "save", argv: [], fullArgv: [], manifest: {} },
            Window: { get: () => nwWin },
            Shell: { openExternal: () => {} }
          };

          const moduleMap = {
            fs: fsShim,
            path: pathShim,
            os: { platform: () => "darwin", homedir: () => ".", tmpdir: () => "/tmp" },
            process: processShim,
            "nw.gui": window.nw
          };

          if (typeof window.require !== "function") {
            window.require = function(name) {
              if (moduleMap[name]) return moduleMap[name];
              console.warn("[HakuWebRuntime] Stubbed unsupported require:", name);
              return {};
            };
          }

          // Speed multiplier via requestAnimationFrame acceleration
          let speedMult = 1;
          const origRAF = window.requestAnimationFrame.bind(window);
          window.requestAnimationFrame = function(cb) {
            return origRAF((ts) => {
              if (speedMult <= 1) {
                cb(ts);
                return;
              }
              for (let i = 0; i < speedMult - 1; i++) {
                try {
                  if (typeof SceneManager !== "undefined" && typeof SceneManager.updateMain === "function") {
                    SceneManager.updateMain();
                  }
                } catch (_) {}
              }
              cb(ts * speedMult);
            });
          };

          // MTool live dictionary translation hook
          let translateEnabled = \(escapedInit);
          const translateString = (raw) => {
            if (!translateEnabled || typeof raw !== "string" || !raw.trim()) return raw;
            try {
              const xhr = new XMLHttpRequest();
              xhr.open("POST", "haku-game://__haku_translate__/lookup", false);
              xhr.setRequestHeader("Content-Type", "application/json");
              xhr.send(JSON.stringify({ text: raw }));
              if (xhr.status >= 200 && xhr.status < 300) {
                const res = JSON.parse(xhr.responseText || "{}");
                if (res.hit && res.translated) return res.translated;
              }
            } catch (_) {}
            return raw;
          };

          const installRPGMakerHooks = () => {
            if (typeof Game_Message !== "undefined" && Game_Message.prototype && !Game_Message.prototype.__hakuHooked) {
              const origAdd = Game_Message.prototype.add;
              Game_Message.prototype.add = function(text) {
                return origAdd.call(this, translateString(text));
              };
              Game_Message.prototype.__hakuHooked = true;
            }
            if (typeof Window_Base !== "undefined" && Window_Base.prototype && !Window_Base.prototype.__hakuHooked) {
              const origDraw = Window_Base.prototype.drawText;
              if (origDraw) {
                Window_Base.prototype.drawText = function(text, x, y, maxWidth, align) {
                  return origDraw.call(this, translateString(text), x, y, maxWidth, align);
                };
              }
              Window_Base.prototype.__hakuHooked = true;
            }
          };

          document.addEventListener("DOMContentLoaded", () => {
            installRPGMakerHooks();
            setTimeout(installRPGMakerHooks, 600);
          });

          window.__HAKU__ = {
            setSpeed: (m) => { speedMult = Math.max(1, Math.min(8, Number(m) || 1)); },
            setTranslationEnabled: (b) => {
              translateEnabled = !!b;
              document.querySelectorAll("[data-haku-orig]").forEach((el) => {
                const orig = el.getAttribute("data-haku-orig");
                if (orig != null) {
                  el.textContent = translateEnabled ? translateString(orig) : orig;
                }
              });
              window.dispatchEvent(new CustomEvent("haku-translation-toggled", { detail: { enabled: translateEnabled } }));
            },
            translateText: translateString,
            getTrainerState: (varId, switchId) => {
              const hasParty = typeof $gameParty !== "undefined";
              const hasVars = typeof $gameVariables !== "undefined";
              const hasSwitches = typeof $gameSwitches !== "undefined";
              const vid = Number(varId) || 1;
              const sid = Number(switchId) || 1;
              return {
                supported: hasParty || hasVars || hasSwitches,
                gold: hasParty ? ($gameParty.gold ? $gameParty.gold() : ($gameParty._gold ?? 0)) : 0,
                varId: vid,
                varValue: hasVars && $gameVariables.value ? $gameVariables.value(vid) : 0,
                switchId: sid,
                switchValue: hasSwitches && $gameSwitches.value ? !!$gameSwitches.value(sid) : false
              };
            },
            setGold: (amount) => {
              if (typeof $gameParty !== "undefined") {
                $gameParty._gold = Math.max(0, Number(amount) || 0);
                return true;
              }
              return false;
            },
            setVariable: (id, value) => {
              if (typeof $gameVariables !== "undefined" && $gameVariables.setValue) {
                $gameVariables.setValue(Number(id), Number(value));
                return true;
              }
              return false;
            },
            setSwitch: (id, value) => {
              if (typeof $gameSwitches !== "undefined" && $gameSwitches.setValue) {
                $gameSwitches.setValue(Number(id), !!value);
                return true;
              }
              return false;
            }
          };
        })();
        """
    }
}
