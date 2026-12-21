import Foundation
import HakuCore

public enum NodeShimScript {
    public static func buildDocumentStartScript(
        initialTranslationEnabled: Bool,
        initialSpeed: Double = 1.0,
        initialVolume: Double = 1.0,
        initialMuted: Bool = false,
        initialUpscaleFactor: Int = 1,
        initialUpscaleFilter: String = "off",
        hostArch: String = HardwareProfile.current().isAppleSilicon ? "arm64" : "x86_64",
        manifestJSON: String = "{}",
        entryFilename: String = "./index.html",
        gameRootPath: String = "."
    ) -> String {
        let escapedInit = initialTranslationEnabled ? "true" : "false"
        let clampedSpeed = min(5.0, max(0.5, initialSpeed))
        let clampedVol = min(1.0, max(0.0, initialVolume))
        let escapedMuted = initialMuted ? "true" : "false"
        let clampedFactor = max(0, min(6, initialUpscaleFactor))
        let escapedFilter = initialUpscaleFilter.replacingOccurrences(of: "\"", with: "")
        let escapedArch = hostArch.replacingOccurrences(of: "\"", with: "")
        let escapedEntry = entryFilename
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let escapedGameRootPath = gameRootPath
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let safeManifestLiteral: String = {
            if let data = manifestJSON.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return manifestJSON
            }
            return "{}"
        }()
        return """
        (function() {
          if (window.__HAKU_INITIALIZED__) return;
          window.__HAKU_INITIALIZED__ = true;
          window.global = window.global || window;

          // Diagnostic log bridge to Playfolio Logs Sheet (rate-limited to prevent flooding)
          let hakuLogCount = 0;
          const postHakuLog = (level, msg) => {
            if (hakuLogCount > 250) return;
            hakuLogCount += 1;
            try {
              const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hakuLog;
              if (handler) {
                handler.postMessage({ level: String(level || "log"), message: String(msg || "").slice(0, 2000) });
              }
            } catch (_) {}
          };

          const formatLogArgs = (args) => args.map((a) => {
            if (a instanceof Error) return a.stack || a.message || String(a);
            if (typeof a === "object" && a !== null) {
              try { return JSON.stringify(a); } catch (_) { return String(a); }
            }
            return String(a);
          }).join(" ");

          window.addEventListener("error", (ev) => {
            const loc = ev.filename ? ` (${ev.filename}:${ev.lineno || 0}:${ev.colno || 0})` : "";
            const errText = ev.error ? (ev.error.stack || ev.error.message || String(ev.error)) : "";
            const detail = errText ? `${ev.message || "Error"}: ${errText}${loc}` : `${ev.message || "Error"}${loc}`;
            postHakuLog("error", detail);
          });
          window.addEventListener("unhandledrejection", (ev) => {
            const r = ev.reason;
            const detail = (r && r.stack) ? r.stack : String(r || "Unhandled rejection");
            postHakuLog("rejection", detail);
          });
          if (typeof console !== "undefined") {
            const origErr = console.error ? console.error.bind(console) : null;
            const origWarn = console.warn ? console.warn.bind(console) : null;
            if (origErr) {
              console.error = function(...args) {
                postHakuLog("error", formatLogArgs(args));
                return origErr(...args);
              };
            }
            if (origWarn) {
              console.warn = function(...args) {
                postHakuLog("warn", formatLogArgs(args));
                return origWarn(...args);
              };
            }
          }

          if (typeof window.gc !== "function") {
            window.gc = () => {};
          }

          const callSyncFS = (op, payload) => {
            const xhr = new XMLHttpRequest();
            xhr.open("POST", "haku-game://game/__haku_fs__/" + op, false);
            xhr.setRequestHeader("Content-Type", "application/json");
            xhr.send(JSON.stringify(payload || {}));
            if (xhr.status >= 200 && xhr.status < 300) {
              return JSON.parse(xhr.responseText || "{}");
            }
            const errMsg = "HakuFS RPC HTTP " + xhr.status + " (" + op + ")";
            postHakuLog("error", errMsg);
            throw new Error(errMsg);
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

          // Minimal Node.js Buffer polyfill backed by Uint8Array
          const textEncoder = (typeof TextEncoder !== "undefined") ? new TextEncoder() : null;
          const textDecoder = (typeof TextDecoder !== "undefined") ? new TextDecoder("utf-8") : null;
          const wrapBuffer = (u8) => {
            u8.__isHakuBuffer = true;
            u8.toString = function(enc) {
              const e = String(enc || "utf8").toLowerCase();
              if (e === "base64") return uint8ToBase64(this);
              if (e === "hex") return Array.from(this, (b) => b.toString(16).padStart(2, "0")).join("");
              return textDecoder ? textDecoder.decode(this) : String.fromCharCode.apply(null, Array.from(this));
            };
            u8.equals = function(other) {
              if (!other || this.length !== other.length) return false;
              for (let i = 0; i < this.length; i++) if (this[i] !== other[i]) return false;
              return true;
            };
            return u8;
          };
          const HakuBuffer = {
            from: (input, enc) => {
              if (typeof input === "string") {
                const e = String(enc || "utf8").toLowerCase();
                if (e === "base64") return wrapBuffer(base64ToUint8(input));
                if (e === "hex") {
                  const len = Math.floor(input.length / 2);
                  const out = new Uint8Array(len);
                  for (let i = 0; i < len; i++) out[i] = parseInt(input.slice(i * 2, i * 2 + 2), 16) || 0;
                  return wrapBuffer(out);
                }
                return wrapBuffer(textEncoder ? textEncoder.encode(input) : new Uint8Array(Array.from(input, (c) => c.charCodeAt(0) & 0xff)));
              }
              if (input instanceof ArrayBuffer) return wrapBuffer(new Uint8Array(input.slice(0)));
              if (ArrayBuffer.isView(input)) return wrapBuffer(new Uint8Array(input.buffer.slice(input.byteOffset, input.byteOffset + input.byteLength)));
              if (Array.isArray(input)) return wrapBuffer(new Uint8Array(input));
              return wrapBuffer(new Uint8Array(0));
            },
            alloc: (size, fill) => {
              const out = new Uint8Array(Math.max(0, Number(size) || 0));
              if (fill !== undefined) out.fill(typeof fill === "number" ? fill : (String(fill).charCodeAt(0) || 0));
              return wrapBuffer(out);
            },
            allocUnsafe: (size) => wrapBuffer(new Uint8Array(Math.max(0, Number(size) || 0))),
            concat: (list, totalLength) => {
              const total = totalLength !== undefined ? Number(totalLength) : list.reduce((s, b) => s + (b ? b.length : 0), 0);
              const out = new Uint8Array(Math.max(0, total));
              let offset = 0;
              for (const b of list) {
                if (!b) continue;
                const copyLen = Math.min(b.length, out.length - offset);
                if (copyLen <= 0) break;
                out.set(b.subarray ? b.subarray(0, copyLen) : b.slice(0, copyLen), offset);
                offset += copyLen;
              }
              return wrapBuffer(out);
            },
            isBuffer: (obj) => !!(obj && obj.__isHakuBuffer),
            byteLength: (str) => textEncoder ? textEncoder.encode(String(str || "")).length : String(str || "").length
          };
          if (typeof window.Buffer === "undefined") {
            window.Buffer = HakuBuffer;
          }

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
            join: (...parts) => parts.filter(Boolean).join("/").replace(/\\\\/g, "/").replace(/\\/+/g, "/"),
            resolve: (...parts) => pathShim.join(...parts),
            normalize: (p) => String(p || "").replace(/\\\\/g, "/").replace(/\\/+/g, "/"),
            isAbsolute: (p) => /^(\\/|[A-Za-z]:[\\/])/.test(String(p || "")),
            relative: (from, to) => {
              const f = pathShim.normalize(from).replace(/\\/$/, "");
              const t = pathShim.normalize(to);
              return (f && t.startsWith(f + "/")) ? t.slice(f.length + 1) : t;
            },
            parse: (p) => {
              const s = String(p || "");
              const ext = pathShim.extname(s);
              const base = pathShim.basename(s);
              const name = ext ? base.slice(0, -ext.length) : base;
              const dir = pathShim.dirname(s);
              return { root: pathShim.isAbsolute(s) ? "/" : "", dir, base, ext, name };
            },
            format: (obj) => {
              const o = obj || {};
              const base = o.base || ((o.name || "") + (o.ext || ""));
              return o.dir ? pathShim.join(o.dir, base) : base;
            }
          };
          pathShim.posix = pathShim;
          pathShim.win32 = pathShim;

          const makeStatObj = (res) => ({
            size: res.size || 0,
            mtimeMs: res.mtimeMs || 0,
            mtime: new Date(res.mtimeMs || 0),
            isDirectory: () => !!res.isDirectory,
            isFile: () => !res.isDirectory,
            isSymbolicLink: () => false
          });

          const fsShim = {
            existsSync: (p) => !!callSyncFS("existsSync", { path: String(p) }).exists,
            accessSync: (p) => {
              if (!callSyncFS("existsSync", { path: String(p) }).exists) {
                const err = new Error("ENOENT: no such file or directory, access '" + String(p) + "'");
                err.code = "ENOENT";
                throw err;
              }
            },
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
              if (!res.ok) {
                const err = new Error(res.error || "statSync failed");
                err.code = "ENOENT";
                throw err;
              }
              return makeStatObj(res);
            },
            lstatSync: (p) => fsShim.statSync(p),
            readFileSync: (p, opts) => {
              const enc = typeof opts === "string" ? opts : (opts && opts.encoding) || null;
              const res = callSyncFS("readFileSync", { path: String(p), encoding: enc });
              if (!res.ok) {
                const err = new Error(res.error || "readFileSync failed");
                err.code = "ENOENT";
                throw err;
              }
              if (enc) return res.text || "";
              return wrapBuffer(base64ToUint8(res.base64 || ""));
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
            appendFileSync: (p, data) => {
              const payload = { path: String(p) };
              if (typeof data === "string") {
                payload.text = data;
              } else if (data instanceof Uint8Array || ArrayBuffer.isView(data)) {
                payload.base64 = uint8ToBase64(new Uint8Array(data.buffer, data.byteOffset, data.byteLength));
              } else {
                payload.text = String(data ?? "");
              }
              const res = callSyncFS("appendFileSync", payload);
              if (!res.ok) throw new Error(res.error || "appendFileSync failed");
            },
            renameSync: (oldP, newP) => {
              const res = callSyncFS("renameSync", { path: String(oldP), dest: String(newP) });
              if (!res.ok) throw new Error(res.error || "renameSync failed");
            },
            copyFileSync: (src, dst) => {
              const res = callSyncFS("copyFileSync", { path: String(src), dest: String(dst) });
              if (!res.ok) throw new Error(res.error || "copyFileSync failed");
            },
            unlinkSync: (p) => {
              const res = callSyncFS("unlinkSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "unlinkSync failed");
            },
            rmdirSync: (p) => {
              const res = callSyncFS("rmdirSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "rmdirSync failed");
            },
            rmSync: (p) => {
              const res = callSyncFS("rmSync", { path: String(p) });
              if (!res.ok) throw new Error(res.error || "rmSync failed");
            },
            exists: (p, cb) => { Promise.resolve().then(() => cb && cb(fsShim.existsSync(p))); },
            access: (p, mode, cb) => {
              const fn = typeof mode === "function" ? mode : cb;
              Promise.resolve().then(() => {
                try { fsShim.accessSync(p); fn && fn(null); } catch (e) { fn && fn(e); }
              });
            },
            readFile: (p, opts, cb) => {
              const fn = typeof opts === "function" ? opts : cb;
              const o = typeof opts === "function" ? undefined : opts;
              Promise.resolve().then(() => {
                try { fn && fn(null, fsShim.readFileSync(p, o)); } catch (e) { fn && fn(e); }
              });
            },
            writeFile: (p, data, opts, cb) => {
              const fn = typeof opts === "function" ? opts : cb;
              Promise.resolve().then(() => {
                try { fsShim.writeFileSync(p, data); fn && fn(null); } catch (e) { fn && fn(e); }
              });
            },
            stat: (p, cb) => {
              Promise.resolve().then(() => {
                try { fnCall(cb, null, fsShim.statSync(p)); } catch (e) { fnCall(cb, e); }
              });
            },
            lstat: (p, cb) => fsShim.stat(p, cb),
            readdir: (p, opts, cb) => {
              const fn = typeof opts === "function" ? opts : cb;
              Promise.resolve().then(() => {
                try { fn && fn(null, fsShim.readdirSync(p)); } catch (e) { fn && fn(e); }
              });
            },
            mkdir: (p, opts, cb) => {
              const fn = typeof opts === "function" ? opts : cb;
              Promise.resolve().then(() => {
                try { fsShim.mkdirSync(p); fn && fn(null); } catch (e) { fn && fn(e); }
              });
            },
            unlink: (p, cb) => {
              Promise.resolve().then(() => {
                try { fsShim.unlinkSync(p); fnCall(cb, null); } catch (e) { fnCall(cb, e); }
              });
            },
            rename: (o, n, cb) => {
              Promise.resolve().then(() => {
                try { fsShim.renameSync(o, n); fnCall(cb, null); } catch (e) { fnCall(cb, e); }
              });
            },
            promises: {
              readFile: (p, o) => new Promise((res, rej) => { try { res(fsShim.readFileSync(p, o)); } catch (e) { rej(e); } }),
              writeFile: (p, d) => new Promise((res, rej) => { try { fsShim.writeFileSync(p, d); res(); } catch (e) { rej(e); } }),
              stat: (p) => new Promise((res, rej) => { try { res(fsShim.statSync(p)); } catch (e) { rej(e); } }),
              readdir: (p) => new Promise((res, rej) => { try { res(fsShim.readdirSync(p)); } catch (e) { rej(e); } }),
              mkdir: (p) => new Promise((res, rej) => { try { fsShim.mkdirSync(p); res(); } catch (e) { rej(e); } }),
              unlink: (p) => new Promise((res, rej) => { try { fsShim.unlinkSync(p); res(); } catch (e) { rej(e); } }),
              access: (p) => new Promise((res, rej) => { try { fsShim.accessSync(p); res(); } catch (e) { rej(e); } })
            }
          };
          const fnCall = (fn, ...args) => { if (typeof fn === "function") fn(...args); };

          class HakuEventEmitter {
            constructor() { this._events = Object.create(null); }
            on(ev, fn) { (this._events[ev] = this._events[ev] || []).push(fn); return this; }
            addListener(ev, fn) { return this.on(ev, fn); }
            once(ev, fn) {
              const wrap = (...args) => { this.removeListener(ev, wrap); fn.apply(this, args); };
              return this.on(ev, wrap);
            }
            off(ev, fn) { return this.removeListener(ev, fn); }
            removeListener(ev, fn) {
              const list = this._events[ev];
              if (list) this._events[ev] = list.filter((f) => f !== fn);
              return this;
            }
            removeAllListeners(ev) {
              if (ev) delete this._events[ev]; else this._events = Object.create(null);
              return this;
            }
            emit(ev, ...args) {
              const list = this._events[ev];
              if (!list || !list.length) return false;
              list.slice().forEach((fn) => fn.apply(this, args));
              return true;
            }
          }

          const processShim = {
            platform: "darwin",
            arch: "\(escapedArch)",
            cwd: () => "\(escapedGameRootPath)",
            argv: ["nw", "\(escapedEntry)"],
            mainModule: { filename: "\(escapedEntry)" },
            versions: { node: "18.0.0", nw: "0.70.0", "node-webkit": "0.70.0" },
            env: {},
            nextTick: (fn, ...args) => Promise.resolve().then(() => fn(...args)),
            hrtime: (prev) => {
              const now = (typeof performance !== "undefined" && performance.now) ? performance.now() : Date.now();
              const sec = Math.floor(now / 1000);
              const nsec = Math.floor((now % 1000) * 1e6);
              if (!prev) return [sec, nsec];
              let ds = sec - prev[0];
              let dn = nsec - prev[1];
              if (dn < 0) { ds -= 1; dn += 1e9; }
              return [ds, dn];
            },
            exit: () => window.close(),
            on: () => processShim,
            once: () => processShim,
            removeListener: () => processShim
          };

          class HakuMenu {
            constructor(opts) {
              this.type = (opts && opts.type) || "contextmenu";
              this.items = [];
            }
            append(item) { this.items.push(item); }
            insert(item, i) { this.items.splice(i, 0, item); }
            remove(item) {
              const idx = this.items.indexOf(item);
              if (idx >= 0) this.items.splice(idx, 1);
            }
            removeAt(i) { this.items.splice(i, 1); }
            popup() {}
            createMacBuiltin(appName, opts) { this._macBuiltin = { appName, opts }; }
          }
          class HakuMenuItem {
            constructor(opts) { Object.assign(this, opts || {}); }
          }
          class HakuShortcut extends HakuEventEmitter {
            constructor(opts) { super(); Object.assign(this, opts || {}); }
          }

          let parsedManifest = {};
          try { parsedManifest = \(safeManifestLiteral); } catch (_) { parsedManifest = {}; }

          const nwWin = new HakuEventEmitter();
          nwWin.menu = null;
          nwWin.x = 0;
          nwWin.y = 0;
          nwWin.isFullscreen = false;
          nwWin.zoomLevel = 0;
          nwWin.window = window;
          nwWin.isDevToolsOpen = () => false;
          Object.defineProperties(nwWin, {
            title: {
              configurable: true,
              enumerable: true,
              get() { return document.title || ""; },
              set(v) { document.title = String(v || ""); }
            },
            width: {
              configurable: true,
              enumerable: true,
              get() { return window.innerWidth || 816; }
            },
            height: {
              configurable: true,
              enumerable: true,
              get() { return window.innerHeight || 624; }
            }
          });
          Object.assign(nwWin, {
            showDevTools: () => {},
            enterFullscreen: () => { nwWin.isFullscreen = true; document.documentElement.requestFullscreen?.(); },
            leaveFullscreen: () => { nwWin.isFullscreen = false; document.exitFullscreen?.(); },
            toggleFullscreen: () => { nwWin.isFullscreen ? nwWin.leaveFullscreen() : nwWin.enterFullscreen(); },
            enterKioskMode: () => nwWin.enterFullscreen(),
            leaveKioskMode: () => nwWin.leaveFullscreen(),
            close: () => window.close(),
            reload: () => window.location.reload(),
            reloadIgnoringCache: () => window.location.reload(),
            setMinimumSize: () => {},
            setMaximumSize: () => {},
            setResizable: () => {},
            setAlwaysOnTop: () => {},
            setPosition: () => {},
            resizeTo: () => {},
            resizeBy: () => {},
            moveTo: () => {},
            moveBy: () => {},
            maximize: () => {},
            unmaximize: () => {},
            minimize: () => {},
            restore: () => {},
            focus: () => {},
            blur: () => {},
            show: () => {},
            hide: () => {},
            capturePage: (cb) => { if (typeof cb === "function") cb(""); }
          });

          // Prevent Community_Basic.js / YEP_CoreEngine.js window resize/move calls from throwing or jittering
          window.moveBy = () => {};
          window.resizeBy = () => {};
          window.moveTo = () => {};
          window.resizeTo = () => {};

          const nwScreen = {
            Init: () => {},
            screens: [{
              id: 0,
              bounds: { x: 0, y: 0, width: (window.screen && screen.width) || 1920, height: (window.screen && screen.height) || 1080 },
              work_area: { x: 0, y: 0, width: (window.screen && screen.availWidth) || 1920, height: (window.screen && screen.availHeight) || 1080 },
              scaleFactor: window.devicePixelRatio || 1
            }],
            on: () => {},
            removeListener: () => {}
          };

          const nwClipboard = {
            get: () => ({ get: () => "", set: () => {}, clear: () => {} })
          };

          window.process = window.process || processShim;
          window.nw = window.nw || {
            App: {
              dataPath: "save",
              argv: [],
              fullArgv: [],
              filteredArgv: [],
              manifest: parsedManifest,
              quit: () => window.close(),
              closeAllWindows: () => window.close(),
              clearCache: () => {},
              registerGlobalHotKey: () => {},
              unregisterGlobalHotKey: () => {},
              on: () => {}
            },
            Window: {
              get: () => nwWin,
              open: (url, opts, cb) => {
                if (typeof cb === "function") cb(nwWin);
                return nwWin;
              }
            },
            Menu: HakuMenu,
            MenuItem: HakuMenuItem,
            Shortcut: HakuShortcut,
            Screen: nwScreen,
            Clipboard: nwClipboard,
            Shell: { openExternal: () => {}, openItem: () => {}, showItemInFolder: () => {} }
          };

          const moduleMap = {
            fs: fsShim,
            "fs/promises": fsShim.promises,
            path: pathShim,
            os: {
              platform: () => "darwin",
              arch: () => "\(escapedArch)",
              homedir: () => ".",
              tmpdir: () => "/tmp",
              EOL: "\\n"
            },
            events: Object.assign(HakuEventEmitter, { EventEmitter: HakuEventEmitter }),
            url: {
              parse: (u) => {
                try {
                  const parsed = new URL(String(u), window.location.href);
                  return { href: parsed.href, protocol: parsed.protocol, host: parsed.host, hostname: parsed.hostname, port: parsed.port, pathname: parsed.pathname, search: parsed.search, hash: parsed.hash };
                } catch (_) {
                  return { href: String(u), pathname: String(u) };
                }
              },
              format: (obj) => (obj && obj.href) || "",
              URL: window.URL
            },
            util: {
              format: (...args) => formatLogArgs(args),
              inspect: (v) => String(v),
              promisify: (fn) => (...args) => new Promise((res, rej) => fn(...args, (err, val) => err ? rej(err) : res(val))),
              inherits: (ctor, superCtor) => { ctor.prototype = Object.create(superCtor.prototype); ctor.prototype.constructor = ctor; }
            },
            querystring: {
              parse: (s) => Object.fromEntries(new URLSearchParams(String(s || ""))),
              stringify: (o) => new URLSearchParams(o || {}).toString()
            },
            crypto: {
              randomBytes: (n) => {
                const buf = HakuBuffer.alloc(n);
                if (window.crypto && window.crypto.getRandomValues) window.crypto.getRandomValues(buf);
                return buf;
              }
            },
            buffer: { Buffer: HakuBuffer },
            process: processShim,
            "nw.gui": window.nw
          };

          if (typeof window.require !== "function") {
            window.require = function(name) {
              if (moduleMap[name]) return moduleMap[name];
              postHakuLog("warn", "[WebRuntime] Stubbed unsupported require: " + String(name));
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
              xhr.open("POST", "haku-game://game/__haku_translate__/lookup", false);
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
