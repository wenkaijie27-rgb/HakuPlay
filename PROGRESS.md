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
| **Phase 6** | **LocalOCR 级定制控制中心弹窗、设置中心、双语切换、向导与游戏增强 (`v0.6.0`)** | ✅ 已完成 | 完全可定制 2D 控制中心网格菜单栏弹窗与 WYSIWYG 设置工作室、独立 Settings 中心（实时同步菜单栏）、简体中文/English 实时双语切换、4 步首次启动引导向导、`0.5x–5.0x` 分数倍速 / 独立音量静音 / 全引擎存档快照 / 扩展修改器、可选 BYOS 游戏源与直链 URL 一键下载器 |
| **Phase 6.1** | **第七轮 QA 全项清零 & Apple MetalFX 硬件实时超分辨率 (`v0.6.1`)** | ✅ 已完成 | 自动热更新旧版 Demo 资源、彻底补齐配置/翻译/运行时/底部胶囊中英双语、极窄高度侧栏渐隐滚动隔离、配置滑块全宽对齐、RSS HTML 数字实体解码、设置页统一左中轴、快照浮层增高；新增 `HakuUpscaler` (`MTLFXSpatialScaler` + FidelityFX CAS 锐化 + Pixel 邻近) 与 WebRuntime 实时滤镜 |
| **Phase 7** | **无缝自动更新、本地持久签名、配置备份迁移与零门槛超清引擎重构 (`v0.7.0`)** | ✅ 已完成 | 对齐 LocalOCR 的本机钥匙串持久化签名（更新后保留录屏/辅助功能权限、消除 Gatekeeper 拦截）、12h 自动检查与原地原子自更新（支持关闭自动更新）、JSON 配置导出/换机恢复备份（默认剥离 API Key）、以及去术语化「智能自动 / 高清立绘与文字 / 复古像素」超清引擎（1:1 锁定 Retina 像素、超过 2× 自动双级 MetalFX 级联、Intel GPU 纯 Metal FSR 1.0 EASU+RCAS、SCStream 事件驱动 0% 静止功耗） |
| **Phase 8A (Batch 1)** | **LocalOCR 质感对齐：Apple TV 3D 视差、外观切换与全站交互大修 (`v0.8.0`)** | ✅ 已完成 | 移植 LocalOCR 同源 `AppleTVParallaxButton`/`Surface` + `ParallaxWindowGuard` 防卡滞与 `macOSScrollGutter`；新增「跟随系统（默认）/ 浅色 / 深色」全局外观切换与三档悬停动效实时预览；严格校准 Apple TV 3D 视差仅用于独立单动作按钮瓷贴（多控制游戏卡/列表保持沉稳静止）；重做运行时管理中心「✓ 已安装 + `⋯` 更多菜单」；重做 `超清视口` 真开关状态机与跨游戏状态重置；浅色模式微对比度与极窄边栏精修 |
| **Phase 8B (Batch 2)** | **实时性能遥测（FPS / RAM / CPU / GPU）与控制中心拖拽钉选菜单栏 (`v0.8.0`)** | ✅ 已完成 | 新增 [GameTelemetryModels.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Telemetry/GameTelemetryModels.swift) 与 [GameTelemetryMonitor.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Telemetry/GameTelemetryMonitor.swift)（Darwin `<libproc.h>` 进程树 RAM/CPU + `IOKit` `IOAccelerator` GPU + WebRuntime `rAF` / `SCStream` FPS，闲时 0% 开销）；新增 6 个弹窗瓷贴（含 30 采样 Sparkline 折线图）及游戏级 Apple Metal HUD (`MTL_HUD_ENABLED`)；工作室顶部 1:1 仿真菜单栏拖放条 + 多 `NSStatusItem` 独立钉选（默认仅游戏运行时显示） |
| **Phase 9 (Stage P1)** | **Playfolio 品牌升级、单窗渲染重构与多引擎双游戏基线收口 (`0.9.1 build 16`)** | ✅ 已完成 | 品牌升级为 **Playfolio / Playfolio Lite** + Classic V7 图标（保留原 Bundle ID 无损继承）；彻底清除旧 ScreenCaptureKit 副窗超分，落地单窗等比自由缩放、4pt 边缘防误点、`syncWindowColorSpace` 保色、`HakuSurfaceGate` 稳态重叠、黑屏纹理自愈、SHM v2（160B）三模式画面增强（`原画 / 自动增强 / 像素画` + 处理上限）与 13 项控制布局编辑器；完成 G4 187.5 ms 周期定位（OGG 补缓冲锁等待）；Stage P1 修复切后台 FPS 滞留、GDI/OpenGL `HakuOriginal` 回执、WebGL2 `3840×3200` 比例上限及 `NodeShimScript` `origCAF` JS 异常，通过 92 项单测及 OpenGL+GDI 双游戏并发/`WKWebView` 实机回归并收敛本地基线提交 |
| **Phase 10 (Stage P2)** | **分层游戏级高级覆盖与 Wine 容器防污染隔离 (`0.9.1 build 17`)** | ✅ 已完成 | 新增 [GameLaunchOverrides.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/GameLaunchOverrides.swift) 实现四层配置继承与纯函数解析器（`产品默认 → 全局组件默认 → 游戏 UUID 覆盖 → 本次会话`）；升级 [MicroWineManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/MicroWineManager.swift) 只读容器巡检、同名 `.exe` 防冲突、确定性 `game-<UUID>` 锁定、注册表差异自动隔离、`cloneDefaultPrefixIfPossible` 防误删与热拷贝保护、增量 `regedit` 同步、精确 `dinput` 判定与进程级 `DXMT_CONFIG`；[RuntimeLauncher.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Runtime/RuntimeLauncher.swift) 贯通 EasyRPG / mkxp-z / ONScripter / Ruffle / Ren'Py / NW.js 已验证参数；[SettingsBackupCodec.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Settings/SettingsBackupCodec.swift) 实现 UUID 优先 + 跨设备唯一标题回退；[GameInspectorSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/GameInspectorSheet.swift) 改为无壳空间安全参数数组编辑、画面增强覆盖及容器防污染卡片；98 项单测与真实 Wine A/B 双前缀 `regedit` 隔离验证全过 |
| **Phase 11 (Stage P3)** | **音频实时线程加固、RCAS 评估修复、DXMT MetalFX 交换链互斥与跨设备能力 (`0.9.1 build 18`)** | ✅ 已完成 | `HakuCompanion.m` CoreAudio 渲染回调改写为无锁原子快路径并消除硬编码 `2.0` 缩放因子（跨屏 1×/2× 实时同步重发原画遥测）；`GameInspectorSheet.swift` 增补 RGSS3 OGG Rosetta 2 解码锁提示（推荐无 Win DLL 游戏切原生 `mkxp-z`）；修复 `NodeShimScript.swift` WebGL2 RCAS 符号反转 bug（`4.0 * (1.0 - mn)`），离屏实测原生 `hakuFSR1RCAS` 后因存在轻微平色漂移与光晕（`flat_max=3`, `halo_p99=10.75`）依数据门槛保留现行 `hakuFSR1EASU + hakuReconstruct`；新增 `DXMTMetalFXSwapchainMode` 与 `DXMTConfigInspection`（按 `DXMT_CONFIG > Playfolio 设置 > 游戏 dxmt.conf` 优先级自动暂停外层窗口增强防止双重缩放）；扩展 `MetalFXCapability` 硬件内存/GPU/纹理能力元数据 |
| **Phase 12 (Stage P4)** | **便携存档归档、BYOS 社区订阅安全合并与菜单栏弹窗可读性打磨 (`0.9.1 build 19`)** | ✅ 已完成 | 新增 [SaveArchiveCodec.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Library/SaveArchiveCodec.swift) 实现 `.playfolio-save.zip` 导出/只读校验（拒绝符号链接逃逸）/导入（替换前自动备份快照或仅存为新快照，无损合并历史快照）；扩展 [MToolDictionary.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Translation/MToolDictionary.swift) 并新增 [CommunityFeedManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Discovery/CommunityFeedManager.swift) 支持零默认地址 BYOS 社区词典与兼容配方只读预览、过滤不安全字段（DLL/参数/环境变量/路径）与冲突安全合并；打磨 [StatusPopoverView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/StatusPopoverView.swift) 深/浅液态玻璃对比度衬底、文字可读性与勾选/无障碍选中态 |

