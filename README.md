# Playfolio — macOS 原生全能 PC / 同人游戏与视觉小说启动器

[![macOS](https://img.shields.io/badge/macOS-27%20Apple%20Silicon%20%7C%2026%20Intel-black?logo=apple)](https://developer.apple.com)
[![Swift](https://img.shields.io/badge/Swift-6.2%2B%20SwiftUI-F05138?logo=swift)](https://swift.org)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/wenkaijie27-rgb/HakuPlay)](https://github.com/wenkaijie27-rgb/HakuPlay/releases)

**Playfolio** 是 macOS 上的经典游戏与视觉小说启动器，原名 HakuPlay。通过游戏库管理本地游戏，按需安装运行时，并在游戏中使用翻译、音量、倍速、画面增强和存档快照。

## 下载安装与旧版升级

下表是 v0.9.1 的构建产物。已发布版本以 [GitHub Releases](https://github.com/wenkaijie27-rgb/HakuPlay/releases) 为准。

| 应用 | 平台 | 安装包 |
|---|---|---|
| Playfolio | Apple Silicon，macOS 27+ | `Playfolio-0.9.0-arm64-macOS27.dmg` |
| Playfolio Lite | Intel，macOS 26+ | `Playfolio-Lite-0.9.0-x86_64-macOS26.dmg` |

升级前请保存游戏进度并退出游戏和旧版应用。选择相同版本系列，在原设备、相同 macOS 用户下直接打开新版。手动安装时，两个名称不同的应用包可能并存，请避免同时运行。旧版自动更新器按原路径替换包，Finder 中可能仍显示旧文件名。确认新版的游戏库和存档正常后，可将旧应用包移出应用程序目录。保留数据目录。

- 游戏库、导入的游戏、运行时、Wine 容器、存档和配置继续使用 `~/Library/Application Support/HakuPlay/`。原地升级无需更名或搬移。用户自己导入的外部游戏文件夹也应保留原路径。
- 两版各自沿用原有 Bundle ID、设置域及本地签名身份。跨版本系列切换时，两套偏好独立。macOS 可能重新询问屏幕录制或辅助功能授权。
- 设置备份 JSON 主要保存选项和游戏配置。备份存档还需要单独保存数据目录和游戏自身使用的存档文件。

## 核心特性（`v0.9.1`）

### 1. LocalOCR 级外观体验、控制中心拖拽钉选与实时游戏遥测
- **自适应外观与精准 3D 视差**：默认 **跟随系统**（支持浅色 / 深色 / 跟随系统零重启切换），并在单动作控制瓷贴上提供 Apple TV 3D 视差悬停动效，多按钮卡片与游戏列表保持沉稳静止、交互降噪无干扰。
- **游戏实时性能遥测（FPS / RAM / CPU / GPU）**：零子进程开销原生调用 Darwin `libproc` 进程树与 `IOKit` `IOAccelerator`，结合 WebRuntime `rAF` 与超清视口帧捕获流实时显示游戏帧率、物理内存足迹、多核 CPU 与 GPU 负载折线图（无游戏运行时自动 0% 休眠），并支持为 Wine 游戏开启原生 Apple Metal HUD。
- **Control Center 级菜单栏钉选引擎**：在 **设置 → 外观与菜单栏弹窗** 工作室中，可将 `FPS` / `RAM` / `CPU` / `GPU` / `性能总览` / `Local OCR` / `超清视口` / `一键静音` 等组件**直接拖入顶部仿真菜单栏（或点击图钉 📌）**，原生常驻在 macOS 状态栏并支持「仅在游戏运行时显示性能指标」。

### 2. 画面增强与窗口缩放

默认使用原画，支持等比缩放窗口。设置可选择原画、自动增强或像素画，正在运行的游戏可临时切换。旧版已启用的固定倍率继续保留，选择新模式即可切换，设置中也可恢复旧偏好。

- 自动增强按可见内容的实际像素计算。可设置处理宽度上限，窗口大小不受限制。支持的原生路径优先尝试一次 MetalFX 空间缩放，FSR 1 兼容路径每边最多增强到两倍，剩余部分等比缩放。
- 像素画按显示网格采样。网页游戏单独使用 WebGL 2。原图尺寸已足够时跳过增强，只有最终帧时不对同尺寸画面重复处理。
- 运行中的画面面板显示原图、增强和显示区域尺寸。选择与实际结果分开，等待回报时显示待机。原生渲染需要随包的新版 Companion，不能混用旧版库。

### 3. 更新与 JSON 配置迁移

应用按架构选择 ZIP 升级包，仍访问原更新仓库。兼容签名证书的名称保留为 `HakuPlay Local Dev`。

- **一键备份与换机恢复**：将界面语言、控制中心弹窗 2D 网格布局、倍速/音量默认策略、超清偏好、BYOS 发现源、AI 翻译参数及每款游戏兼容配方导出为单文件 JSON（默认剥离敏感 API Key），在新 Mac 上一键还原。

### 4. 可定制控制中心弹窗、游玩增强与 100% 双语切换
- **所见即所得（WYSIWYG）菜单栏弹窗工作室**：提供 10 个控制中心磁吸组件，支持卡片本体拖拽换位、角弧自由拉宽/拉高（`1×1`–`2×2`）、窗口边缘缩放与 3 套预设布局，所改即所见并实时同步顶部菜单栏常驻弹窗。
- **游玩增强工具箱**：`0.5x–5.0x` 分数倍速调节（含 `1.2x` / `1.5x` / `2.0x` 快捷按钮）、独立音量滑块与静音开关、跨引擎隔离存档时间线快照（修改前自动备份）以及扩展版 RPG Maker 修改器（金币 / 变量 / 开关 / 全队满状态 / 穿墙）。
- **零默认 BYOS 游戏发现中心 & 首次欢迎向导**：内置 **简体中文 / English** 无重启实时切换与 4 步欢迎向导；默认零开启任何外部站点源，按需启用 itch.io 等公开源或粘贴直链 URL 一键下载导入。

### 5. Tier 1 · 零额外体积 WebRuntime 与原生解释器
- **内置 `HakuWebRuntime`（`WKWebView` + 自定义 `WKURLSchemeHandler`）**：原生零拷贝并发静态服务、HTTP `Range` 分片读取，全面支持 **RPG Maker MV / MZ**、**TyranoScript**、**Construct 2/3** 与 **HTML5** 游戏：
  - 内置同步 `Node fs / path / nw` 垫片，隔离存档可靠读写；
  - 支持游戏 **变速倍率（`0.5x`–`5.0x`）**、**RPG Maker Trainer**、实时超清锐化/像素滤镜以及 **MTool（`ManualTransFile.json`）** 即时词典替换；
- **五大原生外部引擎**：**EasyRPG Player**（RM2k/2k3）、**mkxp-z**（RMXP/VX/VXAce，纯 ASCII 代理目录规避 `Downloads` 与路径编码闪退）、**KirikiriSDL2**（纯脚本 `.xp3`）、**ONScripter-Yuri**（UTF-8 / Shift-JIS / GBK 自动嗅探）、**Ruffle**（Flash `.swf`）。

### 6. Tier 2 & Tier 3 · Micro-Wine (`CrossOver 23.7.1 wine32on64`) + DXMT Metal
- **Tier 2**：按需一键安装 **Ren'Py SDK** 与 **NW.js**（自动识别含 `child_process` / `ffi-napi` 原生 Node 插件的游戏）。
- **Tier 3（Windows 兼容层）**：
  - 一键拉取自包含全部动态库的 **CrossOver 23.7.1（`wine32on64` + 64-bit）**，提交前强制执行 `wineserver --version` 自检，彻底根除残缺 `dylib` 报错与 32 位 KiriKiri2 / Borland SEH 崩溃；
  - 伴生一键安装 **DXMT（Direct3D 10/11 → Metal）**，并在 `Auto` 模式下智能区分 2D 引擎（直走轻量化渲染）与 3D/Unity 游戏；
  - **真 CJK 字体 + UTF-16LE 注册表自动注入**：软链 macOS 原生 `Arial Unicode MS`、`Heiti SC`、`Hiragino Sans`、`Songti SC` 等字体并写入 `FontLink\SystemLink`，解决游戏左上角 Win32 菜单栏与系统弹窗方框乱码（`□□□`）；
  - **1 键兼容预设（Quick Presets）** 与 **智能启动诊断（`LaunchDiagnosticSheet`）**：出错自动给出中文根因、关键过滤日志与一键切换修复操作。

### 7. Local OCR 悬浮取景器、MTool 与常驻菜单栏
- **Local OCR（全局快捷键 `⇧⌘T`）**：多显示器跟随弹窗（`ScreenCaptureKit` + `Vision`），内置 `16×8` 静止帧差分降耗，支持 `ManualTransFile.json` 词典加载 / 社区补丁合并（`Merge Patch JSON`）/ 导出及 Ollama / OpenAI 兜底翻译。
- **LocalOCR 级 Runtime Governance**：8 大引擎版本巡检（含单项失败点击重试）、带速率实时下载、Finder 定位、安全回收站卸载与内置安装日志浮层。
- **常驻菜单栏生命周期**：关闭主窗口继续常驻菜单栏（实时显示运行游戏数 `🎮 N`），支持控制中心快速启动/调节倍速音量与 `⌘,` 快捷键直达设置。

---

## 开源协议与 GPL 隔离边界

宿主应用与核心库（`HakuCore`、`HakuWebRuntime`、`HakuOCR`、`Playfolio`）全部采用 **MIT License** 开源。所有外部 GPL / LGPL / MPL 引擎（`EasyRPG Player`、`mkxp-z`、`KirikiriSDL2`、`ONScripter-Yuri`、`Ruffle`、`Ren'Py`、`NW.js`、`Wine`、`DXMT`）均按需下载至 `~/Library/Application Support/HakuPlay/Runtimes/`，并**严格作为独立隔离的子进程**运行，从不静态或动态链接进宿主主程序。

---

## 开发者从源码构建（可选）

需要 macOS 26+ SDK 与 Swift 6.2+（支持 Xcode 或纯 CommandLineTools）：

```bash
git clone https://github.com/wenkaijie27-rgb/HakuPlay.git
cd HakuPlay

# 运行测试
./scripts/test.sh

# 构建并严格签名 Apple Silicon（macOS 27）与 Intel Lite（macOS 26）应用包
./scripts/build-app.sh
./scripts/build-app.sh --lite-intel

# 一站式测试 + 双架构构建 + 生成 DMG / ZIP / SHA256SUMS.txt 至 dist/release/
./scripts/package-release.sh
```
