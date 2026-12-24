# Playfolio — macOS 原生全能 PC / 同人游戏与视觉小说启动器

[![macOS](https://img.shields.io/badge/macOS-27%20Apple%20Silicon%20%7C%2026%20Intel-black?logo=apple)](https://developer.apple.com)
[![Swift](https://img.shields.io/badge/Swift-6.2%2B%20SwiftUI-F05138?logo=swift)](https://swift.org)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/wenkaijie27-rgb/HakuPlay)](https://github.com/wenkaijie27-rgb/HakuPlay/releases)

**Playfolio** 是 macOS 上的原生多引擎游戏与视觉小说启动器（原名 **HakuPlay**），基于 Swift 6 + SwiftUI + AppKit + Metal / MetalFX + 通用 Objective-C Companion 动态库构建。支持在单个应用内统一管理本地游戏、按需隔离安装运行时、无损独立存档与快照迁移，并提供翻译、独立音量/静音、倍速、单窗等比画面增强与实时性能遥测。

## 下载安装与旧版升级

以下为 `v0.9.6` 目标双架构发布产物说明（发布包由 `./scripts/package-release.sh` 生成，请前往 [GitHub Releases](https://github.com/wenkaijie27-rgb/HakuPlay/releases) 获取正式已发布版本及随附 `SHA256SUMS.txt`）：

| 应用 | 平台要求 | 安装包 |
|---|---|---|
| **Playfolio** | Apple Silicon，macOS 27+ | `Playfolio-0.9.6-arm64-macOS27.dmg` / `.zip` |
| **Playfolio Lite** | Intel (`x86_64`)，macOS 26+ | `Playfolio-Lite-0.9.6-x86_64-macOS26.dmg` / `.zip` |

升级说明：
- 升级前请保存游戏进度并退出运行中的游戏与旧版应用；在原设备、同一 macOS 用户下直接替换或打开新版即可。
- **无损继承数据**：游戏库、已导入游戏、运行时、Wine 容器、隔离存档与配置继续使用 `~/Library/Application Support/HakuPlay/`，无需搬移或重命名。
- **保留原有标识**：标准版与 Lite 版各自沿用原有 Bundle ID、设置域与本地持久签名身份（`HakuPlay Local Dev`）。首次从 ad-hoc 公开包覆盖安装时，macOS 可能需重新确认屏幕录制/辅助功能权限。
- **配置备份 vs 存档备份**：JSON 设置备份迁移选项与游戏兼容配方（默认剥离 API Key）；游戏存档请使用新增的 **`.playfolio-save.zip` 便携存档归档**（或单独备份数据目录）。

## 核心特性（`v0.9.6`）

### 0. Phase 15A–15D 全新能力
- **macOS 27.3 Liquid Glass 与严格 HIG 分层**：独立侧栏设置窗口（`⌘,`）、原生开关、`ⓘ` 说明气泡、分页面精准重置（双选项弹窗，均支持 `⌘Z` 撤回）、中英双语顶部菜单栏（含 `⌥⌘U` 检查更新、`⇧⌘F` 搜索设置、`工具 → 原生游戏汉化工坊 / AI 排障助手` 等）。主窗口、设置窗口与开发者配置职责彻底分离，零页面重复。
- **零模型在线实时翻译与无边框单层玻璃侧边译窗（`⇧⌘T`）**：内置 Apple 原生 `Translation.framework`（复用系统语言包）+ Google 在线（0 MB 占用）+ 可选自定义 OpenAI 兼容接口，零模型捆绑。侧边实时翻译窗采用单层无边框 `NSGlassEffectView`（无双重描边、无孤立交通灯），绑定目标窗口后自动切焦并共进退，默认全窗识别 + 1 键游戏窗内直接框选（随缩放同步）+ 显式刷新按钮 + 立即清除旧译文与内联重试。
- **原生游戏汉化工坊（Wave-1 + Wave-2）**：
  - 首批 + 第二波覆盖：**RPG Maker MV / MZ**（保留 `note` 不动、合并 `401`/`405` 与 `101` 说话人）、**RPG Maker XP / VX / VX Ace（RGSS）**（纯 Swift 无损 Ruby Marshal 4.8 编解码）、**RPG Maker 2000 / 2003（EasyRPG）**（写入 `Language/<lang>/` 标准 `.po` 与 `meta.ini`，不改原版二进制）、**KiriKiri2 / KiriKiriZ**（明文 `.ks` 跳过 `[iscript]` 块、未加密 `.xp3` 克隆生成 UTF-16LE `patch.xp3`）、**Ren'Py**、**TyranoScript**、**ONScripter**（UTF-16/UTF-8/Shift-JIS/GBK）与 **HTML5 / JSON 语言包**。
  - 上下文保留 `.playfolio-tl.md` 导出、自动术语表与智能分卷、专属翻译提示词、控制符完整性校验、APFS 写时复制无损副本回导（默认托管至 `TranslatedGames/`，原游戏目录全程只读）。
  - 对加密封包（`.rgssad`/`.rgss2a`/`.rgss3a`/`.tpm`/加密 `.xp3`）与编译型引擎（Unity / Wolf RPG / SiglusEngine / Unreal / BGI / Flash）诚实提示，并提供 1 键「打开侧边实时翻译窗 (`⇧⌘T`)」回退入口。
- **3 步 AI 排障助手与按游戏日志自动清理**：
  - 主窗口「AI 与翻译工作台 → AI 排障助手」按游戏严格去重选择，仅列该游戏带本地时间戳的运行日志，正确区分「正常退出 / 手动停止 / 异常退出」并内置查看原文、Finder 定位与单条删除；内置 **8 个常见症状快捷标签** + 自由描述框，脱敏后置顶写入全部 3 套 Prompt 模板；支持 `playfolio-fix.json` 安全白名单 Diff 与 `⌘Z` 撤回。
  - 设置页「高级 → 开发者与日志」集中管理诊断日志目录与三重自动清理（默认 **每款游戏 10 条 / 14 天自动过期 / 单条上限 5 MB**，均可手动调整、清理过期或二次确认清空全部）、本地只读 MCP 服务（默认关闭）、单游戏自定义环境变量/UserJS 开关、本地源码仓库路径与只读 `--cli` 参考。

### 1. Phase 13.4–14D 兼容与基础能力
- **HakuWebRuntime 系统性兼容大修**：同源 `haku-game://game/__haku_shim__.js` 彻底消除 `"Script error."` 匿名脱敏、修复 MV/MZ 启动期 `$gameParty === null` 崩溃、支持 `/save/` 虚拟路径、`.ogg`↔`.m4a` 双向音频回退、大文件分块编解码与无 `runModal()` `WKUIDelegate`；消除 Intel 主线程布局风暴并停止向 NW.js 注入伴生 dylib。
- **全设置实时搜索、全局 Undo/Redo 与可撤回一键重置**：中英文多关键词检索并**原地直接修改**；50 步事务型撤回/重做（`⌘Z` / `⇧⌘Z`，滑块连续拖动自动合并，文本框内自动让位）；恢复本页/全部默认设置带确认弹窗、自动保留最近 10 份检查点且依然支持 `⌘Z` 撤回。
- **分级高级引擎默认与真并发隔离**：`引擎高级默认`（9 引擎可视化默认参数 + 游戏级三态覆盖 + `customEnvironment` + `Resolved Launch Preview`）常驻设置侧栏；`mkxp-z`（APFS CoW 独立代理与 `mkxp.json`）与 `NW.js`（独立 `--user-data-dir`）实现真多开零竞态。
- **更新抗限流与 `.p12` 跨机签名证书迁移**：GitHub Releases ETag `304` 缓存与 `403`/`429` 跳转回退；重签失败中止更新绝不静默降级临时签名；支持加密 `.p12` 导出/导入，多台 Mac 共享同一持久签名身份免重授 TCC 权限。

### 1. 单窗等比缩放与三模式画面增强（Metal / MetalFX / WebGL2）
- **单窗等比自由缩放**：彻底移除旧版 ScreenCaptureKit 副窗录屏超分方案，通过零拷贝 `IOSurface → Metal` 在原游戏窗口内直接实现等比缩放与 4pt 边缘拖拽防误点保护，支持 `syncWindowColorSpace` 色彩空间保真与纹理失效黑屏自愈。
- **三模式画面增强（默认原画）**：提供 **`原画` / `自动增强` / `像素画`** 及可选处理宽度上限（跟随窗口 / `1280` / `1920` / `2560`），原生路径优先走单级 MetalFX 空间缩放（不支持 MetalFX 的设备自动回退 `FSR 1.0 EASU + hakuReconstruct`），支持 **`设为本游戏默认`**。
- **WebGL2 RCAS 修复与 DXMT MetalFX 互斥**：修复 WebRuntime `fsCrisp` RCAS 分母符号问题（平色零漂移、边缘清晰锐化）；支持为 D3D10/11 游戏配置 **DXMT MetalFX 交换链超分（`1.5×` / `2.0×`）**，启用后（含 `DXMT_CONFIG` 或游戏目录 `dxmt.conf`）自动暂停外层窗口增强以避免双重缩放。
- **跨设备能力驱动**：基于 `MTLDevice` 运行时属性探测（统一内存 / 集显 / 独显、推荐工作集、最大纹理尺寸）与实时 `NSScreen` `1×`/`2×` 缩放因子同步，无任何特定机型硬编码。

### 2. 四层配置继承与 Micro-Wine 容器防污染
- **四层解析器（`GameLaunchConfigResolver`）**：`产品默认 → 全局组件默认 → 游戏 UUID 覆盖 → 本次会话`，在设置与游戏检查器间统一来源标记与「恢复继承」。
- **空间安全参数数组编辑器**：逐项编辑启动参数数组（不经 Shell 拆分，保留引号内空格），并按后端开放已验证参数（EasyRPG、mkxp-z、ONScripter-Yuri、Ruffle、Ren'Py `RENPY_RENDERER`、NW.js `--disable-gpu`）。
- **Micro-Wine 容器防污染隔离**：
  - 只读巡检容器归属、同名 `.exe` 冲突预警、双容器存档分支提示（绝不自动覆盖或合并）；
  - 存在注册表差异/冲突/独立偏好时确定性锁定 `game-<UUID>`，拒绝热拷贝运行中 `default` 及误删非空目录；
  - 增量 `regedit` 差异同步、精确 `dinput`/`dinput8` 判定与 `MouseWarpOverride` 无效提醒、进程级 `DXMT_CONFIG` 注入；
  - RGSS3 + Rosetta 2 音频提示：对不依赖 Windows 专属 DLL 的游戏，引导切至原生 `mkxp-z`（`arm64 + Metal`）以规避 `RGSS300.dll` 约 187 ms 解码锁并完整保留 `LOOPSTART`/`LOOPLENGTH` 循环点。

### 3. 便携存档与快照归档（`.playfolio-save.zip`）
- 按游戏一键导出隔离存档与历史快照（含 `manifest.json` 校验信息）。
- 导入前只读校验并**拒绝逃逸符号链接与路径穿越**，提示来源 UUID / 引擎差异。
- 提供两种安全模式：**替换当前存档（自动创建安全备份快照并无损合并非冲突历史快照）** 与 **仅导入为新快照（不改动当前存档）**。

### 4. BYOS 社区 MTool 词典与兼容配方订阅（只读预览 + 安全合并）
- 严格零内置第三方链接，支持添加自选 `https://` 或本地 JSON 订阅源，随配置备份迁移。
- **MTool 词典合并预览**：展示新增 / 冲突 / 相同条数及冲突样本，默认 **`仅补充缺失词条`**（可选覆盖冲突词条）。
- **兼容配方安全过滤**：仅在引擎与标题唯一无歧义时匹配游戏，**强制剔除并告警** `dllOverrides`、`customArguments`、`env`、`executablePath`、`rootPath`、`command`、`shell`、`dxmtConfigOverride` 等不安全字段。

### 5. LocalOCR 级外观体验、控制中心弹窗与实时遥测
- **深/浅液态玻璃可读性打磨**：默认跟随系统，浅/深模式自适应对比度衬底、色阶加深与高对比度激活态，全部单选/菜单项提供可见勾选与辅助功能状态。
- **Control Center 弹窗工作室与菜单栏钉选**：16 个组件自由拖拽布局与尺寸调整，支持将 `FPS` / `RAM` / `CPU` / `GPU` / `性能总览` / `Local OCR` / `超清开关` / `一键静音` 钉选至顶部菜单栏（默认仅在游戏运行时显示性能指标）。
- **无锁 CoreAudio 与精确遥测**：CoreAudio 渲染回调采用原子无锁快路径（支持逐游戏独立音量/静音与 `0.5×–5.0×` 变速）；切后台/停帧超 `1.5s–2.0s` 自动将滞留 FPS 归零。
- **13 项底栏与弹窗布局自定义**：自由配置底部运行状态条与菜单栏弹窗内的会话操作按钮。

### 6. 全引擎生态与本地 OCR / 翻译
- **内置 `HakuWebRuntime`（`WKWebView`）**：零拷贝并发静态服务、同步 `Node fs / path / nw` 垫片、RPG Maker MV/MZ / TyranoScript / Construct / HTML5、MTool 即时替换、扩展修改器与修改前自动快照。
- **Tier 1 / Tier 2 外部原生引擎**：`EasyRPG Player`、`mkxp-z`（纯 ASCII 代理目录）、`KirikiriSDL2`、`ONScripter-Yuri`、`Ruffle`、`Ren'Py SDK`、`NW.js`。
- **Tier 3 Micro-Wine (`CrossOver 23.7.1 wine32on64`) + DXMT**：自包含完整动态库、CJK 真字体注册表注入、`LaunchDiagnosticSheet` 智能诊断。
- **Local OCR（`⇧⌘T`）与 Runtime Governance**：多屏跟随取景框、`ScreenCaptureKit` + `Vision`、Ollama/OpenAI 兜底翻译、8 引擎在线版本巡检、安全卸载与内置安装日志。

---

## OpenGL 与 Metal 架构说明

- 已安装的 Tier 1/2 原生运行时（`EasyRPG Player`、`KirikiriSDL2`、`mkxp-z`、`Ruffle`）以及 `HakuMetalPresenter` 增强合成管线均直接运行在原生 **Metal / MetalFX** 上；`HakuWebRuntime` 运行在 WebKit WebGL2（底层 ANGLE → Metal）。
- `libHakuCompanion.dylib` 中的 OpenGL/CGL 钩子**仅用于拦截 WineD3D（DirectDraw / D3D9 / RGSS300.dll）与遗留 GL2 游戏输出**，通过零拷贝 `IOSurface` 桥接至 Metal，避免魔改 Wine。D3D10/11 游戏可启用 DXMT 走原生 Metal。

## 开源协议与 GPL 隔离边界

宿主应用与核心库（`HakuCore`、`HakuWebRuntime`、`HakuOCR`、`Playfolio`）全部采用 **MIT License** 开源。所有外部 GPL / LGPL / MPL 引擎均按需安装至 `~/Library/Application Support/HakuPlay/Runtimes/`，严格作为**独立隔离的子进程**运行。

## 开发者从源码构建

需要 macOS 26+ SDK 与 Swift 6.2+（支持 Xcode 或纯 CommandLineTools）：

```bash
git clone https://github.com/wenkaijie27-rgb/HakuPlay.git
cd HakuPlay

# 运行单元测试（含无损隔离检查与真实子进程 Companion 验证）
./scripts/test.sh --skip testLiveWineCrossoverInjectionProof

# 构建并持久签名 Apple Silicon（macOS 27）与 Intel Lite（macOS 26）应用包
./scripts/build-app.sh
./scripts/build-app.sh --lite-intel

# 构建公开 ad-hoc 发布包（DMG / ZIP / SHA256SUMS.txt 至 dist/release/）
./scripts/package-release.sh
```