---

## Phase 8 详细完成清单（当前版本 `v0.8.0`）

- [x] **LocalOCR 质感对齐与全局外观模式**：[AppearanceModels.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/AppearanceModels.swift)、[AppearanceManager.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/AppearanceManager.swift)、[ParallaxSurface.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/ParallaxSurface.swift) 与 [MacOSScrollGutter.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/MacOSScrollGutter.swift) 支持「跟随系统（默认）/ 浅色 / 深色」即时切换、`Apple TV 3D 视差 / 液态玻璃高亮 / 无动效` 三档动效实时预览，并严格限定 Apple TV 3D 视差仅作用于单动作瓷贴（[StatusPopoverView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/StatusPopoverView.swift)、[LibraryView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LibraryView.swift)）。
- [x] **全站交互降噪与超清视口真开关闭环**：[RuntimeManagerView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/RuntimeManagerView.swift) 已安装模块改为克制绿色 `✓ 已安装` + `⋯` 更多菜单；[ContentView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/ContentView.swift) 语境化顶栏隐藏非适用导入按钮、点击左下角 `菜单栏后台常驻` 直达外观定制；[AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 与 [MetalFXUpscalerWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/MetalFXUpscalerWindowController.swift) 实现录屏权限前置校验、双向开启/关闭与跨游戏状态重置。
- [x] **原生游戏实时性能遥测 (`GameTelemetryMonitor`)**：1Hz 采集游戏及 `Micro-Wine`/`WebKit` 子进程树物理内存 (`ri_phys_footprint`)、多核 CPU 利用率、Apple `IOAccelerator` GPU 负载与显存占用，结合 [NodeShimScript.swift](file:///Users/wenkaijie/HY/Sources/HakuWebRuntime/NodeShimScript.swift) (`rAF`) 和 [WindowCaptureStream.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/WindowCaptureStream.swift) (`SCStream`) 统计实时 FPS（闲时自动休眠 0% 占用）；[GameInspectorSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/GameInspectorSheet.swift) 新增 `MTL_HUD_ENABLED` 原生 Metal HUD 开关。
- [x] **Control Center 式拖拽固定到 macOS 菜单栏**：[PopoverWidgetModels.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/PopoverWidgetModels.swift)、[PopoverWidgetChrome.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/PopoverWidgetChrome.swift)、[SettingsView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/SettingsView.swift) 与 [StatusBarController.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/StatusBarController.swift) 提供工作室内 1:1 仿真菜单栏拖放条与图钉一键钉选，支持将 `FPS` / `RAM` / `CPU` / `GPU` / `性能总览条` / `Local OCR` / `超清视口` / `一键静音` 独立钉选为原生等宽数字 `NSStatusItem`（默认仅在游戏运行时展示性能指标，配置同步支持 JSON 导出迁移）。

---

## Phase 7 详细完成清单（当前版本 `v0.7.0`）

- [x] **LocalOCR 级本地持久代码签名 (`LocalSigningManager`)**：[LocalSigningManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Update/LocalSigningManager.swift) 与 [build-app.sh](file:///Users/wenkaijie/HY/scripts/build-app.sh) 在 `login.keychain-db` 创建并信任 `HakuPlay Local Dev` 代码签名身份，在设置中心与引导向导中显示实时签名状态并支持一键启用；从此自动更新覆盖不会重置「屏幕录制」或「辅助功能」权限。
- [x] **无缝后台自动更新 (`AppUpdateManager`)**：[AppUpdateManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Update/AppUpdateManager.swift) 每 12 小时自动检查 GitHub Releases 最新版本（区分 Apple Silicon `.zip` 与 Intel Lite `.zip`，可在设置中随时勾选退出自动检查/下载），下载解包后自动清除 quarantine 并写入同一持久签名，点击一次「立即重启完成更新」即可原子替换重启。
- [x] **设置备份导出与换机恢复 (`SettingsBackupCodec`)**：[SettingsBackupCodec.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Settings/SettingsBackupCodec.swift) 与 [AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 支持将语言、菜单栏弹窗 2D 网格布局、倍速/音量策略、超清增强偏好、BYOS 源、AI 翻译配置与游戏兼容配方导出为 JSON 备份（默认剔除敏感 API Key），换机时一键恢复并保留本地密钥。
- [x] **零门槛超清画质增强全面重构 (`HakuUpscaler` & `UpscalePlanner`)**：[UpscaleSettings.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/UpscaleSettings.swift)、[MetalFXEngine.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/MetalFXEngine.swift)、[WindowCaptureStream.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/WindowCaptureStream.swift) 与 [MetalFXUpscalerWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/MetalFXUpscalerWindowController.swift) 合并冗余术语选项为统一「开启开关 + 3 档直观画面风格（`智能自动` / `高清立绘与文字` / `复古像素风格`）+ 3 档真实视口尺寸（`原尺寸超清` / `大窗 1.5×` / `全屏超清`）」；实现 `MTKView` 事件驱动渲染（静止对白 ~0% GPU）、1:1 Retina `drawableSize` 输出、>2× 自动两级 MetalFX 级联、Intel GPU 纯 Metal **AMD FSR 1.0 EASU + RCAS** 以及鼠标+键盘双向穿透转发。
- [x] **v0.7.0 第八轮 QA 全项清零 + 外置游戏实机超分自动附加修复**：[AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 与 [WindowCaptureStream.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/WindowCaptureStream.swift) 为 `Micro-Wine`/外置引擎增加启动窗口指纹追踪与自动附加超清视口；默认视口提升为 `大窗 1.5×`，RGSS / KiriKiri2 (`≤640×480`) 不再误入像素模式而正常走硬件 MetalFX + RCAS（新增「对比原画」实时切换开关）；补齐 [OCROverlayWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuOCR/OCROverlayWindowController.swift)、[LogViewerSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LogViewerSheet.swift)、[LibraryView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/LibraryView.swift)、[GameInspectorSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/GameInspectorSheet.swift) 与 [RuntimeManagerView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/RuntimeManagerView.swift) 100% 双语覆盖；修复控制中心卡片拖拽换位命中区、WKWebView 胶囊停止按钮、设置页顶部绿色反馈条、菜单原生 `✓` 勾选态及极窄屏 `macOS 27` 防截断。
- [x] **v0.7.0 第九轮 QA (9.5/10) 全项收口 & GitHub Release 发布**：修复多显示器下独立超清视口在自动附加或点击预设尺寸时漂移回主屏的 P1 问题（[MetalFXUpscalerWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/MetalFXUpscalerWindowController.swift) 改用游戏所在屏与当前窗口屏精准居中）；将 ScreenCaptureKit 断连/关窗错误（[WindowCaptureStream.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/WindowCaptureStream.swift)）、GitHub API `403`/`429`/`404` 限流提示（[AppUpdateManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Update/AppUpdateManager.swift)）与存档快照自动备注/时间区域格式（[SaveSnapshotManager.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Library/SaveSnapshotManager.swift)）完整中文化；降低 [PopoverWidgetChrome.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/PopoverWidgetChrome.swift) 同行 1×1 卡片左右短距拖拽换位阈值（约 25% 滑入即换位且带动画防抖回滞）；完成 `v0.7.0` 双架构 Release 打包并推送至 GitHub Releases。

---

## Phase 6.1 详细完成清单（当前版本 `v0.6.1`）

- [x] **Apple MetalFX 空间超分辨率引擎 (`HakuUpscaler`)**：[MetalFXEngine.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/MetalFXEngine.swift)、[WindowCaptureStream.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/WindowCaptureStream.swift) 与 [MetalFXUpscalerWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuUpscaler/MetalFXUpscalerWindowController.swift) 通过 `ScreenCaptureKit` 零拷贝采集低分辨率游戏窗口，调用硬件 `MTLFXSpatialScaler` + 运行时编译 Metal CAS 锐化 / Pixel 邻近着色器实时超分至 1.5x–3.0x（最高 4K），支持点击穿透转发与 `⌥⌘U` 全局呼出。
- [x] **WebRuntime 原生实时超分滤镜**：[NodeShimScript.swift](file:///Users/wenkaijie/HY/Sources/HakuWebRuntime/NodeShimScript.swift) 与 [WebGameWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuWebRuntime/WebGameWindowController.swift) 新增内置 SVG CAS 立绘文字锐化与 Pixel Art 邻近滤镜（重启/重载自动同步）及一键跳转 MetalFX 窗口入口。
- [x] **QA 第七轮 P1/P2 全项修补**：[DemoGameBuilder.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Demo/DemoGameBuilder.swift) 与 [AppState.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/AppState.swift) 启动自动检测升级旧版 Demo 资源；[GameInspectorSheet.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/GameInspectorSheet.swift)、[RuntimeManagerView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/RuntimeManagerView.swift)、[TranslationSettingsView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/TranslationSettingsView.swift) 与 [ContentView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/ContentView.swift) 完成 100% 简体中文/英文覆盖、滑块全宽、最小高度侧栏防裁切与快照浮层高度扩容；[GameSourceCatalog.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Discovery/GameSourceCatalog.swift) 完整解码 `&#039;`/`&#x27;` 等 HTML 数字实体；[SettingsView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/SettingsView.swift) 统一设置页视觉左中轴。

---

## Phase 6 详细完成清单（当前版本 `v0.6.0`）

- [x] **LocalOCR 同款可定制控制中心弹窗 & WYSIWYG 工作室**：[ResizablePopupPanel.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/ResizablePopupPanel.swift)、[PopoverWidgetChrome.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/UI/PopoverWidgetChrome.swift)、[PopoverWidgetModels.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Models/PopoverWidgetModels.swift) 与 [StatusPopoverView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/StatusPopoverView.swift) 实现 3–6 列自适应 2D 网格、10 个控制中心组件自由拖拽排布/角弧调跨度/边缘拖放改尺寸，并与顶部菜单栏浮窗 100% 同源实时同步。
- [x] **独立 Settings 中心 & 实时双语切换 (`L10n`)**：[SettingsView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/SettingsView.swift)、[AppSettings.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Settings/AppSettings.swift) 与 [L10n.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Localization/L10n.swift) 提供 `跟随系统 / 简体中文 / English` 实时零重启切换、常驻生命周期开关、Popover 定制工作室及默认游戏增强策略；`⌘,` 直达设置中心。
- [x] **4 步首次启动引导向导**：[OnboardingView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/OnboardingView.swift) 引导新用户选择界面语言、了解 Tier 1/2/3 架构与 MTool / Local OCR / 倍速工具，并提供 Demo / 导入 / 弹窗定制一键直达（可在设置中随时重开）。
- [x] **游戏内增强工具箱（倍速 / 音量 / 存档快照 / 扩展 Trainer）**：[NodeShimScript.swift](file:///Users/wenkaijie/HY/Sources/HakuWebRuntime/NodeShimScript.swift) 与 [WebGameWindowController.swift](file:///Users/wenkaijie/HY/Sources/HakuWebRuntime/WebGameWindowController.swift) 支持 `0.5x–5.0x` 分数倍速（含 `1.2x` / `1.5x` / `2.0x` 快捷预设）、Web Audio 与 `<audio>/<video>` 独立音量静音控制、`SaveSnapshotManager` 跨引擎存档快照时间线，以及 Trainer 满状态治愈与穿墙开关（修改前自动备份快照）。
- [x] **BYOS 游戏源发现与直链 URL 一键下载**：[GameSourceCatalog.swift](file:///Users/wenkaijie/HY/Sources/HakuCore/Discovery/GameSourceCatalog.swift) 与 [DiscoverGamesView.swift](file:///Users/wenkaijie/HY/Sources/HakuPlay/Views/DiscoverGamesView.swift) 默认零开启任何外部源，按需支持 itch.io 免费 RSS、Freem! / NovelGame.jp / PLiCy 入口、自定义 RSS/JSON 源及 `.zip/.7z/.rar/.swf/.exe` 直链高速下载解压即玩。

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

## 下一步行动（后续规划 · Phase 7 预览）

1. **CoreAudio 进程级音量控制（Tier 1/2/3 子进程）**：探索 macOS 26/27 `AudioHardwareCreateProcessTap` / Process Tap API，将独立静音与音量滑块从 WebRuntime 延伸至 Micro-Wine、Ren'Py、EasyRPG 与 mkxp-z 外部进程。
2. **存档云同步 / 本地备份归档导出**：支持一键将单款或多款游戏的隔离存档与快照导出为可迁移 `.haku-save.zip` 便携归档包。
3. **社区词典与兼容配方直连索引**：支持从 GitHub/自定义只读索引导入开源社区 MTool 词典与兼容预设方案。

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
