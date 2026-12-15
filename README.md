# HakuPlay — macOS 原生全能 PC / 同人游戏与视觉小说启动器

[![macOS](https://img.shields.io/badge/macOS-27%20Apple%20Silicon%20%7C%2026%20Intel-black?logo=apple)](https://developer.apple.com)
[![Swift](https://img.shields.io/badge/Swift-6.2%2B%20SwiftUI-F05138?logo=swift)](https://swift.org)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/wenkaijie27-rgb/HakuPlay)](https://github.com/wenkaijie27-rgb/HakuPlay/releases)

**HakuPlay** 是一款纯粹使用原生 **Swift 6 + SwiftUI + AppKit + WebKit + Vision + ScreenCaptureKit + Metal/MetalFX** 编写的轻量化 macOS All-in-One 游戏启动器（宿主本体约 `~12 MB`），面向 **Apple Silicon Mac（macOS 27+）** 与 **Intel Mac（macOS 26+ Lite 版）**，一站式覆盖 RPG Maker 2000–MZ、KiriKiri2 / Z、ONScripter、TyranoScript、Ren'Py、Flash（`.swf`）、HTML5 与 Tier 3 Windows `.exe` 游戏。

---

## 下载安装（Apple Silicon 满血版在上 · Intel Lite 轻量版在下）

前往 [**GitHub Releases**](https://github.com/wenkaijie27-rgb/HakuPlay/releases) 下载对应你 Mac 架构的压缩镜像（建议下载 `.dmg` 后将应用拖入「应用程序」文件夹使用，随后即可在应用内开启无感自动更新与本地持久签名）：

| 版本 | 适用机型与系统 | 安装包 (`v0.8.0`) | 定位与体积 |
| :--- | :--- | :--- | :--- |
| **1. HakuPlay 满血版 (`v0.8.0`)** | **Apple Silicon** (`arm64` · macOS 27+) | `HakuPlay-0.8.0-arm64-macOS27.dmg` | **主力推荐**：Tier 1/2 原生引擎 + Micro-Wine (`CrossOver wine32on64`) + DXMT Metal + **MetalFX 硬件超清放大** + **实时 FPS/RAM/CPU/GPU 遥测** + Apple Vision Local OCR（本体约 `13 MB`） |
| **2. HakuPlay Lite 极简版 (`v0.8.0`)** | **Intel x86_64 Mac** (`macOS 26+`) | `HakuPlay-Lite-0.8.0-x86_64-macOS26.dmg` | **Intel 专用版**：完整 Tier 1/2 引擎治理、内置 WebRuntime、MTool 翻译、**Pure Metal FSR 1.0 超清**、实时性能遥测与 Intel x86_64 Wine 支持（本体约 `13 MB`） |

> **首次打开与永久免重授权**：开源版首次从 `.dmg` 拖入「应用程序」时若系统提示“无法验证开发者”，请打开 **系统设置 → 隐私与安全性 → 仍要打开**（或按住 `Control` 键点击应用选择 **打开**）；进入设置开启一次 **本地持久签名（`HakuPlay Local Dev`）** 后，未来所有自动更新都将无缝保留 **屏幕录制** 与 **辅助功能** 权限且不再受 Gatekeeper 拦截。

---

## 核心特性（`v0.8.0`）

### 1. LocalOCR 级外观体验、控制中心拖拽钉选与实时游戏遥测
- **自适应外观与精准 3D 视差**：默认 **跟随系统**（支持浅色 / 深色 / 跟随系统零重启切换），并在单动作控制瓷贴上提供 Apple TV 3D 视差悬停动效，多按钮卡片与游戏列表保持沉稳静止、交互降噪无干扰。
- **游戏实时性能遥测（FPS / RAM / CPU / GPU）**：零子进程开销原生调用 Darwin `libproc` 进程树与 `IOKit` `IOAccelerator`，结合 WebRuntime `rAF` 与超清视口帧捕获流实时显示游戏帧率、物理内存足迹、多核 CPU 与 GPU 负载折线图（无游戏运行时自动 0% 休眠），并支持为 Wine 游戏开启原生 Apple Metal HUD。
- **Control Center 级菜单栏钉选引擎**：在 **设置 → 外观与菜单栏弹窗** 工作室中，可将 `FPS` / `RAM` / `CPU` / `GPU` / `性能总览` / `Local OCR` / `超清视口` / `一键静音` 等组件**直接拖入顶部仿真菜单栏（或点击图钉 📌）**，原生常驻在 macOS 状态栏并支持「仅在游戏运行时显示性能指标」。

### 2. 零门槛画质超清增强（Apple Silicon MetalFX · Intel FSR 1.0）
- **外置全引擎自动挂接 + 独立超清放大视口（`⌥⌘U`）**：启动 Micro-Wine / mkxp-z 等低分辨率经典游戏时自动识别窗口并打开事件驱动超清视口，静止对白画面接近 **0% GPU 占用**，1:1 锁定 Retina 屏幕像素并支持鼠标/滚轮/键盘双向操作穿透。
- **双平台原生管线（完全去术语化）**：仅需选择「智能自动（推荐） / 高清立绘与文字 / 复古像素风格」与「原尺寸超清 / 大窗 1.5× / 全屏超清」——Apple Silicon 自动调度 **MetalFX 空间超分（超过 2× 自动两级级联）+ RCAS 边缘锐化**；Intel Mac 自动使用纯 Metal **AMD FSR 1.0 EASU + RCAS**；支持实时点击 **对比原画** 即时切换对照效果。

### 2. 无缝自动更新、持久签名与 JSON 配置迁移
- **自动更新与持久签名**：每 12 小时静默检查 GitHub Releases（可随时勾选关闭自动检查/自动下载），支持按本机架构下载对应 `.zip` 升级包、自动清除 quarantine 并写入同一把 `HakuPlay Local Dev` 钥匙串证书，点击一次即可原地无损重启升级。
- **一键备份与换机恢复**：将界面语言、控制中心弹窗 2D 网格布局、倍速/音量默认策略、超清偏好、BYOS 发现源、AI 翻译参数及每款游戏兼容配方导出为单文件 JSON（默认剥离敏感 API Key），在新 Mac 上一键还原。

### 3. 可定制控制中心弹窗、游玩增强与 100% 双语切换
- **所见即所得（WYSIWYG）菜单栏弹窗工作室**：提供 10 个控制中心磁吸组件，支持卡片本体拖拽换位、角弧自由拉宽/拉高（`1×1`–`2×2`）、窗口边缘缩放与 3 套预设布局，所改即所见并实时同步顶部菜单栏常驻弹窗。
- **游玩增强工具箱**：`0.5x–5.0x` 分数倍速调节（含 `1.2x` / `1.5x` / `2.0x` 快捷按钮）、独立音量滑块与静音开关、跨引擎隔离存档时间线快照（修改前自动备份）以及扩展版 RPG Maker 修改器（金币 / 变量 / 开关 / 全队满状态 / 穿墙）。
- **零默认 BYOS 游戏发现中心 & 首次欢迎向导**：内置 **简体中文 / English** 无重启实时切换与 4 步欢迎向导；默认零开启任何外部站点源，按需启用 itch.io 等公开源或粘贴直链 URL 一键下载导入。

### 4. Tier 1 · 零额外体积 WebRuntime 与原生解释器
- **内置 `HakuWebRuntime`（`WKWebView` + 自定义 `WKURLSchemeHandler`）**：原生零拷贝并发静态服务、HTTP `Range` 分片读取，全面支持 **RPG Maker MV / MZ**、**TyranoScript**、**Construct 2/3** 与 **HTML5** 游戏：
  - 内置同步 `Node fs / path / nw` 垫片，隔离存档可靠读写；
  - 支持游戏 **变速倍率（`0.5x`–`5.0x`）**、**RPG Maker Trainer**、实时超清锐化/像素滤镜以及 **MTool（`ManualTransFile.json`）** 即时词典替换；
- **五大原生外部引擎**：**EasyRPG Player**（RM2k/2k3）、**mkxp-z**（RMXP/VX/VXAce，纯 ASCII 代理目录规避 `Downloads` 与路径编码闪退）、**KirikiriSDL2**（纯脚本 `.xp3`）、**ONScripter-Yuri**（UTF-8 / Shift-JIS / GBK 自动嗅探）、**Ruffle**（Flash `.swf`）。

### 5. Tier 2 & Tier 3 · Micro-Wine (`CrossOver 23.7.1 wine32on64`) + DXMT Metal
- **Tier 2**：按需一键安装 **Ren'Py SDK** 与 **NW.js**（自动识别含 `child_process` / `ffi-napi` 原生 Node 插件的游戏）。
- **Tier 3（Windows 兼容层）**：
  - 一键拉取自包含全部动态库的 **CrossOver 23.7.1（`wine32on64` + 64-bit）**，提交前强制执行 `wineserver --version` 自检，彻底根除残缺 `dylib` 报错与 32 位 KiriKiri2 / Borland SEH 崩溃；
  - 伴生一键安装 **DXMT（Direct3D 10/11 → Metal）**，并在 `Auto` 模式下智能区分 2D 引擎（直走轻量化渲染）与 3D/Unity 游戏；
  - **真 CJK 字体 + UTF-16LE 注册表自动注入**：软链 macOS 原生 `Arial Unicode MS`、`Heiti SC`、`Hiragino Sans`、`Songti SC` 等字体并写入 `FontLink\SystemLink`，解决游戏左上角 Win32 菜单栏与系统弹窗方框乱码（`□□□`）；
  - **1 键兼容预设（Quick Presets）** 与 **智能启动诊断（`LaunchDiagnosticSheet`）**：出错自动给出中文根因、关键过滤日志与一键切换修复操作。

### 6. Local OCR 悬浮取景器、MTool 与常驻菜单栏
- **Local OCR（全局快捷键 `⇧⌘T`）**：多显示器跟随弹窗（`ScreenCaptureKit` + `Vision`），内置 `16×8` 静止帧差分降耗，支持 `ManualTransFile.json` 词典加载 / 社区补丁合并（`Merge Patch JSON`）/ 导出及 Ollama / OpenAI 兜底翻译。
- **LocalOCR 级 Runtime Governance**：8 大引擎版本巡检（含单项失败点击重试）、带速率实时下载、Finder 定位、安全回收站卸载与内置安装日志浮层。
- **常驻菜单栏生命周期**：关闭主窗口继续常驻菜单栏（实时显示运行游戏数 `🎮 N`），支持控制中心快速启动/调节倍速音量与 `⌘,` 快捷键直达设置。

---

## 开源协议与 GPL 隔离边界

宿主应用与核心库（`HakuCore`、`HakuWebRuntime`、`HakuOCR`、`HakuPlay`）全部采用 **MIT License** 开源。所有外部 GPL / LGPL / MPL 引擎（`EasyRPG Player`、`mkxp-z`、`KirikiriSDL2`、`ONScripter-Yuri`、`Ruffle`、`Ren'Py`、`NW.js`、`Wine`、`DXMT`）均按需下载至 `~/Library/Application Support/HakuPlay/Runtimes/`，并**严格作为独立隔离的子进程**运行，从不静态或动态链接进宿主主程序。

---

## 开发者从源码构建（可选）

需要 macOS 26+ SDK 与 Swift 6.2+（支持 Xcode 或纯 CommandLineTools）：

```bash
git clone https://github.com/wenkaijie27-rgb/HakuPlay.git
cd HakuPlay

# 运行全部单元测试（11 个套件，68 项测试）
./scripts/test.sh

# 构建并严格签名 Apple Silicon（macOS 27）与 Intel Lite（macOS 26）应用包
./scripts/build-app.sh
./scripts/build-app.sh --lite-intel

# 一站式测试 + 双架构构建 + 生成 DMG / ZIP / SHA256SUMS.txt 至 dist/release/
./scripts/package-release.sh
```
