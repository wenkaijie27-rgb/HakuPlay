# HakuPlay 项目开发进度表 (Progress & Roadmap)

> 本进度表记录 **HakuPlay** 的全生命周期阶段划分、当前完成度、Computer Use 像素级 QA 整改状态以及后续规划。每次重大更新或新增能力时同步更新本表。

---

## 总体里程碑进度

| 阶段 | 核心目标 | 状态 | 说明与关键产物 |
| :--- | :--- | :--- | :--- |
| **Phase 1** | **核心骨架与 Tier 1/2 调度基础** | ✅ 已完成 | SwiftPM 4 模块架构 (`HakuCore` / `HakuWebRuntime` / `HakuOCR` / `HakuPlay`)、11 类引擎指纹识别、Shift-JIS/GBK ZIP 防乱码解压、WKWebView 同步 `fs` 垫片、MTool 词典、Demo RPG 生成器 |
| **Phase 2** | **平台分级、常驻后台与全局热键** | ✅ 已完成 | Apple Silicon (`macOS 27`) / Intel Lite (`macOS 26`) 双端打包、菜单栏常驻与浮窗、Dock 恢复主窗口、全局 `⇧⌘T` 热键、Squircle AppIcon 生成器 |
| **Phase 2.5** | **LocalOCR 风格重塑 + 一键下载源修复** | ✅ 已完成 | 对齐 LocalOCR 克制深色质感、修复多屏 OCR 定位 (P0)、WebView 刷新同步与即时重译 (P1/P2)、修复全部 7 个 Tier 1/2 运行时一键下载源 |
| **Phase 3** | **LocalOCR 级运行时治理 + 智能路由 + QA 收口** | ✅ 已完成 | 新增 `RuntimeStorageManager` 与 `RuntimeUpdateChecker`（扫描最新版本、一键升级、安全卸载含回收空间统计、Finder 显示）；批量目录扫描与游戏卡片缺运行时一键安装；修复 2 个 P1 与 3 个 P2 |
| **Phase 3.1** | **运行时安装极速化、权限自愈与原子暂存** | ✅ 已完成 | 改用原生 `URLSessionDownloadDelegate` 满速下载、`ditto -xk` 保留 `+x` 与 `.framework` 软链、`CFBundleExecutable` 解析、`.staging` 原子校验、已下载模块自动修复 `+x` 与持久安装日志 |
| **Phase 3.5** | **全栈性能深度优化审计** | ✅ 已完成 | 主线程零阻塞扫描与后台权限修复、`GameSchemeHandler` 并发异步 I/O + 零拷贝 `Range` 分片读取、游戏图标有界 `NSCache` 缩略图缓存、单次 `O(N)` 侧栏统计、正则预编译、OCR 帧像素差分跳过、外部进程日志 100ms 节流合并 |
| **Phase 4** | **Tier 3 Windows 兼容层（Micro-Wine）** | ✅ 已完成 | Gcenx macOS Wine 11（Apple Silicon Rosetta 2 WoW64 / Intel x86_64）与 **DXMT**（Direct3D 10/11 → Metal）一键安装与治理；自动初始化 `ja_JP` Shift-JIS 环境与日/中字体注册表替换（防豆腐块乱码）；支持共享/独立 Prefix、虚拟桌面、ESync、Retina HiDPI、`Winecfg` 与 Yu-Ris / CatSystem2 / Wolf RPG / Artemis / Siglus / BGI `.exe` 智能路由 |
| **Phase 4.1** | **实机游戏兼容性修复 + 弹窗稳定性重构 + QA 收口** | ✅ 已完成 | 修复 `mkxp-z` macOS 默认读取 `.app` 同级 `mkxp.json` 导致闪退问题；KiriKiri 含 Windows DLL 自动切 `Micro-Wine` 并智能切换 `.exe`；中/日文游戏自动区分 `zh_CN`/`ja_JP` 与 GBK `Game.ini` 解码；按 `LocalOCR` 架构重构菜单栏弹窗、`@StateObject` 弹窗状态与异步 `NSOpenPanel.begin`；清零 3 项 P2 |
| **Phase 4.2** | **CrossOver `wine32on64` 内核升级 + `mkxp-z` 代理 + 智能启动诊断引擎** | ✅ 已完成 | 彻底根治 `mkxp-z` `Downloads` 限制 / `uchardet` 中文路径误判 / `PHYSFS_enumerate` SIGSEGV（纯 ASCII `game_proxy` + `pathCache: false`）；将 `Micro-Wine` 升级为 **CrossOver Wine**；RGSS 含额外 Windows DLL 自动路由 `Micro-Wine`；新增 [LaunchDiagnostics.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/LaunchDiagnostics.swift) 与 [LaunchDiagnosticSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift) 给出中文根因、过滤核心日志与一键修复重拉起 |
| **Phase 4.3** | **修复 `libinotify.0.dylib` 缺失、自包含 CrossOver 23.7.1 与启动自检** | ✅ 已完成 | 将 `Micro-Wine` 下载源切换为自包含完整动态库的 **Heroic `Wine-Crossover-23.7.1-1`**（解决 `WS12WineCX` 缺 `libinotify.0.dylib`）；新增提交前 `wineserver --version` 暂存自检、现有残缺包红色 `Missing dylibs` 告警，以及将 `dyld` 缺库诊断规则优先级提至 RTP 检查之前 |
| **Phase 4.4** | **第五轮 QA 全项清零、Wine CJK 菜单字体补全与智能警告去重** | ✅ 已完成 | 隔离用户主动 `Stop`（`wasTerminatedByUser` 不再误弹 Exit 15 诊断）；统一 `Micro-Wine (CrossOver wine32on64)` 文案；极窄底部胶囊固定 `Clear` 按钮；动态加高 `Game Configuration`；隐藏已切 `Micro-Wine` 游戏上的旧引擎 DLL 黄色警告；软链 macOS 真 CJK 字体 + UTF-16LE `FontLink\SystemLink` 自动修复左上角菜单栏方框乱码（`schemaVersion = 2` 无损迁移） |
| **Phase 5** | **开源发布、兼容性预设与自动化分发 (`v0.5.0`)** | ✅ 已完成 | 新增 5 套 1 键 `CompatibilityPreset` 预设、`MToolDictionary.mergeFromFile` 社区词典合并、零依赖 GitHub `AppUpdateChecker`、双端 `DMG + ZIP + SHA256SUMS.txt` 发布打包脚本 (`scripts/package-release.sh`)、GitHub Actions CI/Release 工作流，以及完善 `README.md` 与 `CONTRIBUTING.md` |
| **Phase 5.1** | **第六轮 QA 收口、性能优化与 GitHub 仓库发布 (`v0.5.1`)** | ✅ 已完成 | 单项 `Check failed · Retry` 重试与 HTTP 429/5xx 自动退避重试、极窄底部胶囊渐变裁切遮罩、`Quick Preset` ✓ Applied 微反馈与 `⌘,` 快捷键；`RuntimeManifest` 持久化包体积（消除启动/Play 2.5 万级文件遍历）、`O(1)` 运行时查表、`MicroWineStatus.hasWine32on64` 后台计算；推送开源仓库至 `wenkaijie27-rgb/HakuPlay` |

