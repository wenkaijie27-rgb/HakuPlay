import Foundation

public enum NodeShimScript {
    public static func buildDocumentStartScript(
        initialTranslationEnabled: Bool,
        initialSpeed: Double = 1.0,
        initialVolume: Double = 1.0,
        initialMuted: Bool = false,
        initialUpscaleFactor: Int = 1,
        initialUpscaleFilter: String = "off"
    ) -> String {
        let escapedInit = initialTranslationEnabled ? "true" : "false"
        let clampedSpeed = min(5.0, max(0.5, initialSpeed))
        let clampedVol = min(1.0, max(0.0, initialVolume))
        let escapedMuted = initialMuted ? "true" : "false"
        let clampedFactor = max(0, min(6, initialUpscaleFactor))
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
          // Covers rAF, performance.now(), Date.now(), setTimeout(), and setInterval() monotonically.
          let speedMult = \(clampedSpeed);
          const origPerfNow = (typeof performance !== "undefined" && performance.now)
            ? performance.now.bind(performance)
            : () => 0;
          const origDateNow = Date.now.bind(Date);
          const origSetTimeout = window.setTimeout.bind(window);
          const origSetInterval = window.setInterval.bind(window);
          const origRAF = window.requestAnimationFrame.bind(window);
          const origCAF = (typeof window.cancelAnimationFrame === "function")
            ? window.cancelAnimationFrame.bind(window)
            : () => {};

          let perfRealBase = origPerfNow();
          let perfVirtBase = perfRealBase;
          let dateRealBase = origDateNow();
          let dateVirtBase = dateRealBase;

          const getVirtualPerfNow = () => {
            const nowR = origPerfNow();
            return perfVirtBase + Math.max(0, nowR - perfRealBase) * speedMult;
          };
          const getVirtualDateNow = () => {
            const nowR = origDateNow();
            return Math.floor(dateVirtBase + Math.max(0, nowR - dateRealBase) * speedMult);
          };
          const rebaseVirtualClocks = (nextSpeed) => {
            const nowPR = origPerfNow();
            const nowDR = origDateNow();
            perfVirtBase = perfVirtBase + Math.max(0, nowPR - perfRealBase) * speedMult;
            perfRealBase = nowPR;
            dateVirtBase = dateVirtBase + Math.max(0, nowDR - dateRealBase) * speedMult;
            dateRealBase = nowDR;
            speedMult = nextSpeed;
          };

          if (typeof performance !== "undefined" && typeof performance.now === "function") {
            performance.now = getVirtualPerfNow;
          }
          Date.now = getVirtualDateNow;

          window.setTimeout = function(fn, delay, ...rest) {
            const d = Number(delay) || 0;
            const scaledDelay = (speedMult !== 1.0 && d >= 4) ? Math.max(1, d / speedMult) : delay;
            return origSetTimeout(fn, scaledDelay, ...rest);
          };
          window.setInterval = function(fn, delay, ...rest) {
            const d = Number(delay) || 0;
            const scaledDelay = (speedMult !== 1.0 && d >= 4) ? Math.max(4, d / speedMult) : delay;
            return origSetInterval(fn, scaledDelay, ...rest);
          };

          let rafAccum = 0;
          let lastStepTs = -1;
          let stepsForTs = 1;
          let suppressNestedRAF = false;
          let fpsWindowStart = origPerfNow();
          let fpsFrameCount = 0;
          const recordFrameTelemetry = () => {
            fpsFrameCount += 1;
            const now = origPerfNow();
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

          window.requestAnimationFrame = function(cb) {
            if (suppressNestedRAF) return 0;
            return origRAF(function hakuTick(ts) {
              recordFrameTelemetry();
              const virtTs = getVirtualPerfNow();
              if (speedMult === 1.0) {
                cb(virtTs);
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
                cb(virtTs);
                return;
              }

              // Fast-forward (> 1.0x up to 5.0x)
              if (ts !== lastStepTs) {
                lastStepTs = ts;
                rafAccum += speedMult;
                stepsForTs = Math.max(1, Math.min(5, Math.floor(rafAccum)));
                rafAccum = Math.max(0, rafAccum - stepsForTs);
              }
              cb(virtTs);
              if (stepsForTs > 1) {
                suppressNestedRAF = true;
                try {
                  for (let i = 1; i < stepsForTs; i++) {
                    cb(virtTs + i * 3);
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

          // Native WebGL2 In-Canvas Upscaler (AMD FSR 1.0 EASU+RCAS & Sharp-Bilinear, Default OFF 1x)
          let upscaleFactor = \(clampedFactor);
          let upscaleMode = "\(escapedFilter)";
          let upscaleOverlay = null;
          let upscaleGL = null;
          let upscaleState = null;
          let upscaleRAF = 0;
          let widthLimit = 0, lastReport = "";
          const reportDisplay = (state, canvas, ww=0, wh=0, dw=0, dh=0) => {
            const modeCode = state === 5 ? 0 : (upscaleMode === "pixel" ? 2 : 1);
            const limitCode = state === 5 ? 0 : widthLimit;
            const payload = [state, modeCode, limitCode,
                             canvas?.width || 0, canvas?.height || 0, ww, wh, dw, dh];
            const key = payload.join(",");
            if (lastReport === key) return;
            lastReport = key;
            window.webkit?.messageHandlers?.hakuTelemetry?.postMessage(payload);
          };

          const findMainGameCanvas = () => {
            const candidates = Array.from(document.querySelectorAll("canvas")).filter((c) => c !== upscaleOverlay && c.width >= 160 && c.height >= 120);
            return candidates.sort((a, b) => (b.width * b.height) - (a.width * a.height))[0] || null;
          };

          const stopWebUpscaler = () => {
            lastReport = "";
            if (upscaleRAF) {
              origCAF(upscaleRAF);
              upscaleRAF = 0;
            }
            if (upscaleOverlay && upscaleOverlay.parentNode) {
              upscaleOverlay.parentNode.removeChild(upscaleOverlay);
            }
            const target = findMainGameCanvas();
            if (target) {
              const bounds = target.getBoundingClientRect();
              const dw = Math.round(bounds.width * devicePixelRatio);
              const dh = Math.round(bounds.height * devicePixelRatio);
              reportDisplay(5, target, 0, 0, dw, dh);
            }
          };

          const ensureWebGL2Upscaler = (targetCanvas) => {
            if (!targetCanvas || targetCanvas.width < 160 || targetCanvas.height < 120) return false;
            if (!upscaleOverlay) {
              upscaleOverlay = document.createElement("canvas");
              upscaleOverlay.id = "__haku_webgl2_upscaler__";
              upscaleOverlay.style.pointerEvents = "none";
              upscaleOverlay.style.margin = "0";
              upscaleOverlay.style.padding = "0";
              upscaleOverlay.style.border = "0";
            }
            if (!upscaleGL) {
              const gl = upscaleOverlay.getContext("webgl2", { alpha: true, antialias: false, powerPreference: "high-performance" });
              if (!gl) return false;
              const vsSrc = `#version 300 es
              out vec2 vUV;
              void main() {
                vec2 p = vec2((gl_VertexID == 1) ? 3.0 : -1.0, (gl_VertexID == 2) ? 3.0 : -1.0);
                vUV = vec2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5);
                gl_Position = vec4(p, 0.0, 1.0);
              }`;
              const fsCrisp = `#version 300 es
              precision highp float;
              in vec2 vUV;
              uniform sampler2D uTex;
              uniform vec2 uSrcSize;
              uniform float uSharpness;
              out vec4 oColor;
              float hluma(vec3 c) { return c.g * 0.5 + (c.r + c.b) * 0.25; }
              void main() {
                vec2 inv = 1.0 / max(uSrcSize, vec2(1.0));
                vec3 c = texture(uTex, vUV).rgb;
                vec3 n = texture(uTex, clamp(vUV + vec2(0.0, -inv.y), vec2(0.0), vec2(1.0))).rgb;
                vec3 s = texture(uTex, clamp(vUV + vec2(0.0,  inv.y), vec2(0.0), vec2(1.0))).rgb;
                vec3 w = texture(uTex, clamp(vUV + vec2(-inv.x, 0.0), vec2(0.0), vec2(1.0))).rgb;
                vec3 e = texture(uTex, clamp(vUV + vec2( inv.x, 0.0), vec2(0.0), vec2(1.0))).rgb;
                vec3 mn = min(min(min(n, s), min(w, e)), c);
                vec3 mx = max(max(max(n, s), max(w, e)), c);
                vec3 hMn = mn / max(4.0 * mx, vec3(1e-4));
                vec3 hMx = (1.0 - mx) / max(4.0 * (1.0 - mn), vec3(1e-4));
                vec3 lRGB = max(-hMn, -hMx);
                float lobe = max(-0.1875 * clamp(uSharpness, 0.0, 1.0), min(max(lRGB.r, max(lRGB.g, lRGB.b)), 0.0));
                vec3 res = (c + (n + s + w + e) * lobe) / max(1.0 + 4.0 * lobe, 1e-4);
                float a = texture(uTex, vUV).a;
                oColor = vec4(clamp(res, 0.0, 1.0), a);
              }`;
              const fsPixel = `#version 300 es
              precision highp float;
              in vec2 vUV;
              uniform sampler2D uTex;
              uniform vec2 uSrcSize;
              uniform vec2 uDstSize;
              out vec4 oColor;
              void main() {
                vec2 pix = vUV * max(uSrcSize, vec2(1.0));
                vec2 p = pix - vec2(0.5);
                vec2 base = floor(p);
                vec2 frac = p - base;
                vec2 scale = max(uDstSize / max(uSrcSize, vec2(1.0)), vec2(1.0));
                vec2 sf = clamp((frac - 0.5) * scale + 0.5, 0.0, 1.0);
                vec2 uv = clamp((base + vec2(0.5) + sf) / max(uSrcSize, vec2(1.0)), vec2(0.0), vec2(1.0));
                oColor = texture(uTex, uv);
              }`;
              const compile = (type, src) => {
                const sh = gl.createShader(type);
                gl.shaderSource(sh, src);
                gl.compileShader(sh);
                return gl.getShaderParameter(sh, gl.COMPILE_STATUS) ? sh : null;
              };
              const link = (vs, fsSrc) => {
                const fs = compile(gl.FRAGMENT_SHADER, fsSrc);
                if (!fs) return null;
                const p = gl.createProgram();
                gl.attachShader(p, vs);
                gl.attachShader(p, fs);
                gl.linkProgram(p);
                gl.deleteShader(fs);
                return gl.getProgramParameter(p, gl.LINK_STATUS) ? p : null;
              };
              const vs = compile(gl.VERTEX_SHADER, vsSrc);
              if (!vs) return false;
              const pCrisp = link(vs, fsCrisp);
              const pPixel = link(vs, fsPixel);
              gl.deleteShader(vs);
              if (!pCrisp || !pPixel) return false;
              const tex = gl.createTexture();
              gl.bindTexture(gl.TEXTURE_2D, tex);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
              const vao = gl.createVertexArray();
              upscaleGL = gl;
              upscaleState = { pCrisp, pPixel, tex, vao, maxSize: gl.getParameter(gl.MAX_TEXTURE_SIZE) };
            }
            const parent = targetCanvas.parentElement;
            if (parent) {
              const pStyle = getComputedStyle(parent);
              if (pStyle.position === "static") parent.style.position = "relative";
              if (upscaleOverlay.parentElement !== parent) {
                if (targetCanvas.nextSibling) parent.insertBefore(upscaleOverlay, targetCanvas.nextSibling);
                else parent.appendChild(upscaleOverlay);
              }
              upscaleOverlay.style.position = "absolute";
              upscaleOverlay.style.left = targetCanvas.offsetLeft + "px";
              upscaleOverlay.style.top = targetCanvas.offsetTop + "px";
              upscaleOverlay.style.width = targetCanvas.offsetWidth + "px";
              upscaleOverlay.style.height = targetCanvas.offsetHeight + "px";
            }
            return true;
          };

          const renderWebUpscalerFrame = () => {
            upscaleRAF = 0;
            if (!upscaleMode || upscaleMode === "off" || upscaleFactor === 1) {
              stopWebUpscaler();
              return;
            }
            const target = findMainGameCanvas();
            if (target && ensureWebGL2Upscaler(target) && upscaleGL && upscaleState) {
              const bounds = target.getBoundingClientRect();
              const dw = Math.round(bounds.width * devicePixelRatio);
              const dh = Math.round(bounds.height * devicePixelRatio);
              const gpuLimit = upscaleState.maxSize;
              const requested = upscaleFactor || Math.min(dw / target.width, dh / target.height);
              const cap = upscaleMode === "pixel" || upscaleFactor ? 0 : widthLimit;
              const ratio = Math.min(requested, Math.min(cap || 3840, 3840, gpuLimit) / target.width,
                                     Math.min(3200, gpuLimit) / target.height);
              const outW = Math.max(1, Math.round(target.width * ratio));
              const outH = Math.max(1, Math.round(target.height * ratio));
              if (ratio <= 1.001 || outW <= target.width || outH <= target.height) {
                upscaleOverlay.hidden = true;
                reportDisplay(2, target, 0, 0, dw, dh);
                upscaleRAF = origRAF(renderWebUpscalerFrame);
                return;
              }
              const changed = upscaleOverlay.width !== outW || upscaleOverlay.height !== outH;
              if (changed) {
                upscaleOverlay.width = outW;
                upscaleOverlay.height = outH;
              }
              const gl = upscaleGL;
              gl.viewport(0, 0, outW, outH);
              gl.activeTexture(gl.TEXTURE0);
              gl.bindTexture(gl.TEXTURE_2D, upscaleState.tex);
              try {
                gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, target);
                const prog = (upscaleMode === "pixel") ? upscaleState.pPixel : upscaleState.pCrisp;
                gl.useProgram(prog);
                gl.uniform1i(gl.getUniformLocation(prog, "uTex"), 0);
                gl.uniform2f(gl.getUniformLocation(prog, "uSrcSize"), target.width, target.height);
                if (upscaleMode === "pixel") {
                  gl.uniform2f(gl.getUniformLocation(prog, "uDstSize"), outW, outH);
                } else {
                  gl.uniform1f(gl.getUniformLocation(prog, "uSharpness"), 0.55);
                }
                gl.bindVertexArray(upscaleState.vao);
                gl.drawArrays(gl.TRIANGLES, 0, 3);
                upscaleOverlay.hidden = gl.isContextLost() || ((changed || !lastReport || upscaleOverlay.hidden) && gl.getError() !== gl.NO_ERROR);
                reportDisplay(upscaleOverlay.hidden ? 4 : 1, target, outW, outH, dw, dh);
              } catch (_) {
                upscaleOverlay.hidden = true;
                reportDisplay(4, target);
              }
            } else {
              if (upscaleOverlay) upscaleOverlay.hidden = true;
              reportDisplay(4, target);
            }
            upscaleRAF = origRAF(renderWebUpscalerFrame);
          };

          const applyUpscaleFilter = (mode, factor) => {
            if (factor !== undefined) upscaleFactor = factor === 0 ? 0 : Math.max(1, Math.min(6, Number(factor) || 1));
            upscaleMode = (upscaleFactor === 1) ? "off" : (mode || "crisp");
            if (!upscaleMode || upscaleMode === "off" || upscaleFactor === 1) {
              stopWebUpscaler();
              return;
            }
            if (!upscaleRAF) {
              upscaleRAF = origRAF(renderWebUpscalerFrame);
            }
          };

          document.addEventListener("DOMContentLoaded", () => {
            installRPGMakerHooks();
            applyAudioState();
            applyUpscaleFilter(upscaleMode, upscaleFactor);
            setTimeout(() => {
              installRPGMakerHooks();
              applyAudioState();
              applyUpscaleFilter(upscaleMode, upscaleFactor);
            }, 600);
          });

          window.__HAKU__ = {
            setUpscale: (factor, styleToken, limit = 0) => {
              widthLimit = limit;
              applyUpscaleFilter(styleToken, factor);
            },
            setSpeed: (m) => {
              const clamped = Math.max(0.5, Math.min(5.0, Number(m) || 1.0));
              rebaseVirtualClocks(clamped);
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
