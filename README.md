# HakuPlay

A lightweight (`~6.6 MB` host bundle), open-source, pure native macOS (**Swift 6 + SwiftUI + AppKit + WebKit + Vision + ScreenCaptureKit**) All-in-One launcher and runtime shell for classic & indie PC games (Visual Novels / Galgames, RPG Maker 2000–MZ, KiriKiri2/Z, ONScripter, TyranoScript, Ren'Py, Flash, HTML5, and Windows `.exe` titles).

- **Apple Silicon (`arm64`)**: targets **macOS 27+** (`dist/HakuPlay.app`)
- **Intel Mac (`x86_64` Lite)**: targets **macOS 26+** (`dist/HakuPlay Lite.app`)

---

## Architecture Overview

HakuPlay uses a **Micro-Kernel + Out-of-Process Tiered Runtime** architecture designed around low footprint, calm native macOS UI, and zero-hassle compatibility:

### Tier 1 · Built-in & Native Speed
- **Embedded `HakuWebRuntime` (`WKWebView` + custom `WKURLSchemeHandler`)**: Zero extra disk footprint for **RPG Maker MV / MZ**, **TyranoScript**, **Construct 2/3**, and **HTML5** games:
  - Synchronous Node `fs` / `path` / `nw` shims so isolated saves persist reliably
  - Real-time speed multiplier (`1x`–`5x`), built-in RPG Maker MV/MZ Trainer (Gold, Variables, Switches), and live **MTool (`ManualTransFile.json`)** translation injection
- **Native Out-of-Process Interpreters** (1-click install & governance in Runtime Manager):
  - **EasyRPG Player** (RPG Maker 2000 / 2003)
  - **mkxp-z** (RPG Maker XP / VX / VX Ace, with pure-ASCII proxy root + `pathCache: false`)
  - **KirikiriSDL2** (pure-script KiriKiri2 / Z `.xp3`)
  - **ONScripter-Yuri** (NScripter / ONScripter with UTF-8 / Shift-JIS / GBK auto-sniffing)
  - **Ruffle** (Adobe Flash `.swf`)

### Tier 2 · Modular On-Demand Runtimes
- **Ren'Py SDK** (Ren'Py 7 / 8) and **NW.js** (fallback for RPG Maker MV / MZ titles requiring native Node modules such as `child_process` or `ffi-napi`).

### Tier 3 · Micro-Wine Windows Compatibility Layer (`CrossOver 23.7.1 wine32on64`)
- Self-contained **CrossOver `wine32on64` + 64-bit Wine** (installed with pre-commit `wineserver --version` smoke verification) + optional **DXMT** (`Direct3D 10/11 → Metal`) companion installer
- Auto-routes DLL-bound KiriKiri2/Z (`plugin/*.dll`), Win32API-dependent RGSS (`kernel32` / `CAMouse.dll`), Wolf RPG, Artemis, SiglusEngine, BGI/Ethornell, Yu-Ris, CatSystem2, and Unity `.exe` titles
- **CJK Font & Locale Provisioning**: automatically symlinks macOS CJK fonts (`Arial Unicode MS`, `Heiti SC`, `Hiragino Sans GB`, `Songti SC`, `Hiragino Sans`, `Hiragino Mincho ProN`) into `drive_c/windows/Fonts/` and imports a UTF-16LE `FontLink\SystemLink` + `FontSubstitutes` registry profile, preventing `□□□` menu/UI font boxes across both Japanese (`ja_JP.UTF-8`) and Simplified Chinese (`zh_CN.UTF-8`) games
- Per-game **Quick Compatibility Presets**, shared or isolated prefixes, `Winecfg`, Virtual Desktop, ESync, Retina HiDPI, and `HakuPlay`'s **Launch Diagnostics (`LaunchDiagnosticSheet`)** for human-readable root-cause explanations and 1-click fixes

### Local OCR, MTool & Menu Bar Resident
- **Floating Local OCR (`⇧⌘T`)**: Apple `ScreenCaptureKit` + `Vision` multi-display overlay with `16×8` frame-diff skip, **MTool `ManualTransFile.json`**, community patch **Merge / Export**, and OpenAI / Ollama / LM Studio fallback
- **Menu Bar Resident**: closing the main or game window keeps HakuPlay running cleanly in the menu bar (`🎮` active session counter, instant game launch, OCR toggle)

---

## Out-of-Process GPL Boundary

`HakuCore`, `HakuWebRuntime`, `HakuOCR`, and `HakuPlay` are licensed under the **MIT License**. External GPL/LGPL/MPL runtimes (`EasyRPG Player`, `mkxp-z`, `KirikiriSDL2`, `ONScripter-Yuri`, `Ruffle`, `Ren'Py`, `NW.js`, `Wine`, `DXMT`) are never linked into the host binary—they are downloaded on demand into `~/Library/Application Support/HakuPlay/Runtimes/` and executed strictly as isolated child processes.

---

## Building, Testing & Packaging

Requires macOS 26+ SDK / Swift 6 (`swift --version`). Works with either Xcode or Apple CommandLineTools.

```bash
# Run unit tests
./scripts/test.sh

# Build Apple Silicon bundle (dist/HakuPlay.app)
./scripts/build-app.sh

# Build Intel Lite bundle (dist/HakuPlay Lite.app)
./scripts/build-app.sh --lite-intel

# Run tests + build dual-arch DMG/ZIP + generate SHA256SUMS.txt into dist/release/
./scripts/package-release.sh
```