---

## Phase 3.5 & Phase 4 详细完成清单（当前版本 `v0.4.0`）

### 1. 全栈性能优化（Phase 3.5）
- [x] **消除主线程磁盘阻塞**：[AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 将 `repairAllManagedRuntimes()` 仅在启动时执行一次，并将运行时解析、体积统计、`MicroWineStatus` 检查与批量目录指纹识别全部移入后台 `Task.detached`；[RuntimeStorageManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeStorageManager.swift) 通过 `skipDescendants()` 跳过 Wine `share`/`lib` 与 `renpy/common` 等数万非可执行数据文件。
- [x] **WebRuntime 零拷贝并发静态服务**：[GameSchemeHandler.swift](file:///Users/wenkaijie/HY/Sources/HakuWebRuntime/GameSchemeHandler.swift) 使用并发 `ioQueue` 异步服务静态资源与 `mappedIfSafe` 映射，HTTP `Range` 请求通过 `FileHandle.seek` 只读目标字节切片（不再整包载入大体积音频/视频），并在完成/失败后清理 `stoppedTasks`。
- [x] **UI 渲染与状态计算减负**：[LibraryView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LibraryView.swift) 增加 200 项 / 32MB `NSCache` 游戏缩略图缓存；[ContentView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/ContentView.swift) 单次 `O(N)` 汇总收藏与引擎计数。
- [x] **OCR 帧差分降耗与进程日志批处理**：[OCROverlayWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuOCR/OCROverlayWindowController.swift) Auto-Watch 每次截屏先计算 `16×8` 灰度 FNV-1a 指纹，静止对话画面直接跳过 Vision OCR 与 AI 翻译请求；[RuntimeLauncher.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeLauncher.swift) 使用 `PipeLogBuffer` 每 100ms 批量刷新子进程日志。

### 2. Tier 3 Windows 兼容层 · Micro-Wine（Phase 4）
- [x] **模型兼容与 Tier 3 配置升级**：[GameEngine.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/GameEngine.swift) 将 `.winePlanned` 升级为 `.microWine`（兼容旧 `library.json` 无损反序列化），新增 `WineGameConfig`（Graphics Backend / Shared vs Isolated Prefix / Windows Version / ESync / Retina HiDPI / Virtual Desktop / DLL Overrides）；[HardwareProfile.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Hardware/HardwareProfile.swift) 增加 Rosetta 2 可用性探测。
- [x] **MicroWineManager 与 DXMT Metal 陪伴安装**：[MicroWineManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/MicroWineManager.swift) 实现容器 Prefix 生命周期（`wineboot --init` + 自动注入 `Hiragino Sans` / `PingFang SC` 日中字体替换注册表）、`ja_JP.UTF-8` Shift-JIS 环境构建、`wineserver -k` 强杀、`winecfg` 唤起、`Reset Prefix` 安全清理，以及 GitHub `3Shain/dxmt` 一键安装/卸载。
- [x] **Wine 11 一键安装与启动集成**：[RuntimeRegistry.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeRegistry.swift)、[RuntimeInstaller.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeInstaller.swift) 与 [RuntimeLauncher.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeLauncher.swift) 打通 `Gcenx/macOS_Wine_builds` `wine-staging-*-macos-x64.tar.xz` 一键下载、`.app/Contents/Resources/wine/bin/wine` 精准解析与 `LaunchPlan` 构建。
- [x] **Windows 引擎扩展与智能主程序排序**：[EngineFingerprinter.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Detection/EngineFingerprinter.swift) 新增 Yu-Ris (`*.ypf`)、CatSystem2 (`cs2.exe`/`*.int`) 与直接导入 `.exe` 文件支持，自动过滤 `unins000.exe` / `config.exe` 优先选中游戏主 `.exe`。
- [x] **Runtime Manager 与单游戏 Inspector 完善**：[RuntimeManagerView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/RuntimeManagerView.swift) 升级为 `X / 8 Installed` 并在 Tier 3 区提供 `Micro-Wine Container & DXMT Tools` 管理卡片；[GameInspectorSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/GameInspectorSheet.swift) 增加完整 Micro-Wine 逐游戏兼容设置区。

---

## 下一步行动（后续规划 · Phase 6 预览）

1. **游戏内增强工具箱（倍速 / 音量 / 实用修改器）**：覆盖 WebRuntime 与 Native/Micro-Wine 进程的游戏倍速调节（快捷 `1.2x` / `1.5x` / `2.0x` + 自定义上限滑块）、独立静音/音量控制与扩展 Trainer。
2. **可选游戏源发现中心 & URL 一键导入（BYOS）**：集成 itch.io 免费标签 RSS、Freem!、NovelGame.jp、PLiCy 等可选择源与第三方直链 URL 导入，一键下载解压即玩。
3. **首次启动向导（Onboarding）与中/英文双语切换（Localization）**：介绍三层兼容架构与 MTool / Local OCR 用法，并支持运行时切换简体中文 / English 界面。

---

## Phase 4.4 & Phase 5 详细完成清单（当前版本 `v0.5.0`）

- [x] **停止状态机隔离 & 全局术语统一 (QA P1-1 / P2-1)**：[RuntimeLauncher.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeLauncher.swift) 为 `RunningSession` 增加 `wasTerminatedByUser` 标记，[AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 在主动点击 `Stop` 时静默退出不再误弹 Exit 15 诊断弹窗；[GameEngine.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/GameEngine.swift) 统一 `RuntimeBackend.microWine.displayName` 为 `Micro-Wine (CrossOver wine32on64)`。
- [x] **极窄底部栏固定 `Clear` & 自适应设置弹窗 (QA P2-2 / P2-3)**：[ContentView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/ContentView.swift) 将 `Clear` 固定在底部胶囊右侧滑轨外；[GameInspectorSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/GameInspectorSheet.swift) 选中 `Micro-Wine` 时高度自动延展至 `690pt` 并开启可见滚动条。
- [x] **Wine 菜单栏 / 系统弹窗 CJK 字体修复**：[MicroWineManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/MicroWineManager.swift) 软链 macOS 原生 CJK 字体（`Arial Unicode MS` / `Heiti SC` / `Hiragino Sans` / `Hiragino Sans GB` / `Songti SC` / `Hiragino Mincho ProN`）至 `drive_c/windows/Fonts/`，并以 **UTF-16LE BOM + CRLF** 写入 `FontLink\SystemLink` (`REG_MULTI_SZ`) 与 `FontSubstitutes`，现有前缀（`schemaVersion < 2`）启动时自动无损升级。
- [x] **智能警告过滤 & 1 键兼容预设**：[GameEngine.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/GameEngine.swift) 新增 `activeWarnings` 自动隐藏已切换 `Micro-Wine` 的旧提示，[EngineFingerprinter.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Detection/EngineFingerprinter.swift) 不再对自动路由至 `Micro-Wine` 的游戏生成冗余警告；[CompatibilityPreset.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/CompatibilityPreset.swift) 在设置弹窗提供 5 套常用兼容预设。
- [x] **开源分发与更新体系 (`v0.5.0`)**：[MToolDictionary.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Translation/MToolDictionary.swift) 新增 `mergeFromFile` 补丁合并，[AppUpdateChecker.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/AppUpdateChecker.swift) 支持 GitHub Releases 应用版本检查；新增 [package-release.sh](file:///Users/wenkaijie/HY/scripts/package-release.sh)、[.github/workflows/ci.yml](file:///Users/wenkaijie/HY/.github/workflows/ci.yml)、[.github/workflows/release.yml](file:///Users/wenkaijie/HY/.github/workflows/release.yml) 与 [CONTRIBUTING.md](file:///Users/wenkaijie/HY/CONTRIBUTING.md)。

---

## Phase 4.3 详细完成清单（当前版本 `v0.4.3`）

- [x] **切换自包含 `Wine-Crossover-23.7.1-1`**：[RuntimeInstaller.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeInstaller.swift) 与 [RuntimeRegistry.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeRegistry.swift) 优先拉取并支持非 `.app` 4 层目录结构的 `Heroic-Games-Launcher/wine-crossover`（内置完整 `Contents/Resources/wine/lib/` 动态库与 `wine32on64`）。
- [x] **暂存区自检 + 残缺库健康检查**：安装 `Micro-Wine` 提交前强制执行 `wineserver --version`（设置 `DYLD_FALLBACK_LIBRARY_PATH`）；[MicroWineManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/MicroWineManager.swift) 与 [RuntimeManagerView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/RuntimeManagerView.swift) 自动探测旧 `wswine.bundle` 缺库并给出红色 `Missing dylibs · Reinstall Required` 与一键修复按钮。
- [x] **修正 `dyld` 诊断优先级**：[LaunchDiagnostics.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/LaunchDiagnostics.swift) 将 `dyld[` / `Library not loaded:` / `@rpath/*.dylib` 提至最前，彻底避免被 `(no such file)` 误判为“缺少 RPG Maker RTP”。

---

## Phase 4.2 详细完成清单（`v0.4.2`）

### 1. 深度取证与真机运行时彻底修复
- [x] **根治 `mkxp-z` 三重崩溃与拦截**：[RuntimeLauncher.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeLauncher.swift) 为每次启动建立纯 ASCII `Configs/<UUID>/game_proxy` 软链代理目录（规避 `~/Downloads` 拦截及 `uchardet` 中文路径误判），并在 `mkxp.json` 中关闭 `pathCache: false` 与斜杠转义（规避 `PHYSFS_enumerate` SIGSEGV）。
- [x] **`Micro-Wine` 升级为 CrossOver `wine32on64`（`WS12WineCX`）**：[RuntimeInstaller.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeInstaller.swift) 优先解析 `Sikarugir-App/Engines` 最新 `WS12WineCX` 包；[RuntimeRegistry.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeRegistry.swift) 与 [RuntimeStorageManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeStorageManager.swift) 原生支持 `wswine.bundle/bin/wine` 与 `wine32on64` 权限修复，解决 32 位 KiriKiri2 / Borland 游戏在 Wine 11 `wow64cpu.dll` 下崩溃问题。
- [x] **RGSS Win32 DLL 自动路由与 2D/3D DXMT 分流**：[EngineFingerprinter.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Detection/EngineFingerprinter.swift) 在 RGSS 游戏存在非 RGSS DLL（如 `CAMouse.dll`）及 `.exe` 时默认推荐 `Micro-Wine`；[MicroWineManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/MicroWineManager.swift) 在 `Auto` 模式下仅为 3D/Unity 等游戏启用 DXMT，2D 引擎直走轻量化原生路径。

### 2. 智能启动诊断引擎（`LaunchDiagnostics`）
- [x] **9 类精准错误模式识别与噪声过滤**：[LaunchDiagnostics.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/LaunchDiagnostics.swift) 自动剥离 `[mvk-info]` / `VK_` 冗余信息，精准识别 `mkxp-z` 调用 `kernel32`/`Win32API`、Wine 11 `wow64cpu.dll` SEH 崩溃、`KirikiriSDL2` 插件失效、DXMT 异常、缺 RTP/资源、编码冲突与权限问题。
- [x] **诊断浮层与一键修复恢复**：[LaunchDiagnosticSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift) 与 [AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 在实时报错或非 0 退出时立即展示具体中文原因、核心日志片段及「Switch to Micro-Wine & Relaunch」/「Upgrade Micro-Wine (CrossOver wine32on64)」等一键恢复按钮，底部运行栏提供 `Diagnose` 入口随时重开。

---

## Phase 4.1 详细完成清单（当前版本 `v0.4.1`）

### 1. 真实游戏兼容与调度修复
- [x] **修复 `mkxp-z` macOS 启动配置路径**：[RuntimeLauncher.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeLauncher.swift) 解析 `.app` 默认读取根目录（`<app>/Contents/Game` 或 `.app` 同级目录），并将包含精确 `rgssVersion`、`dataPathOrg`、`dataPathApp` 的 `mkxp.json` 写入该位置，消除 `Could not read Game.ini` 与段错误闪退。
- [x] **非 `.exe` 入口切 `Micro-Wine` 智能回退**：当 KiriKiri / RPG Maker 游戏（原 `entryRelativePath` 为 `Data.xp3` 或 `Game.ini`）切换到 `Micro-Wine` 时，自动识别目录内主程序（如 `开始游戏.exe`、`Game.exe`）而非把 `.xp3`/`.ini` 传给 Wine；同时为 MV/MZ/2k/ONS/RGSS 全系放开 `Micro-Wine` 兜底选项。
- [x] **KiriKiri DLL 自动路由与 GBK/中文区识别**：[EngineFingerprinter.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Detection/EngineFingerprinter.swift) 在 KiriKiri2/Z 检测到 Windows DLL 且存在 `.exe` 时默认推荐 `Micro-Wine`，对 RGSS 游戏附带额外 Win32 DLL（如 `CAMouse.dll`）提示，并修复 GBK `Game.ini` 全角标点（如 `：`）被 Shift-JIS 误判为半角片假名问题；[MicroWineManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/MicroWineManager.swift) 根据标题与目录字符智能区分 `zh_CN.UTF-8` 与 `ja_JP.UTF-8`。
- [x] **非零退出明确诊断**：子进程异常退出时直接通过 `Notice` 提示退出码、日志入口与一键切换 `Micro-Wine` 建议。

### 2. 弹窗、模态框与菜单栏交互重构
- [x] **菜单栏浮窗对齐 `LocalOCR`**：[StatusBarController.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/StatusBarController.swift) 移除按钮与 `hitTest -> nil` 的点击竞态，增加 `0.25s` 防重入保护、弹出即 `makeKeyAndOrderFront` 激活、触发前 `hidePopupImmediately()` 与原生右键上下文菜单。
- [x] **修复视图状态重绘丢失与阻塞文件面板**：将 `UninstallDialogModel`、`LibraryViewModel`、`GameCardHoverModel`、`SidebarRowHoverState` 全部转为 `@StateObject` + `ObservableObject`，并全面以非阻塞 `NSOpenPanel.begin` / `NSSavePanel.begin` 替代 `runModal()`。

### 3. 第四轮 QA 全部 P2 细节收口
- [x] **等高卡片对齐**：[LibraryView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LibraryView.swift) 统一 `GameCardView` 底边锚定与 `.frame(maxHeight: .infinity, alignment: .top)`。
- [x] **底部安全区避让与已退出会话清理**：[ContentView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/ContentView.swift) 使用 `.safeAreaInset(edge: .bottom)` 隔离底部悬浮会话胶囊，补充单条 `×` 关闭与批量 `Clear` 按钮。
- [x] **内置 `Install Log` 面板**：[LogViewerSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LogViewerSheet.swift) 新增内置深色只读 `InstallLogSheet`（支持刷新、复制、Finder 定位）。
