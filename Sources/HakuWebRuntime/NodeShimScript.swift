import Foundation

public enum NodeShimScript {
    public static func buildDocumentStartScript(
        initialTranslationEnabled: Bool,
        initialSpeed: Double = 1.0,
        initialVolume: Double = 1.0,
        initialMuted: Bool = false,
        initialUpscaleFilter: String = "off"
    ) -> String {
        let escapedInit = initialTranslationEnabled ? "true" : "false"
        let clampedSpeed = min(5.0, max(0.5, initialSpeed))
        let clampedVol = min(1.0, max(0.0, initialVolume))
        let escapedMuted = initialMuted ? "true" : "false"
        let escapedFilter = initialUpscaleFilter.replacingOccurrences(of: "\"", with: "")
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

          // Fractional Speed Controller (0.5x - 5.0x safe cap) + rolling 1s FPS telemetry
          let speedMult = \(clampedSpeed);
          let rafAccum = 0;
          let lastStepTs = -1;
          let stepsForTs = 1;
          let suppressNestedRAF = false;
          let fpsWindowStart = performance.now();
          let fpsFrameCount = 0;
          const recordFrameTelemetry = () => {
            fpsFrameCount += 1;
            const now = performance.now();
            const elapsed = now - fpsWindowStart;
            if (elapsed >= 1000) {
              const measured = (fpsFrameCount * 1000) / elapsed;
              fpsFrameCount = 0;
              fpsWindowStart = now;
              try {
                window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hakuTelemetry && window.webkit.messageHandlers.hakuTelemetry.postMessage({ fps: measured });
              } catch (_) {}
            }
          };
          const origRAF = window.requestAnimationFrame.bind(window);

          window.requestAnimationFrame = function(cb) {
            if (suppressNestedRAF) return 0;
            return origRAF(function hakuTick(ts) {
              recordFrameTelemetry();
              if (speedMult === 1.0) {
                cb(ts);
                return;
              }
              if (speedMult < 1.0) {
                if (ts !== lastStepTs) {
                  lastStepTs = ts;
                  rafAccum += speedMult;
                }
                if (rafAccum < 1.0) {
                  origRAF(hakuTick);
                  return;
                }
                if (rafAccum >= 1.0) rafAccum -= 1.0;
                cb(ts * speedMult);
                return;
              }

              // Fast-forward (> 1.0x up to 5.0x)
              if (ts !== lastStepTs) {
                lastStepTs = ts;
                rafAccum += speedMult;
                stepsForTs = Math.max(1, Math.min(5, Math.floor(rafAccum)));
                rafAccum = Math.max(0, rafAccum - stepsForTs);
              }
              cb(ts * speedMult);
              if (stepsForTs > 1) {
                suppressNestedRAF = true;
                try {
                  for (let i = 1; i < stepsForTs; i++) {
                    cb((ts + i * 3) * speedMult);
                  }
                } finally {
                  suppressNestedRAF = false;
                }
              }
            });
          };

          // Audio Volume & Mute Controller (Web Audio API + HTMLAudio/Video + RPG Maker WebAudio)
          let hakuVolume = \(clampedVol);
          let hakuMuted = \(escapedMuted);
          const trackedContexts = [];

          const applyAudioState = () => {
            const gainVal = hakuMuted ? 0 : hakuVolume;
            for (const ctx of trackedContexts) {
              try {
                if (ctx.__hakuMasterGain) {
                  ctx.__hakuMasterGain.gain.value = gainVal;
                }
              } catch (_) {}
            }
            try {
              document.querySelectorAll("audio, video").forEach((el) => {
                el.muted = hakuMuted;
                el.volume = hakuVolume;
              });
            } catch (_) {}
            try {
              if (typeof WebAudio !== "undefined" && typeof WebAudio._masterVolume !== "undefined") {
                WebAudio._masterVolume = gainVal;
              }
            } catch (_) {}
          };

          const wrapAudioContext = (OrigCtx) => {
            if (!OrigCtx || OrigCtx.__hakuWrapped) return OrigCtx;
            const Wrapped = function(...args) {
              const ctx = new OrigCtx(...args);
              try {
                const gain = ctx.createGain();
                gain.gain.value = hakuMuted ? 0 : hakuVolume;
                gain.connect(ctx.destination);
                ctx.__hakuMasterGain = gain;
                trackedContexts.push(ctx);
              } catch (_) {}
              return ctx;
            };
            Wrapped.prototype = OrigCtx.prototype;
            Wrapped.__hakuWrapped = true;
            return Wrapped;
          };

          if (typeof window.AudioContext === "function") {
            window.AudioContext = wrapAudioContext(window.AudioContext);
          }
          if (typeof window.webkitAudioContext === "function") {
            window.webkitAudioContext = wrapAudioContext(window.webkitAudioContext);
          }
          if (typeof AudioNode !== "undefined" && AudioNode.prototype && !AudioNode.prototype.__hakuConnectWrapped) {
            const origConnect = AudioNode.prototype.connect;
            AudioNode.prototype.connect = function(dest, ...rest) {
              if (dest && dest.context && dest === dest.context.destination &&
                  this !== dest.context.__hakuMasterGain && dest.context.__hakuMasterGain) {
                return origConnect.call(this, dest.context.__hakuMasterGain, ...rest);
              }
              return origConnect.call(this, dest, ...rest);
            };
            AudioNode.prototype.__hakuConnectWrapped = true;
          }
          if (typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype && !HTMLMediaElement.prototype.__hakuPlayWrapped) {
            const origPlay = HTMLMediaElement.prototype.play;
            HTMLMediaElement.prototype.play = function(...args) {
              try {
                this.muted = hakuMuted;
                this.volume = hakuVolume;
              } catch (_) {}
              return origPlay.apply(this, args);
            };
            HTMLMediaElement.prototype.__hakuPlayWrapped = true;
          }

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

          // Display Upscale Filter (Anime/Text CAS Sharpening & Pixel Nearest-Neighbor)
          let upscaleMode = "\(escapedFilter)";
          const ensureSVGFilters = () => {
            if (!document.body || document.getElementById("__haku_svg_filters__")) return;
            const ns = "http://www.w3.org/2000/svg";
            const svg = document.createElementNS(ns, "svg");
            svg.setAttribute("id", "__haku_svg_filters__");
            svg.setAttribute("width", "0");
            svg.setAttribute("height", "0");
            svg.style.position = "absolute";
            svg.style.pointerEvents = "none";
            svg.innerHTML = '<defs><filter id="haku-cas-filter"><feConvolveMatrix order="3" kernelMatrix="0 -0.45 0 -0.45 2.8 -0.45 0 -0.45 0" preserveAlpha="true"/></filter></defs>';
            document.body.appendChild(svg);
          };

          const applyUpscaleFilter = (mode) => {
            upscaleMode = mode || "off";
            ensureSVGFilters();
            const root = document.body || document.documentElement;
            const targets = document.querySelectorAll("canvas, img");
            if (upscaleMode === "crisp" || upscaleMode === "animeCAS") {
              if (root) {
                root.style.filter = "url(#haku-cas-filter) contrast(1.04)";
              }
              targets.forEach((el) => { el.style.imageRendering = "auto"; });
            } else if (upscaleMode === "pixel" || upscaleMode === "pixelNearest") {
              if (root) {
                root.style.filter = "";
              }
              targets.forEach((el) => { el.style.imageRendering = "pixelated"; });
            } else {
              if (root) {
                root.style.filter = "";
              }
              targets.forEach((el) => { el.style.imageRendering = ""; });
            }
          };

          document.addEventListener("DOMContentLoaded", () => {
            installRPGMakerHooks();
            applyAudioState();
            applyUpscaleFilter(upscaleMode);
            if (document.body && typeof MutationObserver !== "undefined" && !window.__HAKU_UPSCALE_OBS__) {
              window.__HAKU_UPSCALE_OBS__ = new MutationObserver(() => {
                if (upscaleMode && upscaleMode !== "off") {
                  applyUpscaleFilter(upscaleMode);
                }
              });
              window.__HAKU_UPSCALE_OBS__.observe(document.body, { childList: true, subtree: true });
            }
            setTimeout(() => {
              installRPGMakerHooks();
              applyAudioState();
              applyUpscaleFilter(upscaleMode);
            }, 600);
          });

          window.__HAKU__ = {
            setUpscaleFilter: (mode) => {
              applyUpscaleFilter(mode);
            },
            setSpeed: (m) => {
              speedMult = Math.max(0.5, Math.min(5.0, Number(m) || 1.0));
              rafAccum = 0;
              window.dispatchEvent(new CustomEvent("haku-speed-changed", { detail: { speed: speedMult } }));
            },
            setAudio: (volume, muted) => {
              hakuVolume = Math.max(0.0, Math.min(1.0, Number(volume ?? hakuVolume)));
              hakuMuted = !!muted;
              applyAudioState();
              window.dispatchEvent(new CustomEvent("haku-audio-changed", { detail: { volume: hakuVolume, muted: hakuMuted } }));
            },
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
              const hasPlayer = typeof $gamePlayer !== "undefined";
              const vid = Number(varId) || 1;
              const sid = Number(switchId) || 1;
              let hpSummary = "—";
              if (hasParty && typeof $gameParty.members === "function") {
                const members = $gameParty.members() || [];
                if (members.length > 0) {
                  const first = members[0];
                  const hp = first.hp !== undefined ? first.hp : (first._hp ?? 0);
                  const mhp = first.mhp !== undefined ? first.mhp : (first._mhp ?? 100);
                  hpSummary = `${hp}/${mhp}`;
                }
              }
              return {
                supported: hasParty || hasVars || hasSwitches || hasPlayer,
                gold: hasParty ? ($gameParty.gold ? $gameParty.gold() : ($gameParty._gold ?? 0)) : 0,
                varId: vid,
                varValue: hasVars && $gameVariables.value ? $gameVariables.value(vid) : 0,
                switchId: sid,
                switchValue: hasSwitches && $gameSwitches.value ? !!$gameSwitches.value(sid) : false,
                noClip: hasPlayer ? !!$gamePlayer._through : false,
                partyHP: hpSummary
              };
            },
            setGold: (amount) => {
              if (typeof $gameParty !== "undefined") {
                $gameParty._gold = Math.max(0, Number(amount) || 0);
                window.dispatchEvent(new CustomEvent("haku-trainer-updated"));
                return true;
              }
              return false;
            },
            setVariable: (id, value) => {
              if (typeof $gameVariables !== "undefined" && $gameVariables.setValue) {
                $gameVariables.setValue(Number(id), Number(value));
                window.dispatchEvent(new CustomEvent("haku-trainer-updated"));
                return true;
              }
              return false;
            },
            setSwitch: (id, value) => {
              if (typeof $gameSwitches !== "undefined" && $gameSwitches.setValue) {
                $gameSwitches.setValue(Number(id), !!value);
                window.dispatchEvent(new CustomEvent("haku-trainer-updated"));
                return true;
              }
              return false;
            },
            healParty: () => {
              if (typeof $gameParty !== "undefined" && typeof $gameParty.members === "function") {
                ($gameParty.members() || []).forEach((actor) => {
                  if (typeof actor.recoverAll === "function") {
                    actor.recoverAll();
                  } else {
                    if (actor.mhp !== undefined) actor._hp = actor.mhp;
                    if (actor.mmp !== undefined) actor._mp = actor.mmp;
                  }
                });
                window.dispatchEvent(new CustomEvent("haku-trainer-updated"));
                return true;
              }
              return false;
            },
            setNoClip: (enabled) => {
              if (typeof $gamePlayer !== "undefined") {
                $gamePlayer._through = !!enabled;
                window.dispatchEvent(new CustomEvent("haku-trainer-updated"));
                return true;
              }
              return false;
            }
          };
        })();
        """
    }
}
