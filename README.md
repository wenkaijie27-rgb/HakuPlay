# HakuPlay — macOS 原生全能 PC / 同人游戏与视觉小说启动器

[![macOS](https://img.shields.io/badge/macOS-27%20Apple%20Silicon%20%7C%2026%20Intel-black?logo=apple)](https://developer.apple.com)
[![Swift](https://img.shields.io/badge/Swift-6.2%2B%20SwiftUI-F05138?logo=swift)](https://swift.org)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/wenkaijie27-rgb/HakuPlay)](https://github.com/wenkaijie27-rgb/HakuPlay/releases)

**HakuPlay** 是一款纯粹使用原生 **Swift 6 + SwiftUI + AppKit + WebKit + Vision + ScreenCaptureKit** 编写的轻量化 macOS All-in-One 游戏启动器（宿主本体仅约 `~7 MB`），面向 **Apple Silicon Mac（macOS 27+）** 与 **Intel Mac（macOS 26+ Lite 版）**，一站式覆盖 RPG Maker 2000–MZ、KiriKiri2 / Z、ONScripter、TyranoScript、Ren'Py、Flash（`.swf`）、HTML5 与 Tier 3 Windows `.exe` 游戏。

---

## 下载安装（Apple Silicon 满血版在上 · Intel Lite 轻量版在下）

前往 [**GitHub Releases**](https://github.com/wenkaijie27-rgb/HakuPlay/releases) 下载对应你 Mac 架构的压缩镜像（建议下载 `.dmg` 后将应用拖入「应用程序」文件夹使用）：

| 版本 | 适用机型与系统 | 安装包 (`v0.5.1`) | 定位与体积 |
| :--- | :--- | :--- | :--- |
| **1. HakuPlay 满血版 (`v0.5.1`)** | **Apple Silicon** (`arm64` · macOS 27+) | `HakuPlay-0.5.1-arm64-macOS27.dmg` | **主力推荐**：Tier 1/2 原生引擎 + Micro-Wine (`CrossOver wine32on64`) + DXMT Metal + Apple Vision Local OCR（本体约 `6.9 MB`） |
| **2. HakuPlay Lite 极简版 (`v0.5.1`)** | **Intel x86_64 Mac** (`macOS 26+`) | `HakuPlay-Lite-0.5.1-x86_64-macOS26.dmg` | **Intel 专用版**：完整 Tier 1/2 引擎治理、内置 WebRuntime、MTool 翻译与 Intel x86_64 Wine 支持（本体约 `7.0 MB`） |

> **首次打开提示**：开源版暂未购买 Apple Developer ID 付费签名证书，首次打开若系统提示“无法验证开发者”，请打开 **系统设置 → 隐私与安全性 → 仍要打开**（或按住 `Control` 键点击应用选择 **打开**）即可正常启动；使用 Local OCR 截屏翻译时请在系统弹窗中授予 **屏幕录制** 权限。

---

## 核心特性（`v0.5.1`）

### 1. Tier 1 · 零额外体积 WebRuntime 与原生解释器
- **内置 `HakuWebRuntime`（`WKWebView` + 自定义 `WKURLSchemeHandler`）**：原生零拷贝并发静态服务、HTTP `Range` 分片读取，全面支持 **RPG Maker MV / MZ**、**TyranoScript**、**Construct 2/3** 与 **HTML5** 游戏：
  - 内置同步 `Node fs / path / nw` 垫片，隔离存档可靠读写；
  - 支持游戏 **变速倍率（`1x`–`5x`）**、**RPG Maker Trainer**（实时改金钱、变量、开关）以及 **MTool（`ManualTransFile.json`）** 即时词典替换；
- **五大原生外部引擎**：**EasyRPG Player**（RM2k/2k3）、**mkxp-z**（RMXP/VX/VXAce，纯 ASCII 代理目录规避 `Downloads` 与路径编码闪退）、**KirikiriSDL2**（纯脚本 `.xp3`）、**ONScripter-Yuri**（UTF-8 / Shift-JIS / GBK 自动嗅探）、**Ruffle**（Flash `.swf`）。

### 2. Tier 2 & Tier 3 · Micro-Wine (`CrossOver 23.7.1 wine32on64`) + DXMT Metal
- **Tier 2**：按需一键安装 **Ren'Py SDK** 与 **NW.js**（自动识别含 `child_process` / `ffi-napi` 原生 Node 插件的游戏）。
- **Tier 3（Windows 兼容层）**：
  - 一键拉取自包含全部动态库的 **CrossOver 23.7.1（`wine32on64` + 64-bit）**，提交前强制执行 `wineserver --version` 自检，彻底根除残缺 `dylib` 报错与 32 位 KiriKiri2 / Borland SEH 崩溃；
  - 伴生一键安装 **DXMT（Direct3D 10/11 → Metal）**，并在 `Auto` 模式下智能区分 2D 引擎（直走轻量化渲染）与 3D/Unity 游戏；
  - **真 CJK 字体 + UTF-16LE 注册表自动注入**：软链 macOS 原生 `Arial Unicode MS`、`Heiti SC`、`Hiragino Sans`、`Songti SC` 等字体并写入 `FontLink\SystemLink`，解决游戏左上角 Win32 菜单栏与系统弹窗方框乱码（`□□□`）；
  - **1 键兼容预设（Quick Presets）** 与 **智能启动诊断（`LaunchDiagnosticSheet`）**：出错自动给出中文根因、关键过滤日志与一键切换修复操作。

### 3. Local OCR 悬浮取景器、MTool 与常驻菜单栏
- **Local OCR（全局快捷键 `⇧⌘T`）**：多显示器跟随弹窗（`ScreenCaptureKit` + `Vision`），内置 `16×8` 静止帧差分降耗，支持 `ManualTransFile.json` 词典加载 / 社区补丁合并（`Merge Patch JSON`）/ 导出及 Ollama / OpenAI 兜底翻译。
- **LocalOCR 级 Runtime Governance**：8 大引擎版本巡检（含单项失败点击重试）、带速率实时下载、Finder 定位、安全回收站卸载与内置安装日志浮层。
- **常驻菜单栏生命周期**：关闭主窗口继续常驻菜单栏（实时显示运行游戏数 `🎮 N`），支持菜单栏快速启动/切换与 `⌘,` 快捷键直达设置。

---

## 开源协议与 GPL 隔离边界

宿主应用与核心库（`HakuCore`、`HakuWebRuntime`、`HakuOCR`、`HakuPlay`）全部采用 **MIT License** 开源。所有外部 GPL / LGPL / MPL 引擎（`EasyRPG Player`、`mkxp-z`、`KirikiriSDL2`、`ONScripter-Yuri`、`Ruffle`、`Ren'Py`、`NW.js`、`Wine`、`DXMT`）均按需下载至 `~/Library/Application Support/HakuPlay/Runtimes/`，并**严格作为独立隔离的子进程**运行，从不静态或动态链接进宿主主程序。

---

## 开发者从源码构建（可选）

需要 macOS 26+ SDK 与 Swift 6.2+（支持 Xcode 或纯 CommandLineTools）：

```bash
git clone https://github.com/wenkaijie27-rgb/HakuPlay.git
cd HakuPlay

# 运行全部单元测试（7 个套件，41 项测试）
./scripts/test.sh

# 构建并严格签名 Apple Silicon（macOS 27）与 Intel Lite（macOS 26）应用包
./scripts/build-app.sh
./scripts/build-app.sh --lite-intel

# 一站式测试 + 双架构构建 + 生成 DMG / ZIP / SHA256SUMS.txt 至 dist/release/
./scripts/package-release.sh
```
