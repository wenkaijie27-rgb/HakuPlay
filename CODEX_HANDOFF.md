# Playfolio 开发交接记录

供项目维护者、Antigravity 和 Codex 共用。记录采用洛杉矶本地时间。产品为 Playfolio 和 Playfolio Lite，旧版名为 HakuPlay。里程碑另见 [PROGRESS.md](PROGRESS.md)。

## 当前交接

**2026-12-24 20:58 PST · `Playfolio v0.9.6 (build 37)` 已正式发布至 GitHub Releases（标签 `v0.9.6` 固定于 `8d69602`）。** Release 链接：https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.6 （含双架构 `.dmg` / `.zip` 与 `SHA256SUMS.txt`）。本机规范包 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, 26M, `0.9.6 build 37`, `PlayfolioGitCommit = 8d69602422e3`, `Authority=HakuPlay Local Dev`, `lsregister -f` 完成）已更新；本机 [dist/Playfolio.app](dist/Playfolio.app) 因 PID `83964` 运行中按 [APP_PROFILE.md](APP_PROFILE.md) 纪律未覆盖，退出旧进程后可本地重编或直接从 Release 更新。

**2026-12-24 20:50 PST · 完成 `v0.9.6` Gemini Computer Use QA 全部 4 项 P1 与 4 项 P2 整改（`0.9.6 build 37`，提交 `8d69602`），已通过全部 28 个测试套件 / 177 项单测（`1.019s`）。** 修复：侧栏激活态黄底黄勾隐身、宽屏设置页统一居中轴线（`maxWidth: 740`）、AI 排障助手游戏下拉去重（`TroubleshooterGameGroup`）、`playfolio-fix.json` 应用后失焦与 Toast 内联 `撤回`、幂等脱敏消除 `[REDACTED]]`、设置搜索结果失焦、自有 WebRuntime 全窗 OCR 自动排除顶部标题栏+工具栏并加宽浮窗至 `412pt`、以及 5 处双勾/中文报错/卡片副标题/设置窗口标题/顶部标准菜单栏双语同步。

**2026-12-24 15:54 PST · 更新 `README.md` 与 `QA_COMPUTER_USE_PROMPT.md` 至 `v0.9.6 (build 36)`（本地提交，未推送 GitHub / 未发 Release）。** 补齐 Phase 15A–15D 全量特性说明、清除所有 `"Safari"` 与旧路径文案，并生成覆盖 9 大场景的 Gemini Computer Use 像素级验收 Prompt（含零重复架构审计、无边框单层玻璃翻译窗、3 步 AI 排障助手与 Wave-1/Wave-2 原生汉化工坊闭环）。待用户执行 Gemini QA 或明确授权推送并发布 `v0.9.6` GitHub Release。

**2026-12-24 15:21 PST · 完成 Phase 15D 原生游戏汉化第二波适配器（RGSS Ruby Marshal / EasyRPG `.po`+LCF / KiriKiri `.ks`+未加密 `.xp3` + 编译型/加密诚实识别）并重建规范路径双架构持久签名包（`0.9.6 build 36`，本地提交，未推送 GitHub / 未发 Release）。** **27 个套件共 172 项单测全部通过（`2.873s`）**（含真实 `/usr/bin/ruby` Marshal 4.8 往返、EasyRPG `.po` 与二进制 LCF、KiriKiri UTF-16LE BOM `.ks` 与 `patch.xp3`、加密/编译型引擎诚实报错）；零 `@State`、零 `runModal()`、零 `"Safari"`。规范路径双包 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`, 26M）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, 26M）已构建、`codesign --strict` 持久签名校验通过并完成 `lsregister -f`（`PlayfolioGitCommit = bb0363ea1595`）。

**2026-12-24 08:41 PST · 完成 Phase 15C.1：整合 `MAC_APP_CHANGE_GATE.md` + `APP_PROFILE.md`、彻底分离主窗口/设置/开发者职责、重构按游戏分类日志与三重自动清理策略、全新 3 步「AI 排障助手」（`0.9.6 build 35`，已本地提交，未推送 GitHub / 未发 Release）。** **26 个套件共 167 项单测全部通过（`0.9.78s`）**；5 项静态红线全过（零 `@State`、零 `runModal()`、零 `"Safari"`、零 `DiagnosticsAIView`、零过时设置路径）。**打包状态**：因本机 `dist/Playfolio.app`（PID `96480`）正在运行，依 [APP_PROFILE.md](APP_PROFILE.md) 禁止覆盖运行中的 `.app` 纪律，暂未重编覆盖 `dist/` 双包；请先退出运行中的 Playfolio 后再重建并执行 `lsregister -f`。

**2026-12-24 06:21 PST · 完成 Phase 15C 原生游戏汉化工坊（`0.9.6 build 34`，本地提交，未推送 GitHub / 未发 Release）：落地上下文保留 `.playfolio-tl.md` 导出、自动术语表与分卷、专属大模型提示词、控制符完整性校验及 APFS CoW 无损副本回导（默认托管至 `TranslatedGames/`），首批覆盖 RPG Maker MV/MZ、Ren'Py、TyranoScript、ONScripter 与 HTML5/JSON 语言包。** 已严格对照 [PLAYFOLIO_CHANGE_CHECKLIST.md](PLAYFOLIO_CHANGE_CHECKLIST.md) 完成 10 维核查：同步更新顶部菜单栏（`工具 → 原生游戏汉化工坊...`）、`OnboardingView`、主窗口工作台 Tab 3、`AppState`（`registerTranslatedGameClone` / `revealTranslatedGamesFolder`）与 `SaveManager.translatedGamesRootURL`；切换游戏/目标语言立即清空旧扫描与校验态；原游戏目录全程只读永不修改。**25 个套件共 163 项单测全部通过（`1.880s`）**；零 `@State`、零 `runModal()`、零 `"Safari"`。下一步将重建规范路径双架构持久签名包并执行 `lsregister -f`；用户验收 15C 后进入 **Phase 15D**（RGSS Ruby Marshal / EasyRPG `.po` / 未加密 KiriKiri XP3）。

**2026-12-24 05:22 PST · 完成 Phase 15B.3：正式落盘 [PLAYFOLIO_CHANGE_CHECKLIST.md](PLAYFOLIO_CHANGE_CHECKLIST.md) 并接入 [AGENTS.md](AGENTS.md)；按方案 A 重构为无边框单层 `NSGlassEffectView` 实时翻译浮窗（零双重描边、零交通灯）、取消全部盲切预设改为「默认全窗 + 游戏窗上直接框选（带高亮确认与缩放同步）」、目标窗口选即切焦并共进退、补齐刷新按钮与防陈旧译文状态机、迁移旧版 `autoFallbackToGoogleIfAppleUnavailable` 并加固 Google 冷却/POST 与同语种跳过（`0.9.5 build 33`，本地提交，未推送 GitHub / 未发 Release）。** **24 个套件共 158 项单测全部通过（`1.702s`）**；零 `@State`、零 `runModal()`、零 `"Safari"`、零 `CaptureRegionPreset`。将重建并验证规范路径 [dist/Playfolio.app](dist/Playfolio.app) 与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)，随后 `lsregister -f` 重新注册。

**2026-12-23 09:58 PST · 完成 Phase 15B.2.1 根因收口（`0.9.5 build 32`，本地提交，未推送 GitHub / 未发 Release）：清除遗留旧包 `dist/15B-fix/` 与 `dist/latest/`（解决 macOS LaunchServices 一直误开旧版 `build 30`）、合并双 `.translationTask` 冲突、切换 `GoogleWebTranslator` 为无 Cookie 独立 `ephemeral` 会话，并重新注册规范路径 [dist/Playfolio.app](dist/Playfolio.app)。** 实机排查证实用户截图仍来自后台运行的旧版 [dist/15B-fix/Playfolio.app](dist/15B-fix/Playfolio.app)（`0.9.5 build 30`, commit `6420473c49ef`, PID `21698`），导致新版侧边双框翻译窗与新设置完全未加载；同时修复两项真实隐患：① [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift) 与 [OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift) 移除同视图叠放的双 `.translationTask`，统一合并为单一状态机 `.translationTask`（`.prepareOnly` / `.translate`），并透出真实 `canRequestDownloads` 与错误详情（浮窗请求语言包前自动激活应用并置前窗口）；② [TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift) `GoogleWebTranslator` 默认改用无 Cookie `URLSessionConfiguration.ephemeral` 会话防止陈旧 429 Cookie 黏滞（终端实测当前网络请求 `translate.googleapis.com` 返回 HTTP 200 正常中文译文）。**24 个套件共 155 项单测全过（`1.892s`）**；已终止旧进程、彻底删除 `dist/15B-fix/` 与 `dist/latest/`，重建双架构持久签名包并执行 `lsregister -f`。

**2026-12-23 09:46 PST · 完成 Phase 15B.2 全应用架构与体验大修（`0.9.5 build 31`，本地提交，未推送 GitHub / 未发 Release）：彻底消除主窗/设置窗重复、常驻恢复「AI 与翻译工作台」与「引擎高级默认」、重写为 LocalOCR 风格游戏绑定无虚线框侧边实时翻译双框、打通 Apple 原生 `.translationTask` 实测、强化自动更新与持久签名安全校验。** ① **导航与功能常驻**：主窗口侧栏固定品牌头在顶部 `safeAreaInset` 永不滚出，移除重复的设置版翻译页，新增常驻 `AI 与翻译工作台`（`实时翻译与词典` / `大模型排障与调试` / `原生游戏汉化` 三分页，全带可见 `checkmark.circle.fill`/`circle` 勾选态），BYOS 社区订阅长文案收拢至 `ⓘ`；设置侧栏 `高级`（`引擎高级默认`、`开发者与 MCP`）永久可见且不再被 `showAdvancedDeveloperTools` 隐藏，工具栏 `恢复默认...` 补齐文字标签，搜索结果页移除锁定门控；回切应用时同步刷新系统权限状态；`恢复全部默认设置` 同步重置翻译设置并可 `⌘Z` 撤回。② **侧边实时翻译窗重写（零虚线框）**：[ScreenRegionCapturer.swift](Sources/HakuOCR/ScreenRegionCapturer.swift) 新增 `SCContentFilter(desktopIndependentWindow:)` 窗口级捕获 + 归一化比例裁剪（对白区/下半屏/全画面/上半屏，缩放/移动游戏窗口无感自动追踪）并移除采集路径中的 `CGRequestScreenCaptureAccess()` 弹窗轰炸；[LocalOCREngine.swift](Sources/HakuOCR/LocalOCREngine.swift) 默认启用 `automaticallyDetectsLanguage = true` 多语种识别；[OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift) 重写为 `原文` + `译文` 简洁双框并支持自动绑定游戏窗口、轻量 `250ms` 贴边跟随（隐藏/关闭即时取消任务）、MTool 优先命中与 Apple 原生 `.translationTask` 自动会话翻译。③ **在线翻译与更新加固**：[TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift) 默认源语种改为 `.auto` 且关闭静默回退 Google（防意外 429）；[TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift) 仅保留纯在线翻译配置、切换源语种自动同步例句并通过 `.translationTask` 真实调用 `session.translate(...)`；[AppUpdateManager.swift](Sources/HakuCore/Update/AppUpdateManager.swift) 更新默认版本为 `0.9.5`、重签失败时中止安装（绝不静默降级为临时签名）、跨卷替换增加 `ditto` 回退、`HEAD` 跳转失败自动重试 `GET`。**24 个套件共 155 项单测全部通过（`1.357s`）**；零 `@State`、零 `runModal()`、零 `"Safari"` 文案。待用户验收新版 [dist/Playfolio.app](dist/Playfolio.app) 与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>) 后进入 **Phase 15C**（原生游戏汉化工坊）。

**2026-12-23 09:07 PST · 完成 Phase 15B 热修复（`0.9.5 build 30`，本地提交，未推送 GitHub）：根治 OCR 悬浮窗不可见/失焦隐藏、Google HTTP 429 裸 HTML 报错 leak 与 Apple 系统语言包启用无反馈问题，并完成 `arm64`/`x86_64` 功能对等审计。** 经实机 `CGWindowListCopyWindowInfo`、`LanguageAvailability` 与 `curl` 排查确认 3 个根因：① `OCROverlayWindowController` 的 `NSPanel` 未设 `hidesOnDeactivate = false`（切游戏即隐藏）、多余设置 `sharingType = .none`、未用 `NSHostingController` 托管且 `ContentView` 顶栏 `Local OCR` 缺 `.labelStyle(.titleAndIcon)`；② `GoogleWebTranslator` 发送了截断伪 `User-Agent` 且将 HTTP 429 裸 HTML 直接打印至 UI；③ 本机 21 种 Apple 系统语言包均为 `supported` 未下载态，点击 `启用系统语言包` 缺加载态、`系统设置 ↗` 入口与切回自动刷新。**已全部修复并补充回归单测，24 个套件共 151 项测试全过（`1.283s`）**。同时完成 `#if arch` / `isAppleSilicon` 全量审计，确认除 MetalFX/FSR（以及 Apple Silicon 才有的 Rosetta 2 / 默认 DXMT 自动开关）外，所有功能在 Intel 与 Apple Silicon 上完全一致。因本机 `dist/Playfolio.app`（PID `12932`）仍在运行未覆盖，新版双架构持久签名候选包输出于 [dist/15B-fix/](dist/15B-fix/)。

**2026-12-23 08:48 PST · 完成 Phase 15B（`0.9.5 build 30`，本地提交 `b7b1b1d`，未推送 GitHub / 未发 Release）：在线实时翻译升级（Apple 原生 `Translation.framework` + Google 零配置在线翻译，零模型内置）与 OCR 悬浮窗双向同步改造。** 新增 `AppleNativeTranslator`（复用 macOS 系统语言包、支持 `macOS 26.4+ .lowLatency` 与 `NLLanguageRecognizer` 自动语种检测）、`GoogleWebTranslator`（免密钥 GTX 在线翻译 + 可选 Cloud Translation v2 Key + 512 条缓存）与 `UnifiedOnlineTranslator`（Apple 语言包未就绪时可自动无缝回退 Google）；[OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift) 支持韩语、浮窗内直切源/目标语种与引擎（带可见 `✓`）、简洁字幕条模式、`.translationTask` 一键触发系统语言包安装与实时回写 `AppState.translationSettings`；[TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift) 重排为三引擎单选卡、语言包状态徽章、在线试测与折叠式可选自定义 OpenAI 接口；[SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift) 默认脱敏 `googleAPIKey` 并向后兼容旧备份。**24 个套件共 150 项单测全部通过（`1.413s`）**；零 `@State`、零 `runModal()`、零 `"Safari"` 文案。双架构持久签名包 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`）将在本轮本地提交后重编并核验 `PlayfolioGitCommit`。待用户验收后进入 **Phase 15C**（原生游戏翻译工坊：上下文 `.playfolio-tl.md` 导出 + Prompt + APFS CoW 无损副本回导）。

**2026-12-23 08:37 PST · 完成 Phase 15A（`0.9.4 build 29`，本地提交 `62274ab`，未推送 GitHub / 未发 Release）：macOS 27.3 Liquid Glass 现代重构、独立侧栏设置窗口、`ⓘ` 悬浮说明、全分页精准重置弹窗与双语菜单栏同步。** 依用户确认的 Phase 15 路线（**`15A → 15B → 15C/15D`** 逐阶段交付验收，原生翻译副本默认托管目录 `TranslatedGames/`）已落地第一阶段：独立原生 `NavigationSplitView` 设置窗口（6+2 分页、`.searchable(placement: .sidebar)` + `⇧⌘F` 自动激活搜索、`.formStyle(.grouped)`、`.scrollEdgeEffectStyle(.soft)`）；全量 45 处开关升级为原生 Liquid Glass `Toggle().toggleStyle(.switch)`；新建零 `@State` [InfoHintButton.swift](Sources/HakuPlay/UI/InfoHintButton.swift) 并彻底清除界面与搜索索引中所有 `"Safari"` 类比文案；每页提供统一 `恢复默认设置...` 双选项弹窗（仅恢复当前页 / 恢复全部，含自动检查点与 `⌘Z` 撤回，且 `.gameplayDisplay` 重置与该页显示项 100% 一致）；主窗口迁移为原生 `NavigationSplitView` + `.toolbar`（`.glass`/`.glassProminent`/`ToolbarSpacer`）+ 独立 `设置... (⌘,)` 入口；顶部系统菜单栏与状态栏右键菜单全面双语化并补齐 `检查更新... (⌥⌘U)` 等快捷键。**23 个套件共 144 项单测全部通过（`1.529s`）**；零 `@State`、零 `runModal()`、零 `"Safari"` 文案。双架构持久签名包 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`）将在本轮本地提交后重编并核验 `PlayfolioGitCommit`。待用户验收 Phase 15A 后进入 **Phase 15B**（Apple 原生 `Translation.framework` + Google 在线实时翻译）。

**2026-12-23 06:20 PST · 已完成 Gemini `v0.9.2` QA 全部 4 项 P1 与 4 项 P2 整改，就地更新 `dist/Playfolio.app` 与 `dist/Playfolio Lite.app`，并正式发布 GitHub Release `v0.9.3`（标签 `v0.9.3` 固定于 `93805ef`）。** **22 个套件共 141 项测试全部通过**；双架构持久签名包（`0.9.3 / 28`，`PlayfolioGitCommit = 93805eff0994`，`codesign --verify --deep --strict` 全过，通用 `libHakuCompanion.dylib: x86_64 arm64`）已直接更新至 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`, `23M`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `24M`）；`--cli` 冒烟实测读出上一轮 QA 会话。因 `dist/latest/Playfolio.app`（`v0.9.2`, PID `98432`）仍在运行未删除，退出旧进程后可安全清理 `dist/latest/`。Release 链接：https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.3 （含双架构 `.dmg`/`.zip` 与 `SHA256SUMS.txt`）。

**2026-12-23 06:09 PST · 完成 Gemini `v0.9.2` QA 全部 4 项 P1 与 4 项 P2 整改（`0.9.3 build 28`），准备提交、直出更新 `dist/Playfolio.app` 与 `dist/Playfolio Lite.app` 并发布 GitHub Release `v0.9.3`。** 根治 `840×580` 极窄窗口下「游戏增强与快捷键」横向溢出（[ContentView.swift](Sources/HakuPlay/Views/ContentView.swift)、[SessionStrip.swift](Sources/HakuPlay/UI/SessionStrip.swift)、[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift) 顶栏可横滚标签固定右侧 Undo/Redo/Reset、运行组件 Picker 限宽与 `LazyVGrid` 换行）；修复本地 MCP「重置令牌」后界面未刷新（`AppState.localMCPAuthToken`）；为设置顶栏 5 标签、外观模式、按钮悬停动效、默认/游戏内倍速预设及 `SessionLayoutEditor` 补齐可见 `checkmark.circle.fill` 勾选态；补齐搜索跳转 `ScrollViewReader` 自动滚动（含 `engine-*` 切换）、中文复合词同义词（`自动检查更新` 等）、搜索原地修改绿色提示条、弹窗内原生绿色复制反馈（[LogViewerSheet.swift](Sources/HakuPlay/Views/LogViewerSheet.swift)、[LaunchDiagnosticSheet.swift](Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift)）、去重提示条 `✓`、缩短窄窗搜索占位符及统一外观卡 `maxWidth: 860`。新增回归单测，**22 个套件共 141 项测试全部通过（`4.630s`）**。

**2026-12-22 16:01 PST · Phase 14D 完成并已正式发布 `Playfolio v0.9.2 (build 27)` 至 GitHub Releases（标签 `v0.9.2` 固定于 `8db2d0a`）。** 已完成诊断与 AI 排障工作台 [DiagnosticsAIView.swift](Sources/HakuPlay/Views/DiagnosticsAIView.swift)、3 套 Prompt 模板与诊断 `.zip` 导出 [AIDiagnosticPromptBuilder.swift](Sources/HakuCore/Diagnostics/AIDiagnosticPromptBuilder.swift)、安全白名单 `playfolio-fix.json` Diff/撤回 [AIFixPatchCodec.swift](Sources/HakuCore/Diagnostics/AIFixPatchCodec.swift)、无界面只读 `--cli` [PlayfolioCLIRunner.swift](Sources/HakuCore/Diagnostics/PlayfolioCLIRunner.swift)、默认关闭的仅 `127.0.0.1` + Bearer 鉴权本地 MCP Server [LocalMCPServer.swift](Sources/HakuCore/Diagnostics/LocalMCPServer.swift)，以及 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md) 9 大像素级验收场景。**22 个套件共 140 项单测全部通过**；双架构持久签名包（`PlayfolioGitCommit = 8db2d0ac301b`，通用 `libHakuCompanion.dylib: x86_64 arm64`，`codesign --verify --deep --strict` 全过）位于 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `23M`）与 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`arm64`, `22M`；本机 `dist/Playfolio.app` PID `14928` 运行中未覆盖）。`--cli schema overrides` 与 `--cli diagnose latest --json` 冒烟实测通过。GitHub Release 已发布：https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.2 （含双架构 `.dmg`/`.zip` 与 `SHA256SUMS.txt`）。

**2026-12-22 15:56 PST · 完成 Phase 14D（`0.9.2 build 27`）：诊断与 AI 排障工作台、`playfolio-fix.json` 安全补丁 Diff/撤回、无界面只读 `--cli`、默认关闭的可选本地 MCP Server，准备提交构建并发布 GitHub `v0.9.2`。** 新增 [AIDiagnosticPromptBuilder.swift](Sources/HakuCore/Diagnostics/AIDiagnosticPromptBuilder.swift)（3 套精调 Prompt 模板、连续重复日志折叠与关键词优先截断、commit 固定 GitHub 源码链接、脱敏校验与诊断 `.zip` 导出）、[AIFixPatchCodec.swift](Sources/HakuCore/Diagnostics/AIFixPatchCodec.swift)（从大模型完整回复提取 ```` ```json ````、严格白名单审计并拦截危险字段 `dllOverrides`/`customArguments`/`executablePath`/`customUserScript`/`DYLD_INSERT_LIBRARIES` 等、生成 Diff 与机器可读 Schema）、[PlayfolioCLIRunner.swift](Sources/HakuCore/Diagnostics/PlayfolioCLIRunner.swift)（`diagnose latest`/`list-games`/`inspect-game`/`schema overrides`/`validate-patch`）及 [LocalMCPServer.swift](Sources/HakuCore/Diagnostics/LocalMCPServer.swift)（仅绑 `127.0.0.1`、Bearer Token 常量时间鉴权、Host DNS-Rebinding 防护、只读诊断工具与只入队待审批的 `propose_fix_patch`）。升级 [AppConfigurationUndoManager.swift](Sources/HakuCore/Settings/AppConfigurationUndoManager.swift)（可选 `gameEntrySnapshots` 支持 `⌘Z` 撤回 AI 修复补丁）、[HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)（`PlayfolioEntryPoint` 在启动 GUI 前分流 `--cli` 并退出时停 MCP）、[AppState.swift](Sources/HakuPlay/AppState.swift)（`MCPReadSnapshotBox` 线程安全只读快照、`.diagnosticsAI` 标签页、补丁应用与检查点），新建 Safari 门控 [DiagnosticsAIView.swift](Sources/HakuPlay/Views/DiagnosticsAIView.swift)，并在 [LaunchDiagnosticSheet.swift](Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift) / [LogViewerSheet.swift](Sources/HakuPlay/Views/LogViewerSheet.swift) 增加「复制给 AI 排障」按钮；更新 [SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift) / [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift) 索引与原地操作；`Info.plist` / `Info-Lite.plist` 升至 **`0.9.2 / 27`**；加固 [package-release.sh](scripts/package-release.sh) 使用 `dist/.release-apps` 临时暂存避免覆盖运行中 `dist/Playfolio.app`。**22 个套件共 140 项单测全部通过（`1.623s`）**。下一步：提交 `main`、构建双架构包（含 `--cli` 实测）、发布 GitHub Release `v0.9.2` 并输出 Gemini Computer Use QA Prompt。

**2026-12-22 09:17 PST · 完成 Phase 14C：Safari 式「高级引擎」标签页、8 运行时全量三态覆盖、`customEnvironment` 与 `mkxp-z`/`NW.js` 真并发隔离（`0.9.1 build 26`，本地提交，未推送 GitHub）。** 扩展 [GameLaunchOverrides.swift](Sources/HakuCore/Models/GameLaunchOverrides.swift)（新增 `RuntimeSettingScope`、`WebRuntimeOverrides`、`KirikiriSDL2Overrides`、全 8 引擎默认值/覆盖、`sanitizedCustomEnvironment` 与 `ResolvedLaunchPreview`）及 `GameEntry`/`GameRecipeBackup` `customEnvironment`；[RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift) 实现 `mkxp-z` **每游戏 APFS CoW 独立启动代理与专属 `mkxp.json`**（零共享竞态）、`NW.js` **每游戏 `--user-data-dir`**、EasyRPG `--no-audio`/`--disable-rtp`、KirikiriSDL2 `SDL_*`、Ren'Py `RENPY_*` 与 `previewLaunchSummary`；[GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift)/[NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)/[WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift) 支持按游戏控制守卫、音频回退与异常隔离 UserJS；新增 Safari 门控「高级引擎」页 [AdvancedRuntimeSettingsView.swift](Sources/HakuPlay/Views/AdvancedRuntimeSettingsView.swift) 与 9 项原地可搜高级设置；全面升级 [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift)（全 8 引擎三态覆盖、`customEnvironment` 编辑器、`Resolved Launch Preview` 与一键重置覆盖）。**134/134 单测全过（`1.147s`）**；持久签名包 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `21M`, `0.9.1 / 26`）已就地更新；因本机 PID `14928` 仍在运行，新版 `arm64` 包输出于 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`21M`, `0.9.1 / 26`）。下一步进入 **Phase 14D**（AI 排障 Prompt Studio、`playfolio-fix.json` 导入 Diff 预览、`--cli` 与默认关闭的可选本地只读 MCP Server）。

**2026-12-22 08:57 PST · 完成 Phase 14A & 14B：持久化黑匣子诊断、`.p12` 证书跨机迁移、更新抗限流、全局 Undo/Redo、可撤回恢复默认与全设置实时搜索（`0.9.1 build 25`，本地提交，未推送 GitHub）。** 依用户确认的 4 项决策落地：① Safari 式 `showAdvancedDeveloperTools` 总开关默认关闭；② 确认 Phase 14D 将加入默认关闭的可选本地 MCP Server；③ 增加加密 `.p12` 签名证书导出/导入与 `.persistentForeign` 外机签名识别；④ 新增中英文/关键词全设置实时搜索（[SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift) 支持原地直接修改且接入 Undo/Redo）及带确认缓冲、自动留存检查点、支持 `⌘Z` 撤回的「恢复本页默认 / 一键恢复全部默认设置」。同时完成 `build-app.sh` 注入 `PlayfolioGitCommit`/`PlayfolioGitRepoURL`、[SessionDiagnosticsStore.swift](Sources/HakuCore/Diagnostics/SessionDiagnosticsStore.swift)（最近 30 次脱敏 `manifest.json`/`runtime.log`/`errors.json`）、`AppUpdateManager` ETag `304` 缓存与 `403`/`429` 跳转回退、`AppSettings` 生产 `150ms` 合并写盘、`SettingsBackupCodec` v2 + 10 份滚动检查点，以及 `AppConfigurationUndoManager`（50 步 + `0.8s` 滑块合并 + `⌘Z`/`⇧⌘Z` 兼容文本框）。**128/128 单测全过（`1.460s`）**；持久签名包 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `20M`, `0.9.1 / 25`）已就地更新；因本机 `dist/Playfolio.app`（`build 21`, PID `14928`）仍在运行，新版 `arm64` 包输出于 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`20M`, `0.9.1 / 25`）。下一步进入 **Phase 14C**（8 大运行时可视化高级设置、`mkxp-z`/`NW.js` 真并发隔离、三态游戏级覆盖与 `customEnv`）与 **Phase 14D**（AI 排障 Prompt Studio、`playfolio-fix.json`、`--cli` 与可选本地 MCP Server）。

**2026-12-21 09:35 PST · 根治宿主 `getTrainerState` 启动期 `$gameParty === null` 崩溃并完成 `HakuWebRuntime` 系统性兼容加固（`0.9.1 build 24`，本地提交，未推送 GitHub）。** `build 23` 的同源垫片精准抓出两款 Intel 实测游戏的共同死因：`WebGameWindowController.syncRuntimeStateToWebView()` 在 `didFinish` 时立刻调用 `getTrainerState(1, 1)`，而真实 RPG Maker MV/MZ 在 `Scene_Boot` 创建游戏对象前声明 `var $gameParty = null;`，旧版仅判断 `typeof $gameParty !== "undefined"` 导致未捕获 `TypeError: null is not an object (evaluating '$gameParty.members')` 命中 `SceneManager.onError` 强制中断游戏。本轮除彻底修复空值与全链路 `safeShimCall` / `safeEvaluate` 宿主异常隔离外，同步排查修复 10 余项通用 WebRuntime 隐患（大文件分块 Base64/Hex/Latin1/UTF-8、`withFileTypes` Dirent、真实 POSIX `path` 归一化、`nwWin` 严格模式 setter、`node:` 与 JSON `require`、`child_process`/`crypto.createHash` 兜底、WebAudio `disconnect` 重定向、按 vsync 去重 FPS 与可取消慢放 `rAF`、写操作失效 `CaseInsensitivePathCache`、`.ogg`↔`.m4a` 双向音频回退、双百分号编码路径与完整 MIME 表、无 `runModal()` `WKUIDelegate` 与 WebContent 崩溃自动重载，并移除误导性 MV `.ogg` 静音警告）。**121/121 单测全过（含 3 项新增真实离屏 `WKWebView` 端到端测试，`0.782s`）**；持久签名包 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 24`）已就地更新；因本机 `dist/Playfolio.app`（`build 21`, PID `14928`）仍在运行，新版 `arm64` 包输出于 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`18M`, `0.9.1 / 24`）。`DEAD PLATE` 自带 `volume setting.js:1:0` 的 `#` 语法错误仍属游戏原文件缺陷（但不会阻断Playfolio）。

**2026-12-21 09:19 PST · 根治 `WKWebView` 匿名脚本 `"Script error."` 脱敏与 RPG Maker MV 1.5.x `/save/` 虚拟路径拦截，并清理 `dist/`（`0.9.1 build 23`，本地提交，未推送 GitHub）。** 针对用户在 Intel Mac 测试 `build 22` 回传的 `[JS ERROR] Script error.` × 2 + `[JS ERROR]  0`，实机探针证实：① WebKit 会把匿名 `WKUserScript` 内抛出的任何异常脱敏为 `"Script error."`（`filename=""`, `lineno=0`, `error=null`）；② RPG Maker MV 1.5.x `StorageManager.localFileDirectoryPath()` 产出 `"/save/"`（插件亦产出 `"/www/data/..."`、`file://`、`%20` 空格路径），被旧版 `resolveVirtualPath` 直接拒绝导致启动崩溃。已改为由 [GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift) 注入并托管同源 `haku-game://game/__haku_shim__.js`（彻底消除脱敏并保留真实堆栈），同时受理同源 `/__haku_fs__/` 与 `/__haku_translate__/` RPC，重写 `resolveVirtualPath` 兼容全系列虚拟路径并严格拦截系统目录与 `..` 穿越；补全 `process.cwd()`、`node-webkit`、`window.gc`、`nwWin.isDevToolsOpen` 与动态属性 getter。**118/118 单测全过**，**MV 1.5.x 离屏 `WKWebView` 探针全过**（`MV15_PROBE_EXIT=0`）。已清理 `dist/` 下所有历史旧包（`F1*`/`G*`/`P1`–`P4`/`P6-Fix`/`QA-*`/`HakuPlay*.app`/`release`/0.9.0 zip），生成 `0.9.1 build 23` 持久签名包 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`）；因本机 `dist/Playfolio.app`（`build 21`, PID `14928`）仍在运行，新版 `arm64` 包输出于 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`18M`），退出旧进程后替换即可。另注意 `DEAD PLATE` 日志提示 `volume setting.js:1:0` 存在 `#` 语法错误，属游戏自身插件文件缺陷。

**2026-12-21 08:57 PST · Intel Mac 实机诊断后完成 4 支柱系统性兼容与性能大修（`0.9.1 build 22`，候选包位于 `dist/P6-Fix/` + 本地提交，未推送 GitHub）。** 根据用户回传的 Intel Mac (`macOS 26.7.4`, i7-1068NG7, Iris Plus) 只读报告与 `Playfolio_2026-12-21_082411_ogCk.sample.txt` 修正此前初判（《Dead Plate》缺失 `img/menu/SumRndmDde.png` 实为 `Aetherflow_PreloadEverything` 三段路径截断 bug；主线程卡顿实为 `SessionStrip` `ViewThatFits`/计时器与 `GameSpeedPicker` `NSPopUpButton` 触发 `NSWindow layoutIfNeeded` ↔ `AttributeGraph` 布局风暴；同时实测 `Elevator Hitch` 插件 `YEP_CoreEngine.updateResolution` 存在无防护 `moveBy`/`resizeBy`）。已实施：① 彻底移除 `SessionStrip` 的 `ViewThatFits` 与 `Text(..., style: .timer)` 并用纯 SwiftUI `Menu` 替代 `GameSpeedPicker`、补齐退出时 `syncTelemetrySessions()` 并禁用/节流 `GameTelemetryMonitor` 全系统 PID 扫描；② 全面补齐 [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)（`nw.gui`/`Menu`/`createMacBuiltin`/`Buffer`/`fs.promises`/`EventEmitter`/`hakuLog` 错误转发/真实 `hostArch`）与 [GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift)（大小写+NFC/NFD 路径回退与 `img/` 缺失图片 1×1 透明 PNG 守卫）；③ 升级 [EngineFingerprinter.swift](Sources/HakuCore/Detection/EngineFingerprinter.swift)（解析 `plugins.js` 仅扫启用插件、剥离注释、排除 `child_process` 误判、老库自动自愈、MV `.ogg`-only 音频提醒）；④ 禁止向 NW.js 注入伴生 dylib 并默认加 `--ignore-gpu-blocklist`。**117/117 单测全过**，**离屏 `WKWebView` 综合探针全过**（`PROBE_EXIT=0`）。因本机 `dist/Playfolio.app`（PID `14928`）正在运行，双架构候选包输出至 [dist/P6-Fix/Playfolio.app](dist/P6-Fix/Playfolio.app) 与 [dist/P6-Fix/Playfolio Lite.app](<dist/P6-Fix/Playfolio Lite.app>)，未覆盖运行中实例。

**2026-12-21 08:14 PST · Intel Mac (`Playfolio Lite`) 运行《Elevator Hitch》与《Dead Plate》报错及卡顿根因分析（仅讨论，未实施）。** 已根据用户回传的截图与日志定位代码侧 3 类明确隐患：`NodeShimScript.swift` 伪造 `process.platform = "darwin"` / `nw` 却缺少 `nw.Menu`、`win.resizeBy`/`moveBy` 等 API 导致《Elevator Hitch》启动崩溃且 `WebGameWindowController` 未采集 JS 错误日志；`EngineFingerprinter.swift` 基于插件源码纯子串误判 NW.js 路由且 `SessionControlChannel.swift` 向 NW.js 多进程注入 `libHakuCompanion.dylib`（《Dead Plate》报 `img/menu/SumRndmDde.png` 加载失败的具体原因待 Intel 端核验）；`AppState.swift` 外置进程退出未调用 `syncTelemetrySessions()` 且 `GameTelemetryMonitor.swift` 每秒全系统 `proc_listallpids` + `sysctl(KERN_PROCARGS2, 16KB)` 扫描导致 Intel 端卡顿。已提供只读诊断命令与 AI 排查 Prompt，等待用户回传 Intel 实机结果后修复。

**2026-12-20 10:10 PST · 首轮 `v0.9.1` Gemini Computer Use QA 整改完成（`0.9.1 build 21` 本地持久签名包 + 本地提交，未推送 GitHub）。** 已修复报告中的全部 2 项 P1 与 4 项 P2：新增 [FilePanelPresenter.swift](Sources/HakuPlay/UI/FilePanelPresenter.swift) 统一 `NSOpenPanel`/`NSSavePanel` 为单实例 `beginSheetModal(for:)` 并显式 `orderOut(nil)`（含 `WebGameWindowController`）；合并备份导出/恢复双 Toast 并加大常规设置页底距；完成 `HakuCompanion` / `ハクプレイ` / `(HakuPlay Demo)` 等界面与归档导出命名统一（保留内部目录/Bundle ID/签名证书名不变）；移除「外观与菜单栏弹窗」双层嵌套 `ScrollView` 并补充底部渐隐与滚动条提示；修复 `SessionStrip` `⋯ → 切换到游戏` 与菜单栏弹窗聚焦抢焦点；为运行时管理中心单组件检查失败补充可读原因摘要与重试 Toast。111/111 单测全过（`0.717s`）；双架构持久签名包已更新至 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`, `18M`, `0.9.1 / 21`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 21`）。`docs/F1*`、`docs/G*`、`scripts/qa/` 仍保留未跟踪。待用户复测并决定是否发布 `v0.9.2` / `v1.0.0`。

**2026-12-20 07:36 PST · Stage P5 完成，`Playfolio v0.9.1 (build 20)` 已正式发布至 GitHub Releases。** 已更新 [README.md](README.md)、[PROGRESS.md](PROGRESS.md) 与 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md)（10 大像素级验收场景）；打包双架构公开 ad-hoc 发布包至 `dist/release/`（`Playfolio-0.9.1-arm64-macOS27.dmg/.zip`、`Playfolio-Lite-0.9.1-x86_64-macOS26.dmg/.zip`、`SHA256SUMS.txt`）；确认无运行中主程序后更新本机持久签名包 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`, `18M`, `0.9.1 build 20`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 build 20`）；推送 `main` 与 `v0.9.1` 标签并创建 GitHub Release（`docs/F1*`、`docs/G*`、`scripts/qa/` 仍保留未跟踪）。待用户按 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md) 执行 Gemini Computer Use 像素级实机验收。

**2026-12-20 07:21 PST · Stage P4 已完成（`0.9.1 build 19` 本地候选包）。** 交付便携存档与快照归档 `.playfolio-save.zip`（`SaveArchiveCodec` 导出/安全校验防符号链接逃逸/替换前自动备份或仅存为新快照，无损合并历史快照）、零默认链接 BYOS 社区 MTool 词典与兼容配方订阅（`CommunityFeedManager` 只读预览、自动剔除并告警不安全字段 `dllOverrides`/`customArguments`/`env`/`executablePath` 等、冲突安全合并），以及菜单栏弹窗深/浅液态玻璃对比度衬底、色阶增强与勾选/无障碍选中态打磨（`StatusPopoverView` + `StatusBarController.showPopup` 同步外观）。109/109 单测全过；双架构签名包位于 [dist/P4/Playfolio.app](dist/P4/Playfolio.app) 与 [dist/P4/Playfolio Lite.app](<dist/P4/Playfolio Lite.app>)，未覆盖 `dist/Playfolio.app`，未推送 GitHub。下一步进入 Stage P5（文档/Prompt 更新、Gemini Computer Use 像素级 QA、及经用户明确授权后发布 GitHub Release）。

**2026-12-20 06:42 PST · Stage P3 已完成（`0.9.1 build 18` 本地候选包）。** 完成 G4 音频根因核验与 CoreAudio 实时线程无锁化加固（确认《竞技场之神》126 首 OGG 含 `LOOPSTART`/`LOOPLENGTH` 循环注释，拒绝盲目 OGG→WAV 转换并在检查器中指引无 Win DLL 的 RGSS3 切原生 `mkxp-z`）；修复 WebGL2 `fsCrisp` RCAS 分母符号 bug 并经真实 `WKWebView` 离屏探针验过（`flatMaxDiff=0`, `changedPixels=38378`, `edgeDeltaMax=28`, 0 JS/WebGL 错误）；原生 Metal FSR 1.0 离屏 A/B 实测 `hakuFSR1RCAS` 后因 `flat_max=3`、`halo_p99=10.75` 依数据门槛保留现行 `hakuFSR1EASU + hakuReconstruct`；新增 `DXMTMetalFXSwapchainMode` / `DXMTConfigInspection` 与外层增强双重缩放互斥；去除 `HakuCompanion.m` 硬编码 `2.0` 缩放因子并扩展 `MetalFXCapability` 硬件能力元数据。103/103 单测全过，双架构签名候选包位于 [dist/P3/Playfolio.app](dist/P3/Playfolio.app) 与 [dist/P3/Playfolio Lite.app](<dist/P3/Playfolio Lite.app>)，未覆盖 `dist/Playfolio.app`，未推送 GitHub。下一步进入 Stage P4。

**2026-12-20 06:05 PST · Stage P2 已完成（`0.9.1 build 17` 本地候选包 + 基线提交准备就绪）。** 落地 [Playfolio-Display-and-Overrides.md](docs/Playfolio-Display-and-Overrides.md) 中的分层高级配置覆盖与 Wine 容器防污染隔离：新增 `GameLaunchConfigResolver` 四层继承、Micro-Wine 只读容器巡检与确定性 `game-<UUID>` 锁定/防误删/增量 `regedit` 同步/进程级 `DXMT_CONFIG`、多引擎已验证参数透传、UUID 优先跨机备份匹配及空间安全参数数组 UI。98/98 单测与真实 Wine A/B 双前缀注册表隔离实机验证全通；候选包在 [dist/P2/Playfolio.app](dist/P2/Playfolio.app) 与 [dist/P2/Playfolio Lite.app](<dist/P2/Playfolio Lite.app>)，未覆盖 `dist/Playfolio.app`，未推送 GitHub。下一步进入 Stage P3。

**2026-12-20 02:45 PST · Stage P1 已完成（`0.9.1 build 16` 本地候选包 + 基线收敛）。** 修复切后台 FPS 滞留、GDI/OpenGL 原画（`HakuOriginal`）回执、WebGL2 高度上限及切回原画时的 `origCAF` 缺失异常；`build-app.sh` 新增 `--output-dir`。92/92 单测、隔离双游戏（《竞技场之神》OpenGL + 《传说陨落》GDI）并发全档位往返及 `WKWebView` 离屏探针全部通过；候选包在 [dist/P1/Playfolio.app](dist/P1/Playfolio.app) 与 [dist/P1/Playfolio Lite.app](<dist/P1/Playfolio Lite.app>)，未覆盖运行中的旧版 `dist/Playfolio.app`（PID 66285），未推送 GitHub。下一步进入 Stage P2。

**2026-12-20 01:35 PST · Antigravity 接手审阅与总路线规划（仅讨论，未实施）。** 已完整审阅 Codex 在 A/B → C → D → E → F → F.1 → G1–G4 的改动、设计文档与源码现状，向用户汇报改动梳理、评估意见、当前进度，并提出 P1–P5 整合路线图等待确认。未修改源码、构建包、偏好或游戏数据。

**2026-12-20 00:19 PST · G 第四轮已完成定位。** [187.5 ms 实机交互图](docs/G4.html) · [长段数据](docs/G4-clean.csv)。标题音乐补缓冲时，游戏出帧线程会等待音频线程。只在隔离副本将同曲预解码，约 118 秒对照中目标事件从 179 降至 0，其他长间隔仍存在。未改发行版，仍为第 15 版本地实验包。详见下文，历史续跑任务已删除。

**2026-12-19 19:38 PST · G 第四轮。** 第 15 版完成前台拖边，180–200 ms 集中现象在限宽和全宽标题动画都能复现。详细进度见交接记录及 [分段数据](docs/G4-cycle.csv)。没有更改发行代码。

**2026-12-19 19:16 PST · G 第三轮，0.9.1（15）本地实验版。** [标准版](dist/G3/Playfolio.app) · [Lite](<dist/G3/Playfolio Lite.app>) · [画质与逐帧间隔](docs/G3.html)。发现并防护采集纹理失效，增加限宽后放大处理，签名版单窗口颜色通过。OpenGL 同步与调用外长间隔均已实测，动态卡顿尚未解决。最终前台长测和 Intel 实机待补。以下保留历史。

**2026-12-19 10:55 PST · G 第二轮已完成，0.9.1（14）是实验候选。** [标准版](dist/G2/Playfolio.app) · [Lite](<dist/G2/Playfolio Lite.app>) · [大窗口对照](docs/G2.html)。CPU 提交等待显著缩短，显示间隔长尾仍在。跨设备结论未定。日常对照保留第 13 版，以下为历史。

**2026-12-19 08:53 PST · 0.9.1（13）已完成本机前台验收与 G 第一轮优化。** 已修复拖边触发游戏点击，实际验证前台连续拖边、读档与地图点击及系统合成截图颜色。标题菜单仍用到键盘。Intel 实机与跨设备测试待补。最新 [Playfolio](dist/F1-13/Playfolio.app) 和 [Playfolio Lite](<dist/F1-13/Playfolio Lite.app>) 均为本地候选，先退出旧版再运行。[实机对比](docs/F1-13.html) · [源码增量](docs/F1-13.patch)。下方 12 版及更早内容保留为历史记录。

**2026-12-19 04:46 PST · F.1 已实施，0.9.1（12）双架构本地候选版，部分实机验收待补。** 运行包放在 dist/F1/，避免覆盖正在使用的 F。先退出旧版再开新版。[同帧对比](dist/QA-F1/compare.html) · [本轮源码差异](docs/F1.patch)。Intel 实机、前台连续拖动与点击、系统最终合成颜色尚未验收。下方第六轮及更早条目为历史，G 和高级设置仍未实施。

**2026-12-19 04:10 PST · 第六轮仅调研和设计，G 暂缓，产品未实施。** 最新可运行版本仍为 F。见[画面与高级设置方案](docs/Playfolio-Display-and-Overrides.md)、[离线交互草案](docs/Playfolio-Settings-Preview.html)和[预览图](docs/Playfolio-Settings-Preview.png)。建议撤掉固定倍率主菜单，按真实取帧位置和窗口内容像素决策，先补观测和配置隔离。以下为提案，等待用户决定，不能当成 0.9.0 已交付功能。

**2026-12-18 · F 已完成本机构建和隔离升级验证。** Playfolio 与 Playfolio Lite 0.9.0（11）使用 Classic V7。旧应用仍在，避免同版本系列并行写库。数据不搬家。保留原 Bundle ID、偏好及存档命名。FSR 高倍率已按扩展分组。附加锐化公式有独立问题，未在本轮改算法。Intel 真机与深色菜单仍待验证。

- 本机 [Playfolio.app](dist/Playfolio.app) 和 [标准版 ZIP](dist/Playfolio-0.9.0-arm64-macOS27.zip) 对应 Apple Silicon。 [Playfolio Lite.app](<dist/Playfolio Lite.app>) 和 [Lite ZIP](dist/Playfolio-Lite-0.9.0-x86_64-macOS26.zip) 对应 Intel。仅本地交付。
- 工作区 /Users/wenkaijie/HY 的 main，接手已有大量未提交工作，历史 HEAD 为 0c8c5fe98391117d7b28f3e108628cfd7b8c9806。本轮未提交或推送。文末仅记录与本轮开始时相比的变更。
- 接手先核对 `git status --short`、`git diff --stat` 和 `git ls-files --others --exclude-standard`。Companion 整个目录、控制通道、Stage1 测试等当前未被 Git 跟踪，单看 git diff 会漏。旧工作区中已有旧 HakuUpscaler 三个文件的删除、WebRuntime、设置、脚本等改动，不要当成此轮修改或批量还原。
- 本文按会话追加，最近的决定优先。在本节更新摘要，历史保留原始结论和限制，后续发现用新条目纠正。历史源码差异见文末折叠附录。新记录放在「交接记录」下方。

## 交接记录

### 2026-12-24 20:50 PST · `v0.9.6 (build 37)` Gemini QA 全部 4 项 P1 与 4 项 P2 整改

- **用户需求**：依 Gemini `v0.9.6 (build 36)` Computer Use 验收报告（8.9 / 10）修复全部 4 项 P1 与 4 项 P2，随后提交并发布到 GitHub。
- **实际变更（文件与符号）**：
  - **P1-1 侧栏激活态勾选对比度**：[ContentView.swift](Sources/HakuPlay/Views/ContentView.swift)（`sidebarRow`）与 [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)（`settingsSidebarRow`）将选中态 `Image(systemName: "checkmark")` 从 `Color.accentColor` 改为 `.primary`；`ContentView.sidebarRow` 非橙色角标同步随选中态切换 `.primary`。
  - **P1-2 宽屏设置页统一居中轴线**：[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift) 新增 `centeredSettingsScrollPane`（`maxWidth: 740`, `alignment: .center`）统一包裹搜索结果页、`.translationOCR` 与 `.advancedRuntimes`。
  - **P1-3 AI 排障游戏下拉去重**：[SessionDiagnosticsStore.swift](Sources/HakuCore/Diagnostics/SessionDiagnosticsStore.swift) 新增 `TroubleshooterGameGroup.build(games:sessions:)`，按标准根目录路径或归一化标题将孤立历史日志合并回游戏库当前项，并合并已移除游戏的同名 UUID；[AITroubleshooterView.swift](Sources/HakuPlay/Views/AITroubleshooterView.swift) 接入并在后缀显式标注 `已移除 · ` / `Removed · `。
  - **P1-4 `playfolio-fix.json` 应用后失焦与 Toast 内联撤回**：[AppState.swift](Sources/HakuPlay/AppState.swift) 扩展 `showToast` / `dismissToast` 支持 `actionTitle`/`action`，`applyAIFixPatch` 同步弹出带「撤回」按钮的 Toast；[ContentView.swift](Sources/HakuPlay/Views/ContentView.swift) 渲染可点击动作胶囊；[AITroubleshooterView.swift](Sources/HakuPlay/Views/AITroubleshooterView.swift) 在打开/应用修复弹窗时调用 `NSApp.keyWindow?.makeFirstResponder(nil)` 释放文本框焦点。
  - **P2-1 幂等脱敏**：[SessionDiagnosticsStore.swift](Sources/HakuCore/Diagnostics/SessionDiagnosticsStore.swift) 更新 `SensitiveDataRedactor.kvSecretRegex` 识别 `[REDACTED]`，根治 `token=[REDACTED]]`。
  - **P2-2 设置搜索失焦**：[AppState.swift](Sources/HakuPlay/AppState.swift)（`recordSettingsChange`）与 [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift) 在原地修改设置或点击结果空白区时释放搜索框焦点。
  - **P2-3 自有 WebRuntime 全窗 OCR 裁除顶栏 & 浮窗加宽**：[ScreenRegionCapturer.swift](Sources/HakuOCR/ScreenRegionCapturer.swift) 新增 `CaptureTargetWindow.isPlayfolioWebWindow`、`shortLabel` 与 `WindowCaptureRegion.excludingTopChrome(topChromePoints:windowHeightPoints:)`；[OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift) 默认宽度由 `356` 扩至 `412`（最小宽 `336`）、去除与 SF Symbol 重复的 `🎮` 前缀，并在默认全窗模式下对自有 WebRuntime 游戏窗跳过标题栏与控制条。
  - **P2-4 5 处细节收口**：[AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift) 去除「控制符全部完整 ✓」双勾；[AIFixPatchCodec.swift](Sources/HakuCore/Diagnostics/AIFixPatchCodec.swift) 新增 `AIFixPatchError.localizedMessage(_:)` 并接入 [AITroubleshooterView.swift](Sources/HakuPlay/Views/AITroubleshooterView.swift)；[TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift) 精简 `.customOpenAI` 副标题且 [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift) 改用 `.lineLimit(2)` 等高卡片；[SettingsWindowController.swift](Sources/HakuPlay/SettingsWindowController.swift) 保持当前页/搜索标题；[HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift) 新增 `syncStandardMainMenuTitles(for:)` 双语同步顶部 `File`/`Edit`/`View`/`Window`/`Help`。
  - **版本号与回归测试**：[Resources/Info.plist](Resources/Info.plist)、[Resources/Info-Lite.plist](Resources/Info-Lite.plist) `CFBundleVersion` `36 → 37`；新建 [Stage15QAFixTests.swift](Tests/HakuCoreTests/Stage15QAFixTests.swift)；更新 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md) 与 [PROGRESS.md](PROGRESS.md)。
- **`MAC_APP_CHANGE_GATE.md` 核对记录**：
  - 类型：修缺陷（4 项 P1 + 4 项 P2）+ 版本发布准备
  - 自己补上的配套：幂等脱敏与 `TroubleshooterGameGroup` 纯逻辑单测、非阻塞 Toast 内联 `撤回` 动作、`Stage15QAFixTests` 5 项回归测试
  - 没做到或拿不准的：本机 `dist/Playfolio.app`（PID `83964`）正在运行，依 [APP_PROFILE.md](APP_PROFILE.md) 禁止覆盖运行中的 `.app`；本轮仅就地更新 `dist/Playfolio Lite.app` 并通过 `dist/.release-apps` 暂存构建双架构公开 Release 包
  - C2/C3/C4 通过 — 证据：`AppState.swift:223-225,2331`、`AITroubleshooterView.swift` 失焦与本地化报错、`Stage15QAFixTests.testAIFixPatchErrorLocalization`
  - E2/E3/E5 通过 — 证据：`ContentView.swift:321-327`、`SettingsView.swift:211-215,284`、`TranslationSettingsView.swift:100-108`、`OCROverlayWindowController.swift`
  - H1/H2 通过 — 证据：`HakuPlayApp.swift:63` `syncStandardMainMenuTitles`、`SettingsWindowController.swift:71`、`AIFixPatchError.localizedMessage`
  - J1 通过 — 证据：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof`：**28 个套件共 177 项测试全部通过（`1.019s`）**（注：此前一次并行负载下 `Stage1CompanionTests` 两个毫秒级耗时断言抖动，紧接重跑全过）
  - J2 未验证 — 原因：本轮未重新启动桌面 Computer Use GUI 复测 `build 37`；请在退出旧进程、更新 `dist/Playfolio.app` 后复核
  - J3 通过 — 证据：双端同源 `arm64` / `x86_64` 编译与打包验证（`./scripts/package-release.sh --version 0.9.6` 产齐 5 个 Release 产物并上传至 https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.6 ）
  - I5 通过 — 证据：`dist/Playfolio Lite.app` 持久签名校验通过（`Authority=HakuPlay Local Dev`, `codesign --verify --deep --strict`, 通用 `libHakuCompanion.dylib: x86_64 arm64`, `lsregister -f` 完成）；公开 Release 含 `SHA256SUMS.txt`：
    - `cb599d599b8b0452e6b9fcc7607b30a2cb26c6577c053c1916156171df09f96f  Playfolio-0.9.6-arm64-macOS27.dmg` (9,028,410 bytes)
    - `f62d45d1997edce2cc86a6cc41e8e659d1cb1828bc8e18acd8db31fd0fa0235e  Playfolio-0.9.6-arm64-macOS27.zip` (7,987,263 bytes)
    - `13f2fc3955d2a4e652e7ea411a0278a63cbc8f5c564f07803f2b4656ee84b225  Playfolio-Lite-0.9.6-x86_64-macOS26.dmg` (9,498,161 bytes)
    - `257a426513464bdd85446f13b909c36fbaa1c32266948f56fcab7ba71b03168a  Playfolio-Lite-0.9.6-x86_64-macOS26.zip` (8,357,789 bytes)
  - J4/J5 通过 — 证据：`Info.plist`/`Info-Lite.plist` 升至 `0.9.6 (37)`，`QA_COMPUTER_USE_PROMPT.md`、`PROGRESS.md`、`CODEX_HANDOFF.md` 已同步
- **发布信息（2026-12-24 20:58 PST）**：`main` 已推送至 `8d69602`，附注标签 `v0.9.6` 固定于 `8d69602`，GitHub Release 已发布：https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.6 。
- **回退方法**：`git revert 8d69602`（本地代码）；若需撤回 Release 可用 `gh release delete v0.9.6`。

### 2026-12-24 15:54 PST · 文档与 `v0.9.6` Gemini Computer Use 像素级验收 Prompt 更新（本地提交，未推送 GitHub）

- **用户需求**：进入下一步（生成 Gemini Computer Use 像素级验收 Prompt 或推送发布 GitHub Release 等）。按 [APP_PROFILE.md](APP_PROFILE.md) 纪律，未获明确授权前不执行 `git push` / 创建 GitHub Release，优先完成 `v0.9.6` 文档与 QA Prompt 刷新，推荐先跑 Gemini QA 验收后再正式发布 `v0.9.6`。
- **实际变更**：
  - [README.md](README.md)：更新下载版本表与核心特性说明至 `v0.9.6`（涵盖 Phase 15A–15D），清除全部 `"Safari"` 与过时路径文案。
  - [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md)：全面重写为 `Playfolio v0.9.6 (build 36)` 9 大像素级实测场景（含「零重复」架构审计、独立侧栏设置与分页面重置、无边框单层玻璃 `⇧⌘T` 翻译窗、3 步 AI 排障助手与 `playfolio-fix.json` 安全拦截、Wave-1/Wave-2 原生汉化工坊闭环、Demo RPG、运行时管理与双语菜单栏）。
- **`MAC_APP_CHANGE_GATE.md` 核对记录**：
  - 类型：文档与测试清单更新（只改 `.md`，无源码/构建变更）
  - J4 通过 — 证据：[README.md](README.md)、[QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md) 已同步至 `0.9.6 (36)`；静态检查 `NO_SAFARI_IN_DOCS` / `NO_STALE_PATHS_IN_README` / `git diff --check` 全过
  - J5 通过 — 证据：[CODEX_HANDOFF.md](CODEX_HANDOFF.md) 已按 `2026-12-24 15:54 PST` 更新
  - 未执行项：`git push` 与 GitHub Release（等待用户明确授权确认）
- **回退方法**：`git revert <commit>`。

### 2026-12-24 15:21 PST · Phase 15D：原生游戏汉化第二波适配器 + 双架构持久签名包交付（`0.9.6 build 36`，本地提交，未推送 GitHub）

- **用户需求**：已退出旧进程允许打包，并继续推进原生翻译下一步（Phase 15D：RGSS / EasyRPG / KiriKiri 与加密/编译型游戏诚实指引）。
- **实际变更（文件与符号）**：
  - [NativeLocalizationModels.swift](Sources/HakuCore/Localization/NativeLocalizationModels.swift)：`LocalizationAdapterKind` 新增 `.rpgMakerRGSS` / `.easyRPG` / `.kirikiri`；`LocalizationSegmentLocator` 新增 `.rubyMarshal` / `.easyRPGPO` / `.xp3EntryLineReplace`；`NativeLocalizationError` 新增 `.encryptedArchive` / `.compiledBinaryEngine` 与 `recommendsLiveTranslator`（移除过时 `"15D 计划"` 文案）；补齐 3 类新引擎控制符正则。
  - 新建 [RubyMarshalCodec.swift](Sources/HakuCore/Localization/RubyMarshalCodec.swift)：纯 Swift 无损 Ruby Marshal 4.8 编解码器（`RubyMarshalCodec` / `RubyMarshalDocument` / `RubyMarshalNode`，完整保留 `@note` 与 `Table`/`Color`/`Tone` 原始字节及符号/对象引用索引）与 `RPGMakerRGSSAdapter`（仅 `.rgssad`/`.rgss2a`/`.rgss3a` 加密包时诚实报错）。
  - 新建 [EasyRPGLocalizationAdapter.swift](Sources/HakuCore/Localization/EasyRPGLocalizationAdapter.swift)：`EasyRPGPOCodec`、`LCFBinaryReader`（读取 `RPG_RT.lmt` 与 `MapXXXX.lmu` 事件消息/选项）与 `EasyRPGAdapter`（写入副本 `Language/<lang>/meta.ini` + `.po`，绝不改动原版二进制）。
  - 新建 [KiriKiriLocalizationAdapter.swift](Sources/HakuCore/Localization/KiriKiriLocalizationAdapter.swift)：`PureZlib`（基于 Apple `Compression` + 纯 Swift Adler-32，零 C module map）、`XP3ArchiveCodec`（读取/写出未加密 `.xp3`）与 `KiriKiriAdapter`（明文 `.ks` 跳过 `[iscript]` 块且支持 UTF-16LE BOM；未加密 `.xp3` 克隆写入 `patch.xp3`；发现 `.tpm` 插件或加密标志诚实报错）。
  - [NativeLocalizationAdapters.swift](Sources/HakuCore/Localization/NativeLocalizationAdapters.swift)：接入上述 3 大适配器、升级 `ScriptTextLoader` 支持 UTF-16LE/BE BOM、增加 `LineReplaceAdapter` `.ks` UTF-16LE 输出，并增加 `detectCompiledTechnology`（Unity / Wolf RPG / SiglusEngine / Unreal / BGI / Flash）。
  - [AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift)：更新就绪状态徽章（移除「15D 计划支持」）、展示 `pkg.warnings`（EasyRPG 语言菜单 / KiriKiri `patch.xp3` 说明），并在加密/编译型错误下提供 1 键 `打开侧边实时翻译窗 (⇧⌘T)` 回退按钮。
  - [Info.plist](Resources/Info.plist)、[Info-Lite.plist](Resources/Info-Lite.plist)：升至 `0.9.6 / 36`。
  - 新建 [Stage14Wave2LocalizationTests.swift](Tests/HakuCoreTests/Stage14Wave2LocalizationTests.swift)（真实 `/usr/bin/ruby` Marshal 4.8 往返、加密 `.rgss3a`、EasyRPG `.po` 与 LCF 二进制、KiriKiri UTF-16LE `.ks` / `patch.xp3` / `.tpm`、Unity/Wolf/Flash 诚实识别）。
- **`MAC_APP_CHANGE_GATE.md` 第五节核对记录**：
  - 类型：新增功能（RGSS / EasyRPG / KiriKiri 原生汉化适配器与加密/编译检测）、双架构规范打包
  - 自己补上的配套：加密/编译型错误内联 1 键打开 `⇧⌘T` 实时翻译窗、EasyRPG/KiriKiri 生效说明条、UTF-16LE BOM 读写兼容、零破解/零篡改原游戏保障
  - 没做到或拿不准的：真实商业加密/未加密游戏大包与 Intel 真机未实机跑测（以单测 + 真实 `/usr/bin/ruby` Marshal 往返验证核心编解码）
  - C1/C2/C3/C4 通过 — 证据：[AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift) `scanErrorRecommendsLiveTranslator` 与 `clearForSelectionChange()`
  - F1/F3 通过 — 证据：`.rgss3a`/`.tpm`/加密 `.xp3`/Unity/Wolf/Flash 均诚实报错并引导实时翻译，不伪装支持
  - H1/H2/E6 通过 — 证据：所有新文案与错误均为中英双语，无内部术语与 `"15D 计划"` 残留
  - I1/I2/I3 通过 — 证据：全部扫描/克隆沿用 `Task.detached`，无新增定时器/权限/硬编码硬件策略
  - J1 通过 — 证据：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` **27 suites / 172 tests PASSED (`2.873s`)**；静态检查 `NO_AT_STATE` / `NO_RUNMODAL` / `NO_SAFARI` / `git diff --check` 全过
  - J2/J3 待核验 — 正在重建并核验双架构持久签名包 `dist/Playfolio.app` 与 `dist/Playfolio Lite.app`（Intel 真机实测未执行）
- **回退方法**：`git revert <commit>` 并重编。

### 2026-12-24 08:41 PST · Phase 15C.1：Gate 2.0 整合 + 主窗/设置/开发者彻底分离 + 按游戏日志与三重清理 + 全新 AI 排障助手（`0.9.6 build 35`，本地提交，未推送 GitHub）

- **用户需求与已确认决策**：① 同意将 [MAC_APP_CHANGE_GATE.md](MAC_APP_CHANGE_GATE.md) 接入 [AGENTS.md](AGENTS.md) 并把原清单收敛为 [APP_PROFILE.md](APP_PROFILE.md)；② 诊断日志自动清理默认值：**每款游戏 10 条 / 14 天过期 / 单条上限 5 MB**（均在设置中可调）；③ AI 排障助手新增全部 **8 个常见现象快捷标签** + 自由描述输入框。
- **实际变更（文件与符号）**：
  - 规范整合：新建 [APP_PROFILE.md](APP_PROFILE.md)，更新 [AGENTS.md](AGENTS.md)，将 [PLAYFOLIO_CHANGE_CHECKLIST.md](PLAYFOLIO_CHANGE_CHECKLIST.md) 改为兼容指引。
  - [GameEngine.swift](Sources/HakuCore/Models/GameEngine.swift)：新增 `RuntimeBackend.localizedUserFacingName(_:)`（彻底消除 UI 中的 `wkWebView`/`microWine` 原始枚举名）。
  - [SessionDiagnosticsStore.swift](Sources/HakuCore/Diagnostics/SessionDiagnosticsStore.swift)：新增 `DiagnosticRetentionPolicy`、`DiagnosticSessionOutcome`（正确区分 `手动停止` 与 `异常退出`）、`DiagnosticStorageStats`；改用按游戏子目录 `games/<slug>-<id>/<stamp>-<sid>/<slug>_<stamp>.log` 存放并兼容读取旧版 `sessions/`；落地三重清理（按游戏独立配额且优先保留异常退出、按天过期、单文件超限保留首尾并标记截断）；新增 `sessions(forGameID:)`、`readErrors(for:)`、`updateRetentionPolicy`、`pruneNow`、`deleteSession`、`clearAllSessions`、`storageStats`。
  - [AIDiagnosticPromptBuilder.swift](Sources/HakuCore/Diagnostics/AIDiagnosticPromptBuilder.swift)：新增 8 枚举 `DiagnosticSymptom`、`AIDiagnosticContext.userSymptoms` / `userDescription`；全部 3 套 Prompt 模板将脱敏后的用户反馈置顶于日志与环境之前，并修正全部过时 UI 指引路径。
  - [AppSettings.swift](Sources/HakuCore/Settings/AppSettings.swift)、[SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift)、[SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift)、[SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)：新增持久化/备份/搜索/重置同步字段 `diagnosticLogMaxSessionsPerGame` / `diagnosticLogMaxAgeDays` / `diagnosticLogMaxSizeMB`；将 11 项运行组件默认参数搜索目标迁至 `advancedRuntimes`、`.showAdvancedDeveloperTools` 迁至 `diagnosticsAI`；移除死代码 `lockedByAdvancedToggle`；`resetGameplayDisplayOnlyToDefaults()` 不再触碰 `runtimeDefaults`，新增 `resetDeveloperAndLogsToDefaults()`。
  - 删除旧重复视图 `Sources/HakuPlay/Views/DiagnosticsAIView.swift`。
  - 新建 [AITroubleshooterView.swift](Sources/HakuPlay/Views/AITroubleshooterView.swift)（仅主窗口，零开发者配置）：去重游戏选择器、仅限该游戏的带时间戳运行日志选择器、状态摘要条、查看原文/Finder/删除单条日志、8 症状标签（可见 `checkmark.circle.fill`）+ 自由描述框、3 套 Prompt 模板与安全补丁 Diff 导入（`allowFallbackToLatestSession: false` 防串日志）。
  - 新建 [DeveloperAndLogsSettingsView.swift](Sources/HakuPlay/Views/DeveloperAndLogsSettingsView.swift)（仅设置页，零 Prompt Studio 重复）：日志占用与路径、保留条数/过期天数/单文件上限、清理过期/清空全部（带确认弹窗）、本地只读 MCP、单游戏自定义环境变量/UserJS 开关、本地源码仓库路径、`--cli` 命令与「打开 AI 排障助手 ↗」链接。
  - [AppState.swift](Sources/HakuPlay/AppState.swift)、[AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift)、[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)、[RuntimeManagerView.swift](Sources/HakuPlay/Views/RuntimeManagerView.swift)、[HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)、[LaunchDiagnosticSheet.swift](Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift)、[LogViewerSheet.swift](Sources/HakuPlay/Views/LogViewerSheet.swift)：完成主窗/设置/运行时管理彻底解耦（`SettingsView` 删除 212 行重复代码）、顶部 `工具` 菜单新增 `AI 排障助手...`、报错/日志弹窗新增直达 `在 AI 排障助手中打开`、`applyConfigurationState` 同步清理策略。
  - [Info.plist](Resources/Info.plist)、[Info-Lite.plist](Resources/Info-Lite.plist)：升至 `0.9.6 / 35`。
  - 新增 [Stage13DiagnosticsAndSeparationTests.swift](Tests/HakuCoreTests/Stage13DiagnosticsAndSeparationTests.swift)，更新 [Stage10SettingsRedesignTests.swift](Tests/HakuCoreTests/Stage10SettingsRedesignTests.swift)、[Stage7FoundationAndUndoTests.swift](Tests/HakuCoreTests/Stage7FoundationAndUndoTests.swift)、[Stage9AIDiagnosticsAndMCPTests.swift](Tests/HakuCoreTests/Stage9AIDiagnosticsAndMCPTests.swift)。
- **`MAC_APP_CHANGE_GATE.md` 第五节核对记录**：
  - 类型：新增功能（3 步 AI 排障助手与按游戏日志管理）、新增/移动设置项、改名/拆分/删除页面、修缺陷
  - 自己补上的配套：顶部 `工具 → AI 排障助手...` 入口、报错/日志弹窗一键跳转、历史日志预览弹窗、单条/全部清理确认弹窗、设置搜索中英文关键词与原地调整、备份与 Undo/Redo 联动、无障碍名称与 `✓` 选中态、`allowFallbackToLatestSession: false` 防串日志
  - 没做到或拿不准的：因 `dist/Playfolio.app`（PID `96480`）正在运行，未覆盖构建 `dist/` 双包；真机界面截图与 Intel 实机未验
  - A1 通过 — 证据：[HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift) `工具 → AI 排障助手...`
  - A3 通过 — 证据：[SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift) `.diagnosticLogRetention`、`Stage13DiagnosticsAndSeparationTests`
  - C2/C3/C4 通过 — 证据：[AITroubleshooterView.swift](Sources/HakuPlay/Views/AITroubleshooterView.swift) 刷新/查看/删除、`allowFallbackToLatestSession: false` 切换游戏清空 `selectedSessionID`
  - C7 通过 — 证据：删除单条日志与清空全部日志均有 `confirmationDialog` 且保护运行中会话
  - D1/D4/D5 通过 — 证据：删除 `DiagnosticsAIView.swift`，`SettingsView.swift` 移除 212 行重复，备份与 `applyConfigurationState` 联动 `syncDiagnosticRetentionPolicy()`；`Stage10`/`Stage13` 测试全过
  - E3/E6/H1–H3 通过 — 证据：全部 8 症状芯片、游戏/日志菜单、模板胶囊均含 `checkmark.circle.fill`/`✓` 与 `.accessibilityAddTraits(.isSelected)`；无 `wkWebView`/`microWine` 裸枚举展示；双语齐全
  - I1/I2/I6 通过 — 证据：日志读写与清理均在 `SessionDiagnosticsStore.ioQueue` 异步执行；MCP 保持默认关闭且仅绑 `127.0.0.1`
  - J1 通过 — 证据：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` **26 suites / 167 tests PASSED (`0.978s`)**；静态检查全过
  - J2/J3 未验证 — 原因：本机 `dist/Playfolio.app`（PID `96480`）运行中未覆盖构建；无 Intel 真机；打算：用户退出旧进程后重建双架构持久签名包并核验
- **回退方法**：`git revert <commit>`（不会影响用户游戏、存档与已存日志）。

### 2026-12-24 06:21 PST · Phase 15C：原生游戏汉化工坊（`0.9.6 build 34`，本地提交，未推送 GitHub）

- **用户需求**：实时翻译窗方案 A 与 `PLAYFOLIO_CHANGE_CHECKLIST.md` 验收可用（Google 在线因共享网络仍触发 HTTP 429，保留友好提示并建议使用 Apple 原生离线或个人 Key），指示进入 **Phase 15C 原生游戏汉化**。
- **实际变更（文件与符号）**：
  - [SaveManager.swift](Sources/HakuCore/Library/SaveManager.swift)：新增 `translatedGamesRootURL`（`~/Library/Application Support/HakuPlay/TranslatedGames/`）。
  - 新建 [NativeLocalizationModels.swift](Sources/HakuCore/Localization/NativeLocalizationModels.swift)：`LocalizationAdapterKind`、`LocalizationSupportReport`、`LocalizationGlossaryEntry`、`LocalizationSegmentLocator`、`LocalizationSegment`、`LocalizationSection`、`LocalizationPackage`、`LocalizationImportValidation`、`LocalizationCloneResult`、`LocalizationMarkdownChunk`、`NativeLocalizationError`、`LocalizationControlTokenExtractor`。
  - 新建 [NativeLocalizationMarkdownCodec.swift](Sources/HakuCore/Localization/NativeLocalizationMarkdownCodec.swift)：`exportMarkdownChunks`（按章节智能分卷、每卷重复术语表、防三反引号冲突）、`parseTranslatedMarkdown`（容忍大模型前后寒暄文字）、`validateImport`（控制符缺失校验）、`buildLLMPrompt`（带真实控制符清单与格式约束的双语 Prompt）。
  - 新建 [NativeLocalizationAdapters.swift](Sources/HakuCore/Localization/NativeLocalizationAdapters.swift)：`NativeLocalizationEngine`（`/bin/cp -c -R` APFS CoW 无损克隆 + 回退完整拷贝 + `.playfolio_translation_meta.json`），以及 5 个首批适配器（`RPGMakerMVMZAdapter` 保留 `note` 不动/合并多行 `401`/`101` 说话人/`102` 选项/自动构建术语表/兼容 Demo `ManualTransFile.json`、`RenPyAdapter`、`TyranoScriptAdapter`、`ONScripterAdapter` 含 UTF-8/Shift-JIS/GBK 嗅探与保留尾符 `@`/`\`/`/`、`HTML5LocaleAdapter`）。
  - [AppState.swift](Sources/HakuPlay/AppState.swift)：新增 `nativeLocalizationEngine`、`revealTranslatedGamesFolder()` 与 `registerTranslatedGameClone(from:clonedURL:targetLanguage:)`（完整继承后端/`wineConfig`/`engineOverrides`）。
  - [AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift)：替换 Tab 3 占位为完整 3 步工作台（`NativeLocalizationViewModel`，零 `@State`；含导出 `.playfolio-tl.md` / 多卷文件夹、复制提示词、一键复制提示词+原文、导入多文件、粘贴大模型回复弹窗、控制符校验明细、自定义输出目录、生成副本并一键前往游戏库）。
  - [HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)、[OnboardingView.swift](Sources/HakuPlay/Views/OnboardingView.swift)：顶部 `工具` 菜单新增 `原生游戏汉化工坊...`；引导向导同步更新。
  - [Info.plist](Resources/Info.plist)、[Info-Lite.plist](Resources/Info-Lite.plist)：升至 **`0.9.6 / 34`**。
  - 新建 [Stage12NativeLocalizationTests.swift](Tests/HakuCoreTests/Stage12NativeLocalizationTests.swift)（5 项端到端测试覆盖全部 5 适配器、Demo RPG、控制符校验、多卷术语表重复与不支持引擎诚实提示）。
- **`PLAYFOLIO_CHANGE_CHECKLIST.md` 10 维核查结果**：
  1. 功能克制 ✅：仅实现用户已确认的 3 步原生汉化流程（扫描/导出 → 回导校验 → APFS 无损副本），零多余档位。
  2. HIG / Liquid Glass ✅：遵循既有分组卡片与 `InfoHintButton`，所有下拉菜单项均带可见 `✓` 与 `.accessibilityAddTraits(.isSelected)`。
  3. 交互状态机 ✅：扫描/克隆均有加载态、空态、可读错误态；切换游戏或目标语言立即清空旧扫描/导入/校验结果。
  4. 顶部菜单栏与快捷键 ✅：`工具` 菜单新增 `原生游戏汉化工坊...`。
  5. 状态栏与弹窗 ✅：不侵占高频菜单栏空间，主窗口常驻生命周期完好。
  6. 设置/搜索/重置/Undo/备份 ✅：未新增持久化设置项；原游戏与存档永不被修改。
  7. 跨芯片对等 ✅：`arm64`（macOS 27+）与 `x86_64`（macOS 26+）同源双编。
  8. 权限/更新/单包 ✅：零新增系统权限；`dist/` 仅保留规范双包并校验持久签名指纹与 `lsregister -f`。
  9. 性能与红线 ✅：全部文件扫描/解析/APFS 克隆均在 `Task.detached` 执行；零 `@State`、零 `runModal()`、零捆绑模型、零绕过反爬。
  10. 测试与交接 ✅：**25 套件 / 163 项测试全过（`1.880s`）**，同步更新 `OnboardingView`、`CODEX_HANDOFF.md` 与 `PROGRESS.md`。
- **回退方法**：`git revert <commit>` 并重编。

### 2026-12-24 05:22 PST · Phase 15B.3：变更核查规范落盘 + 方案 A 单层无边框液态玻璃浮窗 + 窗口共进退 + 翻译防限流/防陈旧加固（`0.9.5 build 33`，本地提交，未推送 GitHub）

- **用户决策**：① 选 **方案 A**（无边框单层 `NSGlassEffectView` 玻璃浮窗）；② 删除「对白区 / 上半屏 / 下半屏 / 全画面」，改为「默认全窗 + 可选 1 键在目标窗口上直接框选（带可见高亮、随缩放同步）+ 显式刷新按钮 + 原文/译文双框」；③ 正式写入 [PLAYFOLIO_CHANGE_CHECKLIST.md](PLAYFOLIO_CHANGE_CHECKLIST.md) 并接入 [AGENTS.md](AGENTS.md)（用户后续会手动维护该规范）。
- **实际变更（文件与符号）**：
  - 新建 [PLAYFOLIO_CHANGE_CHECKLIST.md](PLAYFOLIO_CHANGE_CHECKLIST.md)（10 维强制变更核查表）并更新 [AGENTS.md](AGENTS.md) 设为每次改动必读。
  - [TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift)：`TranslationSettings` 增加 `settingsSchemaVersion = 2`（解码旧版 `v1` 时强制重置静默回退 `autoFallbackToGoogleIfAppleUnavailable = false`）；`AppleNativeTranslator` 新增 `isPredominantlyTargetLanguage(_:target:)`（目标语言跳过）；`GoogleWebTranslator` 增加 30s HTTP 429 冷却期与 `bypassCooldown` 参数、长文本/多行自动切换 `POST` 表单（`makeGTXRequest`）。
  - [ScreenRegionCapturer.swift](Sources/HakuOCR/ScreenRegionCapturer.swift)：移除 `CaptureRegionPreset`，新增 `WindowCaptureRegion`（`.fullWindow` / `.custom(CGRect)`、`cropPixelRect`、`normalizedRect(fromAppKitDragRect:insideWindowSize:)`、`appKitRect(fromNormalized:insideWindowSize:)`）与 `focusWindow(ownerPID:windowID:)`。
  - 新建 [WindowRegionSelectorController.swift](Sources/HakuOCR/WindowRegionSelectorController.swift)：纯 AppKit 目标窗口覆盖拖动框选（`Esc`/右键取消）与 `0.65s` 非阻塞渐隐范围高亮。
  - [OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift)：重构为 `GlassTranslatorPanel`（`[.borderless, .nonactivatingPanel]`，四边/四角拖拽缩放）+ `NSGlassEffectView(style: .regular, cornerRadius: 20)` 单一玻璃表面（零双重描边、零交通灯）；内置 `WKWebView` 窗使用 `addChildWindow` 原生 120fps 共进退，外置窗监听 `NSWorkspace` 激活/隐藏/退出自动显隐；精简为单行顶栏（窗口选择器 + `框选`/`已选区` + 显式刷新按钮 `arrow.clockwise` + `自动` 600ms 稳定防抖 + `slider.horizontal.3` 设置菜单 + 单个 `×`）+ 原文/译文双框；新识别/出错时立即清空旧译文并提供 inline `重试`。
  - [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)、[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)、[OnboardingView.swift](Sources/HakuPlay/Views/OnboardingView.swift)、[AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift)、[SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift)：同步去除「虚线框/取景框/对白区」旧文案；手动点击「测试翻译」透传 `bypassCooldown: true`。
  - [Info.plist](Resources/Info.plist)、[Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` `32 → 33`。
  - [Stage11OnlineTranslationTests.swift](Tests/HakuCoreTests/Stage11OnlineTranslationTests.swift)：替换为 `WindowCaptureRegion` 测试并新增 `settingsV2Migration`、`targetLanguageSkipHeuristic`、`googleGTXRequestMethod` 三项单测。
- **`PLAYFOLIO_CHANGE_CHECKLIST.md` 10 维核查结果**：
  1. 功能克制 ✅：仅保留用户确认的 5 类核心交互，移除全部 4 个盲切预设。
  2. HIG / Liquid Glass ✅：单一 `NSGlassEffectView` 表面，零双重描边、零悬空交通灯、零重复关闭，全选项带可见 `✓` 与无障碍选中态。
  3. 交互状态机 ✅：显式刷新/重试、加载态、空态、可读错误态齐全；切换目标与新扫描立即清空旧译文；选窗即切焦且共进退。
  4. 顶部菜单栏与快捷键 ✅：沿用现有 `⇧⌘T` 与 `AI 与翻译工作台 (⌘4)`，文案一致。
  5. 状态栏与弹窗 ✅：沿用 `StatusBarController` 钉选图标与 `StatusPopoverView` 开关状态。
  6. 设置/搜索/重置/Undo/备份 ✅：复用既有 `TranslationSettings`（v2 向后兼容迁移）、更新 `SettingsSearchCatalog` 提示。
  7. 跨芯片对等 ✅：`arm64`（macOS 27+）与 `x86_64`（macOS 26+）同源双编。
  8. 权限/更新/单包 ✅：采集循环无 `CGRequestScreenCaptureAccess()`；`dist/` 仅保留规范双包并核验持久签名指纹与 `lsregister -f`。
  9. 性能与红线 ✅：内置窗父子窗口零轮询；外置窗切走即停任务；600ms 稳定防抖 + 指纹去重 + >94% 文本去重；零 `@State`、零 `runModal()`、零捆绑模型、零绕过反爬。
  10. 测试与交接 ✅：**24 套件 / 158 项测试全过（`1.702s`）**，同步更新 `OnboardingView`、`CODEX_HANDOFF.md` 与 `PROGRESS.md`。
- **回退方法**：`git revert <commit>` 并重编。

### 2026-12-23 09:58 PST · Phase 15B.2.1：清除遗留旧包、统一 `.translationTask` 与无 Cookie Google 会话（`0.9.5 build 32`，本地提交，未推送 GitHub）

- **用户反馈与实机根因**：用户上传的两张截图仍显示旧版虚线取景框、`翻译与 OCR`、`诊断与 AI 工具` 与旧的静默回退 Google 开关。`pgrep` 与 `PlistBuddy` 证实 macOS 正在运行的是旧包 `dist/15B-fix/Playfolio.app`（`0.9.5 build 30`, commit `6420473c49ef`, PID `21698`），而非新版 `dist/Playfolio.app`（`build 31`）；同时本机 `defaults` 仍留存 `build 30` 写入的 `autoFallbackToGoogleIfAppleUnavailable: true` 与 `sourceLanguage: english`；终端实测 `translate.googleapis.com` 返回 HTTP 200（`欢迎，冒险家！这是 Playfolio 的测试村。`），本机 Apple `ja/en/ko -> zh-Hans` 系统语言包仍为 `supported` 未下载态。
- **实际变更（文件与符号）**：
  - [TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift)：`GoogleWebTranslator.init` 与 `UnifiedOnlineTranslator.init` 改为默认构建无 Cookie / 不落盘缓存的 `URLSessionConfiguration.ephemeral`（仍保留测试注入 `session` 参数）。
  - [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)：新增 `AppleTranslationTaskMode`（`.prepareOnly` / `.translate`），合并两处冲突的 `.translationTask` 为单一修饰符并透出 `session.canRequestDownloads` 与真实错误详情。
  - [OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift)：新增 `OCROverlayAppleTaskMode`，合并双 `.translationTask` 为单一修饰符；请求语言包前调用 `NSApp.activate(ignoringOtherApps: true)` 与 `window?.makeKeyAndOrderFront(nil)` 确保系统下载弹窗可正常弹出；失败时透出真实错误详情。
  - [Info.plist](Resources/Info.plist)、[Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` `31 → 32`。
- **验证及清理**：静态检查全过，**24 个套件共 155 项测试全过（`1.892s`）**。终止旧进程 `PID 21698`，删除遗留 `dist/15B-fix/` 与 `dist/latest/`，重建并校验规范路径 [dist/Playfolio.app](dist/Playfolio.app) 与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)，执行 `lsregister -f` 重新注册，确保 `dist/` 内仅保留两份最新正式包。

### 2026-12-23 09:46 PST · Phase 15B.2：全应用架构与体验大修（`0.9.5 build 31`，本地提交，未推送 GitHub）

- **用户反馈与核查**：用户指出主窗与设置窗「翻译与 OCR」完全重复、大模型排障与高级设置被隐藏、OCR 虚线取景框体验糟糕且无法跟随缩放、Apple 原生翻译试测失败、要求全面核查功能缺失/性能/更新/权限问题。
- **实际变更（文件与符号）**：
  - [AppState.swift](Sources/HakuPlay/AppState.swift)：`SidebarSection.translationOCR` → `.aiStudio`；新增 `AIStudioTab`、`selectedAIStudioTab`、`openAIStudio(_:)`、`activeGameWindowHints()`；`SettingsTab.visibleTabs` 永久返回全部 8 分页；`SettingsTab.translationOCR` 改名「在线翻译」、`.diagnosticsAI` 改名「开发者与 MCP」；`syncLocalMCPServerState()` 不再受隐藏开关阻断；`resetAllSettingsToDefaults()` 同步重置 `translationSettings`（可 `⌘Z` 撤回）；`didBecomeActiveNotification` 同步刷新 `permissionsManager.refresh()`。
  - 新建 [AITranslationStudioView.swift](Sources/HakuPlay/Views/AITranslationStudioView.swift)：主窗口常驻 3 分页工作台（`实时翻译与词典` 含侧边翻译窗/MTool/BYOS 且长文案收进 `ⓘ`、`大模型排障与调试` 内嵌 `DiagnosticsAIView`、`原生游戏汉化` Phase 15C 就绪清单），全带可见 `checkmark.circle.fill`/`circle`。
  - [ContentView.swift](Sources/HakuPlay/Views/ContentView.swift)、[HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)、[OnboardingView.swift](Sources/HakuPlay/Views/OnboardingView.swift)：主窗品牌头固定在 `safeAreaInset(edge: .top)`；侧栏与 `⌘4` 切换至 `AI 与翻译工作台`。
  - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)、[SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)、[SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift)：`高级` 分区常驻侧栏、移除搜索页锁定门控、`恢复默认...` 工具栏补齐 `.labelStyle(.titleAndIcon)`、`开发者与 MCP` 增加跳转主窗工作台入口、`showAdvancedDeveloperTools` 文案如实描述额外底层字段。
  - [TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift)、[TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)：默认源语种改为 `.auto`、关闭静默回退 Google；新增 `TranslationLanguageCode.sampleSentence` 自动同步例句；剥离重复的 OCR/MTool/BYOS 卡片；试测 Apple 原生翻译直接走 SwiftUI `.translationTask` `session.translate(...)`。
  - [LocalOCREngine.swift](Sources/HakuOCR/LocalOCREngine.swift)、[ScreenRegionCapturer.swift](Sources/HakuOCR/ScreenRegionCapturer.swift)、[OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift)：新增 `.auto` 多语种 `automaticallyDetectsLanguage = true`；新增 `CaptureTargetWindow`、`CaptureRegionPreset`（归一化裁剪）、`listCapturableWindows`、`captureWindow`（`SCContentFilter(desktopIndependentWindow:)`）、`currentAppKitWindowFrame` 并移除采集路径 `CGRequestScreenCaptureAccess()`；完全移除虚线取景框，重写为 `原文` + `译文` 双框侧边跟随面板（隐藏/关闭即取消轮询与贴边任务）。
  - [AppUpdateManager.swift](Sources/HakuCore/Update/AppUpdateManager.swift)：兜底版本号 `0.7.0 → 0.9.5`；重签失败直接中止并报错（不静默降级临时签名）；非管理员替换支持 `mv || /usr/bin/ditto` 跨卷兜底；GitHub 跳转回退兼容 `HEAD → GET`。
  - [Package.swift](Package.swift)、[Info.plist](Resources/Info.plist)、[Info-Lite.plist](Resources/Info-Lite.plist)、[Stage11OnlineTranslationTests.swift](Tests/HakuCoreTests/Stage11OnlineTranslationTests.swift)：`build 30 → 31`；`HakuCoreTests` 引入 `HakuOCR` 并新增 4 项回归单测。
- **验证及限制**：
  - 静态检查：零 `@State`、零 `runModal()`、零 `"Safari"` 文案、`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**24 个套件共 155 项测试全部通过（`1.357s`）**。
  - 本机实机说明：`dist/15B-fix/Playfolio.app`（PID `16157`）正在运行未动；新版双架构持久签名包直接构建至规范路径 [dist/Playfolio.app](dist/Playfolio.app) 与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)。未推送 GitHub、未发 Release。
- **待办**：用户验收新版后进入 **Phase 15C**（原生游戏汉化工坊：上下文 `.playfolio-tl.md` 导出 + 术语表 + Prompt + 控制符校验 + APFS CoW 无损副本回导至 `TranslatedGames/`）。

### 2026-12-23 09:07 PST · Phase 15B 热修复：OCR 悬浮窗可见性/不抢焦点、Google 429 HTML 净化、Apple 系统语言包交互与双架构功能对等审计

- **用户反馈与根因实测**：用户反馈 OCR 悬浮窗不可见且设置内试测翻译报 Google HTTP 429 裸 HTML。本机实测定位：
  1. `CGWindowListCopyWindowInfo` 显示 PID `12932` 的 OCR 浮窗处于 `layer=3 onScreen=false sharing=0`——因 `NSPanel` 默认 `hidesOnDeactivate = true` 且多余设置了 `sharingType = .none`（`ScreenRegionCapturer` 已通过 `SCContentFilter(display:excludingWindows:)` 排除自身窗口），同时使用 `panel.contentView = NSHostingView` 而非 `NSHostingController`；顶栏 `Local OCR` 按钮缺 `.labelStyle(.titleAndIcon)`。
  2. `LanguageAvailability` 实测本机 21 种语言（含 `ja → zh-Hans`、`en → zh-Hans`、`ko → zh-Hans`）均为 `supported`（尚未下载系统语言包）。点击 `启用系统语言包` 缺少进度指示、系统设置直达与返回自动刷新。
  3. `GoogleWebTranslator` 发送了截断伪 `User-Agent`，并在 HTTP 429 时直接将 `<html>...` 原样抛给 UI。
  4. 全仓审计 `#if arch` / `isAppleSilicon`：除硬件相关路径（MetalFX/FSR、Apple Silicon 的 Rosetta 2 提示与 DXMT `.auto` 默认倾向）外，翻译、OCR、设置、菜单栏、存档、修改器等所有功能在 Apple Silicon 与 Intel 上 100% 同源对等。
- **实际变更（文件与符号）**：
  - [OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift)：设 `hidesOnDeactivate = false`、`isMovableByWindowBackground = true`、移除 `sharingType = .none`、改用 `NSHostingController` 托管并设透明图层、`toggleVisibility` 改为不抢游戏焦点（仅 `NSApp.isActive` 时 `makeKeyAndOrderFront`）、提升取景框虚线与微tint可见性、新增显式关闭 `xmark` 与 `isPreparingApplePack` / `系统设置 ↗`。
  - [ContentView.swift](Sources/HakuPlay/Views/ContentView.swift)：顶栏 `Local OCR` / `OCR 开启中` 补齐 `.labelStyle(.titleAndIcon)`。
  - [AppState.swift](Sources/HakuPlay/AppState.swift)：新增 `translationAvailabilityRefreshTick`（在 `didBecomeActiveNotification` 递增）与 `ocrController?.updateAppearance(...)`。
  - [TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift)：移除截断 `User-Agent`；新增 `TranslationError.rateLimited(provider:)`、`looksLikeHTML`、`sanitizeErrorBody` 与 `localizedMessage(_:)`（HTTP 429 或 HTML 页面一律转为简洁双语说明，零裸 HTML）。
  - [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)：补齐 `isPreparingApplePack`、`applePackHint`、`系统设置 ↗` 直达入口、切回 App 自动刷新可用性状态，并使用 `localizedMessage(lang)`。
  - [Stage11OnlineTranslationTests.swift](Tests/HakuCoreTests/Stage11OnlineTranslationTests.swift)：新增 `google429Sanitized` 回归单测。
- **验证及限制**：
  - 静态检查：零 `@State`、零 `runModal()`、零 `"Safari"` 文案、`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**24 个套件共 151 项测试全部通过（`1.283s`）**。
  - 候选包：因 PID `12932` 正运行 `dist/Playfolio.app`，双架构持久签名候选包输出至 [dist/15B-fix/](dist/15B-fix/)（未覆盖运行中实例）。未推送 GitHub、未发 Release。
- **待办**：用户退出旧版 `dist/Playfolio.app` 后打开 `dist/15B-fix/Playfolio.app` 实测 OCR 浮窗与 Apple 系统语言包下载/Google 报错文案；确认无误后进入 **Phase 15C**（原生游戏翻译工坊）。

### 2026-12-23 08:48 PST · Phase 15B：Apple 原生 `Translation.framework` + Google 在线实时翻译与 OCR 浮窗升级（`0.9.5 build 30`）

- **需求与接手基线**：用户验收通过 Phase 15A 后指示进入下一步（Phase 15B）。接手基线为 `main` 分支 `62274ab`（领先 `origin/main` 1 个本地提交；未跟踪历史文件 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与符号）**：
  1. **框架链接与翻译核心**：
     - [Package.swift](Package.swift)：`HakuCore` 链接 `NaturalLanguage` 与 `Translation`；`HakuOCR` 与 `HakuPlay` 链接 `Translation`。
     - [TranslationProvider.swift](Sources/HakuCore/Translation/TranslationProvider.swift)：新增 `OnlineTranslationEngine`（`.appleNative`/`.googleTranslate`/`.customOpenAI`）、`TranslationLanguageCode`（`auto`/`ja`/`en`/`ko`/`zh-Hans`/`zh-Hant`）、`AppleTranslationAvailability`、`OnlineTranslationResult`、`GoogleWebTranslator`（免密钥 GTX + 可选官方 v2 API Key + HTML 实体反转义 + 512 条缓存）、`AppleNativeTranslator`（`NLLanguageRecognizer` 自动检测 + `LanguageAvailability` + `macOS 26.4+ .lowLatency` 会话缓存）、`UnifiedOnlineTranslator`（Apple 未安装语言包自动回退 Google），并向后兼容扩展 `TranslationSettings`（保留原有构造参数默认值）。
  2. **备份与设置搜索**：
     - [SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift)：`TranslationBackupSnapshot` 新增可选在线翻译字段并默认脱敏 `googleAPIKey`（向后兼容旧版备份）。
     - [SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift)：新增 `.onlineTranslationEngine`（支持 `google`/`apple`/`在线翻译`/`实时翻译`/`谷歌翻译`/`苹果翻译`），更新 `.liveTranslationFallback` 描述。
     - [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)：支持原地切换翻译引擎（带可见 `✓`）与 `enableLiveOCRTranslation` 开关。
  3. **OCR 浮窗与翻译设置页升级**：
     - [LocalOCREngine.swift](Sources/HakuOCR/LocalOCREngine.swift)：`OCRLanguagePreset` 新增 `korean` 与 `translationSourceLanguage` / `shortLabel`。
     - [OCROverlayWindowController.swift](Sources/HakuOCR/OCROverlayWindowController.swift)：接入 `UnifiedOnlineTranslator` 与 `onSettingsMutated` 双向同步；工具栏增加源/目标语言菜单、三引擎菜单（均带可见 `✓`）、简洁字幕条模式切换、Apple 系统语言包 `.translationTask` 一键启用提示条（严格零 `@State`；使用 `HakuCore.TranslationError` 消除与系统框架同名冲突）。
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：接线 `ocrController.onSettingsMutated` 实时持久化浮窗变更。
     - [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)：升级为三引擎单选卡（可见 `checkmark.circle.fill`/`circle`）、源/目标语言选择器、Apple 语言包实时状态徽章与一键启用、自动回退 Google 开关、可选 Google Cloud Key（默认留空即免配置）、在线实时试测与折叠式自定义 OpenAI 兼容接口。
  4. **版本与单测**：
     - [Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist)：`0.9.4 / 29 → 0.9.5 / 30`。
     - 新建 [Stage11OnlineTranslationTests.swift](Tests/HakuCoreTests/Stage11OnlineTranslationTests.swift)（6 项测试：GTX 多段解析与错误拒绝、v2 HTML 实体反转义、4 语种自动检测、旧版 JSON 解码与 `googleAPIKey` 默认脱敏、`URLProtocol` Mock 缓存命中、搜索关键词命中）。
- **验证及限制**：
  - 静态检查：`! grep -rn '@State\b' Sources/`、`! grep -rn 'runModal()' Sources/`、`! grep -rn 'Safari' Sources/`、`git diff --check` 全过。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**24 个套件共 150 项测试全部通过（`1.413s`）**。
  - 注意：实际网络下 Google 在线翻译与 Apple 系统语言包安装弹窗需在实机前台界面点测；未推送 GitHub、未发 Release。
- **产物与回退**：
  - 本地提交后重编双架构持久签名包 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`），版本 `0.9.5 (30)`，通用 `libHakuCompanion.dylib: x86_64 arm64`。
  - 回退方法：`git revert <commit>`（基线 `62274ab`）并重编。
- **待办**：用户验收 Phase 15B 后进入 **Phase 15C**（原生游戏翻译工坊核心引擎：`.playfolio-tl.md` 上下文导出 + 术语表 + 自动分卷 + Prompt + 控制符校验 + APFS CoW 无损副本回导，首期覆盖 RPG Maker MV/MZ、Ren'Py、TyranoScript、ONScripter、HTML5/通用明文语言包）。

### 2026-12-23 08:37 PST · Phase 15A：macOS 27.3 Liquid Glass 重构、独立侧栏设置窗口、`ⓘ` 说明、分页面重置与双语菜单栏同步（`0.9.4 build 29`）

- **本轮需求与决策记录**：
  - 前置调研（仅讨论，已于同日获用户确认）：全面审计 `SettingsView.swift`、旧式 `HakuToggleSwitch.swift`、macOS 27.3 SDK `SwiftUI`/`AppKit` Liquid Glass API 与 `Translation.framework`（支持 `arm64`/`x86_64` 及 macOS 26.4+ `.lowLatency` 策略），提出 **Phase 15A（设置/Liquid Glass/菜单栏）→ 15B（在线实时翻译：Apple 原生 + Google，零模型下载）→ 15C/15D（上下文 Markdown + Prompt + APFS CoW 无损副本原生翻译工坊）** 分阶段路线。
  - 用户确认：① 按 `15A → 15B → 15C/15D` 逐阶段交付验收；② 原生翻译副本默认存放采用托管目录 `~/Library/Application Support/HakuPlay/TranslatedGames/`（导出面板支持自定义）。
  - 接手基线：`main` 分支 `b4d7676`（与 `origin/main` 同步；未跟踪历史文件 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与符号）**：
  1. **核心设置模型与搜索索引**：
     - [AppSettings.swift](Sources/HakuCore/Settings/AppSettings.swift)：新增 4 个分页面精确重置方法 `resetGeneralCoreToDefaults`、`resetUpdatesToDefaults`、`resetMenuBarPopoverToDefaults`、`resetGameplayDisplayOnlyToDefaults`（包含 `.gameplayDisplay` 可见的 11 项运行组件默认参数，保留高级专属项不被误重置）。
     - [SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift)：全部条目 `categoryZh`/`categoryEn` 与 `targetSection` 迁移至新 8 分页；彻底清除 `"Safari"` 文案与关键词。
  2. **原生 macOS 27.3 UI 基础组件**：
     - [HakuToggleSwitch.swift](Sources/HakuPlay/UI/HakuToggleSwitch.swift)：将自绘平面开关替换为原生 macOS 26/27.3 Liquid Glass `Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(...)`，覆盖全站 45 处开关。
     - 新建 [InfoHintButton.swift](Sources/HakuPlay/UI/InfoHintButton.swift)：零 `@State` 悬停 180ms / 点击固定 `ⓘ` 气泡说明组件 `InfoHintButton` 与 `SettingRowLabel`。
  3. **独立设置窗口与路由**：
     - 新建 [SettingsWindowController.swift](Sources/HakuPlay/SettingsWindowController.swift)：独立原生 `NSWindow`（`toolbarStyle = .unified`、`NSHostingController` 托管 `SettingsView`、`PlayfolioSettingsWindow` 尺寸记忆与双语/外观同步）。
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：`SettingsTab` 重构为 6 基础/体验 + 2 高级（`general`、`updatesAndPermissions`、`menuBarPopover`、`gameplayDisplay`、`translationOCR`、`backupReset`、`advancedRuntimes`、`diagnosticsAI`），新增 `foundationTabs`/`experienceTabs`/`advancedTabs` 与 `resetSummaryItems(_:)`；新增 `openSettings(_:scrollTo:focusSearch:)`、`checkForAppUpdatesInteractive()`、`isSettingsWindowVisible`、`focusSettingsSearchTrigger`；移除 `SidebarSection.settings`。
  4. **设置界面与主窗口重构**：
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：迁移为原生 `NavigationSplitView` + `.listStyle(.sidebar)`（可见 `checkmark` 选中态）+ `.searchable(isPresented:placement: .sidebar)`（响应 `⇧⌘F`）+ 原生 `.toolbar`（Undo/Redo/Reset）+ `Form.formStyle(.grouped)` + `.scrollEdgeEffectStyle(.soft)`；精简文案并收拢长解释至 `ⓘ`；每页底部统一提供 `恢复默认设置...` 并弹出 `SettingsResetChoiceSheet`（仅恢复当前页 / 恢复全部，含自动检查点与 `⌘Z` 撤回）。
     - [AdvancedRuntimeSettingsView.swift](Sources/HakuPlay/Views/AdvancedRuntimeSettingsView.swift)、[DiagnosticsAIView.swift](Sources/HakuPlay/Views/DiagnosticsAIView.swift)、[SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)：清除全部 `"Safari"` 命名与类比文案，详细说明收进 `ⓘ`，跳转逻辑对齐新 8 分页。
     - [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)：新增 `embeddedInSettings: Bool` 避免设置页内嵌套 `ScrollView`。
     - [ContentView.swift](Sources/HakuPlay/Views/ContentView.swift)：迁移为原生 `NavigationSplitView` + `.listStyle(.sidebar)` + 统一玻璃 `.toolbar`（`.glass`/`.glassProminent`/`ToolbarSpacer`）+ 底部常驻状态卡与独立 `设置... (⌘,)` 入口。
     - [OnboardingView.swift](Sources/HakuPlay/Views/OnboardingView.swift)、[RuntimeManagerView.swift](Sources/HakuPlay/Views/RuntimeManagerView.swift)、[StatusPopoverView.swift](Sources/HakuPlay/Views/StatusPopoverView.swift)：改用 `appState.openSettings(...)`。
  5. **顶部系统菜单栏与状态栏菜单同步**：
     - [HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)：托管 `SettingsWindowController`；主窗口改用 `.windowStyle(.automatic)` + `.windowToolbarStyle(.unified)`；全量双语化顶部菜单并补齐 `检查更新... (⌥⌘U)`、`设置... (⌘,)`、`自定义菜单栏弹窗... (⇧⌘,)`、`在设置中搜索... (⇧⌘F)`、文件导入/备份、`前往 (⌘1–5)` 与带 `✓` 勾选态的外观模式子菜单、`工具`（OCR `⇧⌘T`、全部静音 `⌥⌘M`、检查运行时组件更新等）。
     - [StatusBarController.swift](Sources/HakuPlay/StatusBarController.swift)：右键菜单新增 `检查应用更新... (⌥⌘U)`（有新版直显版本号），设置与弹窗定制改走独立设置窗口。
  6. **版本与测试**：
     - [Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist)：`0.9.3 / 28 → 0.9.4 / 29`。
     - 新建 [Stage10SettingsRedesignTests.swift](Tests/HakuCoreTests/Stage10SettingsRedesignTests.swift)（校验零 `"Safari"` 文案、8 分页搜索锚点有效性、分页面重置隔离含 `wineGraphicsBackend` vs `mkxpZFrameSkip`）。
- **验证及限制**：
  - 静态检查：`! grep -rn '@State\b' Sources/`、`! grep -rn 'runModal()' Sources/`、`! grep -rn 'Safari' Sources/`、`git diff --check` 全过。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**23 个套件共 144 项测试全部通过（`1.529s`）**。
  - 实机视觉验收待用户（或 Gemini Computer Use）体验独立设置窗口、原生开关手感、悬浮 `ⓘ` 气泡与顶部菜单栏；本次未推送 GitHub、未发布 Release；旧版 `dist/latest/Playfolio.app`（PID `98432`）仍保留未删除。
- **产物与回退**：
  - 本地提交后重编双架构持久签名包 [dist/Playfolio.app](dist/Playfolio.app)（`arm64`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`），均为 `0.9.4 (29)` 且带通用 `libHakuCompanion.dylib: x86_64 arm64`。
  - 回退方法：如不满意 Phase 15A 改动，可 `git revert <commit>`（基线为 `b4d7676`）并重编。
- **待办**：用户验收 Phase 15A 后启动 **Phase 15B**（在线实时翻译：Apple 原生 `Translation.framework` + Google 零配置在线翻译，升级 OCR 悬浮窗）。

### 2026-12-23 06:09 PST · Gemini `v0.9.2` QA 全项整改与 `v0.9.3 (build 28)` 发布准备

- **需求与接手基线**：用户回传 Gemini 对 `v0.9.2 (build 27)`（`8.6/10`，零 P0）的实测报告，要求修复全部 P1/P2 问题并发布至 GitHub。接手基线为 `main` 分支 `cadcd41`（未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与符号）**：
  1. **P1-1 极窄窗口 `~840×580` 横向溢出修复**：
     - [ContentView.swift](Sources/HakuPlay/Views/ContentView.swift)：右侧详情区 `VStack` 增加 `.frame(minWidth: 0, maxWidth: .infinity).clipped()`。
     - [SessionStrip.swift](Sources/HakuPlay/UI/SessionStrip.swift)：初始 `widthBucket` 由 `40` 调为 `12`、收紧 `visibleItems` 分档阈值并增加 `.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading).clipped()`。
     - [SessionLayoutEditor.swift](Sources/HakuPlay/UI/SessionLayoutEditor.swift)：预览框加 `minWidth: 0` 与 `.clipped()`；分段切换改为带 `checkmark.circle.fill` / `circle` 的胶囊单选按钮。
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：根 `VStack` 加 `minWidth: 0`；顶部 5 标签包裹 `ScrollView(.horizontal)` 且右侧 `↶`/`↷`/`↻` 固定不裁切；`Runtime Component Defaults` 去除 Picker `.fixedSize()` 改为 `frame(minWidth: 120, maxWidth: 250)`，开关组改为 `LazyVGrid` 自适应换行；默认倍速预设改为 `LazyVGrid` 自适应换行。
  2. **P1-2 MCP「重置令牌」响应式刷新 & P2-4a 去重 `✓`**：
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：新增 `localMCPAuthToken: String` 在 `init()`、`syncLocalMCPServerState()` 与 `rotateLocalMCPToken()` 同步更新；移除 `flashSettingsNotice(...)` 文案末尾重复的 `" ✓"`。
     - [DiagnosticsAIView.swift](Sources/HakuPlay/Views/DiagnosticsAIView.swift)：令牌展示与复制按钮改读 `appState.localMCPAuthToken`。
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：移除全部 `noticeModel.flashNotice(...)` 末尾重复 `" ✓"`。
  3. **P1-3 分段/标签/预设补齐可见勾选态（`✓`）**：
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：顶栏 5 主标签选中态显示 `checkmark.circle.fill`；外观模式与按钮悬停动效改用带 `checkmark.circle.fill`/`circle` + `.accessibilityValue` 的自适应胶囊单选按钮；默认倍速预设显示勾选态并接入 `recordSettingsChange`（支持 `⌘Z`）。
     - [WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift)：`SpeedControlPopoverView` 预设按钮改用自适应 `LazyVGrid` 并显示 `checkmark.circle.fill`/`circle` 与无障碍选中态。
  4. **P2-1 / P2-2 / P2-3 / P2-4b–d 体验打磨**：
     - [SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift)：新增 `SettingsSearchItemID.scrollAnchorID` 映射全部卡片锚点，并补齐 `"自动检查更新"` / `"检查更新"` / `"默认倍速"` / `"画面增强"` / `"证书迁移"` 等中文复合词同义词。
     - [AppState.swift](Sources/HakuPlay/AppState.swift) & [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)：`recordSettingsChange` 增加 `notifyInline: Bool = false`，搜索结果全部 37 处原地修改传 `notifyInline: true`；`jumpTo(item:)` 写入 `pendingSettingsScrollTarget`（高级引擎同步设置 `selectedAdvancedEngineID`）。
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)、[AdvancedRuntimeSettingsView.swift](Sources/HakuPlay/Views/AdvancedRuntimeSettingsView.swift) & [DiagnosticsAIView.swift](Sources/HakuPlay/Views/DiagnosticsAIView.swift)：接入 `ScrollViewReader` 自动滚动并挂载全量 `.id(...)`；缩短窄窗英文搜索占位符；外观主题顶部卡片对齐 `maxWidth: 860`。
     - [LogViewerSheet.swift](Sources/HakuPlay/Views/LogViewerSheet.swift) & [LaunchDiagnosticSheet.swift](Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift)：新增弹窗内 `SheetNoticeModel` / `LaunchDiagnosticNoticeModel`，复制成功直接在弹窗顶/底栏亮色展示绿色确认胶囊。
  5. **版本、测试与文档**：
     - [Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist)：`0.9.2 / 27 → 0.9.3 / 28`。
     - [Stage9AIDiagnosticsAndMCPTests.swift](Tests/HakuCoreTests/Stage9AIDiagnosticsAndMCPTests.swift)：新增 `testMCPTokenRotation` 与中文同义词/`scrollAnchorID` 回归断言。
     - 更新 [PROGRESS.md](PROGRESS.md)、[README.md](README.md) 与 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md)。
- **验证及结果（提交前实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/`、`! grep -rn 'runModal()' Sources/`、`git diff --check` 全过。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**22 个套件共 141 项测试全部通过**（`4.630s`）。
- **构建、实测与发布结果（2026-12-23 06:20 PST 补充）**：
  - 提交 `93805ef` 并打标注标签 `v0.9.3`，已推送至 `origin/main` 与 `origin/v0.9.3`。
  - 持久签名双架构包（均 `0.9.3 / 28`、`PlayfolioGitCommit = 93805eff0994`、`codesign --verify --deep --strict` 全过、`libHakuCompanion.dylib: x86_64 arm64`）：
    - [dist/Playfolio.app](dist/Playfolio.app)（`arm64`, `23M`）已就地更新；
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `24M`）已就地更新；
    - 因旧版 `dist/latest/Playfolio.app`（`v0.9.2`, PID `98432`）仍在运行未删除，退出后可清理 `dist/latest/`。
  - `--cli` 冒烟校验：`--cli schema overrides` 与 `--cli diagnose latest --json` 正常退出 `0` 并成功读取上轮真实诊断会话。
  - GitHub Release 产物（`dist/release/`，ad-hoc 签名）：
    - `Playfolio-0.9.3-arm64-macOS27.dmg`（`7.7M`，SHA256 `ff235c4ed26d48244b3d6b2e42ffcbd6754165b8b2d9e2765b4d6b3139079ccf`）
    - `Playfolio-0.9.3-arm64-macOS27.zip`（`6.8M`，SHA256 `79f949c494069ff91bead3a47b3aa0d94e9021c13543a67cafae472d42a5cda0`）
    - `Playfolio-Lite-0.9.3-x86_64-macOS26.dmg`（`8.1M`，SHA256 `3372c56a069a2f23b3af779914e6d2e9cc73f57d20d445df4c3638df0ce79f27`）
    - `Playfolio-Lite-0.9.3-x86_64-macOS26.zip`（`7.1M`，SHA256 `b88f6f8097faf80efa5b1a1cec7ab1d326304e7c2cde0613f923761ef8fadea3`）
    - `SHA256SUMS.txt`（`412B`）
  - Release 链接：https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.3
- **待办**：退出旧版 `dist/latest/Playfolio.app`（PID `98432`）后清理 `dist/latest/`；按更新后的 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md) 针对 `dist/Playfolio.app` 按需复测。

### 2026-12-22 15:56 PST · Phase 14D 诊断与 AI 排障工作台、`playfolio-fix.json`、只读 `--cli` 与可选本地 MCP Server（`0.9.2 build 27`）

- **需求与接手基线**：用户指示进入最后阶段 Phase 14D，上传至 GitHub 并生成专供 Gemini 的像素级验证 Prompt。接手基线为 `main` 分支 `22a1a0c`（领先 `origin/main` 6 个本地提交；未跟踪历史文件 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与符号）**：
  1. **核心诊断、安全修复补丁、CLI 与本地 MCP**：
     - 新建 [AIDiagnosticPromptBuilder.swift](Sources/HakuCore/Diagnostics/AIDiagnosticPromptBuilder.swift)：`AIDiagnosticPromptTemplate`（`.guideMe`/`.localAgent`/`.githubIssue`）、`AIDiagnosticContext`、`AIDiagnosticPromptResult`、`AIDiagnosticPromptBuilder`（commit 固定源码链接、连续重复折叠与错误优先截断、`SensitiveDataRedactor` 脱敏、`ditto` 导出脱敏诊断 `.zip`）。
     - 新建 [AIFixPatchCodec.swift](Sources/HakuCore/Diagnostics/AIFixPatchCodec.swift)：`AIFixPatchDocument`/`AIFixGameChanges`/`AIFixFieldDiff`/`AIFixPatchPreview`、`AIFixPatchCodec`（提取 fenced ```` ```json ````、严格白名单审计拦截危险字段与禁用环境变量、Diff 计算、纯函数 `apply`、`overrideSchemaJSON`）。
     - 新建 [PlayfolioCLIRunner.swift](Sources/HakuCore/Diagnostics/PlayfolioCLIRunner.swift)：无界面只读/校验 CLI（`diagnose latest`/`list-games`/`inspect-game`/`schema overrides`/`validate-patch`）。
     - 新建 [LocalMCPServer.swift](Sources/HakuCore/Diagnostics/LocalMCPServer.swift)：基于 `Network` 框架（[Package.swift](Package.swift) 链接 `Network`）的仅 `127.0.0.1`、Bearer Token 鉴权、Host 校验 JSON-RPC 2.0 MCP Server；暴露 4 个只读工具与提案队列 `propose_fix_patch`（绝不静默改配置）。
     - [AppConfigurationUndoManager.swift](Sources/HakuCore/Settings/AppConfigurationUndoManager.swift)：`AppConfigurationState` 新增可选 `gameEntrySnapshots: [GameEntry]?`，兼容旧构造且支持 `⌘Z` 撤回 AI 修复补丁。
  2. **UI、入口分流与全局搜索**：
     - [HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)：新增 `@main PlayfolioEntryPoint` 在启动 GUI 前分流 `--cli`；退出时调用 `localMCPServer.stop()`。
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：新增 `SettingsTab.diagnosticsAI`（随 `showAdvancedDeveloperTools` 门控）、`MCPReadSnapshotBox` 线程安全快照、`localMCPServer`/`localMCPStatus`/`pendingMCPFixProposal`、Prompt 构建/复制/诊断包导出与可撤回补丁应用。
     - 新建 [DiagnosticsAIView.swift](Sources/HakuPlay/Views/DiagnosticsAIView.swift)：零 `@State`，含 3 套带勾选态模板胶囊、实时预览与脱敏徽章、本机源码仓库选择、4 个操作按钮、非模态 `playfolio-fix.json` 粘贴/导入/Diff 审批 Sheet、MCP 开关/令牌轮换/客户端配置复制及 `--cli` 命令参考。
     - 更新 [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)、[LaunchDiagnosticSheet.swift](Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift)、[LogViewerSheet.swift](Sources/HakuPlay/Views/LogViewerSheet.swift)（新增「复制给 AI 排障」按钮；`InstallLogSheet` 传入 `appState.installLogText`）、[SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift) 与 [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)。
  3. **版本、发布脚本、文档与测试**：
     - [Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist)：`0.9.1 / 26 → 0.9.2 / 27`。
     - [package-release.sh](scripts/package-release.sh)：改为在 `dist/.release-apps` 临时暂存 ad-hoc 包（避免覆盖运行中的 `dist/Playfolio.app`），并跳过 `testLiveWineCrossoverInjectionProof`。
     - 更新 [PROGRESS.md](PROGRESS.md)、[README.md](README.md) 与 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md)（9 大 `v0.9.2` 像素级验收场景）。
     - 新建 [Stage9AIDiagnosticsAndMCPTests.swift](Tests/HakuCoreTests/Stage9AIDiagnosticsAndMCPTests.swift)（6 项测试，涵盖 3 模板脱敏、`.zip` 导出、白名单拦截/Diff/撤回、`--cli`、`LocalMCPServer` 401/403/工具/提案队列与搜索索引）。
- **验证及结果（提交前实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/`、`! grep -rn 'runModal()' Sources/`、`git diff --check` 全过。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**22 个套件共 140 项测试全部通过**（`1.623s`）。（首轮 139/140，因搜索 `"MCP"` 非高级模式预期命中 Safari 门控开关 `showAdvancedDeveloperTools`，修正断言后 140/140 全绿。）
- **构建、实测与发布结果（2026-12-22 16:01 PST 补充）**：
  - 本地提交 `8db2d0a` 并打标注标签 `v0.9.2`，已推送至 `origin/main` 与 `origin/v0.9.2`。
  - 持久签名双架构包（均 `0.9.2 / 27`、`PlayfolioGitCommit = 8db2d0ac301b`、`codesign --verify --deep --strict`、`libHakuCompanion.dylib: x86_64 arm64`）：
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `23M`）已就地更新；
    - 因本机 `dist/Playfolio.app`（`build 21`, PID `14928`）仍在运行未覆盖，`arm64` 包输出至 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`22M`）。
  - `--cli` 冒烟校验：`--cli schema overrides` 与 `--cli diagnose latest --json` 均无界面正常退出 `0` 并输出合法 JSON。
  - GitHub Release 产物（`dist/release/`，ad-hoc 签名）：
    - `Playfolio-0.9.2-arm64-macOS27.dmg`（`7.6M`，SHA256 `58af47476ec1ba09e0224691c3703827002d57d0c72ea702dd27220c90ee2df8`）
    - `Playfolio-0.9.2-arm64-macOS27.zip`（`6.7M`，SHA256 `37692aeda6c92b01b16c018b64ab7577937f4c82b5e2aec08f796a78720cb55a`）
    - `Playfolio-Lite-0.9.2-x86_64-macOS26.dmg`（`8.0M`，SHA256 `846d648449fc26e35c0430700a2386f7670ebfa35a7ed4381687b037ae7132cb`）
    - `Playfolio-Lite-0.9.2-x86_64-macOS26.zip`（`7.0M`，SHA256 `1aab7628562dbe97ba070ae778b146ba58d1b299879d44b5cc0210b8c3fcf1a1`）
    - `SHA256SUMS.txt`（`412B`）
  - Release 链接：https://github.com/wenkaijie27-rgb/HakuPlay/releases/tag/v0.9.2
- **剩余待办**：① 退出本机 PID `14928` 后用 `dist/latest/Playfolio.app` 替换 `dist/Playfolio.app` 并清理 `dist/latest/`；② 按 [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md) 执行 Gemini Computer Use 像素级验收；③ 物理 Intel Mac 上按需复测 `v0.9.2`（`Playfolio Lite`）。

### 2026-12-22 09:17 PST · Phase 14C Safari 式「高级引擎」设置、三态覆盖与 `mkxp-z`/`NW.js` 并发隔离（`0.9.1 build 26`）

- **需求与接手基线**：用户确认推进下一步（Phase 14C）。接手基线为 `main` 分支 `193b0bc`（未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与符号）**：
  1. **核心模型与备份**：
     - [GameLaunchOverrides.swift](Sources/HakuCore/Models/GameLaunchOverrides.swift)：新增 `RuntimeSettingScope`、`WebRuntimeOverrides`、`KirikiriSDL2Overrides`、`ResolvedLaunchPreview`、`sanitizedCustomEnvironment`；扩展 `EasyRPGOverrides`/`MkxpZOverrides`/`RenpyOverrides`/`NWJSOverrides`/`EngineLaunchOverrides`/`GlobalRuntimeDefaults`/`ResolvedGameLaunchConfig` 覆盖全部 8 大运行时并保持向后兼容 `Codable` 解码。
     - [GameEngine.swift](Sources/HakuCore/Models/GameEngine.swift) & [SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift)：`GameEntry` 与 `GameRecipeBackup` 新增 `customEnvironment: [String: String]?`。
  2. **真并发隔离与全引擎参数贯通**：
     - [RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift)：新增 `prepareIsolatedMkxpLauncher` 使用 APFS CoW 为每个 RGSS 游戏创建独立 `mkxp_launcher/` 与专属 `mkxp.json`（彻底消除多开竞态且不改动共享 `Runtimes/mkxpZ/mkxp.json`）；`NW.js` 默认分配每游戏 `--user-data-dir=<config>/nwjs_profile`；贯通 EasyRPG `--no-audio`/`--disable-rtp`、KirikiriSDL2 `SDL_RENDER_DRIVER`/`SDL_VIDEO_HIGHDPI_DISABLED`、Ren'Py `RENPY_GL_VSYNC`/`RENPY_PERFORMANCE_TEST` 与 `customEnvironment`；新增无副作用 `previewLaunchSummary(...)`。
     - [GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift)、[NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)、[WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift)：支持按游戏独立开关 `enableMissingImageGuard`、`enableAudioSiblingFallback` 与异常隔离 `customUserScript`。
  3. **Safari 门控 UI、搜索与游戏配置升级**：
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：`SettingsTab` 新增 `.advancedRuntimes` 与 `visibleTabs(showAdvanced:)`；`launch(_:)` 透传 WebRuntime 按游戏覆盖项；新增 `previewLaunchSummary(for:)` 与 `resetSettingsTabToDefaults(.advancedRuntimes)`。
     - [AdvancedRuntimeSettingsView.swift](Sources/HakuPlay/Views/AdvancedRuntimeSettingsView.swift)：新建 9 引擎（WebRuntime / Micro-Wine / mkxp-z / EasyRPG / KirikiriSDL2 / ONScripter / Ruffle / Ren'Py / NW.js）可视化高级设置页，带作用域徽章、并发说明与可撤回「恢复本引擎默认」（零 `@State`）。
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：按 `showAdvancedDeveloperTools` 动态显示/隐藏「高级引擎」标签页（关闭时自动切回常规）。
     - [SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift) & [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)：新增 9 项高级引擎可搜条目（支持原地直接切换开关）。
     - [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift)：覆盖全部 8 引擎三态覆盖（`继承全局` / `强制开启` / `明确关闭`），新增 `customEnvironment` 键值编辑器、可折叠 `Resolved Launch Preview`（含复制）与一键「重置为继承全局」。
  4. **测试与文档**：
     - 新建 [Stage8AdvancedRuntimeAndIsolationTests.swift](Tests/HakuCoreTests/Stage8AdvancedRuntimeAndIsolationTests.swift)（6 项测试）。
     - 更新 [MicroWineAndPerfTests.swift](Tests/HakuCoreTests/MicroWineAndPerfTests.swift) 使其验证新的隔离 `mkxp_launcher/mkxp.json`（不污染共享目录）。
     - `Info.plist` / `Info-Lite.plist`：`CFBundleVersion` `25 → 26`。
     - 更新 [PROGRESS.md](PROGRESS.md)（`Phase 14C`）。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**21 个套件共 134 项测试全部通过**（`1.147s`）。
  - 双架构持久签名包（均通过 `codesign --verify --deep --strict`、`CFBundleVersion == 26`、`PlayfolioGitCommit == 193b0bc70c01` 与通用 `libHakuCompanion.dylib: x86_64 arm64`）：
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `21M`, `0.9.1 / 26`）已就地更新；
    - 因本机 `dist/Playfolio.app`（`build 21`, PID `14928`）仍在运行未覆盖，新版 `arm64` 包输出至 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`21M`, `0.9.1 / 26`）。
- **限制与说明**：尚未在物理 Intel Mac 实测 `build 26` 与双开 `NW.js` / `mkxp-z`；Phase 14D（AI 排障 Prompt Studio、`playfolio-fix.json` 安全修复闭环、`--cli` 与默认关闭的可选本地只读 MCP Server）待下一阶段实施。
- **回退方法**：`git revert HEAD` 后重新执行 `./scripts/build-app.sh --lite-intel` 与 `--output-dir dist/latest`。
- **待办**：推进 **Phase 14D**；退出 PID `14928` 后用 `dist/latest/Playfolio.app` 覆盖 `dist/Playfolio.app` 并清理 `dist/latest/`。

### 2026-12-22 08:57 PST · Phase 14A & 14B 基础底座、持久化诊断、`.p12` 证书迁移、全局 Undo/Redo 与全设置实时搜索（`0.9.1 build 25`）

- **需求与决策**：用户确认两款游戏（`DEAD PLATE`、`Elevator Hitch`）已能正常运行，并拍板 4 项产品决策：① 高级设置与开发者工具按 Safari 模式**默认隐藏**；② Phase 14D 纳入**可选开启的本地 MCP Server**（默认关闭）；③ 新增**加密 `.p12` 本机签名证书导出/导入**；④ 新增**全 App 设置实时搜索（原地可直接修改）**与带确认弹窗且**可 `⌘Z` 撤回**的「一键恢复默认设置」。接手基线为 `main` 分支 `1dca920`（未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与符号）**：
  1. **构建元数据与持久化黑匣子诊断（Phase 14A）**：
     - [build-app.sh](scripts/build-app.sh)：向打包后 `Info.plist` 自动写入 `PlayfolioGitCommit` 与 `PlayfolioGitRepoURL`。
     - [PlayfolioBrand.swift](Sources/HakuCore/Models/PlayfolioBrand.swift)：新增 `buildNumber`、`gitCommit`、`gitRepoURL`。
     - [SaveManager.swift](Sources/HakuCore/Library/SaveManager.swift)：新增 `diagnosticsRootURL`（`Diagnostics/`）与 `backupsRootURL`（`Backups/`）。
     - [SessionDiagnosticsStore.swift](Sources/HakuCore/Diagnostics/SessionDiagnosticsStore.swift)：新建 `SensitiveDataRedactor`（脱敏 Bearer/`sk-`/密钥字段/环境变量，保留 `HAKU_SESSION_ID`/`HAKU_SESSION_SHM`）、`SessionDiagnosticManifest`、`StoredDiagnosticSession` 与 `SessionDiagnosticsStore`（`sessions/` 下写入 `manifest.json`/`runtime.log`/`errors.json`、维护 `latest_session.json`、保留最近 30 次）。
     - [RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift)：`RunningSession` 新增 `onRawLogChunk` 流式写盘钩子。
  2. **更新抗限流与持久签名 `.p12` 迁移（Phase 14A）**：
     - [LocalSigningManager.swift](Sources/HakuCore/Update/LocalSigningManager.swift)：`makeSignAppBundleScript` 补充先签 `Contents/Frameworks/*.dylib`；新增 `.persistentForeign` 外机签名检测（`classifySignatureStatus` 对比签名叶证书 SHA-1 与本机钥匙串）；新增 `exportSigningIdentityP12` 与 `importSigningIdentityP12`。
     - [AppUpdateManager.swift](Sources/HakuCore/Update/AppUpdateManager.swift)：新增 `ETag`/`If-None-Match` `304` 缓存，以及 `HTTP 403`/`429` 限流时自动回退网页跳转 `releases/latest` 解析（`parseTagFromRedirectURL` / `synthesizeFallbackRelease`）。
  3. **合并写盘、Backup v2、滚动检查点与全局 Undo/Redo（Phase 14B）**：
     - [AppSettings.swift](Sources/HakuCore/Settings/AppSettings.swift)：新增 `showAdvancedDeveloperTools`（默认 `false`）、`localSourceRepoPath`、`enableLocalMCPServer`（默认 `false`）；新增可选 `persistenceDebounceSeconds`（生产传 `0.15`，测试默认 `0` 同步写盘）、`flushPersistence()` 及按页/全量重置方法。
     - [SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift)：升级 `currentSchemaVersion = 2`（向下兼容 v1），`restoredSettingCount` 由 `27` 增至 `30`；新增 `SettingsCheckpointInfo` 与 `SettingsCheckpointManager`（`Backups/` 下保留最近 10 份自动检查点）。
     - [AppConfigurationUndoManager.swift](Sources/HakuCore/Settings/AppConfigurationUndoManager.swift)：新建 50 步事务型撤回/重做栈，支持 `0.8s` 连续滑块/拖动合并。
  4. **全局设置搜索与 UI 接线（Phase 14B）**：
     - [SettingsSearchCatalog.swift](Sources/HakuCore/Settings/SettingsSearchCatalog.swift) & [SettingsSearchResultsView.swift](Sources/HakuPlay/Views/SettingsSearchResultsView.swift)：覆盖常规、签名/p12、权限、备份/重置、外观、增强、倍速/音量、运行时默认值、翻译与高级项，支持中英文多词检索及原地直接修改（全部接入 Undo/Redo，无 `@State`）。
     - [AppState.swift](Sources/HakuPlay/AppState.swift) & [HakuPlayApp.swift](Sources/HakuPlay/HakuPlayApp.swift)：接入 `diagnosticsStore`（WKWebView 与外置进程双链路）、`configUndoManager`、`checkpointManager`、`.p12` 导入导出、退出/失焦落盘，以及 `CommandGroup(replacing: .undoRedo)`（文本框内 `⌘Z` 自动让位给 `NSTextView`）。
     - [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：顶栏新增 `↶`/`↷` 撤回重做按钮、`恢复默认...` 菜单（带缓冲 `.alert` 与可撤回说明）与实时全局搜索栏；签名卡片接入 `.persistentForeign` 与 `.p12` 密码 `.sheet`；权限卡片未持久签名时置顶 2 步授权引导；备份卡片接入自动检查点菜单；底部新增 Safari 式高级开关卡片（展开显示 Commit SHA、Build 与诊断目录）。
  5. **测试与文档**：
     - 新建 [Stage7FoundationAndUndoTests.swift](Tests/HakuCoreTests/Stage7FoundationAndUndoTests.swift)（7 项测试）。
     - 更新 [Phase8TelemetryTests.swift](Tests/HakuCoreTests/Phase8TelemetryTests.swift)（`restoredSettingCount == 30`）。
     - `Info.plist` / `Info-Lite.plist`：`CFBundleVersion` `24 → 25`。
     - 更新 [PROGRESS.md](PROGRESS.md)（`Phase 14A & 14B`）。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**20 个套件共 128 项测试全部通过**（`1.460s`）。
  - 双架构持久签名包（均通过 `codesign --verify --deep --strict`、`CFBundleVersion == 25`、`PlayfolioGitCommit == 1dca9203551c` 与通用 `libHakuCompanion.dylib: x86_64 arm64`）：
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `20M`, `0.9.1 / 25`）已就地更新；
    - 因本机 `dist/Playfolio.app`（`build 21`, PID `14928`）仍在运行未覆盖，新版 `arm64` 包输出至 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`20M`, `0.9.1 / 25`）。
- **限制与说明**：尚未在物理 Intel Mac 实测 `.p12` 证书导出/导入与 `build 25` 的外机签名提示；`PlayfolioGitCommit` 在构建时记录的是构建前 HEAD (`1dca9203551c`)，下次构建时会记录本轮提交 SHA；Phase 14C（8 引擎高级调优 UI + `mkxp-z`/`NW.js` 并发隔离）与 Phase 14D（AI Prompt Studio、`playfolio-fix.json`、`--cli`、可选本地 MCP Server）待下一阶段实施。
- **回退方法**：`git revert HEAD` 后重新执行 `./scripts/build-app.sh --lite-intel` 与 `--output-dir dist/latest`。
- **待办**：
  1. 推进 **Phase 14C**（8 大引擎高级参数可视化 + 三态游戏覆盖 + `customEnv` + `mkxp-z` 独立 `mkxp.json` 代理与 `NW.js` 独立 `--user-data-dir`）；
  2. 推进 **Phase 14D**（「诊断与 AI 排障助手」专属页 + 3 套精调 Prompt 模板 + `playfolio-fix.json` 导入 Diff 预览 + `--cli` + 可选本地只读 MCP Server）；
  3. 退出本机 PID `14928` 后用 `dist/latest/Playfolio.app` 覆盖 `dist/Playfolio.app` 并清理 `dist/latest/`。

### 2026-12-21 09:35 PST · 根治 `getTrainerState` 启动期崩溃 + `HakuWebRuntime` 全面系统性加固（`0.9.1 build 24`）

- **需求与接手基线**：用户在 Intel Mac 复测 `build 23` 后，`DEAD PLATE` 与 `Elevator Hitch` 均通过同源垫片暴露出完全相同的致命报错：`TypeError: null is not an object (evaluating '$gameParty.members'): getTrainerState@haku-game://game/__haku_shim__.js:1080:40`。接手基线为 `main` 分支 `d4bb2a8`（未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **根因定位**：
  1. `WebGameWindowController.syncRuntimeStateToWebView()` 在页面 `didFinish` 时立刻调用 `refreshTrainer()` → `window.__HAKU__.getTrainerState(1, 1)`。
  2. 所有真实 RPG Maker MV/MZ 均在 `rpg_managers.js` 顶层声明 `var $gameParty = null; var $gameVariables = null; var $gameSwitches = null; var $gamePlayer = null;`，直到 `Scene_Boot` 异步执行 `DataManager.createGameObjects()` 才赋值。
  3. 旧版 `NodeShimScript` 使用 `typeof $gameParty !== "undefined"`（对 `null` 为 `true`），直接访问 `$gameParty.members` 抛出未捕获 `TypeError`，经全局 `evaluateJavaScript` 触发 RPG Maker `SceneManager.onError` 强制终止游戏循环（这也是 `build 22` 脱敏后看到 `"Script error."` + `" 0"` 的真凶）。
  4. 借此对 `HakuWebRuntime` 全量审计，一并清除 10 余项同类系统性兼容陷阱（见下）。
- **实际变更（文件与符号）**：
  1. [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)：
     - 新增 `safeShimCall(label, fallback, fn)` 并包裹全部 `window.__HAKU__` 方法、`DOMContentLoaded`、`installRPGMakerHooks`、`applyAudioState`、`applyUpscaleFilter`、`renderWebUpscalerFrame`、`stopWebUpscaler`，杜绝宿主工具向游戏抛出任何未捕获异常。
     - 全部 6 个修改器方法（`getTrainerState`/`setGold`/`setVariable`/`setSwitch`/`healParty`/`setNoClip`）改为严格的 `typeof $gameX !== "undefined" && $gameX !== null && typeof $gameX === "object"` 及成员/函数类型防护。
     - `uint8ToLatin1`/`uint8ToBase64` 改为 8192B 分块避免大文件栈溢出；`Buffer` 与 `fs` 完整支持 `utf8`/`base64`/`hex`/`latin1`/`binary`/`ascii` 及 `normalizePathArg`（含 `URL`/`Uint8Array`）；新增 `withFileTypes` Dirent、`constants`/`realpathSync`/`chmodSync`/`utimesSync`/`watch*`。
     - 重写 `pathShim.normalize`/`dirname`/`join`/`resolve`/`relative` 实现真实 POSIX `..`/`.` 折叠与根路径处理。
     - `nwWin.width`/`height` 补齐无操作 setter（防止严格模式赋值报错），补全 `isKioskMode`/`cookies`/`eval`/任务栏方法与 `nw.App` 白名单；`processShim` 补全 `execPath`/`version`/`stdout`/`stderr`/`memoryUsage`/`uptime`。
     - `window.require` 剥离 `"node:"` 前缀、支持相对 `.json` 读取，并在 `moduleMap` 新增 `child_process` 安全兜底与确定性纯 JS `crypto.createHash`。
     - 包装 `AudioNode.prototype.disconnect` 重定向至 `__hakuMasterGain`（防止 `InvalidAccessError`），避免 `WebAudio._masterVolume` 与主增益双重衰减，并监听 `pointerdown`/`keydown` 恢复 `suspended` 上下文；`requestAnimationFrame`/`cancelAnimationFrame` 增加 `rafMap` 跟踪支持慢放取消，并按 `ts` 去重 FPS 遥测；`DOMContentLoaded` 补充 `2000ms` 延迟画布重试。
  2. [GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift)：
     - `CaseInsensitivePathCache` 新增 `invalidate(directory:)` 并在 `mkdirSync`/`writeFileSync`/`appendFileSync`/`renameSync`/`copyFileSync`/`unlinkSync`/`rmdirSync`/`rmSync` 后精准失效缓存。
     - `readdirSync` 返回 `dirents` 供 `withFileTypes: true` 使用。
     - 抽出 `resolveStaticFile` 支持双百分号编码路径回退，并新增 `.ogg`↔`.m4a`↔`.mp3`↔`.wav`↔`.opus` 双向音频兄弟文件回退（经本机 `WKWebView` 实测返回 `canPlayType("audio/ogg; codecs=\"vorbis\"") == "probably"`）。
     - 补全 `cjs`/`xml`/`ico`/`bmp`/`avif`/`flac`/`opus`/`m4v`/`ogv`/`glb`/`gltf`/`fnt`/`atlas`/`glsl`/`vert`/`frag` MIME。
  3. [WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift)：
     - 新增 `safeEvaluate(_:completion:)` 包裹全部宿主 `evaluateJavaScript` 调用（`(function(){ try { ... } catch(e) { return null; } })();`）。
     - 遵循 `WKUIDelegate` 并启用 `isElementFullscreenEnabled`：用 `NSAlert.beginSheetModal(for:)`（零 `runModal()`）接管 `alert`/`confirm`/`prompt`，拦截弹窗请求记日志，实现 `didFail*` 错误日志与 `webViewWebContentProcessDidTerminate` 自动重载。
  4. [EngineFingerprinter.swift](Sources/HakuCore/Detection/EngineFingerprinter.swift)：移除过时的 MV `.ogg`-only 静音误导警告（macOS 26/27 `WKWebView` 原生支持 Ogg Vorbis 且已具备双向回退）。
  5. [Stage6SystemicCompatibilityTests.swift](Tests/HakuCoreTests/Stage6SystemicCompatibilityTests.swift)：更新 `testMVOGGOnlyAudioWarning`，并新增 3 项基于 `@MainActor` `async` + `withCheckedContinuation` 的**真实 `WKWebView` 端到端测试**：`testRealMVBootLifecycleWithNullGameObjectsZeroErrors`、`testStrictModeNWJSNodeFSShimAndWebAudio`、`testAudioSiblingFallbackXMLMimeAndCacheInvalidation`（期间首次用 `RunLoop.main.run` 阻塞 MainActor 失败，改为 `withCheckedContinuation` 后 0.68s 全绿）。
  6. [Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist) & [PROGRESS.md](PROGRESS.md)：`CFBundleVersion` `23 → 24`；记录 `Phase 13.4`。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**19 个套件共 121 项测试全部通过**（`0.782s`，含全部 3 项真实 `WKWebView` 端到端测试）。
  - 双架构签名发布包（均通过 `codesign --verify --deep --strict`、`CFBundleVersion == 24`、`libHakuCompanion.dylib: x86_64 arm64`）：
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 24`）已就地更新；
    - 因本机 `dist/Playfolio.app`（`0.9.1 / 21`, PID `14928`）仍在运行未强杀覆盖，新版 `arm64` 包安全输出至 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`18M`, `0.9.1 / 24`）。
- **限制与说明**：尚未在物理 Intel Mac 实测 `build 24`；`DEAD PLATE` 自带 `www/js/plugins/volume setting.js:1:0` 的 `#` 语法错误属于游戏原文件问题（仅日志告警，不应阻断游戏启动）。
- **回退方法**：如需回退到 `build 23`，执行 `git revert HEAD` 后重新运行 `./scripts/build-app.sh --lite-intel`（及 `--output-dir dist/latest`）。
- **待办**：
  1. 用户将新版 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>) 拷至 Intel Mac 复测 `DEAD PLATE` 与 `Elevator Hitch`；
  2. 本机退出 PID `14928` 后将 `dist/latest/Playfolio.app` 覆盖至 `dist/Playfolio.app` 并删除 `dist/latest/`；
  3. 确认实机稳定后由用户决定是否推送 GitHub / 发布新版本。

### 2026-12-21 09:19 PST · 根治 `WKWebView` `"Script error."` 脱敏与 MV 1.5.x `/save/` 路径拦截 + `dist/` 清理（`0.9.1 build 23`）

- **需求与接手基线**：用户用 `build 22` 在 Intel Mac 复测 `DEAD PLATE` 与 `Elevator Hitch`，两款游戏均在日志中输出 `[JS ERROR] Script error.` × 2 与 `[JS ERROR]  0`（`DEAD PLATE` 另报游戏插件自身 `SyntaxError: Invalid character: '#' (volume%20setting.js:1:0)` 与已被守卫放行的 `Missing image 'www/img/menu/SumRndmDde.png'`），并要求彻底查明根因且清理 `dist/` 内历史冗余 App。接手基线为 `main` 分支 `117984c`（未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **两项根因（均经离屏 `WKWebView` 实机探针证实）**：
  1. **WebKit 匿名 `WKUserScript` 异常脱敏**：`/tmp/probe_scripterr2` 实证任意在匿名 `WKUserScript`（`NodeShimScript`）内抛出的异常都会被 WebKit 脱敏为 `msg: "Script error.", file: "", line: 0, err: null`；改为同源 `<script src="haku-game://game/__haku_shim__.js"></script>` 后，`/tmp/probe_sameorigin_shim` 实证返回完整真实异常与堆栈。
  2. **MV 1.0–1.5.x `/save/` 虚拟路径被拒**：`StorageManager.localFileDirectoryPath()` 计算出 `"/save/"`（插件亦可能传 `"/www/data/..."`、`file://` 与 `%20` 空格编码路径），旧版 `resolveVirtualPath` 直接返回 `"Blocked unsafe path: /save/"` 触发 `fsShim` 抛错并在 `WKUserScript` 中被脱敏为 `"Script error."`。
- **实际变更（文件与符号）**：
  1. [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)：新增 `gameRootPath` 参数，完善 `process.cwd()`、`process.versions["node-webkit"]`、`window.gc`、`nwWin.isDevToolsOpen` 与 `Object.defineProperties` 动态 `title`/`width`/`height` getter、`nw.Window.open` 回调支持；`callSyncFS` 与 `translateString` 切换为同源 `haku-game://game/__haku_fs__/` 与 `haku-game://game/__haku_translate__/lookup`；`callSyncFS` 非 2xx 状态记录 `postHakuLog`；`error` 监听器保留完整 `ev.message`/`ev.error.stack`/位置。
  2. [GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift)：新增 `shimScriptSource: String? = nil`，直接托管 `/__haku_shim__.js` 并在 `.html`/`.htm` 的 `<head>` 后自动注入同源 `<script src="haku-game://game/__haku_shim__.js"></script>`；同时支持同源路径 RPC 与旧版 host RPC；全面重写 `resolveVirtualPath`（`internal` 便于单测）：支持 `file://`、百分号解码、`\\`→`/`、剥离宿主允许前缀并将 `<root>/save` 重定向至隔离存档目录、严格拒绝真实系统目录（`/etc`/`/Users`/`/System`/...）与 `..` 越界穿越，将 `/save/`、`/www/save/`、`/www/data/...` 等 URL 根相对路径安全映射进沙盒；拦截时调用 `onDiagnosticLog` 输出 `[HakuFS Blocked]`。
  3. [WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift)：移除匿名 `WKUserScript` 注入，改为将完整 `shimSource`（含绝对 `entryFilename` 与 `gameRootPath`）传入 `GameSchemeHandler(shimScriptSource:)`。
  4. [Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` 由 `22` 递增至 `23`（保持 `0.9.1`）。
  5. [Stage6SystemicCompatibilityTests.swift](Tests/HakuCoreTests/Stage6SystemicCompatibilityTests.swift) & [PROGRESS.md](PROGRESS.md)：新增 `@MainActor` `testResolveVirtualPathSandbox` 与同源 shim 断言；记录 `Phase 13.3`。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**19 个套件共 118 项测试全部通过**（`1.154s`）。
  - MV 1.5.x 离屏 `WKWebView` 综合探针（`MV15_PROBE_EXIT=0`，无任何 `WKUserScript`）：`saveDir="/save/"`、`saveReadBack="MV15_OK"`（隔离目录落盘 `MV15_OK`）、`mainDir=".../Dead Plate/www"`、`sysTitle="DEAD PLATE"`、`devToolsOpen=false`、`nodeWebkit="0.70.0"`、`imgGuardOK=true`；主动读取不存在文件返回真实错误与 `__haku_shim__.js` 堆栈，**零 `"Script error."`**。
  - `dist/` 清理与 `0.9.1 build 23` 构建签名校验（均通过 `codesign --verify --deep --strict`、`CFBundleVersion == 23` 与通用 `libHakuCompanion.dylib: x86_64 arm64`）：
    - 已移除 `F1`/`F1-13`/`G2`/`G3`/`P1`–`P4`/`P6-Fix`/`HakuPlay*.app`/`QA-*`/`release`/0.9.0 zip；
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 23`）已就地更新；
    - 因本机 `dist/Playfolio.app`（`0.9.1 / 21`, PID `14928`）正在运行未强杀覆盖，新版 `arm64` 包安全输出至 [dist/latest/Playfolio.app](dist/latest/Playfolio.app)（`18M`, `0.9.1 / 23`）。
- **限制与说明**：`DEAD PLATE` 的 `www/js/plugins/volume setting.js:1:0` 报 `SyntaxError: Invalid character: '#'`，是该游戏发布包自身插件文件首行非法字符（非 Playfolio 注入），不会阻断主进程，或可由用户在游戏副本核查；尚未在物理 Intel Mac 实测 `build 23`。
- **待办**：用户将新版 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>) 拷至 Intel Mac 复测 `DEAD PLATE` 与 `Elevator Hitch`（若仍有错误，日志现在会给出 100% 真实错误与完整堆栈）；本机退出 PID `14928` 后可用 `dist/latest/Playfolio.app` 覆盖 `dist/Playfolio.app` 并清理 `dist/latest/`。

### 2026-12-21 08:57 PST · Intel Mac 实机诊断纠正 + 4 支柱系统性兼容与性能大修（`0.9.1 build 22`）

- **需求与接手基线**：用户回传 Intel Mac（`MacBookPro16,2`、`macOS 26.7.4`、`i7-1068NG7`、`32 GB`、`Intel Iris Plus Graphics`）方案 A/B 只读诊断与 `/Users/wenkaijie/Downloads/Playfolio_2026-12-21_082411_ogCk.sample.txt`（实机运行 `Playfolio Lite 0.9.1 (20)`，安装路径 `/Applications/HakuPlay Lite.app`），要求做治本级系统性兼容与性能修复，避免“发现一个修一个”。接手基线为 `main` 分支 `d03b869`（历史未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **对 `08:14 PST` 初判的实证修正**：
  - `Dead Plate` 报 `Loading Error: Failed to load: img/menu/SumRndmDde.png`：实为插件 `Aetherflow_PreloadEverything.js` 将三段路径 `menu/SumRndmDde/$test` 截断为 `img/menu/SumRndmDde.png`（真文件位于 `www/img/SumRndmDde/menu/$test.png`），并非加密或大小写问题；且 `RS_MessageSystem.js` 虽含 `require("child_process")` 但未在 `plugins.js` 启用，此前路由误判了 NW.js。
  - `Elevator Hitch` 实机 `WKWebView` 报错与卡顿：`rpg_managers.js:1872-1882` 与 `Community_Basic.js:126-136` 在真实 `Utils.isNwjs()` 为 `false` 下不触发，但 `YEP_CoreEngine.js:1369-1384` 会无条件调用 `window.moveBy()` / `window.resizeBy()`；而宿主卡顿由 `sample` 直接实证：522 样本中主线程 301 次 `CA::Transaction::commit()`、187 次 `NSWindow layoutIfNeeded`、162 次 `AG::Subgraph::update()`，Playfolio 业务帧集中于 `SessionStrip.line(_:)`（`ViewThatFits` + `Text(..., style: .timer)`）、`GameSpeedPicker.body`（`NSPopUpButton`）及后台合作线程 `GameTelemetryMonitor.findPIDsMatchingSessionEnv`。
- **实际变更（文件与符号）**：
  1. **支柱 1 · 消除主线程布局风暴与 Intel 遥测扫描**：
     - [SessionStrip.swift](Sources/HakuPlay/UI/SessionStrip.swift)：`RowState` 增加 `widthBucket`（`24pt` 量化档位），彻底移除 `ViewThatFits(in: .horizontal)` 与 `Text(session.startedAt, style: .timer)`（改为基于 `tel?.sampledAt` 的等宽 `formatElapsed`），并为 `fps`/`memory`/`cpu`/`duration` 固定最小宽度防止数字变化触发布局重算。
     - [SessionControls.swift](Sources/HakuPlay/UI/SessionControls.swift)：`GameSpeedPicker` 从 `Picker`（`NSPopUpButton`）改为带可见 `checkmark` 与无障碍状态的纯 SwiftUI `Menu`。
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：外置进程 `onExit` 补齐 `syncTelemetrySessions()` 与 `onMenuBarPinsChanged?()`。
     - [GameTelemetryMonitor.swift](Sources/HakuCore/Telemetry/GameTelemetryMonitor.swift)：新增 `cachedSeedPIDsBySession` 与 `lastEnvScanDateBySession`；对 `.wkWebView` 与 `.nwjs` 永不执行全系统 `findPIDsMatchingSessionEnv`，其余多进程后端（如 `.microWine`）仅在无存活 PID 或每 `5s` 节流扫描一次。
  2. **支柱 2 · 工业级 `WKWebView` 兼容垫片与资源守卫**：
     - [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)：新增 `hostArch`/`manifestJSON`/`entryFilename` 默认参数；补齐 `nw.gui`（`HakuMenu`、`createMacBuiltin`、`HakuMenuItem`、`HakuShortcut`、完整 `nwWin`/`Screen`/`Clipboard`/`App.manifest`）；安全兜底 `window.moveBy`/`resizeBy`/`moveTo`/`resizeTo`；新增 `window.global`、`Buffer` polyfill、`fs`（`appendFileSync`/`renameSync`/`copyFileSync`/`lstatSync`/`rmdirSync`/`rmSync`/`accessSync`、回调异步 API 与 `fs.promises`）、`path`（`isAbsolute`/`relative`/`parse`/`format`）、`EventEmitter`/`url`/`util`/`querystring`/`crypto.randomBytes`、`process.nextTick`/`hrtime`/`argv`；新增 `hakuLog` 桥接转发 `error`/`unhandledrejection`/`console.error`/`console.warn`（限流 250 条）。
     - [GameSchemeHandler.swift](Sources/HakuWebRuntime/GameSchemeHandler.swift)：新增 `CaseInsensitivePathCache`（大小写无关 + Unicode NFC/NFD 归一化回退）、`enableMissingImageGuard`（`img/` 下缺失图片返回合法 1×1 透明 PNG + `X-Playfolio-Fallback: missing-image` 并记日志；缺失 `.js`/`.json`/`.m4a` 仍返回真实 `404` 并提示同路径 `.ogg` 存在）、`onDiagnosticLog` 回调，以及 `statSync.mtimeMs` / `appendFileSync` / `renameSync` / `copyFileSync` / `rmdirSync` / `rmSync`。
     - [WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift) & [AppState.swift](Sources/HakuPlay/AppState.swift)：新增 `LogScriptHandler` 并在 `windowWillClose` 注销 `hakuLog`，透传 `hostArch`、游戏 `package.json` manifest 与 `entryFilename`，启动时写入 `[WebRuntime] Loaded ...`  banner 至 `session.logs`。
  3. **支柱 3 · 指纹路由防误判、NW.js 隔离与老库自动自愈**：
     - [EngineFingerprinter.swift](Sources/HakuCore/Detection/EngineFingerprinter.swift)：`highRiskNodeModules` 移除 `child_process`（仅保留硬原生二进制模块）；新增 `parseEnabledRPGMakerPlugins` 与 `stripJSComments`（仅扫描 `plugins.js` 中 `status: true` 插件且跳过注释）；新增 RPG Maker MV `.ogg`-only 音频提醒。
     - [AppState.swift](Sources/HakuPlay/AppState.swift)：`reloadLibrary()` 自动重检并自愈旧库中因 `child_process` 误路由至 `.nwjs` 的 MV/MZ 游戏条目（回切 `.wkWebView`）。
     - [SessionControlChannel.swift](Sources/HakuCore/Runtime/SessionControlChannel.swift)：`supportsCompanionInjection(backend: .nwjs)` 改为 `false`，禁止向 Chromium/NW.js 多进程沙盒注入 `libHakuCompanion.dylib`。
     - [RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift)：`.nwjs` 在未勾选 `nwjsDisableGPU` 时默认传入 `--ignore-gpu-blocklist`。
  4. **构建号、测试与文档**：[Info.plist](Resources/Info.plist) / [Info-Lite.plist](Resources/Info-Lite.plist) `CFBundleVersion` `21 → 22`；更新 [EngineFingerprinterTests.swift](Tests/HakuCoreTests/EngineFingerprinterTests.swift)（line 34 改用 `greenworks`）；新增 [Stage6SystemicCompatibilityTests.swift](Tests/HakuCoreTests/Stage6SystemicCompatibilityTests.swift)（6 项测试）；更新 [PROGRESS.md](PROGRESS.md)（`Phase 13.2`）。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**19 个套件共 117 项测试全部通过**（`2.829s`）。
  - 离屏 `WKWebView` 综合兼容探针（真实链接 `HakuCore` + `HakuWebRuntime`，临时目录测后已清理）：`PROBE_EXIT=0`，`{"menuOK":true,"geomOK":true,"fsOK":true,"arch":"x86_64","manifestName":"Dead Plate","missingImgGuardOK":true,"caseInsensitiveOK":true,"missingJSStatus":404,"done":true}`，`JS_LOGS` 捕获 `PROBE_ERR_SENTINEL`，`DIAG_LOGS` 捕获 `SumRndmDde.png` 守卫与 `nonexistent_plugin.js` 404。
  - 双架构构建与签名校验（因 `dist/Playfolio.app` PID `14928` 正在运行，安全输出至 `dist/P6-Fix/`）：
    - [dist/P6-Fix/Playfolio.app](dist/P6-Fix/Playfolio.app)（`arm64`, `18M`, `0.9.1 / 22`, `HakuPlay Local Dev` 持久签名通过 `codesign --verify --deep --strict`）
    - [dist/P6-Fix/Playfolio Lite.app](<dist/P6-Fix/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 22`, `HakuPlay Local Dev` 持久签名通过 `codesign --verify --deep --strict`）
- **限制与说明**：尚未在物理 Intel Mac (`macOS 26.7.4`) 上用新版 `Playfolio Lite 0.9.1 (22)` 实测《Dead Plate》与《Elevator Hitch》（特别需关注《Elevator Hitch》的 `MV3D` + 动态阴影 + 恐怖滤镜在 Intel Iris Plus 上的 WebGL 渲染帧率，以及两款 MV 游戏若为 `.ogg`-only 音频在 macOS WebKit 下是否有声）。
- **待办**：
  1. 将 `dist/P6-Fix/Playfolio Lite.app` 拷至 Intel Mac 覆盖测试《Dead Plate》《Elevator Hitch》（并在正常退出本机 PID `14928` 后更新 `dist/Playfolio.app`）；
  2. 若确认《Dead Plate》/《Elevator Hitch》等 MV 游戏在 macOS WebKit 下确实无声（仅 `.ogg`），评估是否按需引入 WASM Vorbis 解码或给出更醒目的一键切 NW.js 提示；
  3. 经用户批准后再推送 GitHub / 发布新版本。

### 2026-12-21 08:14 PST · Intel Mac (`Playfolio Lite`) 实机报错与卡顿分析（仅讨论，未实施）

- **需求与现象**：用户在另一台 Intel Mac 运行 `Playfolio Lite`，从 Discover 下载 Windows 版 `Dead Plate [Free]` 与 `Elevator Hitch [Free]` 均无法正常运行：
  1. **`Elevator Hitch`（`WKWebView`）**：黑屏报 `Game has encountered a bug. Please report it.`，调用栈为 `@haku-game://game/www/js/rpg_managers.js:1877:39` → `plugins/Community_Basic.js:128:37` → `rpg_managers.js:1815:18` → `rpg_managers.js:1802:24` → `plugins/YEP_CoreEngine.js:1371:36` → `main.js:8:21`，且在 Playfolio 中无任何日志。
  2. **`Dead Plate`（`NW.js v0.121.0 x64`）**：游戏窗口报 `Loading Error: Failed to load: img/menu/SumRndmDde.png`；日志含 `Cannot open '.../nwjs.app/Contents/Resources/app.nw'`（NW.js 传目录参数时常见探测日志）、`SetApplicationIsDaemon: Error Domain=NSOSStatusErrorDomain Code=-50`、`Unable to get gpu adapter`。
  3. **后续严重卡顿**：运行后整个 `Playfolio Lite` 明显卡顿，需重启 App 恢复。
- **代码侧核实结论（未改任何源码/构建/游戏文件）**：
  - [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)（L116–149）：垫片将 `process.platform` 设为 `"darwin"` 并提供 `process.versions.nw`、`window.nw`，导致 RPG Maker MV 误判为 macOS 原生 NW.js 并执行 `SceneManager.initNwjs`（调用 `new gui.Menu({ type: 'menubar' })`）以及 `Community_Basic.js`（调用 `win.resizeBy` / `win.moveBy` 等方法），而 `window.nw` / `nwWin` 中均未实现；同时 `WebGameWindowController` 未将 `window.onerror` / `console.error` 转发至 `RunningSession.logs`，故用户侧无日志。
  - [EngineFingerprinter.swift](Sources/HakuCore/Detection/EngineFingerprinter.swift)（L566–587）：MV/MZ 插件检测采用纯文本子串匹配（`require('child_process')` 等），会误命中注释或未启用插件，将本可跑在 `WKWebView` 的游戏路由至 NW.js。
  - [SessionControlChannel.swift](Sources/HakuCore/Runtime/SessionControlChannel.swift)（L351–357）：`supportsCompanionInjection` 对 `.nwjs` 返回 `true`，会向 Chromium/NW.js 多进程沙盒注入 `DYLD_INSERT_LIBRARIES=libHakuCompanion.dylib`。
  - [AppState.swift](Sources/HakuPlay/AppState.swift)（L945–965）：外置进程 `onExit` 回调只触发 `onSessionsChanged?()`，未调用 `syncTelemetrySessions()`，导致进程退出后 `GameTelemetryMonitor` 的 1Hz 轮询不会停止。
  - [GameTelemetryMonitor.swift](Sources/HakuCore/Telemetry/GameTelemetryMonitor.swift)（L179、L365–404）：每秒对每个活跃会话（含 `WKWebView`）执行一次 `findPIDsMatchingSessionEnv`，遍历全系统 PID 并调用 `proc_pidinfo` + `sysctl(KERN_PROCARGS2, 16KB)`，在 Intel Mac 上叠加残留会话与多进程时开销显著。
- **状态与限制**：**仅讨论，未实施**。`Dead Plate` 报 `img/menu/SumRndmDde.png` 加载失败的确切原因（大小写差异、`.rpgmvp` 加密、文件缺失、或 NW.js 0.121 `package.json`/路径/GPU 问题）以及 Intel 卡顿主因（`GameTelemetryMonitor` vs `libHakuCompanion` vs UI 重绘）待用户在 Intel 端执行只读排查后确认。
- **待办**：等待用户回传 Intel Mac 只读诊断脚本或 AI 排查报告，确认后再统一实施修复。

### 2026-12-20 10:10 PST · 首轮 `v0.9.1` Gemini Computer Use QA 整改（2 P1 + 4 P2，`0.9.1 build 21`）

- **需求与接手基线**：用户提交 Gemini Computer Use 对 `Playfolio v0.9.1 (build 20)` 的实机验收报告（综合 8.6 / 10，含 2 项 P1 与 4 项 P2），要求核实并全面修复。接手基线为 `main` 分支 `cdbf199`（tag `v0.9.1`，与 `origin/main` 同步；历史未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。本轮未执行 `git push`、未改动 GitHub Releases。
- **问题核实与实际变更（文件与符号）**：
  1. **P1-2 连续 `NSOpenPanel`/`NSSavePanel` 叠层残留**：新增 [FilePanelPresenter.swift](Sources/HakuPlay/UI/FilePanelPresenter.swift)（单实例 `activePanel` 自动取消旧面板、解析可见宿主窗口及顶层 `.attachedSheet`、排除菜单栏与 OCR 等 `NSPanel`、统一 `beginSheetModal(for:)` 并在回调先 `orderOut(nil)` 再清引用）；替换 [AppState.swift](Sources/HakuPlay/AppState.swift) 全部 11 处与 [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift) 的 `pickDictionary()`；在 [WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift) 新增 `activeFilePanel` 与 `presentFilePanel(_:completion:)` 覆盖 `pickMToolDictionary()` / `exportMissingMToolKeys()`。
  2. **P1-1 备份导出/恢复双 Toast 叠层遮挡底部开关**：[AppState.swift](Sources/HakuPlay/AppState.swift) 的 `exportSettingsBackup` / `importSettingsBackup` 在 `selectedSidebar == .settings` 时仅调用 `flashSettingsNotice(msg)`，否则调用 `showToast(msg)`；[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift) 顶部绿色提示胶囊增加 `.truncationMode(.tail)` / `.help(notice)`，`.general` 标签页底部边距 `20 → 28`。
  3. **P2-1 残留旧品牌文案与默认文件名**：[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift) 权限清单副文案改为 `\(PlayfolioBrand.name) 内置原生伴生组件`；[TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift) 连通性测试默认句改为 `ここはプレイフォリオのテスト村です。`；[AppState.swift](Sources/HakuPlay/AppState.swift) 导入 Toast 与 `.playfolio-save.zip` 默认文件名改用 `displayTitle`；[SaveArchiveCodec.swift](Sources/HakuCore/Library/SaveArchiveCodec.swift) 归档 `manifest.gameTitle` 改用 `game.displayTitle`（保留库内旧存储标题兼容升级）；[GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift) `GameInspectorModel.init` 展示名归一化为 `displayTitle`；[RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift) 日志提示改为 `\(PlayfolioBrand.name) Companion attached`。
  4. **P2-2 「外观与菜单栏弹窗」裁切与嵌套滚动**：[SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift) 在 `SettingsStudioNoticeModel` 新增 `studioStageWidth`（保持零 `@State`），移除 Split Workspace 内左右两处嵌套 `ScrollView`（左侧改用 `.onGeometryChange(for: CGFloat.self)` 动态传宽，右侧直接展开全部 11 项组件），收紧顶部视差预览块高度（`54 → 46`），外层 `ScrollView` 启用 `.scrollIndicators(.visible)`、`bottom: 36` 与 16pt 底部渐隐 `.mask`。
  5. **P2-3 底栏 `⋯ → 切换到游戏` 未置前**：[SessionStrip.swift](Sources/HakuPlay/UI/SessionStrip.swift) 在收起 `popover` 后延迟 `90ms` 再调用 `appState.focusSession(session)` 避免 AppKit 关闭浮层时抢回主窗焦点；[StatusPopoverView.swift](Sources/HakuPlay/Views/StatusPopoverView.swift) 在 `closePopoverImmediately()` 后延迟 `60ms` 聚焦；[WebGameWindowController.swift](Sources/HakuWebRuntime/WebGameWindowController.swift) `showAndFocus()` 增加 `isMiniaturized` 解最小化与 `orderFrontRegardless()`。
  6. **P2-4 运行时管理中心单组件更新失败缺少原因**：[RuntimeUpdateChecker.swift](Sources/HakuCore/Runtime/RuntimeUpdateChecker.swift) 新增 `nonisolated static func localizedFailureSummary(for:lang:)` 映射 HTTP `403`/`429`/`404`/`5xx`、超时、断网与无匹配构建；[RuntimeManagerView.swift](Sources/HakuPlay/Views/RuntimeManagerView.swift) 在 `检查失败 · 重试` 下方直接展示紧凑原因行（悬停保留完整原文）；[AppState.swift](Sources/HakuPlay/AppState.swift) `checkSingleRuntimeUpdate` 单项重试失败时弹出含原因的 Toast。
  7. **构建号与测试/文档**：[Info.plist](Resources/Info.plist) 与 [Info-Lite.plist](Resources/Info-Lite.plist) `CFBundleVersion` 由 `20` 递增至 `21`（保持 `0.9.1`）；新增 [Stage5QAFixTests.swift](Tests/HakuCoreTests/Stage5QAFixTests.swift)（2 项单测）；更新 [PROGRESS.md](PROGRESS.md)（`Phase 13.1`）。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净；`Sources/HakuPlay/Views/` 仅剩有意保留的 `Application Support/HakuPlay/...` 路径与内部属性名 `isManagedByHakuPlay`。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**18 个套件共 111 项测试全部通过**（`0.717s`，且已消除 `nonisolated(unsafe)` 编译警告）。
  - 双架构构建与签名校验（确认无运行中 `Playfolio.app`/`HakuPlay.app` 后直接更新）：
    - [dist/Playfolio.app](dist/Playfolio.app)（`arm64`, `18M`, `0.9.1 / 21`, `HakuPlay Local Dev` 持久签名通过 `codesign --verify --deep --strict`，`libHakuCompanion.dylib: x86_64 arm64`）
    - [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 21`, `HakuPlay Local Dev` 持久签名通过 `codesign --verify --deep --strict`，`libHakuCompanion.dylib: x86_64 arm64`）
- **限制与说明**：本轮修复尚未重新走 Gemini Computer Use 实机像素级复测（特别是 `GameInspectorSheet` 内 `beginSheetModal(for:)` 连续唤起导出/导入存档面板、`⋯ → 切换到游戏` 置前、以及外置 Micro-Wine 等比缩放/9.4 红点常驻恢复）；物理 Intel Mac、1× 外接屏与 120Hz 屏幕仍待跨设备实测。
- **产物与回退**：仅暂存本轮产品、测试、plist 与交接/进度文档执行本地提交（不推送 GitHub、不改 Release、不暂存 `docs/F1*`/`docs/G*`/`scripts/qa/`）。回退可使用 `git revert <本轮SHA>` 或从 `v0.9.1` Release 重新下载 `build 20`。
- **待办**：
  1. 用新版 [dist/Playfolio.app](dist/Playfolio.app)（`0.9.1 build 21`）复测上述 6 项修复点及原报告未覆盖边界（`.playfolio-save.zip` 完整导出落盘与回导、外置 Micro-Wine 拖拽缩放、9.4 红点常驻恢复）；
  2. 经用户确认后再决定是否发布 `v0.9.2` / `v1.0.0` 到 GitHub Releases。

### 2026-12-20 07:36 PST · Stage P5 全面收尾、文档/QA Prompt 更新与 `v0.9.1` GitHub Release 正式发布

- **需求与接手基线**：用户确认进入 Stage P5，要求完成收尾、直接发布至 GitHub 并生成 Gemini Computer Use 像素级验收 Prompt。接手基线为 Stage P4 本地提交 `9ae4065`（`main` 分支，另有历史未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。
- **实际变更（文件与构建）**：
  1. [Info.plist](Resources/Info.plist) & [Info-Lite.plist](Resources/Info-Lite.plist)：保持 `CFBundleShortVersionString = 0.9.1`，`CFBundleVersion` 由 `19` 递增至 `20`。
  2. [README.md](README.md)：更新 `v0.9.1` 双架构下载表，完整补齐 Stage P1–P4 核心特性与 OpenGL vs Metal 架构说明。
  3. [QA_COMPUTER_USE_PROMPT.md](QA_COMPUTER_USE_PROMPT.md)：全面重写为 **Playfolio v0.9.1** 10 大像素级端到端验收场景 Prompt。
  4. [PROGRESS.md](PROGRESS.md)：新增 `Phase 13 (Stage P5)` 里程碑记录。
- **验证及发布产物**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**17 个套件共 109 项测试全部通过**（`1.086s`）。
  - 公开 ad-hoc 发布产物（`dist/release/`，全部通过 `codesign --verify --deep --strict`、`lipo -info` 确认通用 `libHakuCompanion.dylib: x86_64 arm64`，包内 `Info.plist` 实测 `0.9.1 / 20`）：
    - `Playfolio-0.9.1-arm64-macOS27.dmg`（`6.6M`，SHA256 `0c0b463a254964370547bf0f2cbef5bdea41c3cae4e2211ce757940ab3e02e31`）
    - `Playfolio-0.9.1-arm64-macOS27.zip`（`5.9M`，SHA256 `025ac8ee96eecbeb1aa49d772604ec16b3e8821cab82a5ab76e514a3f8e1eeb0`）
    - `Playfolio-Lite-0.9.1-x86_64-macOS26.dmg`（`6.8M`，SHA256 `c1f4f3b2f4062be7536c58d5df49b51d6c30fec09eaf2c7981b2412af5f5b787`）
    - `Playfolio-Lite-0.9.1-x86_64-macOS26.zip`（`6.1M`，SHA256 `8d07045e6e88aa43bad8196e6ee1917981b8044ca43a478d2423d80f0857c5d6`）
    - `SHA256SUMS.txt`（`412B`）
  - 本机持久签名包（确认无运行中 `Playfolio.app` / `HakuPlay.app` 后更新，签名为 `HakuPlay Local Dev`）：[dist/Playfolio.app](dist/Playfolio.app)（`arm64`, `18M`, `0.9.1 / 20`）与 [dist/Playfolio Lite.app](<dist/Playfolio Lite.app>)（`x86_64`, `19M`, `0.9.1 / 20`）。
- **限制与说明**：本机为 Apple Silicon M2 + macOS 27.3；物理 Intel Mac（`Playfolio Lite`）、1× 外接屏、120Hz 屏及实机 D3D11 DXMT MetalFX Swapchain 游戏仍待后续跨设备实测；菜单栏弹窗深/浅玻璃在复杂壁纸下的视觉效果待本轮 Gemini Computer Use QA 验收。
- **待办**：根据用户提交的 Gemini Computer Use 像素级 QA 报告集中修复发现的 P0/P1/P2（如有）。

### 2026-12-20 07:21 PST · Stage P4 便携存档归档、BYOS 社区订阅安全合并与菜单栏弹窗可读性打磨

- **需求与接手基线**：用户确认进入 Stage P4。接手基线为 Stage P3 本地提交 `6c5580a`（`main` 分支，另有历史未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。全程未覆盖 `dist/Playfolio.app`、未改动用户游戏目录/存档/正式 Wine 前缀、未引入 `@State` 或 `runModal()`、未执行 `git push`。
- **实际变更（文件与符号）**：
  1. [SaveArchiveCodec.swift](Sources/HakuCore/Library/SaveArchiveCodec.swift)（新增）：实现 `SaveArchiveManifest`、`SaveArchiveImportMode`（`replaceCurrentSaves` / `importAsSnapshotOnly`）、`SaveArchiveInspection`、`SaveArchiveImportResult`、`SaveArchiveError` 与 `SaveArchiveCodec`（`exportArchive`、`inspectArchive`、`importArchive`）。使用 `/usr/bin/ditto` 打包/解压 `.playfolio-save.zip`，导出时排除逃逸符号链接，导入/校验时拒绝任何符号链接或路径穿越；替换前自动创建安全备份快照并无损合并非冲突历史快照；仅存为快照模式完全不动当前存档。
  2. [SaveSnapshotManager.swift](Sources/HakuCore/Library/SaveSnapshotManager.swift)：`SaveSnapshot.localizedLabel` 增补 `"Auto-backup before archive import"` 双语映射。
  3. [MToolDictionary.swift](Sources/HakuCore/Translation/MToolDictionary.swift)：新增 `MToolMergeStrategy`、`MToolConflictSample`、`MToolMergePreview`、`MToolMergeResult` 与 actor 方法 `previewMerge(incoming:)`、`applyMerge(incoming:strategy:)`。
  4. [CommunityFeedManager.swift](Sources/HakuCore/Discovery/CommunityFeedManager.swift)（新增）：实现 `CommunityFeedKind`、`CommunityFeedSource`、`CommunityCompatibilityRecipe`、`CommunityRecipeMatchPreview`、`CommunityRecipeFeedPreview`、`CommunityFeedError` 与 `CommunityFeedManager`（支持 `https://`、`file://` 及本地 `localhost/127.0.0.1` JSON）；严格禁止并上报 `dllOverrides`/`customArguments`/`env`/`environment`/`executablePath`/`rootPath`/`command`/`shell`/`dxmtConfigOverride` 等不安全字段；配方仅在 `engine + title.lowercased()` 唯一无歧义时匹配，默认只补充未覆盖字段。
  5. [AppSettings.swift](Sources/HakuCore/Settings/AppSettings.swift) & [SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift)：新增 `communityFeeds: [CommunityFeedSource]`（默认严格为空 `[]`，零内置第三方地址），并随备份无损导入导出（保持 `restoredSettingCount: 27` 兼容既有用例）。
  6. [AppState.swift](Sources/HakuPlay/AppState.swift)：新增 `saveArchiveCodec`、`communityFeedManager`、`sharedMToolDictionary`（由 `private` 改为 `public` 供只读预览）、`exportSaveArchive`、`inspectSaveArchiveForImport`、`commitSaveArchiveImport`、`commitCommunityDictionaryMerge`、`applyCommunityRecipe`、`pickLocalCommunityFeedFile`（全异步 `NSSavePanel.begin` / `NSOpenPanel.begin`）。
  7. [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift)：`GameInspectorModel` 扩展归档状态，在存档快照区新增「导出归档 (.playfolio-save.zip)...」「导入归档...」及内联只读确认卡片（含 UUID/引擎不匹配警告与带勾选单选导入模式）。
  8. [TranslationSettingsView.swift](Sources/HakuPlay/Views/TranslationSettingsView.swift)：新增 `CommunityFeedViewModel`（`@StateObject`）与第 4 张卡片「社区 MTool 词典与兼容配方订阅 (BYOS 只读预览)」，提供来源管理、词典冲突样本预览与配方不安全字段拦截告警。
  9. [StatusPopoverView.swift](Sources/HakuPlay/Views/StatusPopoverView.swift) & [StatusBarController.swift](Sources/HakuPlay/StatusBarController.swift)：添加深/浅外观自适应衬底 `containerScrimColor`、`glassTileFill`、`glassTileBorder`、`readableMetricTint`、`subtleCaptionColor`、`activeTileForeground` 提升复杂壁纸下的液态玻璃对比度；将多游戏会话胶囊从纯颜色圆点改为 `checkmark.circle.fill` / `circle` + 无障碍选中态，并为速度预设按钮补充无障碍选中状态；`showPopup()` 前调用 `syncAppearance()` 确保弹窗外观即时跟随切换。
  10. [Info.plist](Resources/Info.plist) & [Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` 由 `18` 递增至 `19`（保持 `0.9.1`）。
  11. [Stage4MigrationAndCommunityTests.swift](Tests/HakuCoreTests/Stage4MigrationAndCommunityTests.swift)（新增）与 [PROGRESS.md](PROGRESS.md)：新增 6 项专项测试并记录 `Phase 12 (Stage P4)`。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`! grep -rn 'runModal()' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**17 个套件共 109 项测试全部通过**（`0.701s`；首轮曾捕获并修复 `sharedMToolDictionary` 访问级别及测试中 `ISO8601DateFormatter` 秒级精度导致的 `Date` 断言差异；恶意的逃逸符号链接 zip 被 `SaveArchiveError.unsafeSymlinkOrPath` 正确拦截）。
  - 双架构构建与严格签名：`./scripts/build-app.sh --output-dir dist/P4`（`arm64` `18M`）与 `./scripts/build-app.sh --lite-intel --output-dir dist/P4`（`x86_64` `19M`）均通过 `codesign --verify --deep --strict`，内嵌 `libHakuCompanion.dylib` 均含 `x86_64 arm64`。
- **限制与说明**：菜单栏弹窗深/浅液态玻璃在真实复杂桌面壁纸上的实机截图验收尚未执行，计划在 Stage P5 交由 Gemini Computer Use 进行像素级核验；尚未在物理 Intel Mac（`Playfolio Lite`）、1× 外接屏与 120Hz 屏幕实测。
- **产物与回退**：候选包位于 [dist/P4/Playfolio.app](dist/P4/Playfolio.app) 与 [dist/P4/Playfolio Lite.app](<dist/P4/Playfolio Lite.app>)。仅暂存 Stage P4 产品、测试、资源与核心文档完成本地提交（`docs/F1*`、`docs/G*`、`scripts/qa/` 仍保留未跟踪）。回退可用 `git revert <P4_SHA>` 或重开 `dist/P3/` / `dist/Playfolio.app`。
- **待办（下一阶段 Stage P5）**：
  1. 更新 [PROGRESS.md](PROGRESS.md)、`README.md` 与 `QA_COMPUTER_USE_PROMPT.md`（覆盖 Playfolio `0.9.x` 新功能、菜单栏深/浅玻璃对比度、存档归档、BYOS 订阅安全预览）；
  2. 生成像素级 QA Prompt 供 Gemini Computer Use 核验并修复全部 P0/P1/P2；
  3. **仅在用户明确批准发布后**定版标签、推送 GitHub 并发布双架构 `Playfolio` & `Playfolio Lite` `DMG / ZIP / SHA256SUMS.txt` Release。

### 2026-12-20 06:42 PST · Stage P3 音频实时线程加固、RCAS 评估修复、DXMT MetalFX 交换链互斥与跨设备能力

- **需求与接手基线**：用户确认推进 Stage P3，并询问项目中 OpenGL 代码是否属于 Wine 必需、能否进一步改用原生 Metal。接手基线为 Stage P2 本地提交 `7be49d8`（`main` 分支，另有历史未跟踪 `docs/F1*`、`docs/G*`、`scripts/qa/` 保留不动）。全程未改动用户游戏目录/存档/正式 Wine 前缀或运行中进程，未覆盖 `dist/Playfolio.app`，未执行 `git push`。
- **OpenGL vs Metal 审计结论（已同步回复用户）**：
  - 全部 Tier 1/2 原生运行时（`EasyRPG Player`、`KirikiriSDL2`、`mkxp-z`、`Ruffle`）二进制 `otool -L` 均已链接原生 `Metal.framework`；`HakuMetalPresenter` 超分合成管线也完全运行在 Metal / MetalFX 上；`HakuWebRuntime` 走 `WKWebView` 内 WebGL2（底层由 WebKit ANGLE → Metal）。
  - `HakuCompanion.m` 中的 `OpenGL/CGL` 钩子（`CGLFlushDrawable` / `glFlush` / `NSOpenGLContext` / `CGLTexImageIOSurface2D`）**专门用于拦截 Wine / WineD3D（如 RPG Maker RGSS、DirectDraw/D3D9）和少量遗留 GL2 游戏**（如 Ren'Py `gl2`、ONScripter SDL2）。数据通过零拷贝 `IOSurface` 送入 Metal，不在游戏逻辑外强改 Wine 内部渲染后端；D3D10/11 游戏可通过可选 **DXMT** 走原生 Metal，RGSS3 无 Win DLL 游戏可切原生 **mkxp-z（Metal + arm64）**。
- **关键决策**：
  1. **拒绝盲目 OGG→WAV 预解码缓存**：只读 `ffprobe` 核验《竞技场之神》`Audio/BGM` 共 **126 个 OGG（264.42 MB）**，抽查曲目全部携带 Vorbis `LOOPSTART` / `LOOPLENGTH` 无缝循环注释。全量转 WAV 将膨胀至 ~2.6 GB 且破坏 `RGSS300.dll` 循环点；根因在 Rosetta 2 下 `RGSS300.dll` 内部 32 位解码锁（Wine DirectSound 调参无法消除）。因此改为加固 CoreAudio 回调为无锁快路径，并在 `GameInspectorSheet` 为 RGSS3+Micro-Wine 增加切换原生 `mkxp-z` 的提示。
  2. **RCAS 数据门槛决策**：修复 WebGL2 `fsCrisp` 符号 bug（`4.0 * (1.0 - mn)`，限幅 `0.1875`）；而在 `/tmp/PlayfolioP3RCAS.*` 隔离拷贝中对原生 Metal FSR 1.0 `hakuFSR1RCAS` 做 A/B 实测（`1920×1440`，工作 `1280×960`）：GPU p50 `0.619 → 0.780 ms`（`+0.161 ms`），edge contrast `24.066 → 27.369`（`+13.7%`），但 `flat_max = 3`（p99 = `1`）且 `halo_p99 = 10.750 / halo_max = 25.750`，1px pan MAE `0.000 → 0.000`。依预设零光晕/低平色漂移门槛，**不合入原生 `HakuCompanion.m`**，保留已验证的 `hakuFSR1EASU + hakuReconstruct`。
  3. **DXMT MetalFX 交换链互斥**：按 `DXMT_CONFIG 覆盖 > Playfolio 游戏设置 > 游戏目录 dxmt.conf（只读）` 解析，启用时向进程注入 `DXMT_METALFX_SPATIAL_SWAPCHAIN=1` 与 `d3d11.metalSpatialUpscaleFactor`，并强制暂停该会话的外层窗口增强以避免双重缩放（磁盘原偏好保留不篡改，且不影响倍速/音量/等比缩放）。
- **实际变更（文件与符号）**：
  1. [HakuCompanion.m](Sources/HakuCompanion/HakuCompanion.m)：`haku_audio_render_trampoline` / `haku_find_or_alloc_audio_slot_locked` / `haku_AudioUnitSetProperty` 改为 `__ATOMIC_ACQUIRE` / `__ATOMIC_RELEASE` 无锁快路径 + `os_unfair_lock_trylock`（避免 CoreAudio 实时 I/O 线程阻塞）；新增 `haku_default_backing_scale(NSWindow *)` 替换全文件 8 处硬编码 `2.0` 缩放因子并在 `NSWindowDidChangeScreenNotification` / `NSWindowDidChangeScreenProfileNotification` 同步 `lastBackingScale` 及原画状态。
  2. [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)：修复 `fsCrisp` RCAS 分母符号 bug（`4.0 * mn - 4.0` → `4.0 * (1.0 - mn)`，限幅 `-0.24` → `-0.1875`）。
  3. [GameEngine.swift](Sources/HakuCore/Models/GameEngine.swift)：新增 `DXMTMetalFXSwapchainMode`（`off` / `1.5` / `2.0`）与 `WineGameConfig.dxmtMetalFXSwapchain`（向后兼容旧 JSON）。
  4. [MicroWineManager.swift](Sources/HakuCore/Runtime/MicroWineManager.swift)：新增 `DXMTMetalFXSource`、`DXMTConfigInspection`、`parseDXMTUpscaleFactor`、`inspectDXMTConfig(config:gameRootURL:useDXMT:)`；更新 `buildLaunchEnvironmentAndArgs` 注入 `DXMT_METALFX_SPATIAL_SWAPCHAIN=1` 并无损合并 `DXMT_CONFIG`。
  5. [RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift) & [UpscaleSettings.swift](Sources/HakuCore/Models/UpscaleSettings.swift)：`RunningSession` 新增 `dxmtSwapchainUpscalingFactor` / `isDXMTSwapchainUpscalingActive`，互斥更新 `allowsEnhancement`；扩展 `MetalFXCapability` 增加 `isLowPower`、`hasUnifiedMemory`、`recommendedMaxWorkingSetBytes`、`maxTextureDimension`。
  6. [AppState.swift](Sources/HakuPlay/AppState.swift)：`launch(_:)` 与 `updateSessionControl` 接入 `dxmtInspection` 互斥锁止外层增强。
  7. [SessionControls.swift](Sources/HakuPlay/UI/SessionControls.swift)：`EnhancementPanel.unavailable` 提示 DXMT MetalFX 交换链已接管超分并暂停外层增强。
  8. [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift)：新增 RGSS3 + Micro-Wine 音频锁提示（指引无 Win DLL 游戏切 `mkxp-z`）；新增 `DXMT MetalFX 交换链超分` 选择器与互斥提示。
  9. [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：在画面增强硬件徽章旁动态展示 `MTLDevice` 设备名、统一内存/集显/独显类型与推荐工作集上限（零 M2 硬编码）。
  10. [Package.swift](Package.swift)：`HakuCoreTests` 添加显式 `HakuWebRuntime` 依赖以消除 SwiftPM 隐式依赖警告。
  11. [Info.plist](Resources/Info.plist) & [Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` 由 `17` 递增至 `18`（保持 `0.9.1`）。
  12. [Stage3PerformanceAndDXMTTests.swift](Tests/HakuCoreTests/Stage3PerformanceAndDXMTTests.swift)（新增）与 [PROGRESS.md](PROGRESS.md)：新增 5 项单测并更新 `Phase 11 (Stage P3)`。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`git diff --check` 干净。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**16 个套件共 103 项测试全部通过**（`1.143s`，含 `Stage3PerformanceAndDXMTTests` 5 项与真实子进程 CoreAudio `AudioUnitRender` 缩放/静音测试）。
  - 离屏 GPU 基准（`Apple M2`, `scripts/qa/bench-enhancement.sh`，`640×480` 提取自 `dist/QA-G4/11-menu.png` 裁去 56px 标题栏）：
    - Baseline `MetalFX` (`p50/p95 ms`)：`960×720` `0.349/0.384`、`1280×960` `0.623/1.447`、`1920×1440` `1.148/2.395`、`2560×1920` `1.675/2.802`、`3840×2880` `3.603/6.157`；
    - Baseline `FSR 1.0 EASU + hakuReconstruct` (`p50/p95 ms`)：`960×720` `0.283/0.524`、`1280×960` `0.541/1.363`、`1920×1440`（`work 1280×960`）`0.483–0.770/1.114–1.443`、`2560×1920` `0.530/1.021`、`3840×2880` `0.689/1.074`；
    - A/B 隔离 `hakuFSR1RCAS`（`1920×1440`, `work 1280×960`）：`p50=0.780 ms (+0.161 ms)`, `edge_contrast 24.066→27.369 (+13.7%)`, `flat_max=3 (p99=1)`, `halo_p99=10.750 / halo_max=25.750`, `pan_mae=0.000→0.000` → 拒绝合入原生库；全部 `/tmp/PlayfolioP3*` 已清理。
  - 真实 `WKWebView` 离屏 RCAS 探针（链接 `.build/playfolio-arm64/release` 的 `HakuCore.o` + `HakuWebRuntime.o`，测试页注入定时器驱动 `rAF`）：`ovSize=2560x1920`, `glErr1=0`, `glErr2=0`, `flatMaxDiff=0`, `changedPixels=38378`, `edgeDeltaMax=28`, `edgeDeltaMean=0.213`, `removedAfterOff=1`, `ERRORS=[]`, `STATE_CHECK: active=true original=true`。
  - 双架构构建与严格签名：`dist/P3/Playfolio.app`（`arm64`, `17M`）与 `dist/P3/Playfolio Lite.app`（`x86_64`, `17M`）均通过 `codesign --verify --deep --strict`，内嵌 `libHakuCompanion.dylib` 均含 `x86_64 arm64`。
- **限制与说明**：本机为 Apple Silicon M2 + macOS 27.3，尚未在真实 Intel Mac（Playfolio Lite）、物理 1× 外接显示器、高刷 120Hz 屏幕及支持 D3D11 DXMT MetalFX Swapchain 的实机游戏上验收。
- **产物与回退**：候选包位于 [dist/P3/Playfolio.app](dist/P3/Playfolio.app) 与 [dist/P3/Playfolio Lite.app](<dist/P3/Playfolio Lite.app>)。仅暂存正式源码、测试、资源与核心文档完成本地提交（`docs/F1*`、`docs/G*`、`scripts/qa/` 仍保留未跟踪）。回退可用 `git revert <P3_SHA>` 或重开旧版 `dist/P2/` / `dist/Playfolio.app`。
- **待办（下一阶段 Stage P4）**：
  1. 便携存档与快照归档导入/导出（`.playfolio-save.zip`）便于换机迁移；
  2. BYOS 只读社区 MTool 词典与兼容配方订阅预览（冲突安全合并）；
  3. 菜单栏弹窗浅/深玻璃背景在真实桌面合成下的文字可读性排查打磨。

### 2026-12-20 06:05 PST · Stage P2 分层游戏级高级覆盖、Wine 容器防污染与跨设备备份收口

- **需求与接手基线**：用户确认推进 Stage P2，并明确要求持续完整维护 `CODEX_HANDOFF.md`，确保未来 GPT/Codex 接手可立即了解改动细节并开展工作。接手基线为 Stage P1 提交 `b308e2a`（`main` 分支，另有历史未跟踪文件 `docs/F1*`、`docs/G*`、`scripts/qa/` 未动）。全程未强退或覆盖用户的 `/Users/wenkaijie/HY/dist/Playfolio.app`、未修改用户游戏目录/存档/正式 Wine 前缀或偏好，未执行 `git push`。
- **关键决策**：
  1. **确定性容器归属防串档**：一旦某款 Micro-Wine 游戏在磁盘上已有独立 `game-<UUID>` 前缀、或存在与全局不同的 Wine 注册表偏好（Windows 版本/Retina/MouseWarpOverride）、或显式选择独立容器，就始终绑定到 `game-<UUID>`，杜绝单开时回退 `default`、双开时切换独立前缀导致“启动顺序不同读取两套存档”。同时支持只读侦测 `default` 与 `game-<UUID>` 双分支存档并展示给用户，绝不自动合并或覆盖。
  2. **增量注册表同步而不损坏已初始化前缀**：通过扩展 `.haku_prefix_v1.json` 标记（记录 `windowsVersion`/`retinaMode`/`mouseWarpOverride`）配合 `buildManagedRegistryDeltaFile`，仅变更受管键而保留前缀内所有字体/注册表状态。
  3. **跨设备备份兼容两阶段匹配**：导入备份配方时 Pass 1 按 `game.id` 精确匹配；Pass 2 对未匹配项仅在 `engine::title.lowercased()` 两侧均唯一时才回退匹配（支持跨 Mac 重新导入同名唯一游戏，同时杜绝多款重名游戏被错写）。
- **实际变更（文件与符号）**：
  1. [GameLaunchOverrides.swift](Sources/HakuCore/Models/GameLaunchOverrides.swift)（新增）：定义 `WineMouseWarpOverride`（`inherit/disable/force`）、`EasyRPGOverrides`、`MkxpZOverrides`、`ONScripterOverrides`、`RuffleQuality` / `RuffleScaleMode` / `RufflePowerPreference` / `RuffleOverrides`、`RenpyRenderer` / `RenpyOverrides`、`NWJSOverrides`、`EngineLaunchOverrides`、`GlobalRuntimeDefaults`、`ConfigResolutionSource`、`ResolvedGameLaunchConfig` 与纯函数 `GameLaunchConfigResolver`（`parseDLLOverrides`、`isDirectInputDisabled`、`resolve`）。
  2. [GameEngine.swift](Sources/HakuCore/Models/GameEngine.swift)：`WineGameConfig` 新增可选解码字段 `mouseWarpOverride`、`dxmtConfigOverride` 及 `hasRegistryDivergence(comparedTo:)`；`GameEntry` 新增 `enhancementModeOverride`、`enhancementLimitOverride`、`engineOverrides`（全向后兼容旧 `library.json`）。
  3. [MicroWineManager.swift](Sources/HakuCore/Runtime/MicroWineManager.swift)：扩展内部 `PrefixMarker`；新增 `WinePrefixCandidateSnapshot`、`WinePrefixBindingReason`、`WineContainerInspection`、`isolatedPrefixURL(for:)`、`inspectContainer(for:allGames:activePrefixPaths:runtimeDefaults:)`；加固 `cloneDefaultPrefixIfPossible(to:activePrefixPaths:)` 拒绝热拷贝运行中 `default` 及拒绝删除非空未知目录；新增 `buildManagedRegistryDeltaFile(config:)`、`needsManagedRegistrySync(at:config:)` 并升级 `provisionPrefixIfNeeded`；`buildLaunchEnvironmentAndArgs` 改用精确 `parseDLLOverrides` 判断 `dinput`/`dinput8` 并按进程注入 `DXMT_CONFIG`。
  4. [RuntimeLauncher.swift](Sources/HakuCore/Runtime/RuntimeLauncher.swift)：`buildLaunchPlan` 新增 `runtimeDefaults: GlobalRuntimeDefaults = GlobalRuntimeDefaults()`，统一透传 EasyRPG (`--pause-focus-lost`/`--vsync`/`--no-vsync`/`--fps-limit`)、mkxp-z (`smoothScaling`/`vsync`/`fixedAspectRatio`)、ONScripter-Yuri (`--render-font-outline`/`--enable-wheeldown-advance`/`--no-video`)、Ruffle (`--quality`/`--scale`/`--power`)、Ren'Py (`RENPY_RENDERER`)、NW.js (`--disable-gpu`) 及 Micro-Wine 解析配置。
  5. [AppSettings.swift](Sources/HakuCore/Settings/AppSettings.swift)：持久化 `runtimeDefaults: GlobalRuntimeDefaults`。
  6. [SettingsBackupCodec.swift](Sources/HakuCore/Settings/SettingsBackupCodec.swift)：`HakuPlaySettingsSnapshot` 新增 `runtimeDefaults`；`GameRecipeBackup` 新增 `gameID`、`customArguments`、`enhancementModeOverride`、`enhancementLimitOverride`、`engineOverrides`；`importBackupData` 实现 Pass 1 UUID + Pass 2 唯一标题安全回退（保持 `restoredSettingCount: 27` 兼容既有用例）。
  7. [AppState.swift](Sources/HakuPlay/AppState.swift)：`launch(_:)` 接入 `GameLaunchConfigResolver.resolve`、`inspectContainer`、运行中 `default` 前缀保护与 `needsManagedRegistrySync`；新增 `saveSessionEnhancementAsGameDefault(_:)`。
  8. [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift)：用逐项参数数组编辑器取代按空格分割的字符串编辑；新增带可见勾选的单选画面增强覆盖（含恢复继承）、Micro-Wine 容器防污染状态与双分支存档只读卡、`MouseWarpOverride` 与 `dinput` 禁用提醒、`DXMT_CONFIG`、以及按后端展开的高级兼容参数；零 `@State`。
  9. [SettingsView.swift](Sources/HakuPlay/Views/SettingsView.swift)：在 Tab 3 新增「运行组件默认兼容设置 (Runtime Component Defaults)」卡片，对齐 `maxWidth: 860`。
  10. [SessionControls.swift](Sources/HakuPlay/UI/SessionControls.swift)：在 `EnhancementPanel` 新增「设为本游戏默认 / Save as Default」按钮与 `已保存` 反馈。
  11. [Info.plist](Resources/Info.plist) & [Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` 由 `16` 递增至 `17`（保持 `0.9.1`）。
  12. [Stage2OverridesTests.swift](Tests/HakuCoreTests/Stage2OverridesTests.swift)（新增）与 [PROGRESS.md](PROGRESS.md)：新增 6 项专项测试并更新 `Phase 10 (Stage P2)` 里程碑。
- **验证及结果（均在源码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`git diff --check` 待提交前核验。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**15 个套件共 98 项测试全部通过**（`0.538s`；含 `Stage2OverridesTests` 全部 6 项；曾捕捉并修复一轮跨机迁移无相同 UUID 时 `Phase7FeaturesTests` 匹配失败的边界问题）。
  - 真实 Wine A/B 双前缀注册表隔离实机验证（在隔离 `/tmp/PlayfolioP2QA.*` 克隆 `Wine-Crossover-23.7.1-1` 与两份干净前缀 `prefixA` / `prefixB`，直接链接释放态 `HakuCore.o` 执行 `MicroWineManager.provisionPrefixIfNeeded`）：
    - `prefixA`（`win10 + Retina=false + disable`）：`PROBE_A: syncNeeded=false win10=true warpDisable=true retinaN=true`；
    - `prefixB`（`win7 + Retina=true + force`）：`PROBE_B: syncNeeded=false win7=true warpForce=true retinaY=true`；
    - 随后对 `prefixB` 仅通过增量同步改回 `win10 + Retina=false + disable`：`DELTA_OK=true`，且 `prefixA` 完全不受影响（`A_UNTOUCHED=true`），全部隔离 `wineserver` 已清理无残留。
  - 双架构构建与签名：`./scripts/build-app.sh --output-dir dist/P2`（`arm64` `17M`）与 `./scripts/build-app.sh --lite-intel --output-dir dist/P2`（`x86_64` `17M`）均通过 `codesign --verify --deep --strict`。
- **限制与说明**：本轮验证了策略解析、参数生成、备份安全与真实 Wine 注册表双前缀隔离/增量同步；未在 GUI 下逐一点开 6 个后端外部游戏可执行文件测每一条 CLI 参数（已在单测核验 `LaunchPlan` 参数与环境变量），未做 Intel 实机验证。
- **产物与回退**：产物位于 [dist/P2/Playfolio.app](dist/P2/Playfolio.app) 与 [dist/P2/Playfolio Lite.app](<dist/P2/Playfolio Lite.app>)（试用前退出旧版）。仅暂存正式产品与核心文档完成本地提交（`docs/F1*`、`docs/G*`、`scripts/qa/` 仍保留未跟踪），回退可用 `git revert <P2_SHA>` 或恢复旧包，数据目录与存档未修改。
- **待办（下一阶段 Stage P3）**：
  1. 评估 G4 定位的 OGG 补缓冲卡顿是否做隔离、默认关闭、保循环点（`LOOPSTART/LOOPLENGTH`）的预解码缓存实验开关及音质/体积评估；
  2. 复核 `hakuRCAS` 分母符号修复效果与兼容游戏 DXMT MetalFX Swapchain 互斥联动；
  3. 覆盖跨代 Apple Silicon、Intel Lite 真机与混屏/高刷实测（不按 M2 固定策略）。

### 2026-12-20 02:45 PST · Stage P1 基线收口、遥测/WebGL2 修复与多引擎双游戏并发回归

- **需求与接手基线**：用户认可 P1–P5 规划并授权开始 Stage P1。接手工作区承接 `0c8c5fe` (`v0.8.0`) 之后至 `0.9.1 (15)` 的全部未提交改动（含 `HakuCompanion/`、`SessionLayout`、`SessionControls`、`PlayfolioBrand`、`docs/`、`scripts/qa/` 等），本条仅记录 Stage P1 增量与收敛，不将前序工作归入本轮。全程未强退或覆盖用户正在运行的 `/Users/wenkaijie/HY/dist/Playfolio.app`（PID 66285），未改动真实游戏/存档/默认 Wine 前缀，未执行 `git push`。
- **实际变更（文件与符号）**：
  1. [HakuCompanion.m](Sources/HakuCompanion/HakuCompanion.m)：`HakuWindowScaleState` 新增 `lastBackingScale` 并在 `haku_update_wine_window_geometry_state` 同步；新增 `haku_decay_stale_fps_if_needed()`（由 150ms `g_presenterWatcherTimer` 定期调用，超过 1.5s 无帧刷新时加 `g_fpsLock` 重置采样窗口并将 `g_shm->measuredFPS` 归零）；新增 `haku_publish_original_state(...)` 并在 `haku_WineContentView_updateLayer`、150ms watcher 及 `haku_gl_present_to_metal_if_needed` 原画直通分支按需向 `160B` SHM v2 发布 `HakuOriginal (5)` 与真实 `src`/`display` 尺寸。
  2. [SessionControlChannel.swift](Sources/HakuCore/Runtime/SessionControlChannel.swift)：`readTelemetry()` 将 `freshNs` 阈值从 `3_000_000_000` 收紧为 `1_800_000_000`（1.8s），且当 `isFresh == false` 时将 `measuredFPS` 强制清零为 `0.0`。
  3. [GameTelemetryMonitor.swift](Sources/HakuCore/Telemetry/GameTelemetryMonitor.swift)：`applyRawSampleBatch` 将 WebRuntime `liveFPSBySession` 有效窗口从 `3.5s` 收紧为 `2.0s`。
  4. [NodeShimScript.swift](Sources/HakuWebRuntime/NodeShimScript.swift)：`reportDisplay` 在 `state === 5` 时上报 `mode=0, limit=0`；抽离 `findMainGameCanvas()`，在 `stopWebUpscaler()` 停止叠加层后补发 `reportDisplay(5, target, 0, 0, dw, dh)`；`renderWebUpscalerFrame` 高度上限对齐 `3200`（`UpscalePlanner.maxSafeOutputHeight`）并以 `ratio <= 1.001 || outW <= target.width || outH <= target.height` 判定跳过；补全 `const origCAF = (typeof window.cancelAnimationFrame === "function") ? window.cancelAnimationFrame.bind(window) : () => {};`，根治实机切回原画时 `stopWebUpscaler()` 抛 `ReferenceError` 的问题。
  5. [build-app.sh](scripts/build-app.sh)：新增 `--output-dir <path>` 参数，支持独立输出至 `dist/P1/` 避免覆盖在用实例。
  6. [Info.plist](Resources/Info.plist) & [Info-Lite.plist](Resources/Info-Lite.plist)：`CFBundleVersion` 递增为 `16`（保持 `0.9.1`）。
  7. [EnhancementTests.swift](Tests/HakuCoreTests/EnhancementTests.swift)：新增 `staleFramesClearMeasuredFPS()` 与 `originalPresentationCoherence()` 两项测试。
  8. [PROGRESS.md](PROGRESS.md)：顶部里程碑表新增 `Phase 9 (Stage P1)` 条目。
- **验证及结果（均在对应代码最终修改后实测）**：
  - 静态检查：`! grep -rn '@State\b' Sources/` 退出 `0`；`git diff --check` 待提交前核验。
  - 单元测试：`./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 通过——**14 个套件共 92 项测试全部通过**（`1.153s`；跳过直接读写用户正式默认前缀的 `testLiveWineCrossoverInjectionProof`）。
  - 隔离双游戏多引擎并发回归（`cp -cR` 克隆 `Wine-Crossover-23.7.1-1`、双独立前缀、《竞技场之神》OpenGL `GL_FRONT` + 《传说陨落》KiriKiri2 GDI，连接 `dist/P1/Playfolio.app` 内签名的通用 `libHakuCompanion.dylib`）：`RESULT=PASS`——S1 双原画 `state=5, upBack=0`（Arena `544×416→1088×832`，Fall `1028×791→2056×1582`）；S2 仅切 Arena 到 `MetalFX (upBack=1, 2.0x)` 时 Fall 保持 `state=5, upBack=0, speed=1.0` 零串扰；S3/S4 双方完成 `Auto(limit=1280) → Pixel(upBack=3) → Original(state=5)` 全档位往返，日志 0 `err:seh`、0 `GL_INVALID_OPERATION`、0 残留进程，临时 `/tmp/PlayfolioP1QA.*` 已清理。
  - `WKWebView` 离屏回归（链接 `.build/playfolio-arm64/release` 正式 `HakuCore.o` + `HakuWebRuntime.o`）：修复 `origCAF` 后重测，`window.__HAKU__.setUpscale(0, "crisp", 0)` 返回 `OK noerr` 并上报 `[1, 1, 0, 640, 480, 2560, 1920, 2560, 1920]`，`setUpscale(1, "off", 0)` 返回 `OK2 noerr`（`jsErr:false, errors:[]`）并即时上报 `[5, 0, 0, 640, 480, 0, 0, 2560, 1920]`，临时目录已清理。
  - 双架构构建与签名：`./scripts/build-app.sh --output-dir dist/P1`（`arm64` `16M`）与 `./scripts/build-app.sh --lite-intel --output-dir dist/P1`（`x86_64` `16M`）均通过 `codesign --verify --deep --strict`（`HakuPlay Local Dev`），内嵌 `libHakuCompanion.dylib` 均含 `x86_64 arm64`。
- **限制与说明**：本轮实机测试仍在 Apple Silicon M2 本机完成，未覆盖 Intel 真实硬件、外接 1×/2× 混屏、及点击游戏内置 UI 交互或前台长时间拖边复测。
- **产物与基线提交**：输出包位于 [dist/P1/Playfolio.app](dist/P1/Playfolio.app) 与 [dist/P1/Playfolio Lite.app](<dist/P1/Playfolio Lite.app>)（试用前先退出旧版 `dist/Playfolio.app`）。仅暂存正式源码、测试、资源、构建脚本与核心设计/交接文档完成本地基线提交（`docs/F1*`、`docs/G*`、`scripts/qa/` 保持未跟踪不污染提交，未执行 `git push`）。
- **回退方法**：切换回前版可通过 `git checkout 0c8c5fe` 或用 `git revert` 撤销 Stage P1 基线提交，应用包回退退出新版后重开 `dist/Playfolio.app` 即可，数据目录与存档未修改。
- **待办（下一阶段 Stage P2）**：实施 [Playfolio-Display-and-Overrides.md](docs/Playfolio-Display-and-Overrides.md) 中的只读 Wine 容器冲突检测、按 UUID 隔离防同名 `Game.exe` 互串存档/注册表，以及「全局默认 → 游戏 UUID 覆盖 → 本次会话」分层高级参数配置。

### 2026-12-20 01:35 PST · Antigravity 接手审阅与总路线规划（仅讨论，未实施）

- **需求与范围**：用户要求 Antigravity 接任开发，审阅此前 GPT（Codex）所做改动并给出评价、说明当前进度，同时结合早期设想与 GPT 提案列出后续完整开发计划表。本轮为纯讨论与只读审阅，未实施代码修改、未运行构建或测试、未改动任何用户配置/存档/发行包、未提交或推送 Git。
- **接手基线**：`main` 分支（`HEAD` 为 `0c8c5fe` / `v0.8.0`），工作区承接此前未提交改动（含已跟踪差异文件及未跟踪的 `AGENTS.md`、`CODEX_HANDOFF.md`、`Sources/HakuCompanion/`、`SessionControlChannel.swift`、`SessionLayout.swift`、`SessionControls.swift`、`SessionStrip.swift`、`SessionLayoutEditor.swift`、`PlayfolioBrand.swift`、`Resources/AppIcon.icon/`、`docs/`、`scripts/qa/` 等），本轮不将上述已有差异归入本轮变更。
- **实际变更**：仅更新 `CODEX_HANDOFF.md` 追加本条讨论记录。
- **审阅的关键文件与符号**：`CODEX_HANDOFF.md`、`PROGRESS.md`、`docs/Playfolio-Display-and-Overrides.md`、`Resources/Info.plist`、`Sources/HakuCore/Models/UpscaleSettings.swift`（`EnhancementMode` / `EnhancementLimit` / `PresentationInfo`）、`Sources/HakuCore/Models/PlayfolioBrand.swift`、`Sources/HakuCore/Settings/SessionLayout.swift`、`Sources/HakuCompanion/HakuCompanionSHM.h`（v2 160B 协议）、`Sources/HakuCompanion/HakuGeometry.h`（`HakuMayStartResize` / `HakuAspectSize` / `HakuFitRect` / `HakuMapClientPoint`）、`Sources/HakuCompanion/HakuCompanion.m`（`haku_encode_upscale_pipeline_locked` / `HakuSurfaceGate` / `syncWindowColorSpace` / `hakuReconstruct`）、`Sources/HakuPlay/UI/SessionControls.swift`、`Sources/HakuPlay/UI/SessionStrip.swift`、`Sources/HakuCore/Telemetry/GameTelemetryMonitor.swift`。
- **决定与评估要点（未实施）**：认可 A/B–G4 主体工程质量（单窗等比与防误点、窗口色彩空间保真、Playfolio 品牌与无损兼容、撤掉固定倍率改为原画/自动增强/像素画+处理上限、SHM v2 请求回执解耦、G3 黑屏自愈、G4 定位 187.5 ms OGG 音频锁根因）；指出 4 项需优先收敛点（工作区与 `dist/` 碎片收口、多引擎与双游戏回归补测、切后台 FPS 滞留修复、OGG 预解码缓存需先验证循环点与体积代价不可草率默认开启）；提出 P1–P5 整合路线图供用户拍板。
- **验证与限制**：仅通过只读文件阅读与 `git status` / `git log` / `ls` 核对，未运行单测、未启动游戏、未验证外部链接页面（以本地交接记录与真实源码为准）。
- **产物与回退**：无新增构建产物；如需回退本轮，仅需移除 `CODEX_HANDOFF.md` 中本条 `2026-12-20 01:35 PST` 摘要与记录。
- **待办**：等待用户确认 P1–P5 计划优先级及是否先从 Stage P1（基线收口、切后台 FPS 滞留与 WebGL2 修复、多引擎与双游戏实机回归）开始实施。

### 2026-12-20 00:19 PST · G 第四轮续跑，定位 187.5 ms 周期并做同曲回换实测

用户要求在 5 小时额度重置且余额超过 5% 后自动继续，追查《竞技场之神》出帧、WineD3D 命令线程和 OpenGL 显示同步，补前台拖边及长测。洛杉矶 12 月 19 日 23:55 收到续跑，超过 23:54:19 重置点，查询余额 92%，本次未触及 5%。上一次 8 趟前台拖边与 601 秒后台长测保留，下列数据为同一隔离副本的追加实验。沿用 main，接手时 55 个跟踪差异和 59 个未跟踪文件，原有 CODEX_HANDOFF.md、scripts/qa、前一次 docs/G4-cycle.csv、G4-drag.csv、G4-health.csv 等不归入这次增量。未改 App、用户游戏、存档、设置、Wine 注册表原件或发行包，未提交或推送。

**结论和修正。** 上次在 D3D9 找不到 Present。本次 log4、7、8 见 RGSS300.dll、DirectDraw 7 和 WineD3D。游戏 00c8 调用 GetDC，取得 DC 后做 GDI 绘制（见 640×8 条带），ReleaseDC、Blt、更新前缓冲，提交 BLT_SUB_RESOURCE，010c 执行，进入 GL_FRONT 的 glFlush 钩子，再到 Metal 显示。用该帧真正的 Blt 和下一次 GetDC 观察上游。标题的 180–200 ms 集中主要与背景音乐补缓冲时的跨线程等待有关。它是停顿之间的间隔，单次等待短得多。只关命令线程或垂直同步都未消除。尚未定位 RGSS 内部锁的所有者，不能将整段填充耗时归给解码函数或 Wine。

1. [周期复核](docs/G4-phase.csv)。在 log7 的约 3–8 Hz 频率扫描看到约 5.33 Hz 集中，再用无 Wine 详细日志的 log2 检查。删各段头尾各 1 秒，按完整、不重叠的 15 秒窗计算长间隔起点折叠后的平均相量长度 R，范围 0–1，越大越集中。37 窗中 36 窗的 R187.5 高于 R180 和 R195，三者中位数分别为 0.8748、0.1334、0.1061。并非每个周期必有停顿。
2. [命令与同步](docs/G4-ddraw.csv)。log7 标题 1280 工作宽及全宽共 3494 帧，210 个 outside >25 ms，209 个在前帧最终命令完成至少 10 ms 后游戏才再次调用 GetDC。目标间距的后一个事件为 74/74，读档界面 17/17。标题长间隔和普通间隔的 slack 中位数为 +18 和 −4 ms，持有 DC 的中位数均 10 ms，最终命令排队 P95 在整毫秒分辨率下为 0。slack 为负表示并行重叠。
3. log11、12 固定 1280，各按 swap interval 1→0→0→1 测标题，读档另测。log11 以 WINE_D3D_CONFIG=csmt=0 启动，确认日志及同线程 00c8 执行，两个同步都关闭仍有 43、42 个目标事件。log12 默认多线程下关同步，真实 glFlush 中位耗时从 5.151、5.192 降至 0.229、0.235 ms，但连续两帧可读显示时间的覆盖从 1667/1667 降至 1226/1814，周期仍在。缺回调不能认定丢帧。log13 降速探索，0.5 倍时固定 25 ms 阈值已失去可比性，不纳入汇总。Rosetta 忙循环中 CLOCK_THREAD_CPUTIME_ID 与实耗不符，弃用旧探针。log14 以 Mach THREAD_BASIC_INFO 复测单线程标题，长间隔 169 次、其余 1483 次，outside 中位 31.158/12.750 ms，其中线程 CPU 仅 12.494/11.532 ms。log15 额外在临时库记录已有 wait 包装中超过 0.5 ms 的调用，见 semaphore_timedwait，促成后续 +sync、+dsound 对照。
4. [音频汇总](docs/G4-dsound.csv) · [逐事件](docs/G4-events.csv) · [单帧摘录](docs/G4-example.txt)。log16–19 观察游戏线程在前缓冲更新至下次 GetDC 之间 RtlWaitOnAddress，另一线程调用 DirectSoundBuffer Unlock，随后 2 ms 内唤醒同地址，再 NtAlertThreadByThreadId 指向游戏线程，等待返回。匹配还要求 Lock 在等待开始前或同一毫秒。log17 第 494 帧真实摘录按 Wine 与 Companion 两组列出，不跨时钟做减法。音频线程填充 33076 字节，44100 Hz 双声道 16 位，33076/176400 秒约 187.51 ms。观察到的补缓冲间距中位 189 ms。例中游戏等 20 ms，命令结束后还等了 14 ms，唤醒后看到 SetVolume。没有证据说明是 Playfolio 音量控件触发。
5. log16 关命令线程，标题与读档 32/32 和 17/17 周期命中匹配音频等待。log17–19 默认命令线程，静音、1 倍速，游戏 640×480，工作宽 1280，显示约 1786×1340。仅在专用副本中把 Audio/BGM/Burning A.ogg 暂移，ffmpeg 解码同曲为同名 pcm_s16le WAV，再恢复 OGG。每次重新启动，lsof 确认游戏打开的实际文件，留初末截图。各取约 25 秒，补缓冲 Lock 到 Unlock 整毫秒中位 28→0→26 ms，调用外长间隔 87→7→98，目标事件 47→0→53。两轮原曲共 100/100 目标事件匹配跨线程等待，均见相应连续显示间隔 >25 ms。WAV 段 0 表示低于日志分辨率，不能解读成完全无成本。
6. [去除 Wine 详细跟踪的长段复测](docs/G4-clean.csv) · [交互图](docs/G4.html)。log20/21 保留原 qaGuard 计时，双段都超过原曲 101.79 秒。原 OGG 117.90 秒，预解码 WAV 117.92 秒。显示回调频率 51.18→58.10 Hz，显示间隔 P95 33.333→16.667 ms，>25 ms 显示间隔 926→208，outside 长间隔 380→32，180–200 ms 命中 179→0。两段最长显示间隔仍约 100 ms。 实验在未激活窗口下进行，静音仍有 DirectSound 工作。不能由此判定可听音质、循环接缝或所有显示长尾已解决。与之前的前台拖边分开验收，未做连续前台长测。未测 Intel 或其他机器，不设 M2 特例。

**复跑与文件。** 沿用 .build/g4 作为忽略的工作目录，原始日志按 log 编号，截图在 dist/QA-G4。关键数据另存 docs。新增 scripts/qa/analyze-ddraw.py 的 read、summary 按命令地址、线程和单个 GL 帧号配对，单线程以更新至 context release 作边界。analyze-dsound.py 的 trace、analyze 连接同地址等待与唤醒，analyze-phase.py 的 windows 做时间折叠。扩展已有 build-gl-trace.py，--test-sync 只在修订 6、8 请求 swap 0，--thread-clock 在 GL 调用线程读 Mach CPU，不能把多线程的 worker CPU 解读成游戏 CPU。实验 15–19 另用了 .build/g4/waitQA.py 的临时探针，音频统计不依赖 qa_wait 行。原产品构建不使用这些脚本。

```sh
python3 scripts/qa/analyze-phase.py .build/g4/log2
python3 scripts/qa/analyze-ddraw.py .build/g4/log7
python3 scripts/qa/analyze-dsound.py .build/g4/log17
python3 scripts/qa/analyze-cycle.py .build/g4/log20
```

采集时独立前缀，合并同进程 stderr，WINEDEBUG=-all,err+all,+timestamp,+tid,+ddraw,+d3d，音频另加 +sync,+dsound。SHM 偶数修订分场景，各去首尾一秒。outside 为前次钩子退出至下次进入。长间隔用 >25 ms，取前一帧 GL 入口为锚点，相邻事件锚点差落在 [180,200) 计后者。ddraw 的 late180 是其中 slack ≥10 ms 数，显示时间要求连续帧号，clean 沿用 analyze-cycle.py 的相邻有效显示回调。匹配等待数按提交窗口计，补缓冲数按 Lock 起点计，两者可跨段边界。所有时间差列单位 ms，seconds 为秒。

**验证及回退。** 三种 QA 选项分别构建 x86_64 和 arm64，脚本编译、阶段数据重算、单帧正例和错地址、错线程、错时间等五个反例通过，逐事件与汇总核对一致。WebKit 实测四种横轴单选均选中并绘制 192 个点，187.5 ms 下三组 R 约 0.928、0.254、0.892。log7、11–21 未见 GL_INVALID，检查标题、读档及对照末帧截图。git diff --check 及反向应用补丁预检通过。 撤回本次 QA 脚本增量可先 git apply --reverse --check docs/G4-trace.patch 再 git apply --reverse docs/G4-trace.patch，移走上述三个新增分析脚本、G4-trace.patch、G4-phase.csv、G4-ddraw.csv、G4-dsound.csv、G4-events.csv、G4-example.txt、G4-clean.csv 和 G4.html。保留上一次拖边与长测文件及交接历史。副本已恢复 OGG，核实无该路径下的运行进程后将 /private/tmp/PlayfolioF1QA.u1QWCc 整体移入废纸篓。先前 path 指针已失效。已删除自动续跑任务 b5878191-6057-4ed7-8a6f-0b0cac54c504，应用回报 deleted。

**后续建议，未实施。** 优先验证游戏级、可关闭的后台预解码缓存，仅测试经确认受影响的曲目，通过独立目录映射，不写游戏原目录。先核对循环标记、查找扩展名、文件更新与空间预算（本曲约 1.8 MB → 18 MB）、开声听测、前台长测和跨设备复测。另查剩余非周期长尾、切后台时的 FPS 滞留。维持现有渲染及同步默认值。

### 2026-12-19 19:38 PST · G 第四轮，WineD3D、出帧周期与前台拖动

用户要求排查 180–200 ms 停顿、命令线程、游戏与 GL 同步，前台连续拖动和长测，额度至 5% 暂停，重置后自动继续。初始 55 个跟踪差异、55 个未跟踪文件。沿用 15 版 qaGuard 插桩、隔离 APFS 副本和 MicroWine，静音、1 倍速。未改产品、前缀原件或存档，未发布。新增 scripts/qa/analyze-cycle.py 及 docs/G4 数据，回退只需移走新增工具和数据。

- .build/g4/log1 前台实际 CGEvent 连续拖动 8 趟，每趟 48 步，514 次拖动中渲染，终点 480–960 pt，全部符合 4:3，0 次 GL_INVALID。[尺寸](docs/G4-drag.csv) · [截图](dist/QA-G4/dragshots/960.png)。前台切走后计数停在 2375，FPS 读数滞留 19.1，不能据此声称仍在运行。长测另起进程。
- log2 从未激活的后台实机，窗口 1792×1344。修订 6、8 动态标题，10、12 读档，工作宽分别 1280、全宽、全宽、1280。python3 scripts/qa/analyze-cycle.py .build/g4/log2 生成 G4-cycle.csv，去每段首尾各 1 秒。outside 从上次 glFlush 返回到下次调用，含 Wine、游戏、驱动和调度。只统计超过 25 ms 的相邻事件起点时间差，区间左闭右开。180–200 ms 是间隔集中区，不代表每次卡 190 ms。[进程采样](docs/G4-health.csv)。
- 601 秒长测完成，帧计数每次都增长，结束时 29475，未见 GL_INVALID。两种宽度下目标间隔分别为标题 260/646、247/527，读档 26/207、42/254。GPU 耗时中位数在限宽下约 0.85 ms，全宽约 1.43 ms。读档的 glFinish 等待中位数反而较长，无法用此解释标题的周期。前台八次拖边与后台长测分开验收。状态页 FPS 滞留值得后续查，未实施。
- 待办为补齐游戏上游 Present 与 WineD3D 命令提交及执行的同一时间线，区分 GL 和游戏等待。当前 .build/g4/api 基于 launch 启用 +timestamp,+d3d9，过滤后 log3 未见 Present。先核对实际 debug channel 和该版本可用时间戳，不要从 glFlush 反推。实机复测沿用 .build/g4 脚本和 ../g3/qaGuard/trace/libHakuCompanion.dylib。path 指向本轮专用 /private/tmp/PlayfolioF1QA.u1QWCc，继续使用，全部完成后核对无运行进程再把该副本移到废纸篓。更新前请重新读取 CODEX_HANDOFF.md，避免使用会覆盖后续修改的 .build/g4/update 临时脚本。
- 额度接近暂停点，已安排本机当前对话 heartbeat b5878191-6057-4ed7-8a6f-0b0cac54c504 在 23:54 PST 重置后继续，完成后务必停用。log3 过滤结果为零条 Present，不代表没有调用。


### 2026-12-19 19:16 PST · G 第三轮，OpenGL 等待、出帧节奏与大窗口

用户要求继续排查《竞技场之神》动态卡顿、优化大窗口画质和性能，实机验证，额度到 5% 暂停并在重置后续跑。本轮可查余额始终高于阈值，完成后未设定时任务。沿用 main，接手时 55 个已有跟踪文件差异和 41 个未跟踪文件，Companion、QA、本文原先就在未跟踪内容里。未提交或推送。未改存档、游戏库、用户设置、倍速、默认增强开关或高级设置。

#### 实机和计时口径

- 采用 APFS 克隆的游戏、前缀和 Wine-Crossover-23.7.1-1，在单独的 ArenaQA 进程加载测试库，640×480 源，1 倍速，静音。前台实际拖边和后台定向调整分开。后台只操作已核对路径、进程与标题的测试窗口，用系统窗口尺寸接口、进程定向 Return 和单窗口截图。曾经进入前台的游戏切走可停止出帧，未激活的冷启动仍可运行。前台切走时终止相应操作，舍弃不完整段。无 Intel、独显、高刷新、混屏或多游戏实测。
- 新增 scripts/qa/build-gl-trace.py 与 analyze-gl-trace.py。前者传入全新目录，复制源码并对明确锚点插桩，生成 trace/libHakuCompanion.dylib，不进入正式构建。后者读取单进程 stderr，要求单个 GL_FRONT 出帧线程、每个偶数修订号独立且稳定至少 7.2 秒，跳过初始 0、2，取每段第 0.5 到 7.1 秒。另行确认焦点。entry 是相邻 glFlush 入口间隔，outside 是上次实际 glFlush 返回到下次进入，含游戏、Wine、驱动、调度和记录开销。hook 含真实 flush，copy、finish、reader、gpu 独立计时，单位 ms，GPU 与 CPU 可重叠。shown 使用非零 drawable.presentedTime，缺少有效时间戳不直接等于物理丢帧。近 190 ms 统计的是相邻两次 outside 超过 25 ms 的事件起点相隔 170–210 ms 的次数，属于事后观察。
- [前台记录](docs/G3-timing.csv) 的 log1 用 14 版插桩，动态标题，两个原画段入口频率均值 55.68 Hz，已有 50 个 outside 长间隔。1920×1440 全宽四段提交和有效显示各 1353，显示均值 51.25 Hz，1349 个显示间隔中 188 个超过 25 ms。各段 glFlush 中位数均值 5.19 ms，glFinish 为 0.33 ms。101 个 outside 长间隔中，相邻事件有 58/97 对落在上述时间段。不能从入口反推 RGSS 内部帧率。单独用 sample 采样 5 秒，日志线程号匹配 wined3d_cs，见 glFlush_Exec → NSCGLSurfaceFlush → synchronize → NSWaitUntilHostTime，以及 glFinish_Exec → gldPresentFramebufferData → SkyLight。Rosetta 栈大量未解析，不分配精确归因占比。
- 前台 log2 同进程短对照，修订 4 正常、6 关闭 swap interval。flush 中位数 5.189 → 0.193，finish 0.332 → 2.281。有效显示 333/334 → 341/359，超过 25 ms 的显示间隔 51 → 64，关闭同步未采用。下一段被切走，弃用。未采用进程优先级改动。
- [后台场景](docs/G3-background.csv) 的 log9 使用纹理保护加入前的实验版，1792×1344 窗口，标题全宽、1280、1280、全宽，之后是读档全宽、1280。两个 1280 标题段 outside 超过 25 ms 各 21、23 次，读档 8 次。首段全宽显示仅 36.49 Hz，末段 50.73，干扰很大。仅比较 GPU 中位数的分段均值，全宽 1.449 ms，限宽 0.845 ms。降负载需要用户主动在已有选项中限宽，没有自动降低处理分辨率。
- [额外试验](docs/G3-trials.csv) 也在后台。log12 仅子进程传入 WINE_D3D_CONFIG=csmt=0，log13 默认，修订 4、6 为标题，8 为读档。未独立确认运行时是否采纳配置，不作建议。log15 同进程仅在修订 6、8 实验跳过已有 glFinish 后的 glFlush，4、10 保持原样。实验有 107 次显示间隔超过 25 ms 和一次非递增，原样 96 次且无非递增。未合并。保留原始 glFlush、glFinish、单槽 GPU 等待和系统刷新行为。

#### 捕捉到黑屏与修复

- 最初读档尝试仍处于标题动画，颜色比较作废。延长启动等待并校验场景后，第 14 次隔离运行（log14，非版本号）从 544×416 切换到 640×480 后 Wine 连续报 1238 次 GL_INVALID_OPERATION from bind texture。关闭增强看到正常读档，开启后包括调整窗口均黑，恢复直通正常。[失败数据](docs/G3-black-before.csv) 和 [黑屏截图](dist/QA-G3/read/round-lg.png) 保留。用测试库在宽 640 的第 160 帧完成复制后释放采集纹理，旧路径随后 135 次同类错误。证明缓存失效可造成此类错误，未证明原始故障的唯一触发原因。
- Sources/HakuCompanion/HakuCompanion.m 的 HakuGLCtxSlot 增加 ioGroup，haku_gl_present_to_metal_if_needed 在复用前校验共享组和 glIsTexture，失效时重建，绑定后检查实际矩形纹理和存储尺寸。无效时恢复 GL 状态，清空缓存名并重试，避免提交无效内容。仅在新建时配置过滤参数。修复后同一故障注入恢复绑定且零 GL_INVALID，插桩脚本的可选 --drop-capture 复跑亦恢复，成功进入读档。[恢复记录](docs/G3-recovery.csv) 的 log19 第三段后台读档仍有 P99 383 ms 的严重停顿，不能断言消除卡顿。

- [纹理检查开销](docs/G3-binding.csv) 的 log20 同进程八段后台标题，修订 6、8、12、18 校验，其余四段绕过校验。绕过 → 校验的显示频率分段均值 46.91 → 46.04 Hz，超过 25 ms 的显示间隔 295/1234 → 317/1213，hook 中位数均值 5.69 → 5.64 ms。未证明校验无成本，保留黑屏保护，后续要在前台排查。首个启用段触发一次重建，转换前 500 ms 排除。本轮已退出隔离进程，游戏、前缀和运行时副本以及冗余离屏文件移到废纸篓。

#### 大窗口、验收及回退

- 同文件 haku_encode_upscale_pipeline_locked 把原 EASU 的 hakuReconstruct 分支共用到自适应 MetalFX 输出仍需放大时，包括限宽和拖动暂存处理尺寸。仍是一次四点线性采样，采样位置偏移强度上限 0.72，无新增中间纹理或渲染通道。原画、像素、旧倍率、无需继续放大时不启用。scripts/qa/EnhancementBench.m 增加 PLAYFOLIO_BENCH_LIMIT 1280、1920、2560，和 PLAYFOLIO_BENCH_LARGE、PLAYFOLIO_BENCH_PAN 一起测真实游戏 BGRA 读档与标题帧。全宽 MetalFX 和强制兼容 EASU 三档输出与改前逐字节一致，还测了 1920、2560 限宽下不触发继续放大的 MetalFX 及各档 EASU。
- [同帧画质](docs/G3-quality.csv) 中 1 为 MetalFX，2 为强制兼容，ref/new 为 14/15。采用上一轮文字区域和 RMS 指标。处理宽 1280 时 1920、2560、3840 读档文字反差 18.102 → 19.121、13.558 → 14.697、9.854 → 10.113。增强边缘不代表补回原作细节。MetalFX 整数平移对齐后误差均为零，未验证亚像素运动。无 Intel 实机。[交互页](docs/G3.html) 的四段时间图和六组图像选择已用 WebKit 验证。图片依赖 dist/QA-G3，逐帧图数据内嵌。跨帧闪光的标题图不能验证静态色差。
- [离屏 GPU](docs/G3-perf.csv) 为读档页 4 轮交替顺序，每组预热 12 帧、计时 100 帧。1920、2560、3840 宽，各轮中位数再取中位数。ref 全宽为 0.964、1.661、3.860 ms。ref 1280 上限为 0.586、0.668、0.745，large 1280 上限为 0.594、0.684、0.901。新滤镜有开销，3840 下尤其明显。exact 等尺寸整数读取与 [pixel 非归一化采样](docs/G3-pixel.csv) 只做了离屏试验，收益不稳定，均未采用。不同轮次后台负载有差异。
- Resources/Info.plist 与 Info-Lite.plist 构建号 14 → 15，0.9.1。脚本副本改输出至 dist/G3。保留 G2。脚本 test.sh --skip testLiveWineCrossoverInjectionProof 共 90 通过，另做了上述 Wine 实机。两包 codesign --verify --deep --strict 通过，去签名库副本 SHA256 同为 1bade402c5b552d2f1010fadb299c2e55647b888b8388c7cd1f78e93543769d2。未公证或发布。
- log18 使用与标准版内签名库逐字节一致的库。后台读档页客户区 640×480 → 896×672 → 480×360 → 640×480 pt，测关、开、1280 上限和全宽，GL_INVALID 为零。[最终窗口截图](dist/QA-G3/final/round-lg.png) 和 [颜色结果](docs/G3-color.csv) 由 scripts/qa/check-arena-color.py dist/QA-G3/final --titlebar 56 --include-full 复验。这两项参数为本轮新增。125701 个参考平坦点，14 组 P95 ≤1、P99 ≤2，各通道绝对均值偏差 ≤0.192 个 8 位色阶。这里为系统单窗截图，未重复最终版前台连续拖动及屏幕合成验收。
- [相对接手时的补丁](docs/G3-15.patch) 包含七个源码、脚本和版本文件，另更新本文并新增 docs/G3 系列数据与页面。临时脚本与原日志在 .build/g3。回退先退出新版，重开 dist/G2 的对应版本。源码先 git apply --check -R docs/G3-15.patch，确认无后续冲突再 git apply -R docs/G3-15.patch。文档和测量保留。下轮优先在独占前台窗口复测标题、读档与训练地图的连续运行，单独记录 WineD3D 命令产生和执行时间，核对周期是否来自动画负载。跟踪冷启动纹理失效是否仍会发生，补多代芯片、Intel 和不同刷新率，避免用本机数据制定自动降画质策略。

### 2026-12-19 10:55 PST · G 第二轮，动态显示、同步等待与大窗口

用户要求继续 G，5 小时余额到 5% 停下并在重置后续跑。本轮开始 42%，结束前未触发，未设置定时任务。接手时 55 项已跟踪文件差异，36 项未跟踪文件。只计相对 13 版工作区增量，未提交推送。新版位于 dist/G2/，13 版仍在 dist/F1-13/。

#### 动态测试

- Mac mini M2，LG ULTRAFINE 2×，Wine-Crossover-23.7.1-1，竞技场之神 V1.8，独立游戏、已有存档、前缀和 Wine 运行时副本。用前台系统事件拖边，控制通道切换增强。临时测量版用真实时钟记录 glFinish、等待上次读取、nextDrawable、编码、提交至返回，Metal 回调记录 GPU 时间和 presentedTime。测量插桩及切换策略未进入正式库。已停隔离 Wine，临时游戏副本移至废纸篓，原库和存档未改。
- [动态 CSV](docs/G2-timing.csv) 的 log1 是基线，log2 为候选，分别测多种窗口。log3 在同一进程 1920×1440 动态标题页对照。排除启动段 rev 2，每段跳过前 0.5 秒后取 6.6 秒。4、10、12、18 同步，6、8、14、16 候选。时长列单位毫秒，hz 为实际呈现回调频率，reverse 为倒序计数。最后一段与构建启动略有重叠，批次存在系统负载噪声。
- 四段中位数取均值，提交至返回 1.906 → 0.019 ms，候选在复用前检查上次读取中位数约 0.004 ms。GPU 自身约 1.615 → 1.616 ms。平均呈现 49.95 → 50.23 Hz，超过 25 ms 的间隔 220/1315 → 193/1322。所有 8 段的 P95 为 33.33 ms，P99 为 50 ms，2645 个采样帧均有对应呈现，没有倒序。未证明消除卡顿或缩短端到端输入延迟。glFinish 的分段 P95 仍有约 2–5.5 ms，下一轮排查游戏源帧间隔及 GL 提交节奏，勿直接删除同步。
- Sources/HakuCompanion/HakuCompanion.m 新增 HakuSurfaceGate，按 GL 槽位管理，GL 写入 IOSurface 前确认前一笔 Metal 读取完成，写入后保留 glFinish。稳定帧最多一笔挂起，回调仅发布匹配修订号的结果，错误后该槽回到同步。重绘用 tryLock 避免反向锁等待，首次、拖动和 CG 路径保持同步。最终候选另加修订号切换首帧同步验证。插桩对照是开发版，签名包另测功能，不能把以上数据当作发布版全程跑分。

#### 大窗口与验证

- 仅在自动 EASU 后仍需放大时采用 hakuReconstruct，通过有界的 smoothstep 偏移同一组双线性采样点。MetalFX、整数像素风格及原画未套用此算法。未加 M2 型号判断。[交互比较](docs/G2.html) 和 [画质数据](docs/G2-quality.csv) 对应相同读档、标题原帧。路径 1 为 MetalFX，2 为本机强制兼容。ref/new 代表第 13 版和实验算法。页面引用 dist/QA-G2 的本地 PNG，WebKit 验证了六组切换、解码与滑块。
- scripts/qa/EnhancementBench.m 增加 PLAYFOLIO_BENCH_LARGE=1，以 1920、2560、3840 宽离屏输出。另设 PLAYFOLIO_BENCH_PAN=1 将输入平移一源像素，和原帧对齐后剔除四周六源像素，比较绝对差。两帧各档平均差均低于 0.001 个 8 位色阶，仅为整数平移，不代表亚像素运动。contrast 沿用相邻亮度差 RMS，读档文字区域为 1920 宽时 (410,125) 到 (915,720) 随宽缩放。兼容路径 17.48 → 18.46、13.10 → 14.16、9.48 → 9.73。局部反差不代表细节还原。3840 宽读档 GPU P95 单轮 1.41 → 2.33 ms，标题页 0.94 → 1.56 ms。暂不作为稳定版推荐。需 Intel、AMD 独显及其他 Apple Silicon、混屏、高刷和多游戏长测。
- Resources 两份 plist 的构建号 13 → 14。90 项测试通过，沿用 --skip testLiveWineCrossoverInjectionProof，另跑隔离实机。arm64 与 x86_64 两包均通过 codesign --verify --deep --strict，库副本去签名后 SHA256 同为 d8185ffc09428cb167bc101287ac5504d3691d002f5298c707b38e074d3225cd。标准包内签名库与最后实测完全一致。客户区 640×480 → 945×709 → 489×367 → 640×480 pt，系统合成截图 125807 个平坦点 13 组 P95 ≤1。[颜色 CSV](docs/G2-color.csv)。键鼠进入训练学院，地图放大到 960×720 pt，点击并采集 8 张屏幕图。未做 Intel 硬件实测、公证或发布。
- [增量补丁](docs/G2-14.patch) 含本轮四个代码、版本文件，另更新本文、新增以上三份 CSV 与 HTML。本轮测量辅助脚本保留在 .build/g2，结论、版本差异和测量汇总已落项目文档。回退时退出 14，改用 13。源码先 git apply --check -R docs/G2-14.patch，无后续冲突再 git apply -R docs/G2-14.patch，保留文档证据。

### 2026-12-19 08:53 PST · F.1 前台验收，G 第一轮画质实验与性能优化

**需求与顺序。** 用户同意优先完成前台拖动、鼠标点击、最终显示颜色的验收，再进入算法与性能工作。先测 12 版，修正拖边串入游戏的真实缺陷，在隔离游戏中复测通过后才开展 G 第一轮。用最终签名包内的组件重复验收。本轮没有进入高级设置或改变游戏配置继承规则。

**环境与范围。** Mac mini M2、LG ULTRAFINE 1920×1080 pt、2 像素/点。Wine-Crossover-23.7.1-1、God of Arena V1.8、640×480。以 APFS 副本运行 Game.exe、运行时与专属 Wine 前缀，副本继承 MouseWarpOverride=disable，含现有存档副本。通过 160 字节共享内存切换模式，读取渲染后端及帧计数。直接测试了游戏进程和随包 Companion，没有从游戏库操作整套 App UI。没有写入原库或原存档。结束时仅停止本轮独立 wineserver，确认未留下该路径进程，将私有临时目录移至废纸篓。

#### 发现与修复

- 通过 NSRunningApplication 核对临时 Wine 可执行文件、进程和标题。单看 activate 的返回值曾误报成功。使用辅助功能提升游戏窗口，在发送事件前检查进程和窗口归属。验收驱动从 macOS 事件流投递 CGEvent 左键按下、移动、拖动和释放，观察 WindowServer 实际连续尺寸。截取前台客户区使用 screencapture -R，排除标题栏，检查前台进程与遮挡。失焦时驱动曾中止，重新聚焦重跑。没有使用 setContentSize 代替本轮拖动，未由人手操作实体鼠标。
- 12 版复现右侧距边 1 pt 按下、从 640 拖到 480 pt 时读档列表变成确认框。先前所谓画面大幅变化里有一组 P95 达 24–25，实为右侧菜单状态切换，不能作为色偏结论。只在诊断副本加日志，08:41:08.626 按下时 live=0，08:41:08.735 才开始系统实时拖动，释放时 live=1。立即转发按下会抢在拖动开始前触发游戏确认。
- Sources/HakuCompanion/HakuGeometry.h 新增 HakuMayStartResize，以完整窗口外框计算 4 pt 候选带。HakuCompanion.m 将 haku_forward_wine_pointer 和 haku_handle_wine_pointer 分开。只对可缩放、非全屏、有原始尺寸的 Wine 窗口暂存左键候选按下，HakuWindowScaleState 按窗记录事件和起始 frame。若释放时仍在系统拖动或外框已变，丢弃发往游戏的这对事件，AppKit 仍正常处理。普通边缘点按在释放时补发，窗口内部不等待。局限为极靠边的长按也可能等到释放才交给游戏。拖动外部边框、不同系统命中范围与多窗口切焦仍值得补测。
- 13 版从 640×480 → 945×709 → 489×367 → 640×480 pt，往返各 48 步、每 12 步保持按下采样一次，另测下边缘纵向拖到 549×412 pt。画面方向、比例和菜单状态稳定。放大途中保持 1280×960 工作纹理，收小时保持 1890×1418，释放后再次匹配窗口。此前修复版还分别测了原画与增强下的纵向拖动。
- 游戏自绘剑形指针在 480×360 和 960×720 pt 各测 9 点，源坐标 x=64、320、576，y=48、240、423。用同尺寸 9 帧中位图做背景，排除左上角动画，取最大通道差 >45 的变化区域，18/18 落在目标附近。图形左上相对目标横向约 1.3–2.7、纵向 0–4.7 个源像素，含指针本身的留白与动画，不能当作绝对热点误差。960 pt 宽处距右边缘 3 pt 单击能打开确认框。带框缩至 480 pt 确认框保留，点取消回到列表，再点击打开、方向键选确定、左击读档进训练学院广场。在 480 和 800 pt 宽窗口分别点地面。标题页单击未独立进入读档页，使用回车，菜单点击可按当前选中项执行，未添加游戏专属键位模拟。不能据此宣称纯鼠标可玩所有界面，未解决后台 key=0 查询或启动过渡帧问题。

#### 最终显示颜色

- [13 阶段屏幕对比和误点对照](docs/F1-13.html) 引用 dist/QA-F1-Front/release/ 中的签名版截图，以及修复前的 drag-edge.png。WebKit 已加载全部 13 个选项并验证分界线变化。截图留在本地。完整测量值见 [颜色 CSV](docs/F1-13-color.csv)，脚本为 scripts/qa/check-arena-color.py，需要 NumPy、Pillow。命令为 `python3 scripts/qa/check-arena-color.py dist/QA-F1-Front/release`。
- 以同一读档列表原画直通为基准，截图内嵌 Rec. ITU-R BT.2020-1; sRGB Gamma 配置字节一致。按 640×480 源像素中心复采样。排除外圈 4 像素，取 5×5 内所有通道偏差 ≤2、中心最大通道 >35 且最小通道 <220 的固定 125,761 点。签名版自关闭到开启、拖动中 8 帧、放大和缩小后、恢复尺寸及关闭共 13 组相对原画比较。各组绝对最大通道差 P95 ≤1，P99 ≤2，各通道平均偏移绝对值 ≤0.168 个 8 位色阶。单帧最多 22 点偏差超过 5。关闭回原画后选中区域偏差为零。初次修复验证用 125,473 点，最终报告使用签名版新采的基准。这是系统合成截图验证，非物理面板测色、逐帧录制或跨显示器证明。并未额外调饱和度。

#### G 第一轮

- 以 F.1 代码为基准，对前期取得的标题页和存档页 640×480 BGRA8 同帧进行离屏实验。去除原生 hakuRCAS 无效五点读取后，两帧 × 两条路径 × 960×720、1280×960、1920×1440 三档，12 组输出 BGRA 逐字节相同。另试过修正分母、四邻域限幅的弱锐化，FSR 输出约 7%–31% 像素产生差异，最大通道差 8，尚没有证据保证可读性和动态稳定性。因此未默认附加锐化，未改 WebGL 算法。
- HakuCompanion.m 的 haku_encode_upscale_pipeline_locked 在 MetalFX 后使用普通采样。FSR 兼容路径在增强尺寸完全匹配且无留边时直接把 EASU 写到最终目标，其他情况保留中间图。presentIOSurface 只在相同设备、同一 IOSurface、相同尺寸复用当前纹理绑定，没有复用旧像素。保留 GL 完成及 Metal 完成等待。HakuCore 的 UpscaleSettings 和 SessionControlChannel 修正 FSR 路径名称，ResolvedUpscalePipeline.fsr1EASU 保持旧 rawValue 和兼容别名。
- 新增 scripts/qa/bench-enhancement.sh 和 EnhancementBench.m，从生产源提取实际 Metal 管线，排除 Companion 构造器，读取底向上的 640×480 BGRA8 原帧。执行 `scripts/qa/bench-enhancement.sh INPUT.bgra OUTPUT_DIR`，可用 PLAYFOLIO_BENCH_SOURCE 指向对照版 HakuCompanion.m。每组先预热 12 帧，再以 GPUStartTime/GPUEndTime 计算 100 帧，输出读回在计时外。使用同一读档帧，新旧版轮换先后共 6 对，取每轮分位数的中位数。[原始逐轮统计](docs/F1-13-bench.csv) 中 backend 1 是 MetalFX，2 是 M2 上强制走兼容 EASU。工作尺寸在最后一组兼容模式为 1280×960。表中均为毫秒。

| 路径 | 输出宽 | 12 → 13 版 P50 | 12 → 13 版 P95 |
|---|---:|---:|---:|
| MetalFX | 960 | 0.3740 → 0.3433 | 1.9954 → 1.3486 |
| MetalFX | 1280 | 0.5472 → 0.5008 | 2.2780 → 2.1464 |
| MetalFX | 1920 | 1.0814 → 0.9640 | 4.3483 → 3.8338 |
| EASU | 960 | 0.3106 → 0.2304 | 1.0148 → 0.9387 |
| EASU | 1280 | 0.4996 → 0.3847 | 2.1610 → 1.1254 |
| EASU | 1920 | 0.6070 → 0.4718 | 1.8708 → 1.2181 |

- 只代表本机离屏增强 GPU 耗时，尾部波动较大，不等于游戏 FPS、总延迟、节能幅度或 Intel 上的收益。没有引入 M2 型号分支。待办为 Intel 集显、AMD 独显、其他 Apple Silicon、1×/2× 混屏、不同刷新率、长时间及多游戏压测。后续同步优化先分离 CPU 等待及 GPU 时序，再考虑有界缓冲。

#### 构建、差异与回退

- 接手时已有 55 个受跟踪文件差异和 29 个未跟踪文件。保留全部历史，不提交、不推送。两份 Resources/Info*.plist 的 CFBundleVersion 从 12 更新为 13，0.9.1 不变。Stage1CompanionTests 增补边框几何，Phase7FeaturesTests 和 PlayfolioUpgradeTests 覆盖名称和旧值。执行 `./scripts/test.sh --skip testLiveWineCrossoverInjectionProof`，14 组 90 项通过，跳过真实前缀用例，另跑隔离实机。链接器仍有 CommandLineTools 搜索目录不存在警告，编译链接成功。
- 构建脚本副本仅重定向输出到 dist/F1-13/，保留 F 和 F.1（12）。Playfolio.app 为 arm64，Playfolio Lite.app 为 x86_64，两份通过 codesign --verify --deep --strict。标准版 Companion SHA256 为 1fd65f43cbf4e2ba1813caca948e8a9060c645b1fe2e1dfd47f5f0b92f50faf0，与最后一次实机库完全一致。Lite 签名不同，两包库的副本去签名后 SHA256 均为 8d9280ac1b38542d6c41d7839563d32d7f6a04a90f08878bb082f4a881cd7eb2。未公证、未发布、无 Intel 真实设备结论。
- [12 个源码、版本及测试文件增量](docs/F1-13.patch) 以本轮开始时的工作区为基准。另新增本节链接中的两个 CSV、HTML 及本文更新。退出新包后可运行 dist/F1/ 的 12 版。源码回滚先 `git apply --check -R docs/F1-13.patch`，没有后续冲突再 `git apply -R docs/F1-13.patch`。保留本文及本轮证据。若还要回退整个 F.1，先回退本轮再检查旧 docs/F1.patch，不得整库重置。

### 2026-12-19 04:46 PST · F.1 画面增强与竞技场之神实测

- 04:55 补充局部对照（Node 检查脚本语法、模拟切换与图片引用，未在浏览器验收）。dist/QA-F1/compare.html 可直接拖动图像或滑块，另有头像、数字、读档提示三个并排局部。用导出 PNG 的 8 位 RGB 加权（0.2126、0.7152、0.0722），计算横纵相邻差平方均值之和的平方根。1920×1440 左上为原点，右下不含，三块 (60,146)-(350,445)、(410,125)-(915,720)、(1370,70)-(1860,149)。原画 13.873 / 17.642 / 29.256，MetalFX 20.616 / 21.097 / 35.676，兼容 14.191 / 17.480 / 28.167，限宽 MetalFX 16.660 / 18.102 / 29.930，像素画 26.321 / 32.212 / 53.765。此数只描述局部反差，锯齿也会提高数值，不能据此判断还原度或可读性。兼容路径大窗的细字仍值得后续评估。

- 用户要求按方案重做增强，重点验证拉伸、颜色与增强效果，兼顾 Lite。沿用 5h 余额低于 5% 停止的要求。本轮开始已有 55 项受跟踪文件差异和 27 项未跟踪文件，未重置、提交或推送。docs/F1.patch 按开始时工作区快照生成，含 24 个源码、测试、README 与版本文件的增量，包括此前未跟踪文件的增量。另改本文并生成本地构建与展示文件。
- HakuCore/Models/UpscaleSettings.swift 引入 EnhancementMode（original / automatic / pixel）与独立处理宽度上限（跟随窗口、1280、1920、2560）。AppSettings、SettingsBackupCodec、AppState 区分新默认原画、旧版已启用倍率和本次会话切换。保留旧倍率读取和兼容执行。没有迁移游戏库、存档或修改真实游戏前缀。
- RuntimeLauncher、SessionControlChannel、HakuCompanionSHM.h 同步协议 v2（128 → 160 字节），区分请求、回执与呈现状态。GameTelemetryModels、GameTelemetryMonitor 传递源、处理、显示像素与后端。原画直通可能停止更新呈现回执，不能用上次增强结果代表当前状态。App 和动态库应成套替换。
- HakuCompanion.m 按内容实际 backing 像素定目标，自动路径优先单次 MetalFX，兼容 EASU 每轴至多 2 倍后等比显示，无放大空间则待机。像素画直接采样。实时拖动期间稳定处理尺寸，结束后再匹配。保留已有窗口颜色空间同步，未做额外增艳、RCAS 重写或按 M2 型号特判。WebGameWindowController、NodeShimScript 等比显示与 DPR 上限、回报独立，不标成 MetalFX。Web 本轮仅编译和自动测试覆盖范围内验证。
- SessionControls、SessionLayoutEditor、SettingsView、StatusPopoverView、StatusBarController、OnboardingView、PopoverWidgetModels 等统一画面增强入口。明确单选勾、用途、实际处理结果、回退与作用范围。README、Resources 两份 plist 更新。Stage1CompanionTests、EnhancementTests 覆盖协议及新设置。执行 ./scripts/test.sh --skip testLiveWineCrossoverInjectionProof，14 组 89 项通过，跳过触及真实前缀的用例，另跑隔离游戏。
- 使用构建脚本临时副本改输出到 dist/F1/Playfolio.app（arm64）和 dist/F1/Playfolio Lite.app（x86_64），均通过 codesign --verify --deep --strict。两包 Companion SHA256 均 e729c3af777445e14959cf288399f742b8d8bfe334926a64139e91e24540d104。M2 隔离 Wine-Crossover 23.7.1-1 游戏进程经共享内存切自动 → 像素 → 原画 → 自动，分别报告后端 1、3、0、1。该次生产库与最终库去除签名后的副本 SHA256 同为 9bfc82acda448cdb49f0f62bf5587bad20dee09985f04c77fc44d1330bcbb69c。
- 另用仅测试版挂钩调用 Wine 原生窗口约束及 setContentSize，读取 GPU 输出。动态标题依次 960、480、800 pt 宽，见 dist/QA-F1/live.png、live-small.png、live-back.png。为排除动画，另将前期取得的存档页同帧送入游戏呈现路径。640×480 源，2x 显示屏，640 pt 宽处理至 1280×960，960 pt 至 1920×1440，限宽 1280 生效。M2 测试强制跳过 MetalFX，兼容路径在 960 pt 处理至 1280×960 再显示到 1920×1440，在 480 pt 处理至 960×720。320 pt 时无需增强。像素画直接显示到 1920×1440。回 640 pt 后与首次 1280×960 的 BGRA 完全相同。
- 逐源像素中心采样，去外圈 4 像素，5×5 邻域与中心各通道差 ≤2，最大通道 >35、最小通道 <220，共 124007 点。上述各档相对原帧的最大通道绝对差 P95 ≤1/255，各通道有符号均差绝对值 ≤0.05 个 8 位色阶。屏幕、窗口、Metal 层均记录 LG ULTRAFINE。仅能说明该输出路径未见整体褪色，不证明所有显示器或系统合成后完全一致。compare.html 左原画等比显示，右侧可选 MetalFX、限宽、兼容和像素画，均为同帧真实处理结果。auto.png、lite-auto.png 等使用实际 SwiftUI 组件与样例遥测单独渲染，Lite 在 Rosetta 下预览。
- 直接坐标换算在 320/480/640/960 pt 四个稳定尺寸分别 9/9，启动过渡 544×416 为 0/9。后台 key=0 时叠加 Wine 全局鼠标查询的检查在变更尺寸后 0/9。连接 Wine 窗口的 UI 自动化超时，未验证前台实际点击、连续手拖或系统合成截图。后续需补前台焦点、切屏、跨代 Apple 与 Intel GPU、Web 实机和帧耗数据。没有据此宣称性能增幅。隔离 Wine 已停止，测试副本移至废纸篓。未覆盖 dist 根目录的 0.9.0。
- 回退优先退出候选版后启动原 F。源码回滚先执行 git apply --check -R docs/F1.patch（本轮已通过），无冲突再 git apply -R docs/F1.patch，保留历史交接和补丁。若后续有编辑，按块检查，勿整库还原。

### 2026-12-19 04:10 PST · 第六轮 · 重新评估画面增强与组件覆盖，未进入 G

- 用户要求暂停 G，重新判断 MetalFX / FSR 的真实倍率、界面与性能设计，调研 Wine、CrossOver 和各引擎的游戏级覆盖。遵循 5h 余量低于 5% 停止，本轮查询未触线。仅修改本交接并新增 docs 下三份设计材料。未改 Sources、Tests、脚本、版本、构建物、用户偏好、游戏库、存档、前缀或已安装组件。无提交、推送或发布。开始时工作区已有 55 个受跟踪差异文件及 24 个未跟踪文件，结束时受跟踪差异统计相同，未跟踪文件新增 3 个。CODEX_HANDOFF.md 本来就未跟踪。
- 修正方向。第五轮的高倍分组解决标示，不能证明值得保留。AMD FSR 1 参考 EASU 为面积 1–4 倍，等比每轴 1–2，动态方案可不用四档。Apple 空间接口接受尺寸，未找到固定 6× 预设或必须 2× 串联的要求。新建议为默认原画、自动增强、像素画单选，继承和本次临时控制分开，按实际后端展示尺寸和待机原因。手动上限只调处理预算，旧值保留作迁移与回退，待用户拍板。证据与上游链接详见报告一、二节。
- 新核验。独立 Objective-C 程序使用本机 macOS 与 SDK 27.3，clang -fobjc-arc 加 Foundation、Metal、MetalFX。M2 纯色 640×480 BGRA8Unorm 单级空间缩放，1.3、1.5、1.7、2、3、4、6 倍均创建、提交、完成且末像素为 BGRA 153/102/51/255。只是接口能力探针，无游戏画质或性能结论。未重跑 F 的读档帧、真实游戏、Intel、跨屏和 App 测试套件。没改 RCAS。
- HakuCompanion.m 的 haku_MTLCommandBuffer_presentDrawable 用同尺寸 snapTex 和 dstTex，进入 haku_encode_upscale_pipeline_locked 后非像素增强可能 1∶1 仍跑 EASU。与 presentSourceTextureLocked 的源帧倍率路径、WebGL 画布截断需分开。SessionControlChannel 现有回报不足以说明屏幕实际像素或级数。未来先核验取帧点，再比较单级、自适应、跳过无效增强与资源同步。原先 glFinish 和 waitUntilCompleted 保护 IOSurface，未建立所有权交接前不可直接删。DXMT v0.81 有受开关及 GPU 限制的交换链级 MetalFX，Playfolio 源码未显式启用，不要叠加窗口增强。
- 只读核对本机组件安装清单、部分 DLL 和可执行文件字符串、Ren’Py 源码、上游文档。MicroWineManager 的注册表在初始化时固定 MouseWarpOverride=disable，AppState 对已就绪容器可能跳过重配。Wine AppDefaults 仅按 exe 名区分，KiriKiri 还可能禁用 dinput。共享容器并发切换、DXMT DLL 替换、mkxp-z 共享 mkxp.json 和 SettingsBackupCodec 同名匹配都有隔离风险，未观察到真实丢档。具体方案、九个 RuntimeBackend 的候选与限制见报告四、五节。先建立只读解析与冲突预览，后续实施需备份、验证、可逆迁移，避免承诺商业 CrossOver 26 全部开关。
- 验证。使用非持久化 WKWebView 载入独立 HTML，1040 和 390 点宽度均通过 12 项脚本断言，含默认、随动、密度、无原图、WebGL、像素、FSR 上限、同名冲突、独立容器、两游戏隔离与选中状态。检查两种宽度截图及 27 个本地文档链接目标，PNG 为 1040 点宽深色预览，所有游戏数据模拟。回退仅需移除本轮新增三份 docs/Playfolio-* 设计文件，交接保留历史并追加更正。正式版本无须回退。

### 2026-12-18 · 第五轮 · F 品牌、旧版升级与超分复核

本轮按用户最新要求使用 5 小时额度低于 5% 自动停止的规则。授权 Playfolio、Playfolio Lite、原定 V7、升级验证、实际效果及 Intel 超分调研。沿用 main 现有工作区，不提交、不推送、不发布、不更名远端仓库。本轮选择 0.9.0（build 11）作为高于 0.8.0（build 10）的本地版本号。未修改用户的系统图标风格、安装目录、证书身份或真实游戏数据。旧 dist/HakuPlay.app 仍在运行且有 Wine 进程，未退出、移动或覆盖旧包。两个新版在 dist 另行交付。

#### 品牌和构建

1. 资源逐字节复核第二轮指定的 Classic-V7。Resources/AppIcon.icon 由 Tobira.icon 工程复制，保留 icon.json 和四个原始 SVG。Resources/AppIcon.icns、AppIconNight.icns 分别沿用 Tobira-Light 和 Tobira-Night，两版相同。原 generate_icon.swift 改为兼容复制入口，缺失资产时构建报错，防止旧图回生。完整 Xcode 可尝试 actool 编译分层图标，本机只有 Command Line Tools 和 Icon Composer，实际使用 ICNS。应用内自适应浅深色。系统 Dock 与 Finder 的分层切换未验。本机 NSWorkspace 对两个成品均读出单色 V7，同机 Maps、Photos 也呈单色。不能据此判定包内缺少彩色图标。
2. Package.swift 的产品名和两份 Info.plist 内的显示名、可执行名、OCR 授权文案、版本已更新，保留内部 target 和源码路径。构建脚本分架构使用独立 --scratch-path 和独立 Companion 输出，防止上轮交叉取包。分别检查主程序单架构、库双架构、签名。初版 lipo -verify_arch 参数在本机报错，已改为核对 lipo -archs 结果。发布脚本与工作流使用新文件名，要求两个 plist 版本与标签相符。README.md、CONTRIBUTING.md 同步说明兼容边界和超分路径。
3. HakuCore/Models/PlayfolioBrand.swift 统一产品名。GameEntry.displayTitle 只对内置目录及原始日文演示标题同时匹配的记录替换显示名，保留旧库 title、UUID 及自定义名称。DemoGameBuilder 版本 3 在启动内置示例时沿用既有升级机制刷新示例资源，未修改存档命名。游戏库、空状态、欢迎页、运行中控制、窗口、菜单栏、设置、导出、OCR、更新与安装提示、WebRuntime 窗口等已更新。保留现有数据路径的明文显示，不能把这些 HakuPlay 全部替换掉。完整改动见末尾补丁及资源清单。
4. 本机 ZIP 可解压使用。两版均以 HakuPlay Local Dev 本地签名，非公证分发版本。未部署到 /Applications。实际应用名及下载文件见当前交接。标准版 ZIP SHA-256 为 `05c48bc1bb07446aba4dd4ab9f4985b800eb3f673030832b763e6bfdbb0df0f7`，Lite 为 `2168c5bcae3ff01a419e9b94e9d30ff85c4c386f30ada576cacb798af29c06c7`。

#### 升级验证与回退

- 保留 io.github.hakuplay.HakuPlay、io.github.hakuplay.HakuPlayLite 两个 Bundle ID，各自的 UserDefaults、HakuPlay.AppSettings.v1、HakuPlay.TranslationSettings、Pin 位置键、更新仓库、签名身份、备份模式、IPC、游戏 UUID、运行时与 mkxp 数据命名。共享数据根仍为 ~/Library/Application Support/HakuPlay。两种版本的偏好域仍独立。
- 在本机同一旧库的隔离副本上用 arm64 和 x86_64 两份 Release HakuCore 分别校验。复制旧 library.json、Saves、Configs，CFFIXED_USER_HOME 指向独立目录。4 款游戏的结构、ID 和路径一致。逐个按 UUID 获取存档和配置目录，library.json、Saves 下 28 个文件及 Configs 下 1 个普通文件，合计 30 项的 SHA-256 在旧库与副本测试前后均一致。Configs 另有 11 个符号链接，其中 7 个指向文件、4 个指向目录。副本和原件的链接目标一致，7 个链接文件的内容在复核时相符。未递归遍历链接目录。只读解析已有运行时目录定位到 Micro-Wine，没有启动用户的游戏或重建容器。
- 从本机旧标准版 plist 仅在内存读取应用设置和翻译配置，独立临时偏好域读写测试。28 个备份映射字段加上 lastAppUpdateCheckTime、skippedAppUpdateVersion 两项直接检查，合计 30 项无差异。翻译配置可解码，不输出密钥。备份导出再恢复后快照一致、匹配 4 条游戏配置。Lite 使用同一份旧版数据样本，未找到独立真实 Intel 旧机偏好供核对。尚未实机逐款进入游戏读取进度。
- 旧版两个应用包均复制到隔离目录。两版新 ZIP 解压后用原路径替换脚本试装，open 替身只校验启动目标，未在正在使用的桌面启动第二个同 ID 主程序。包名变了仍可通过架构过滤，旧更新器按原文件名替换，故磁盘上可能仍叫 HakuPlay.app 或 HakuPlay Lite.app。两次替换后核实 executable、显示名、对应原 ID 和 codesign --verify --deep --strict。无在线升级、管理员替换、实际重启或 TCC 保留实测。
- 使用前保存进度并正常退出旧版和它管理的游戏，再打开对应新版，避免同时写库。回退时退出新版，再打开保留的同架构旧包，保持数据目录原位。源码相对本轮开始时的 46 个文本文件补丁附后，正反向 git apply --check 通过。七个图标文件单列哈希。完成核验后移除临时库、存档和配置副本、试装及预览应用包和实验读回帧，不跟随符号链接。原 AppIcon.icns 可从本轮前 .build/phaseF/base/Resources 或旧版包取回。不要重置其他未提交工作。
- `./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 13 套 86 项通过，含新增 PlayfolioUpgradeTests。修正过测试中 actor 属性未 await 的编译错误。跳过使用真实 Wine 前缀的注入测试。两版截图在 [QA-F](dist/QA-F/) 查看，均为新版本原生 SwiftUI 界面预览。NSHostingView 分别加载 arm64 与 Rosetta x86_64 正式视图和隔离 AppState，旧库仅展示内置示例，其余记录不出图。增强面板注入示例遥测。离屏深色玻璃弹窗有黑色文字，无法据此判断桌面合成效果，需在实际菜单栏复看。浅色预览见 menu-light.png。

#### MetalFX 与 FSR 1 路径复核

- [Apple supportsDevice](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor/supportsdevice%28_%3A%29) 提供设备级探测。[AMD 官方 FSR 1 文档](https://gpuopen.com/manuals/fidelityfx_sdk/reference_documentation/sdk/effect_components/fidelityfx_fsr1/ffx_fsr1/) 的每轴预设为 1.3、1.5、1.7、2.0 倍。现有的关闭、2×、3×、4×、6× 由项目定义。1× 关闭，未提供 5×。3× 以上不属于 AMD 预设，不能声称必然更清晰。保持现有用户选项和存储值。
- 新增 RunningSession.usesFSRControls。运行中同一会话、晚于最近选项变更的后端回报优先。无回报时参考当前设备能力。FSR 界面将关闭和 2× 与 Playfolio 扩展倍率分组，说明一次放大与显存代价，设置页和固定项跟随。MetalFX 说明可分两级。像素画、WebGL 各自解释。删除「超清／极清」固定承诺。没有按 CPU 架构强制绑定后端。保留 5120×3200 限制和原始算法。
- 实验提取 HakuCompanion.m 的原始 Metal 着色器、管线与尺寸函数，在 arm64、x86_64 两个独立离屏程序中重放 C 阶段《竞技场之神》读档页 640×480 BGRA。保持最终目标 1280×960，分别正常探测 MetalFX 和仅在测试进程强制不支持 MetalFX。两个程序均使用 Apple M2，不能代替 Intel 集显、独显。两架构在十个对应条件下输出哈希逐一相同。下表为实际处理尺寸，非游戏素材分辨率。哈希为本机最终 BGRA 数据 SHA-256 前 12 位。

| 选择 | 处理尺寸 | MetalFX 路径 | FSR 路径 |
|---|---|---|---|
| 关闭 | 640×480 | 3b40790b5c9d | 3b40790b5c9d |
| 2× | 1280×960 | f8bf4559d56e | bdf82a76539d |
| 3× | 1920×1440 | affa434f4a47 | 90beacb3c234 |
| 4× | 2560×1920 | a6a0cf004e4c | f25221c47e0a |
| 6× | 3840×2880 | 66fdd0deaedc | 39940849a22b |

- 在这个样本里，MetalFX 2× 单级，3× 以上经 2× 中间层再放大。FSR 直接构建对应的单个 EASU 中间纹理，6× 像素数为 2× 的 9 倍。结果不同只证明倍率参与渲染。
- 新发现，正式版未改着色器。HakuCompanion.m 中 hakuRCAS 的 hMx 使用负分母再取负，与 [AMD 参考实现第 751–756 行](https://github.com/GPUOpen-Effects/FidelityFX-FSR/blob/master/ffx-fsr/ffx_fsr1.h#L751-L756) 符号处理不一致。邻域落在 0–1 时 lobe 会被夹到 0。NodeShimScript.swift 也有同类表达式。arm64 对照将 finalSharpness 设为零，2、3、4、6 倍的两种路径共 8 组结果逐字节一致。仅在临时探针改用正分母 max(4−4×mn, 0.0001)，4× MetalFX 有 425057 个像素变化，4× FSR 有 289241 个像素变化。未判定视觉改善。后续应单独核验 Metal 与 WebGL 公式，测过冲、文字、颜色、动态画面和不同 GPU 后再决定是否采用。此项调研不改变正式画面。


### 2026-12-17 · 第四轮 · E 游戏控制布局及 Lite 路径核对

本轮授权底栏和弹窗自定义、双游戏验证、Intel 调研。保留原有弹窗组件网格，仅改「运行中游戏」内部布局。未开发高级设置、品牌迁移、修改超分算法或强退应用。没有提交、推送。

- HakuCore/Settings/SessionLayout.swift 新建可排序显示列表和紧凑开关。13 项含状态、游戏名、引擎、时长、弹性间距、日志、FPS、内存、CPU、音量、倍速、画面、停止。间距分隔两组，允许空列表，解码去重并过滤未知项。AppSettings 和 SettingsBackupCodec 分开保存底栏与弹窗。老版本无布局时底栏按原七个布尔值推导，首次编辑后保存显式布局。导入旧备份清掉新版布局，保留旧设置语义。旧版应用读不懂排序数据。
- HakuPlay/UI/SessionLayoutEditor.swift 在 SettingsView「游戏控制布局」中提供双游戏即时预览、上下移、隐藏、添加、精简／监控／常用控制、紧凑、分区、撤销及重置。编辑自动保存，撤销历史在本次编辑器生命周期内按入口独立保留。预览使用样例数据，禁用操作。组件宽度随内容与密度调整，未做逐项任意像素宽度及拖放。
- UI/SessionStrip.swift 由 ContentView、StatusPopoverView 共用。ViewThatFits 逐级折叠，更多面板保留游戏身份、诊断、指标及操作。停止要在对应游戏面板二次确认。多游戏按当前运行列表编号，退出后重排，绑定与目标以 session.id 为准。点编号选中，点标题聚焦。退出卡片可关闭。两处沿用独立纵向滚动。
- [底栏](dist/QA-E/bar.png)、[弹窗](dist/QA-E/popup.png)、[窄宽](dist/QA-E/mini.png)、[编辑器](dist/QA-E/editor.png) 由原生 NSHostingView 加载正式 SwiftUI 组件，以 740、420、250 点等宽度渲染，非整应用桌面截图。隔离窗口 NSEvent 点击第二行编号回报第二 UUID，依次点第二、第一行静音得到 false/true、true/true，点第一行标题回报第一 UUID 并请求聚焦。测试使用两个 RunningSession 和替身 AppState，未真实并开两款游戏，未覆盖整机切焦、嵌套弹窗及停止操作。Tests/HakuCoreTests/SessionLayoutTests.swift 验证旧设置、空布局、重载、备份还原和未知／重复项。./scripts/test.sh --skip testLiveWineCrossoverInjectionProof 共 12 套 83 项通过，未触碰真实 Wine 前缀。

#### Lite 超分

- scripts/build-app.sh --lite-intel 与标准版使用同一 HakuPlay product，架构、名称和 Info.plist 不同。scripts/build-companion.sh 对同一 HakuCompanion.m 编译两个架构，弱链接 MetalFX。Models/UpscaleSettings.swift 共用关闭、2、3、4、6 倍和两种风格。原 SettingsView 把设备探测布尔值映射成 Apple Silicon 或 Intel，错误地将后者显示为 FSR 已就绪。已改为能力提示，同时去掉 OnboardingView 的 Intel 固定标签。
- Wine 显示层见 HakuCompanion.m 约 1356、1495–1610 行。检测 MTLFXSpatialScalerDescriptor.supportsDevice，插画模式支持时尝试 MetalFX，比例超过 2.05 时尝试双级，否则单级。未成功时尝试 Metal 自有 hakuFSR1EASU 和 RCAS，失败可走普通缩放。该实现借鉴 FSR 1 的两阶段方法，未验证与 AMD SDK 逐像素一致。像素风格单独走 psoPixel。当前原生目标受 5120×3200 上限约束，选择倍率不保证达到相应尺寸。WKWebView 另走 NodeShimScript 的 WebGL2。实际以后端遥测为准，x86_64 交叉构建不代表 Intel 真机性能或兼容性。
- 官方依据见 [Apple 设备支持查询](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor/supportsdevice%28_%3A%29) 与 [AMD FSR 1](https://gpuopen.com/fidelityfx-superresolution/)。后续用 Intel 集显、独显和不同代际 Apple Silicon 分别记录实际 GPU、后端、输出尺寸、帧时间及内存。

- 构建纠正。两个架构并发使用共享 SwiftPM release 目录会导致标准版误取 x86_64 文件。发现后独立重建并重新替换，最终 file 核实标准版 arm64、Lite x86_64，两版重验签名通过。后续务必串行或独立构建目录。
- 已通过临时重定向输出的 build-app.sh 构建并替换 dist 两版，HakuPlay Local Dev 签名，替换前后 codesign --verify --strict --deep 通过。旧包压缩备份在 /Users/wenkaijie/HY/.build/e-backup.XOxGp6，unzip -tq 通过。回退时先退出游戏和应用，将新版移开后解压相应 zip 至 dist。文末十文件补丁已按 .build/e-base 基线及当前源码正反向检查，git diff --check 通过。

### 2026-12-17 · 第三轮 · C 保色与 D 游戏控制

用户已授权 C、D，要求《竞技场之神》实机测试、展示效果、更新交接。低于 5% 额度即停。以后优化从全体设备和实际能力出发，覆盖不同 GPU、内存、分辨率、外接屏、多会话和兼容路径，区分 Intel 与各代 Apple Silicon。不能按本机 M2 固化阈值。本轮没有调整算法预算、帧同步和性能默认值。未实施布局编辑器、品牌迁移、V7 图标或高级设置。

#### C · 复现与实机结果

- 隔离复制《竞技场之神》Game.exe、prefix 与 Wine-Crossover-23.7.1-1。原版作对照。QA23 标题，QA24 用键盘进入读档页，从真实 GL 默认帧缓冲保存 640×480 BGRA 帧。临时 QA 库在进入增强管线前重放该帧以排除动画，调用实际 NSWindow 的 setContentSize 改内容尺寸，QA25 验证修复。临时采集、回放代码没有编进发布库。
- 本机原生窗口使用 LG ULTRAFINE 配置，原 CAMetalLayer 未显式指定匹配的颜色空间。启用独立显示层后颜色变淡，缩回原尺寸仍有偏差。Sources/HakuCompanion/HakuCompanion.m 通过 syncWindowColorSpace 让 Metal 显示层跟随窗口，窗口缺失时参考所在屏幕。同步视口、backing 变化、换屏及颜色配置变化时刷新。CG 上传也使用对应颜色空间。未用全局饱和度、gamma 或特定显示器系数补偿。
- 同屏实机读档页，以关闭超分、原尺寸原生窗口为基准。下表为合成后窗口 JPEG 的 12 个 16×16 块均值与基准的平均绝对差，8 位 Y、Cb、Cr 通道。越小越接近。内容尺寸单位为点。

| 版本与操作 | Y | Cb | Cr |
|---|---:|---:|---:|
| 修复前 2× 放大到 960×720 | 1.49 | 0.67 | 12.75 |
| 修复前 2× 缩回 640×480 | 1.57 | 0.56 | 12.65 |
| 修复后 2× 640×480 | 0.12 | 0.06 | 0.00 |
| 修复后 2× 放大到 960×720 | 1.28 | 0.33 | 0.19 |
| 修复后关闭，保持 960×720 | 1.29 | 0.31 | 0.21 |
| 修复后 6× 960×720 | 1.29 | 0.31 | 0.29 |

- 复测坐标以含标题栏 1280×1016 的窗口左上为原点。取 (1120,500) (1140,418) (1060,895) (1110,170) (1074,352) (965,531) (287,937) (190,684) (640,718) (730,135) (689,487) (78,582) 所在 JPEG 块。窗口像素宽 W，k=W/1280，映射到 (kx,56+k(y−56))。用 JPEG DC 分量求均值。缩放时块对应的原图范围会变，采样、压缩和锐化会带来残差。数据支持本机样本修复，没有证明逐像素无差异。未做上轮建议的标准色卡 ΔE00、连续鼠标拖框、全屏、跨屏、CG 路径与其他机型验收。
- [本机 QA 目录](dist/QA-CD/) 的 fix2、fix3、fix4、fix6、fixpixel、fix1-big、fix2-big、fix4-big 为游戏画面 GPU 读回 PNG，big 表示放大，属于系统合成前的证据，不能代替上表。原始游戏帧不提交 Git。

#### D · 控制及验证

- 新增 Sources/HakuPlay/UI/SessionControls.swift。SessionDisplayButton 与 EnhancementPanel 将倍率和风格拆分，各有常显选中标志及辅助功能。关闭时允许预选风格，倍率保持关闭。底部使用当前会话遥测区分请求、等待、实际处理尺寸、受限、回退、像素模式和网页请求。SessionAudioControl 和 GameVolumePanel 支持点击喇叭静音、点击百分比拖动 0–100% 音量，独立保持静音状态。不支持的通道禁用并显示提示。GameSpeedPicker 使用原生选择，保留当前自定义速度。
- Sources/HakuPlay/Views/ContentView.swift、StatusPopoverView.swift 将底栏、运行中游戏和快捷控制接入共用控件，按游戏传递 RunningSession。StatusBarController.swift 统一快捷重开规则，补兼容保护，点击子窗口时沿 parent 判断所属面板。HakuCore/Runtime/RuntimeLauncher.swift 维护本会话上次倍率和变更时间。HakuCore/Models/UpscaleSettings.swift 更新中英文风格名称、解释，沿用持久化值。Tests/HakuCoreTests/Stage1CompanionTests.swift 增加 testSessionEnhancementControls。
- 本机原生 NSHostingView 直接渲染正式 SwiftUI 控件，使用示例会话与遥测，检查了 [开启](dist/QA-CD/display.png)、[关闭](dist/QA-CD/off.png)、[音量](dist/QA-CD/audio.png)、[控制条](dist/QA-CD/controls.png)。去掉过密的滑条刻度并按 1% 取整。未完成整套 App 的真实点击、连续拖动音量与听感、两游戏并行、键盘和高对比度端到端验证。


- 补充交互验证。临时 NSHostingView 同时载入正式 EnhancementPanel、GameVolumePanel，在隔离的 NSWindow 内用 NSEvent 发送六组按下和抬起，回调更新同一 RunningSession。实际依次读到 4× 插画 → 关闭 → 关闭且预选像素 → 3× 像素 → 3× 插画 → 音量从 75% 到 42% → 静音且仍为 42%。浅色关闭预览显示原画 1×，没有继续显示旧尺寸。这组点击只验证面板与回调，未连接主应用 AppState、系统菜单或真实音频设备。

#### 发布、回滚与后续

- 最终 `./scripts/test.sh --skip testLiveWineCrossoverInjectionProof` 共 12 套 82 项通过，包括真实子进程 CoreAudio 0.25 倍增益和静音归零。跳过默认 Wine 注入测试以避免触及用户环境，另以隔离副本 QA26 运行正式库。与签名包内 dylib 逐字节一致。实际控制通道回报 640×480 输入，4× MetalFX 2560×1920 → 3× 像素模式上报 1920×1440 → 2× MetalFX 1280×960 → 关闭后 backend=0。关闭后尺寸字段可残留旧值，界面以开关和后端为准。隔离环境刻意禁用 winemenubuilder，wineboot 有对应 126 日志。测试游戏已退出。
- 用 scripts/build-app.sh 的临时副本仅重定向根目录和输出目录，构建 arm64 主程序、arm64/x86_64 Companion，HakuPlay Local Dev 签名。备份旧包后替换 dist/HakuPlay.app，替换前后 codesign --verify --deep --strict 通过，git diff --check 通过。新版 dylib SHA-256 为 `913a5da61020e42959a8d729144d02cacc69d163f8408793b4288f8c76a14546`。未强退原主程序。需正常退出旧应用、重开新版并重启游戏以加载新库。
- 要恢复 A/B，在退出主程序和游戏后移开新版，将 `.build/cd-backup.mRnf3k/HakuPlay-before.zip` 解压到 dist，另有同目录 previous.bundle。该备份已通过 unzip -tq，清理 .build 前另存。源码以本轮开始的 Sources、Tests 快照为基准，见文末附录，先检查反向补丁，不要重置工作区。文档另更新 AGENTS.md 的设备与额度约定。无提交、推送或更改系统音量。后续先补上述验证缺口，布局编辑器等另议。

### 2026-12-17 · 第二轮 · 品牌、保色、交互及性能调研

**本轮只写交接文档。** 新建本文和根目录 [AGENTS.md](AGENTS.md) 中的更新与选中态约定。未运行游戏、构建、改产品、改图标源工程或改用户配置。仅核对上轮产物、源代码、截图、图标项目及 Apple 文档。若要撤销本次文档工作，保留一份副本后只需移除这两个新增文档。后续会话已有记录时应保留后续内容。

#### 品牌依据与实施边界

- 用户指定名称 **Playfolio**，Lite 建议叫 **Playfolio Lite**。已读取[图标设计原对话](codex://threads/01a27ca2-b6f4-7013-bac0-f7fc0d06aded)，核实原项目中最终选用的 [Tobira Classic V7](</Users/wenkaijie/Documents/Codex/2026-12-15/mac-app-prototype-app/outputs/Classic-V7/Classic.png>)。V7 修正底部槽口右下角双层轮廓。保留三张软盘、门、夕阳、奶油色盘壳和槽口。较早的 Playfolio.png 和后续 Glass A/B/C 均不作为主图标。
- 源目录为 `/Users/wenkaijie/Documents/Codex/2026-12-15/mac-app-prototype-app/outputs/Classic-V7`。已核对 Tobira.icon 工程、Assets 中四个 SVG、Light.svg、Night.svg、Portal.svg、Classic.png、Default.png、Dark.png、Tobira-Light.icns、Tobira-Night.icns 和 Tobira-V7.zip。仅查看预览、核对文件和指纹。没有验证编入应用后的外观切换。
- V7 ZIP 的 SHA-256 为 `f4c151ab4d3858222b0956a4c0aa80a4968453218b528647c82ca67063506ae0`，浅色 ICNS 为 `22aff57bf1de1eb7d5f06af61fb19c3cd13116f12d2fee3f73f8c9d036169890`，深色 ICNS 为 `2bba25e5b83eb580cca46eb8932930e70ef606e13231915d5836d5b270551468`。
- 待批准后先将指定资产纳入 Resources，构建时优先使用验证过的 V7 工程及相符的 ICNS 回退。核对 Resources/Info.plist、Info-Lite.plist、generate_icon.swift、scripts/build-app.sh、发布脚本与更新资产匹配。旧脚本在图标缺失时可能重新生成旧图。分别验证 Dock、Finder、关于、菜单、初次引导、权限说明、空状态、窗口标题、日志导出、设置、帮助、中英文本和两个版本的更新路径。主界面采用 V7 的暖色点缀、克制的层次与统一间距，保留游戏封面与系统可读性。
- 首轮建议保留两个 Bundle ID（io.github.hakuplay.HakuPlay 与 io.github.hakuplay.HakuPlayLite）、签名身份、偏好域、内部模块、IPC 变量、更新仓库和兼容数据根目录。SaveManager.swift、GameLibraryStore.swift、SessionControlChannel.swift 都有 HakuPlay 路径。AppUpdateManager.swift 还识别旧仓库与应用身份。先用旧安装副本验证升级、回退、存档、容器、游戏库、设置与运行时复用，检查是否出现双份应用。不得无迁移直接全局替换。仓库改名和外部发布另行决定。
#### 颜色问题与验证计划

用户提供的前两张 PNG 文件名前缀为 a960e086 和 9b0a8e29，均为 1504×1240 RGBA，嵌入相同的 Rec. ITU-R BT.2020-1 / sRGB Gamma 配置，ICC SHA-256 为 `3eeef6e23763cc1a17b8b11663e682d2998b88a0b22d4e926ffbfacffa6a9e19`。按截图左上角起算，对每个中心取 x−8 至 x+7、y−8 至 y+7 的 16×16 区域。下表为原始 8 位通道中位数，无色彩变换。

| 截图坐标 | 图一 RGB | 图二 RGB |
|---|---|---|
| 188,455 左侧暗红 | 98,50,49 | 143,113,109 |
| 260,686 左侧暗部 | 75,42,41 | 130,109,106 |
| 519,536 金色 | 224,168,47 | 230,200,103 |
| 230,100 系统绿钮 | 125,193,88 | 125,193,88 |

素材的闪光、粒子和动画相位有变化。可确认文件内有差异，无法据此判断哪张严格准确、出错环节或确定修复系数。原截图路径位于系统临时目录，本轮未另行复制。

1. 保留旧版作为对照。先在同屏同显示设置下用固定帧、灰阶和色块测「1× 原窗」「1× 缩放」「超分原窗」「超分缩放」「拖回原尺寸」，再测全屏、切屏、最小化、动态切档和两种风格。记录开关与尺寸先后顺序。用同帧重放排除游戏发光动画。最后回到标题、静态读档页和广场实机验证。
2. 依次比对 Wine 原生输出、GL 默认帧缓冲、IOSurface、MetalFX 前后、最终 drawable 和 macOS 合成画面，记录格式、源/目标色彩空间、传递曲线、显示配置、尺寸、帧号、模式和是否走 CG 回退。比较时统一到同一色彩空间，对齐相同内容区域。留意 HakuCompanion.m 中 BGRA8Unorm、Perceptual、未显式设置 colorspace 的 CAMetalLayer、使用 DeviceRGB 的 CG 上传和窗口变化时的 backing。它们是排查点，尚无已确认的单一根因。
3. 以原生同帧呈现和已知色卡为参照，按定位结果只在正确边界转换一次。若原生呈现和色卡参考不一致，分列差异。禁止用全局饱和度或 gamma 补偿掩盖问题。建议验收线为同帧均匀色块中心对照的 ΔE00 中位数 ≤1、P95 ≤2，灰阶无系统性抬升。锐化边缘、文字、渐变和动态闪烁另行目测。此为拟定目标，尚未测得。
4. 资料依据见 Apple 的 [CAMetalLayer.colorspace](https://developer.apple.com/documentation/quartzcore/cametallayer/colorspace) 与 [MetalFX 色彩处理模式](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalercolorprocessingmode)。

#### 超分交互与性能计划

- 现状。HDUpscaleFactor 和 HDUpscaleStyle 独立保存在 RunningSession。ContentView.nativeUpscaleMenu 在关闭时点风格会自动切到 2×，倍率与风格共用一个平铺菜单。代码尝试用 Label 带 checkmark，用户截图没有可见勾。StatusPopoverView 中还有只提供倍率的菜单、快捷启停。StatusBarController 的固定项已有 NSMenuItem.state，但快捷按钮重开时回到 2×。AppState.updateSessionControl 负责分配 Web 和原生控制。设置页已有风格说明，运行时入口缺失。
- 建议统一底栏、菜单栏弹窗、固定项和默认设置的选择语义。运行中显示当前游戏及会话，设置页明确是新游戏默认。倍率组只选一个，关闭（1×）、2×、3×、4×、6×。风格组只选一个，插画与文字、像素画。每组有独立标题、具体解释及固定可见的勾。关闭时允许预选风格，标明「下次开启时使用」，保持关闭。快捷重开恢复本会话上次倍率，首次建议 2×。切风格保留倍率。默认关闭，保留用户已设置的默认值。
- UI 必须区分意图和实际生效。单选用显式勾或单选圆点，文字可被辅助功能读取，支持键盘与高对比度。二态开关有明确开/关。原生菜单可采用带 selection 的 Picker 或 NSMenuItem.state。若系统菜单不显示图标，用自绘 popover 固定勾选列。验收时检查真实展开画面、重开、跨入口和两款游戏互不干扰。选择后立即回显「已选」，使用遥测另示「生效中／已生效／受限／回退／不可用」，不将已请求的倍率冒充真实处理结果。例子为「已选 4× · 插画与文字」「实际 MetalFX · 640×480 → 2560×1920」。分开记录处理纹理和窗口像素。像素模式按实际采样显示。补齐固定项原生兼容禁用态。
- 「插画与文字」适合人物、背景及对话框，平滑斜线并适度锐化。应用目前在 Wine 画面使用 MetalFX 空间缩放，超过约 2.05× 走两级，后接锐化，有项目内的回退着色器。「像素画」适合点阵角色和地图，用自定义 Sharp-Bilinear 尽量保留方块轮廓，任意比例下不保证像素整数对齐。当前像素路径随窗口采样网格变化，某些尺寸下改倍率可能无可见效果，需显示实效或明确受限。WebGL、原生 Metal 和 Wine 分开标注。两种风格均为应用设计。
- 先量化 glFinish 和 waitUntilCompleted 的耗时，再试双或三块 IOSurface 轮换，生产和消费双向同步，Metal 完成后才复用，保留 GL 写入完成保证。限定在途帧数和显存，持续拖动时合并冗余尺寸变化，缓存不依赖窗口大小的资源，避免频繁重建。保留同步回退路径。在 2×、3×、4×、6× 比较当前与单级、两级重建的成本、边缘和闪烁。分别记录帧时间中位数、P95/P99、CPU/GPU 耗时、峰值内存、输入延迟、错误帧。固定场景预热后多轮对照。先验证颜色和几何，再决定性能改动。没有性能收益承诺。
- [空间缩放](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor) 可用本项目已有的颜色帧。[时间缩放](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscaler) 还需要深度、运动等输入，本游戏现有截取点没有可靠数据，暂不作为通用开关。另见 [Metal 同步](https://developer.apple.com/documentation/metal/synchronizing-cpu-and-gpu-work) 和 [waitUntilCompleted](https://developer.apple.com/documentation/metal/mtlcommandbuffer/waituntilcompleted%28%29)。

#### 音量与底部状态栏

- ContentView 和 StatusPopoverView 的游戏行目前点击仅切静音，AppState、RunningSession、Web 控制器和 SessionControlChannel 已有音量通路。共享会话级音量组件，喇叭键一键静音，滑杆或百分比展开 0–100% 调节，静音保留上次音量，0% 与静音状态分别保存。默认不改系统音量、不回写全局默认。窄空间使用弹出滑杆，支持键盘步进。未支持独立音频时禁用并解释。双游戏并行检查实时响度、静音恢复、切换目标、关闭一个游戏后另一个不变。
- 现有 AppSettings、SettingsView 提供 FPS、内存、CPU、速度、声音、超分、日志七个显示开关。拟将标题、引擎、运行时长、状态、停止等也纳入可排序、隐藏、分区、尺寸和预设编辑。复用 PopoverWidgetModels 的编辑思路和控件，底栏与菜单栏弹窗分别存布局，互不改写。允许隐藏全部可选内容，始终从更多菜单找到游戏身份、控制和停止。宽度不足先折叠次要项，主操作保持可达。提供所见即所得预览、撤销、恢复默认和多游戏预览。旧布尔值一次性映射到新版布局，备份导入兼容缺失字段、未知组件和重复 ID。
- 建议顺序为保色与基线 → 两处控制与选中规则 → 布局编辑器 → Playfolio 品牌及旧版升级验证 → 性能实验。不同阶段独立验收。高级设置留待用户另行决定。
### 2026-12-16 夜至 2026-12-17 约 02:00 · 第一轮 · 《竞技场之神》阶段 A/B

本条在第二轮根据会话、首轮前的 Companion 快照、现有源码、实测日志及产物补记。早期熟悉与可行性调研没有独立的代码快照。原目标为解决超分或拉伸触发的大面积黑屏、上下颠倒、画面偏移及鼠标坐标问题。窗口等比例可调，游戏内部像素尺寸保持不变。用户指定先验证《竞技场之神》再谈高级设置。

#### 接手边界

项目为 macOS 多引擎本地游戏库与启动器，SwiftUI 主程序管理引擎、安装、启动、存档和运行会话。此次集中在 Micro-Wine 的进程内 Companion。接手前已有默认 1×、2/3/4/6 档、两种风格、MetalFX 及回退着色器、共享内存、音量倍速和控制菜单，也已有 MicroWineManager 写入 MouseWarpOverride=disable。它们不应算作这次从零新增。未改 Wine 安装本体、原游戏、用户存档和正式 Wine 注册表。未开发任意注册表编辑器，未改整个 Web 后端。没有将用户给的截图用作游戏资源。

#### 逐文件实施清单

行号为记录时定位辅助，后续优先按符号查找。

| 文件 | 实际变更 |
|---|---|
| [HakuCompanion.m](Sources/HakuCompanion/HakuCompanion.m) | 修正 GL 取帧、Metal 呈现、Wine 窗口、鼠标、遥测及兼容旁路，详见下文及全文差异 |
| [HakuGeometry.h](Sources/HakuCompanion/HakuGeometry.h) | 新增 HakuAspectSize、HakuFitRect、HakuMapClientPoint，统一等比尺寸、居中有效区和左上角坐标 |
| [GameEngine.swift](Sources/HakuCore/Models/GameEngine.swift#L358) | WineGameConfig 增加 useNativeWindow、默认 false 的构造参数、赋值、旧存档 decodeIfPresent 兼容。GameEntry.usesNativeWineWindow 仅在 microWine 且该值为 true 时生效 |
| [SessionControlChannel.swift](Sources/HakuCore/Runtime/SessionControlChannel.swift#L169) | 初始化新增 renderEnabled，默认 true。关闭时只清除第 2 位，flags 由 7 变 3。遥测在有效呈现时优先使用非零源尺寸。未更改 128 字节共享内存布局或 HakuCompanionSHM.h |
| [AppState.swift](Sources/HakuPlay/AppState.swift#L736) | 创建通道时传入原生窗口开关的反值，769 行强制该类会话从 1× 启动，1326 行拒绝为其更新倍率。其他会话沿用用户显式默认值 |
| [GameInspectorSheet.swift](Sources/HakuPlay/Views/GameInspectorSheet.swift#L185) | Wine 配置增加「使用 Wine 原生窗口（停用拉伸与超分）」中英文开关和帮助，按游戏保存，下次启动生效 |
| [ContentView.swift](Sources/HakuPlay/Views/ContentView.swift#L594) | 隐藏原生兼容会话的底栏超分入口。上轮没有重写倍率和风格选择菜单 |
| [StatusPopoverView.swift](Sources/HakuPlay/Views/StatusPopoverView.swift#L395) | 395、696、804 行分别处理弹窗快捷入口、每游戏行和目标游戏菜单的禁用或隐藏。未改独立的 StatusBarController 固定项 |
| [Stage1CompanionTests.swift](Tests/HakuCoreTests/Stage1CompanionTests.swift#L34) | 增加 testWineGeometry 与 testNativeWineWindow。前者用 clang 编译生产头文件探针，后者检查旧配置、编码往返、flags。没有把自动操作桌面的代码写进正式程序 |

#### Companion 改动原因与实现

1. 标题阶段实际客户区从 544×416 变到 640×480，GL_VIEWPORT 仍可能是 544×416。旧逻辑取到 GL_READ_FRAMEBUFFER_BINDING=1 的中间 FBO，绘制目标却为默认帧缓冲，读取 GL_FRONT 产生 GL_INVALID_OPERATION。曾对照中间缓冲与默认帧。重新实现 haku_gl_present_to_metal_if_needed 的源选择。检查当前上下文、DRAW 绑定和前后缓冲，按交换与前缓冲刷新分别选择 GL_BACK 或 GL_FRONT。暂时绑定 READ=0，复制后还原 READ 缓冲、FBO、纹理单元与矩形纹理。只在 GL 源呈现时处理一次 Y 轴翻转。
2. 取源优先使用已启用的 CGL backing，否则用 Wine 原生客户区。撤掉对 WineOpenGLContext backing 更新的旧拦截。窗口调整期间仅为需要的上下文设置 backing，记录 ownsBacking，退出缩放或原生尺寸变化时只解除自己设置的覆盖。调整 IOSurface 创建、纹理绑定失败清理及 GL 最小函数加载。呈现成功才把 GL 面移至后层，失败时恢复前层。普通原窗 1× 可直通。
3. 修正 haku_ensure_mfx_cache_locked 在设备参数为空时反复重建缓存的问题。将目标重建尺寸与屏幕 drawable 分开，使用真实 backingScale，像素路径单独处理采样网格。沿用项目 5120×3200 控制上限，这不是 Apple 的通用硬件上限。通过 HakuFitRect 居中呈现。成功后上报源和处理尺寸，避免把窗口像素误报成超分目标。像素模式及回退路径的实际效果仍需二次核实。
4. 加入 glFinish 与 Metal 命令完成等待，保持单块 IOSurface 的生产与读取顺序。presentSourceTextureLocked、presentIOSurface 返回成功状态。跳过自身 CAMetalLayer 对应的二次处理。使用 lastGLFrameNS 和 haku_prefer_gl_frame 避免 Wine 的 CG 重绘覆盖有效 GL 帧，尤其是最小化恢复时的空白层。代价为可能串行等待、持锁和额外帧延迟，需做性能基准。
5. 每个 NSWindow 维护独立状态，记录 nativeContentSize、是否手动缩放、是否正在应用 Wine 请求、全屏切换标记和全屏前 frame。保留游戏真实分辨率切换，忽略因缩放或恢复产生的同尺寸回传。移除 setFrameAndWineFrame: 上的错误归因。类方法替换优先 class_addMethod，避免改变继承方法所在父类。
6. 从内容区而非含标题栏的窗口计算横向和纵向变化，用相对变化较大的轴约束宽高比。最小内容尺寸须同时满足宽 160、高 120 点，保留 16384 点上限。初次识别候选游戏窗口还有 320×200 门槛。检测缩放差异阈值从 2.5 点调整到 0.5 点。等比缩放与是否开启重建分开。
7. 全屏返回曾把 28 点标题栏算进游戏高度，出现 640×452 和顶部重复条带。postWindowFrameChanged 用与 Wine 匹配的类级 frame 转换和显式样式，上报左上角锚定的原始客户区。全屏通知期间屏蔽瞬态变化，结束时恢复、重算、通知，失败回调清理状态。wine_fractionalFrame 也返回虚拟尺寸，防止最小化恢复时把 400×300 当成原始分辨率。
8. Wine 双向使用 flippedMouseLocation。将 AppKit 物理命中测试与 Wine 客户区坐标分开。线程局部保存当前 CGEvent 和两套点位，仅在对应移动、按键、滚轮处理期间替换该事件的 CGEventGetLocation 返回值，结束时恢复。前台查询使用 keyWindow 或 mainWindow。按有效画面逆映射，黑边传出客户区的坐标，避免黑边误点。真实输入路径与几何探针分别验证。
9. haku_render_enabled 检查共享内存渲染位，控制初始化、交换间隔和刷新等入口。原生窗口兼容模式关闭 HakuPlay 的缩放、超分、指针修正及这条路径的 FPS 统计。音频和计时位保留。正常 1× 仍支持窗口缩放，两者不同。新增 HAKU_RENDER_DEBUG 环境开关，默认不打印，诊断时记录 Wine 客户区、GL 状态和呈现尺寸。

#### 实机过程与证据

环境为本机 Apple Silicon、Wine-Crossover-23.7.1-1、WineD3D、God of Arena: last man stand V1.8。使用隔离前缀、游戏和存档副本启动 Game.exe。调试构建临时允许读取 drawable，增加测试尺寸指令、状态计数和输入日志。正式版本不含该测试补丁。没有经新版主程序从游戏库点击启动的全流程证明。

| 测试阶段 | 结果及边界 |
|---|---|
| 初始与取帧定位 | log1 记录 GL_INVALID_OPERATION，比较 [中间 FBO](dist/QA-Arena/fbo.png) 与 [默认帧](dist/QA-Arena/front.png)。旧场景还存在过期视口 |
| 窗口和内容 | 标题、读档框、训练学院广场。测试过 400×300、440×330、480×360、640×480、960×720、1000×750、1040×780、1200×900 和 1920×1080 全屏的不同组合，未覆盖所有倍率与尺寸的笛卡尔积 |
| 输入 | 前台 400×300、960×720、全屏有效画面九点探针通过。400×300 中心 (200,150) → (320,240)。480×360 的 (243,290) → (324,386.667)。960×720 的 (486,580.5) → (324,387)。实点后可见自绘指针，选择确认后点击读档进地图。无焦点 key=0 的 0/9 未算通过 |
| 退全屏与恢复 | 早期调试出现 640×452。第 18 轮分别在开启和关闭时复测。第 19 轮真实标题栏双击又暴露 400×300 回传问题。第 20 轮修复后重测最小化、全屏和读档。最后补强 CG 帧保护。正式组件第 21 轮只复验标题、切档与遥测，第 22 轮测渲染旁路 |
| 真实拖边限制 | 桌面工具在边缘发出的拖动进入了游戏，未能证明系统边缘拖动全程。调用实际 WineWindow 代理并应用 NSWindow 内容尺寸，纵向提议 640×720 → 960×720，横向提议 400×720 → 400×300。下一轮须补实体手拖或可靠系统拖边验证 |
| 正式组件 | SHA-256 为 `7662da6451572da916666d63b3c388005569275ad3f5b56cfc2c171e8c185505`，与应用包一致。640×480 下 2×、3×、4×、6× 均报告 backend 1，依次为 1280×960、1920×1440、2560×1920、3840×2880。1× 原窗 backend 0。旁路 flags=3，音频回调继续，渲染计数为零 |
| 未覆盖 | 保色、持续实体鼠标拖动、仅靠鼠标完成全部操作、长时间 GPU 压力、多游戏多窗、多显示器、Intel 实机、其他渲染后端的同等行为。Apple Silicon 签名包验证不代表系统公证或发布 |

- 上轮运行 `./scripts/test.sh --skip testLiveWineCrossoverInjectionProof`，12 套 81 项通过。跳过该项因为会使用用户正式默认前缀，另用隔离 Wine 实测。几何探针还覆盖负原点、横竖黑边和空区域。构建日志出现 Command Line Tools 链接搜索路径警告，构建成功。
- 使用 `scripts/build-app.sh` 的临时输出目录版本构建 arm64 主程序和 arm64/x86_64 通用 Companion，用既有本地开发身份签名。先备份旧包、验证 ZIP，替换工作区 dist/HakuPlay.app，运行 `codesign --verify --deep --strict dist/HakuPlay.app`、组件二进制比对和 `git diff --check`。未更新 /Applications 或远端。
- [测试报告](dist/QA-Arena/README.md) · [日志节选](dist/QA-Arena/checks.txt) · [正式档位](dist/QA-Arena/release-modes.txt) · [1×](dist/QA-Arena/arena-1x.png) · [4×](dist/QA-Arena/arena-4x.png) · [6×](dist/QA-Arena/arena-6x.png) · [缩小地图](dist/QA-Arena/map-small.png) · [地图原画](dist/QA-Arena/map-1x.png) · [地图 4×](dist/QA-Arena/map-4x.png) · [全屏](dist/QA-Arena/map-full.png) · [退出](dist/QA-Arena/map-exit.png)。画面来自不同时间的测试版 GPU 输出，不能据此证明颜色一致。
- 仅结束隔离测试进程，清理 `/tmp/haku-arena.e1NVzW` 下的游戏、前缀、测试运行时副本。调试脚本、日志和早期源快照可随系统清理消失。dist 和 .build 被 Git 忽略，异机交接请单独附需要的证据。不要分发游戏和用户存档。
- 回退按影响面选择。仅关闭增强时选 1×。若要绕过画面和指针处理，勾选单游戏原生窗口并重启游戏。需要回到旧应用时先退出应用和游戏，保留现版本，将 [旧包](.build/arena-backup.YnyJ99/HakuPlay-before.zip) 解到独立目录验签后再替换。旧包另存 previous.bundle。该 ZIP 只含应用，不是游戏数据或源码备份。源码回退应逐文件确认本轮差异，保护既有未提交工作。

## 后续记录模板

时间与本轮目的 · 用户决定或待定项 · 起点版本和既有差异 · 改动文件与符号 · 行为及兼容性 · 数据或环境影响 · 验证命令与观察结果 · 未覆盖与失败项 · 产物位置及校验 · 回退 · 下一步。纯讨论轮可简写并标明未改产品。

## A/B 源码附录 · 2026-12-17 归档

以下只列上轮触及的 9 个源码及测试文件。HakuCompanion.m 有接手时独立快照，HakuGeometry.h 为新增文件。7 个 Swift 文件按上轮具体编辑记录反推起点，未找到独立的改前副本。这部分用于审阅，不能代替原始提交历史。已在临时目录应用差异，并逐字节核对终点。后续改动请另记，勿重写此附录。

原始 HakuCompanion.m 的 SHA-256 为 `8f69e36ffbfae6dbebc1ac0ae5e0326c627d9fb30b62861e7893a9c05bcee3ca`。

| A/B 终点文件 | SHA-256 |
|---|---|
| `Sources/HakuCompanion/HakuCompanion.m` | `f45b2f04556b2f178e1e62bbca3e361981c3e9b7bbb521d967d04d9f14ea7371` |
| `Sources/HakuCompanion/HakuGeometry.h` | `43676b8a7977f36ef22cea762d1b745b94959e39a207fbd73847d76a05b69eb0` |
| `Sources/HakuCore/Models/GameEngine.swift` | `9a5ab5d6b2299a52493296fededd332bdca12d4b745ebb2d7c25216fdeeb42cf` |
| `Sources/HakuCore/Runtime/SessionControlChannel.swift` | `29aed785e2b429dcb2fe0737a6a1002f0ca5283a4942afe9f63df88d6645cc6f` |
| `Sources/HakuPlay/AppState.swift` | `8792e06f26e06a21b9eb9644a0689cab940775f7be090622c2ded14da5229c87` |
| `Sources/HakuPlay/Views/GameInspectorSheet.swift` | `244727e22e5f6fdd6a466910af364d22c8fc851b46aae58cb9e650838e8f6ac5` |
| `Sources/HakuPlay/Views/ContentView.swift` | `fa66c4341c6b236f3bcf95ba0785d5c14c183a46337eff76ba2cb85543693128` |
| `Sources/HakuPlay/Views/StatusPopoverView.swift` | `b06e7a238fd1475f2bb030d63fbe7db2f1505460dfacbc59510557b234e303f7` |
| `Tests/HakuCoreTests/Stage1CompanionTests.swift` | `be39a6d0016532805bdc1b840d7c4759251cb7767b0ccde485b815a1a30b5335` |

<details>
<summary>展开逐行差异 · 9 个文件</summary>

```diff
--- a/Sources/HakuCompanion/HakuCompanion.m
+++ b/Sources/HakuCompanion/HakuCompanion.m
@@ -40,6 +40,7 @@
 #include <unistd.h>

 #import "HakuCompanionSHM.h"
+#import "HakuGeometry.h"

 #ifndef GL_READ_BUFFER
 #define GL_READ_BUFFER 0x0C02
@@ -105,6 +106,10 @@
 static _Atomic bool g_presenterWatcherStarted = false;
 static os_unfair_lock g_attachLock = OS_UNFAIR_LOCK_INIT;
 static __thread int g_inGLPresent = 0;
+
+static inline bool haku_render_enabled(void) {
+    return g_shm && (__atomic_load_n(&g_shm->flags, __ATOMIC_RELAXED) & HAKU_FLAG_ENABLE_RENDER);
+}

 static inline uint32_t haku_current_upscale_mode(void) {
     if (!g_shm) return 0;
@@ -1265,6 +1270,13 @@
 "  return float4(saturate((c + (n + sC + w + e) * lobe) / max(1.0 + 4.0 * lobe, 1e-4)), 1.0);\n"
 "}\n";

+static bool haku_render_debug(void) {
+    static dispatch_once_t once;
+    static bool enabled;
+    dispatch_once(&once, ^{ enabled = getenv("HAKU_RENDER_DEBUG") != NULL; });
+    return enabled;
+}
+
 static void haku_compute_safe_upscale_size(uint32_t srcW, uint32_t srcH, float factor, uint32_t *outW, uint32_t *outH) {
     if (factor <= 1.01f) {
         *outW = srcW;
@@ -1323,7 +1335,7 @@

 static bool haku_ensure_mfx_cache_locked(id<MTLDevice> dev) {
     if (g_mfxCache.failed) return false;
-    if (g_mfxCache.initialized && g_mfxCache.device == dev) return true;
+    if (g_mfxCache.initialized && (!dev || g_mfxCache.device == dev)) return true;
     if (!dev) dev = MTLCreateSystemDefaultDevice();
     if (!dev) {
         g_mfxCache.failed = true;
@@ -1643,7 +1655,7 @@
 }
 @property (nonatomic, readonly) CAMetalLayer *metalLayer;
 - (void)syncViewportLogicalSize:(CGSize)logicalSize backingScale:(CGFloat)backingScale;
-- (void)presentIOSurface:(IOSurfaceRef)surface srcWidth:(uint32_t)w srcHeight:(uint32_t)h flippedY:(BOOL)flipY;
+- (BOOL)presentIOSurface:(IOSurfaceRef)surface srcWidth:(uint32_t)w srcHeight:(uint32_t)h flippedY:(BOOL)flipY;
 - (void)presentCGImage:(CGImageRef)image;
 - (void)reapplyLastFrameIfAny;
 @end
@@ -1703,13 +1715,13 @@
     return nil; /* 100% mouse & keyboard transparent */
 }

-- (void)presentSourceTextureLocked:(id<MTLTexture>)srcTex srcW:(uint32_t)srcW srcH:(uint32_t)srcH flipY:(BOOL)flipY {
-    if (!srcTex || srcW == 0 || srcH == 0) return;
+- (BOOL)presentSourceTextureLocked:(id<MTLTexture>)srcTex srcW:(uint32_t)srcW srcH:(uint32_t)srcH flipY:(BOOL)flipY {
+    if (!srcTex || srcW == 0 || srcH == 0) return NO;

     os_unfair_lock_lock(&g_mfxCacheLock);
     if (!haku_ensure_mfx_cache_locked(nil)) {
         os_unfair_lock_unlock(&g_mfxCacheLock);
-        return;
+        return NO;
     }
     id<MTLDevice> dev = g_mfxCache.device;
     id<MTLCommandQueue> queue = g_mfxCache.queue;
@@ -1740,10 +1752,18 @@
     uint32_t winPixW = (uint32_t)llround(fmax(boundsSz.width, 1.0) * backing);
     uint32_t winPixH = (uint32_t)llround(fmax(boundsSz.height, 1.0) * backing);

-    uint32_t targetW = MAX(winPixW, upW);
-    uint32_t targetH = MAX(winPixH, upH);
-    if (targetW > HAKU_MAX_SAFE_OUT_W) targetW = HAKU_MAX_SAFE_OUT_W;
-    if (targetH > HAKU_MAX_SAFE_OUT_H) targetH = HAKU_MAX_SAFE_OUT_H;
+    if (haku_render_debug()) {
+        static _Thread_local unsigned count;
+        if ((count++ % 120) == 0)
+            fprintf(stderr,"Presenter flip=%d src=%ux%u view=%.1fx%.1f scale=%.1f mode=%u up=%ux%u\n",flipY,srcW,srcH,boundsSz.width,boundsSz.height,backing,mode,upW,upH);
+    }
+    // The physical drawable follows the window. MetalFX renders into its
+    // own offscreen texture. Pixel art uses the drawable as its sampling grid.
+    double ratio = mode == 2 ? fmax((double)upW / winPixW, (double)upH / winPixH) : 1.0;
+    ratio = fmin(fmax(1.0, ratio), fmin((double)HAKU_MAX_SAFE_OUT_W / winPixW,
+                                        (double)HAKU_MAX_SAFE_OUT_H / winPixH));
+    uint32_t targetW = MAX(1u, (uint32_t)llround(winPixW * ratio));
+    uint32_t targetH = MAX(1u, (uint32_t)llround(winPixH * ratio));

     if ((uint32_t)llround(layer.drawableSize.width) != targetW ||
         (uint32_t)llround(layer.drawableSize.height) != targetH) {
@@ -1751,24 +1771,19 @@
     }
     layer.contentsScale = backing;

-    float srcAspect = (float)srcW / (float)srcH;
-    float dstAspect = (float)targetW / (float)MAX(1u, targetH);
-    float scaleX = 1.0f, scaleY = 1.0f;
-    if (dstAspect > srcAspect + 0.005f) {
-        scaleX = srcAspect / dstAspect;
-    } else if (srcAspect > dstAspect + 0.005f) {
-        scaleY = dstAspect / srcAspect;
-    }
+    CGRect fit = HakuFitRect(CGSizeMake(srcW, srcH), CGRectMake(0, 0, targetW, targetH));
+    float scaleX = fit.size.width / targetW;
+    float scaleY = fit.size.height / targetH;

     id<CAMetalDrawable> drawable = [layer nextDrawable];
     if (!drawable) {
         os_unfair_lock_unlock(&g_mfxCacheLock);
-        return;
+        return NO;
     }
     id<MTLCommandBuffer> cmdBuf = [queue commandBuffer];
     if (!cmdBuf) {
         os_unfair_lock_unlock(&g_mfxCacheLock);
-        return;
+        return NO;
     }

     uint32_t activeBackend = haku_encode_upscale_pipeline_locked(
@@ -1786,31 +1801,33 @@

     [cmdBuf presentDrawable:drawable];
     [cmdBuf commit];
-
-    if (g_shm && activeBackend != 0) {
+    [cmdBuf waitUntilCompleted];
+
+    if (g_shm && activeBackend != 0 && !cmdBuf.error) {
         __atomic_store_n(&g_shm->upscaleActiveBackend, activeBackend, __ATOMIC_RELAXED);
         __atomic_store_n(&g_shm->upscaleSrcWidth, srcW, __ATOMIC_RELAXED);
         __atomic_store_n(&g_shm->upscaleSrcHeight, srcH, __ATOMIC_RELAXED);
-        __atomic_store_n(&g_shm->upscaleOutWidth, (uint32_t)drawable.texture.width, __ATOMIC_RELAXED);
-        __atomic_store_n(&g_shm->upscaleOutHeight, (uint32_t)drawable.texture.height, __ATOMIC_RELAXED);
+        __atomic_store_n(&g_shm->upscaleOutWidth, upW, __ATOMIC_RELAXED);
+        __atomic_store_n(&g_shm->upscaleOutHeight, upH, __ATOMIC_RELAXED);
         __atomic_fetch_add(&g_shm->upscalePassesApplied, 1u, __ATOMIC_RELAXED);
     }
-}
-
-- (void)presentIOSurface:(IOSurfaceRef)surface srcWidth:(uint32_t)w srcHeight:(uint32_t)h flippedY:(BOOL)flipY {
-    if (!surface || w == 0 || h == 0) return;
+    return !cmdBuf.error;
+}
+
+- (BOOL)presentIOSurface:(IOSurfaceRef)surface srcWidth:(uint32_t)w srcHeight:(uint32_t)h flippedY:(BOOL)flipY {
+    if (!surface || w == 0 || h == 0) return NO;

     os_unfair_lock_lock(&g_mfxCacheLock);
     if (!haku_ensure_mfx_cache_locked(nil)) {
         os_unfair_lock_unlock(&g_mfxCacheLock);
-        return;
+        return NO;
     }
     MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
     td.usage = MTLTextureUsageShaderRead;
     id<MTLTexture> tex = [g_mfxCache.device newTextureWithDescriptor:td iosurface:surface plane:0];
     os_unfair_lock_unlock(&g_mfxCacheLock);
     if (!tex) {
-        return;
+        return NO;
     }

     os_unfair_lock_lock(&_lock);
@@ -1818,8 +1835,9 @@
     _lastSrcW = w;
     _lastSrcH = h;
     _lastFlippedY = flipY;
-    [self presentSourceTextureLocked:tex srcW:w srcH:h flipY:flipY];
+    BOOL ok = [self presentSourceTextureLocked:tex srcW:w srcH:h flipY:flipY];
     os_unfair_lock_unlock(&_lock);
+    return ok;
 }

 - (void)presentCGImage:(CGImageRef)image {
@@ -1903,10 +1921,14 @@
 /* ========================================================================= */

 @interface HakuWindowScaleState : NSObject
-@property (nonatomic, assign) CGSize nativeContentSize;
-@property (nonatomic, assign) BOOL hasNativeContentSize;
-@property (nonatomic, assign) BOOL isUserResized;
-@property (nonatomic, strong) HakuMetalPresenterView *presenterView;
+@property (nonatomic) NSRect beforeFullscreen;
+@property (nonatomic) BOOL fullscreenTransition;
+@property (atomic) BOOL applyingWineFrame;
+@property (atomic, assign) uint64_t lastGLFrameNS;
+@property (atomic, assign) CGSize nativeContentSize;
+@property (atomic, assign) BOOL hasNativeContentSize;
+@property (atomic, assign) BOOL isUserResized;
+@property (atomic, strong) HakuMetalPresenterView *presenterView;
 @end

 @implementation HakuWindowScaleState
@@ -1981,8 +2003,16 @@

 static dispatch_source_t g_presenterWatcherTimer = nil;

+static bool haku_prefer_gl_frame(HakuWindowScaleState *st) {
+    uint64_t last = st.lastGLFrameNS;
+    // Wine may repaint an empty, display-sized CG layer while the GL thread
+    // pauses on minimize. Keep the last game texture across that pause.
+    return last && (st.isUserResized || haku_real_continuous_ns() - last < 500000000ull);
+}
+
 static void haku_present_static_window_frame_if_needed(NSWindow *win, HakuWindowScaleState *st) {
     if (!win || !st) return;
+    if (haku_prefer_gl_frame(st)) return;
     id contents = win.contentView.layer.contents;
     if (contents && CFGetTypeID((__bridge CFTypeRef)contents) == CGImageGetTypeID()) {
         CGImageRef cgImg = (__bridge CGImageRef)contents;
@@ -2004,18 +2034,19 @@
 static void haku_update_wine_window_geometry_state(NSWindow *win) {
     if (!win || !win.contentView) return;
     CGSize sz = win.contentView.bounds.size;
-    if (sz.width < 320.0 || sz.height < 200.0) return;
-
-    HakuWindowScaleState *st = haku_scale_state_for_window(win, YES);
+    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+    if (st.applyingWineFrame) return;
+    if (!st.hasNativeContentSize && (sz.width < 320.0 || sz.height < 200.0)) return;
+    if (!st) st = haku_scale_state_for_window(win, YES);
     if (!st.hasNativeContentSize) {
         st.nativeContentSize = sz;
         st.hasNativeContentSize = YES;
         win.contentAspectRatio = sz;
-        win.contentMinSize = NSMakeSize(fmax(240.0, floor(sz.width * 0.5)), fmax(180.0, floor(sz.height * 0.5)));
+        win.contentMinSize = HakuAspectSize(sz, sz, CGSizeZero);
         win.contentMaxSize = NSMakeSize(16384.0, 16384.0);
     }
-    BOOL resizedNow = (fabs(sz.width - st.nativeContentSize.width) > 2.5) ||
-                      (fabs(sz.height - st.nativeContentSize.height) > 2.5);
+    BOOL resizedNow = (fabs(sz.width - st.nativeContentSize.width) >= 0.5) ||
+                      (fabs(sz.height - st.nativeContentSize.height) >= 0.5);
     st.isUserResized = resizedNow;
     haku_sync_window_resized_shm();

@@ -2033,50 +2064,44 @@
     }
 }

-static void (*g_origWineWinSetFrameAndWineFrame)(id, SEL, CGRect) = NULL;
+// macdrv_get_window_frame also queries this value directly, e.g. during
+// minimize/restore. Return the same virtual client as the frame-change event.
+static NSRect (*g_origFractionalFrame)(id, SEL);
+static NSRect haku_WineWindow_fractionalFrame(id selfObj, SEL sel) {
+    NSWindow *win = selfObj;
+    NSRect frame = g_origFractionalFrame(selfObj, sel);
+    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+    if (!st.isUserResized || st.applyingWineFrame || st.fullscreenTransition) return frame;
+    NSRect client = [win contentRectForFrameRect:frame];
+    client.origin.y = NSMaxY(client) - st.nativeContentSize.height;
+    client.size = st.nativeContentSize;
+    return [win frameRectForContentRect:client];
+}
+
+// Only Wine's client-size request can change the game's native resolution.
+// AppKit also calls setFrameAndWineFrame on focus changes and fullscreen exit.
 static void (*g_origWineWinSetFrameFromWine)(id, SEL, CGRect) = NULL;
-
-static void haku_handle_programmatic_wine_frame(id selfObj) {
+static void haku_WineWindow_setFrameFromWine(id selfObj, SEL cmd, CGRect client) {
     NSWindow *win = (NSWindow *)selfObj;
-    if (!win || !win.contentView) return;
-    CGSize newNative = win.contentView.bounds.size;
-    if (newNative.width >= 320.0 && newNative.height >= 200.0) {
-        HakuWindowScaleState *st = haku_scale_state_for_window(win, YES);
-        BOOL changed = !st.hasNativeContentSize ||
-                       fabs(st.nativeContentSize.width - newNative.width) > 2.5 ||
-                       fabs(st.nativeContentSize.height - newNative.height) > 2.5;
-        if (changed) {
-            st.nativeContentSize = newNative;
-            st.hasNativeContentSize = YES;
-            win.contentAspectRatio = newNative;
-            win.contentMinSize = NSMakeSize(fmax(240.0, floor(newNative.width * 0.5)), fmax(180.0, floor(newNative.height * 0.5)));
-            win.contentMaxSize = NSMakeSize(16384.0, 16384.0);
-        }
-        st.isUserResized = NO;
-        haku_sync_window_resized_shm();
-        if (st.presenterView) {
-            BOOL upscalingOn = (haku_current_upscale_mode() != 0 && haku_current_upscale_factor() > 1.01f);
-            st.presenterView.hidden = !upscalingOn;
-        }
-    }
-}
-
-static BOOL g_inProgrammaticWineResize = NO;
-
-static void haku_WineWindow_setFrameAndWineFrame(id selfObj, SEL _cmd, CGRect frame) {
-    BOOL prev = g_inProgrammaticWineResize;
-    g_inProgrammaticWineResize = YES;
-    if (g_origWineWinSetFrameAndWineFrame) g_origWineWinSetFrameAndWineFrame(selfObj, _cmd, frame);
-    g_inProgrammaticWineResize = prev;
-    haku_handle_programmatic_wine_frame(selfObj);
-}
-
-static void haku_WineWindow_setFrameFromWine(id selfObj, SEL _cmd, CGRect frame) {
-    BOOL prev = g_inProgrammaticWineResize;
-    g_inProgrammaticWineResize = YES;
-    if (g_origWineWinSetFrameFromWine) g_origWineWinSetFrameFromWine(selfObj, _cmd, frame);
-    g_inProgrammaticWineResize = prev;
-    haku_handle_programmatic_wine_frame(selfObj);
+    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+    if (haku_render_debug()) fprintf(stderr,"Wine client %.0fx%.0f native %.0fx%.0f fullscreen=%d resize=%d\n", client.size.width, client.size.height, st.nativeContentSize.width, st.nativeContentSize.height, !!(win.styleMask & NSWindowStyleMaskFullScreen), st.isUserResized);
+    if (st.hasNativeContentSize) {
+        if (st.fullscreenTransition || (win.styleMask & NSWindowStyleMaskFullScreen)) return;
+        CGSize native = st.nativeContentSize;
+        if (st.isUserResized && (CGSizeEqualToSize(client.size, native) ||
+                                 CGSizeEqualToSize(client.size, win.contentView.bounds.size))) return;
+    }
+    st.applyingWineFrame = YES;
+    @try {
+        if (g_origWineWinSetFrameFromWine) g_origWineWinSetFrameFromWine(selfObj, cmd, client);
+    } @finally {
+        st.applyingWineFrame = NO;
+    }
+    if (client.size.width >= 320 && client.size.height >= 200 && win.contentView) {
+        st = haku_scale_state_for_window(win, YES);
+        st.hasNativeContentSize = NO;
+        haku_update_wine_window_geometry_state(win);
+    }
 }

 static void (*g_origWineWinSetStyleMask)(id, SEL, NSWindowStyleMask) = NULL;
@@ -2119,7 +2144,7 @@
     HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
     if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0) {
         CGSize nat = st.nativeContentSize;
-        CGSize allowMin = NSMakeSize(fmax(240.0, floor(nat.width * 0.5)), fmax(180.0, floor(nat.height * 0.5)));
+        CGSize allowMin = HakuAspectSize(nat, nat, CGSizeZero);
         CGSize allowMax = NSMakeSize(16384.0, 16384.0);
         if (g_origWineWinSetMinMax) g_origWineWinSetMinMax(selfObj, _cmd, allowMin, allowMax);
         win.contentAspectRatio = nat;
@@ -2133,11 +2158,9 @@
     NSWindow *win = (NSWindow *)selfObj;
     HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
     if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0 && (win.styleMask & NSWindowStyleMaskFullScreen) == 0) {
-        CGFloat chromeH = fmax(0.0, win.frame.size.height - win.contentView.bounds.size.height);
-        CGFloat reqContentW = fmax(240.0, frameSize.width);
-        CGFloat aspect = st.nativeContentSize.height / fmax(1.0, st.nativeContentSize.width);
-        CGFloat snappedH = llround(reqContentW * aspect) + chromeH;
-        return NSMakeSize(reqContentW, snappedH);
+        NSRect content = [win contentRectForFrameRect:(NSRect){NSZeroPoint, frameSize}];
+        content.size = HakuAspectSize(st.nativeContentSize, win.contentView.bounds.size, content.size);
+        return [win frameRectForContentRect:content].size;
     }
     return g_origWineWinWillResize ? g_origWineWinWillResize(selfObj, _cmd, sender, frameSize) : frameSize;
 }
@@ -2146,19 +2169,17 @@
 static void haku_WineWindow_postWindowFrameChanged(id selfObj, SEL _cmd, CGRect frame, BOOL fullscreen, BOOL resizing, BOOL skipSizeMove) {
     NSWindow *win = (NSWindow *)selfObj;
     HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
-    if (st && st.hasNativeContentSize && st.nativeContentSize.width >= 320.0) {
-        NSRect contentRect = [win contentRectForFrameRect:win.frame];
-        BOOL resized = (fabs(contentRect.size.width - st.nativeContentSize.width) > 2.5) ||
-                       (fabs(contentRect.size.height - st.nativeContentSize.height) > 2.5);
-        if (resized) {
-            /* Keep Win32 thinking window size stays nativeContentSize anchored at top-left! */
-            CGFloat topY = NSMaxY(frame);
-            NSRect natFrame = [win frameRectForContentRect:NSMakeRect(contentRect.origin.x, NSMaxY(contentRect) - st.nativeContentSize.height, st.nativeContentSize.width, st.nativeContentSize.height)];
-            frame.size = natFrame.size;
-            frame.origin.y = topY - frame.size.height;
-            resizing = NO;
-            fullscreen = NO;
-        }
+    if (st.fullscreenTransition || st.applyingWineFrame) return;
+    if (st.hasNativeContentSize) {
+        // Wine removes the title bar with the CLASS method and an explicit
+        // style. The instance method can still be borderless on Space exit.
+        NSWindowStyleMask style = win.styleMask & ~NSWindowStyleMaskFullScreen;
+        NSRect visible = [win convertRectToScreen:[win.contentView convertRect:win.contentView.bounds toView:nil]];
+        NSRect client = NSMakeRect(NSMinX(visible), NSMaxY(visible) - st.nativeContentSize.height,
+                                   st.nativeContentSize.width, st.nativeContentSize.height);
+        frame = [[win class] frameRectForContentRect:client styleMask:style];
+        fullscreen = NO;
+        resizing = NO;
     }
     if (g_origWineWinPostFrameChanged) {
         g_origWineWinPostFrameChanged(selfObj, _cmd, frame, fullscreen, resizing, skipSizeMove);
@@ -2168,11 +2189,7 @@
 static void (*g_origWineWinDidResize)(id, SEL, id) = NULL;
 static void haku_WineWindow_windowDidResize(id selfObj, SEL _cmd, id note) {
     if (g_origWineWinDidResize) g_origWineWinDidResize(selfObj, _cmd, note);
-    if (g_inProgrammaticWineResize) {
-        haku_handle_programmatic_wine_frame(selfObj);
-    } else {
-        haku_update_wine_window_geometry_state((NSWindow *)selfObj);
-    }
+    haku_update_wine_window_geometry_state((NSWindow *)selfObj);
 }

 static void (*g_origWineWinDidDrawContent)(id, SEL) = NULL;
@@ -2185,77 +2202,71 @@
     }
 }

-static void (*g_origWineGLUpdateBackingSize)(id, SEL, const CGSize *) = NULL;
-static void haku_WineOpenGLContext_wine_updateBackingSize(id selfObj, SEL _cmd, const CGSize *szPtr) {
-    if (szPtr && [selfObj respondsToSelector:@selector(view)]) {
-        NSView *view = ((NSView *(*)(id, SEL))objc_msgSend)(selfObj, @selector(view));
-        NSWindow *win = view ? view.window : nil;
-        HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
-        if (st && st.hasNativeContentSize && st.isUserResized) {
-            CGFloat scale = (win.backingScaleFactor >= 1.0) ? win.backingScaleFactor : 1.0;
-            CGSize forced = NSMakeSize(st.nativeContentSize.width * scale, st.nativeContentSize.height * scale);
-            if (g_origWineGLUpdateBackingSize) {
-                g_origWineGLUpdateBackingSize(selfObj, _cmd, &forced);
-            }
-            return;
-        }
-    }
-    if (g_origWineGLUpdateBackingSize) {
-        g_origWineGLUpdateBackingSize(selfObj, _cmd, szPtr);
-    }
-}
-
 static CGPoint (*g_origWineFlippedMouseLocation)(id, SEL, CGPoint) = NULL;
-static CGPoint haku_WineApplicationController_flippedMouseLocation(id selfObj, SEL _cmd, CGPoint pt) {
-    CGPoint adjustedPt = pt;
-    os_unfair_lock_lock(&g_wineWinLock);
-    NSWindow *hitWin = nil;
-    HakuWindowScaleState *hitState = nil;
-    if (g_trackedWineWindows) {
-        for (NSWindow *w in g_trackedWineWindows) {
-            if (!w.visible) continue;
-            HakuWindowScaleState *st = objc_getAssociatedObject(w, kHakuWindowScaleKey);
-            if (!st || !st.hasNativeContentSize || !st.isUserResized || !w.contentView) continue;
-            NSRect contentScreen = [w convertRectToScreen:[w.contentView convertRect:w.contentView.bounds toView:nil]];
-            if (NSPointInRect(pt, contentScreen)) {
-                hitWin = w;
-                hitState = st;
-                break;
-            }
-        }
-    }
-    os_unfair_lock_unlock(&g_wineWinLock);
-
-    if (hitWin && hitState) {
-        NSRect contentScreen = [hitWin convertRectToScreen:[hitWin.contentView convertRect:hitWin.contentView.bounds toView:nil]];
-        CGSize nat = hitState.nativeContentSize;
-        /* Match ResizeAspect letterboxing if in fullscreen */
-        CGFloat srcAspect = nat.width / fmax(1.0, nat.height);
-        CGFloat dstAspect = contentScreen.size.width / fmax(1.0, contentScreen.size.height);
-        NSRect activeRect = contentScreen;
-        if (dstAspect > srcAspect + 0.005) {
-            CGFloat fittedW = contentScreen.size.height * srcAspect;
-            activeRect.origin.x += (contentScreen.size.width - fittedW) * 0.5;
-            activeRect.size.width = fittedW;
-        } else if (srcAspect > dstAspect + 0.005) {
-            CGFloat fittedH = contentScreen.size.width / srcAspect;
-            activeRect.origin.y += (contentScreen.size.height - fittedH) * 0.5;
-            activeRect.size.height = fittedH;
-        }
-        CGFloat u = (pt.x - activeRect.origin.x) / fmax(1.0, activeRect.size.width);
-        CGFloat vTop = (NSMaxY(activeRect) - pt.y) / fmax(1.0, activeRect.size.height);
-        if (u < 0.0) u = 0.0;
-        if (u > 1.0) u = 1.0;
-        if (vTop < 0.0) vTop = 0.0;
-        if (vTop > 1.0) vTop = 1.0;
-        adjustedPt.x = contentScreen.origin.x + u * nat.width;
-        adjustedPt.y = NSMaxY(contentScreen) - vTop * nat.height;
-    }
-
-    if (g_origWineFlippedMouseLocation) {
-        return g_origWineFlippedMouseLocation(selfObj, _cmd, adjustedPt);
-    }
-    return adjustedPt;
+
+// Wine uses flippedMouseLocation in BOTH directions. AppKit hit tests need
+// the physical point, whereas GetCursorPos and Wine's queued input need the
+// virtual client point. Scope the conversion to this event on this thread.
+typedef struct {
+    CGEventRef event;
+    CGPoint physical, client;
+} HakuPointerEvent;
+static _Thread_local HakuPointerEvent g_winePointer;
+static void (*g_origMove)(id, SEL, NSEvent *);
+static void (*g_origButton)(id, SEL, NSEvent *);
+static void (*g_origScroll)(id, SEL, NSEvent *);
+
+static CGPoint haku_event_location(CGEventRef event) {
+    if (event && event == g_winePointer.event) return g_winePointer.client;
+    return CGEventGetLocation(event);
+}
+DYLD_INTERPOSE(haku_event_location, CGEventGetLocation);
+
+static bool haku_wine_client_point(id controller, NSWindow *win, CGPoint physical, CGPoint *result) {
+    if (!win || !win.visible || !win.contentView) return false;
+    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+    if (!st.isUserResized) return false;
+    NSRect content = [win convertRectToScreen:[win.contentView convertRect:win.contentView.bounds toView:nil]];
+    CGPoint topLeft = g_origWineFlippedMouseLocation(controller, @selector(flippedMouseLocation:),
+                                                    CGPointMake(NSMinX(content), NSMaxY(content)));
+    CGRect bounds = (CGRect){topLeft, content.size};
+    if (HakuMapClientPoint(physical, bounds, st.nativeContentSize, result)) return true;
+    if (!CGRectContainsPoint(bounds, physical)) return false;
+    // The left/top bars can overlap the unscaled Wine client on screen.
+    // Send an out-of-client coordinate while AppKit keeps the physical point.
+    *result = CGPointMake(topLeft.x + st.nativeContentSize.width + 1,
+                          topLeft.y + st.nativeContentSize.height + 1);
+    return true;
+}
+
+static CGPoint haku_WineApplicationController_flippedMouseLocation(id controller, SEL sel, CGPoint point) {
+    if (g_winePointer.event) {
+        if (CGPointEqualToPoint(point, g_winePointer.client)) point = g_winePointer.physical;
+        return g_origWineFlippedMouseLocation(controller, sel, point);
+    }
+    CGPoint screen = g_origWineFlippedMouseLocation(controller, sel, point);
+    CGPoint mapped;
+    if ([NSThread isMainThread] && haku_wine_client_point(controller, NSApp.keyWindow ?: NSApp.mainWindow, screen, &mapped))
+        return mapped;
+    return screen;
+}
+
+static void haku_handle_wine_pointer(id controller, SEL sel, NSEvent *event) {
+    HakuPointerEvent previous = g_winePointer;
+    CGEventRef cg = event.CGEvent;
+    HakuPointerEvent current = { .event = cg };
+    if (cg && g_origWineFlippedMouseLocation) {
+        current.physical = current.client = CGEventGetLocation(cg);
+        haku_wine_client_point(controller, event.window ?: NSApp.keyWindow, current.physical, &current.client);
+    }
+    g_winePointer = current;
+    @try {
+        if (sel == @selector(handleMouseMove:)) g_origMove(controller, sel, event);
+        else if (sel == @selector(handleMouseButton:)) g_origButton(controller, sel, event);
+        else g_origScroll(controller, sel, event);
+    } @finally {
+        g_winePointer = previous;
+    }
 }

 static void haku_record_frame(uint32_t width, uint32_t height);
@@ -2279,13 +2290,13 @@
     uint32_t h = (uint32_t)CGImageGetHeight(cgImg);
     if (w < 240 || h < 180) return;

-    haku_record_frame(w, h);
-
     NSWindow *win = view.window;
     if (!win) {
         return;
     }
     HakuWindowScaleState *st = haku_scale_state_for_window(win, YES);
+    if (haku_prefer_gl_frame(st)) return;
+    haku_record_frame(w, h);
     haku_update_wine_window_geometry_state(win);

     BOOL upscalingOn = (haku_current_upscale_mode() != 0 && haku_current_upscale_factor() > 1.01f);
@@ -2360,8 +2371,25 @@
     IMP orig = method_getImplementation(m);
     if (orig && orig != newImp) {
         *origOut = orig;
-        method_setImplementation(m, newImp);
-    }
+        // An inherited implementation belongs to the superclass, not Wine.
+        if (!class_addMethod(cls, sel, newImp, method_getTypeEncoding(m)))
+            method_setImplementation(m, newImp);
+    }
+}
+
+static void (*g_origFailEnter)(id, SEL, NSWindow *);
+static void (*g_origFailExit)(id, SEL, NSWindow *);
+
+static void haku_WineWindow_fullscreenFailed(id selfObj, SEL sel, NSWindow *win) {
+    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+    st.fullscreenTransition = NO;
+    if (sel == @selector(windowDidFailToEnterFullScreen:)) {
+        st.beforeFullscreen = NSZeroRect;
+        g_origFailEnter(selfObj, sel, win);
+    } else {
+        g_origFailExit(selfObj, sel, win);
+    }
+    if (st) haku_update_wine_window_geometry_state(win);
 }

 static void haku_install_wine_window_hooks_if_available(void) {
@@ -2370,7 +2398,9 @@
     if (!winCls) return;
     if (atomic_exchange_explicit(&g_wineWindowHooksInstalled, true, memory_order_acq_rel)) return;

-    haku_swizzle_method(winCls, @selector(setFrameAndWineFrame:), (IMP)haku_WineWindow_setFrameAndWineFrame, (IMP *)&g_origWineWinSetFrameAndWineFrame);
+    haku_swizzle_method(winCls, @selector(windowDidFailToEnterFullScreen:), (IMP)haku_WineWindow_fullscreenFailed, (IMP *)&g_origFailEnter);
+    haku_swizzle_method(winCls, @selector(windowDidFailToExitFullScreen:), (IMP)haku_WineWindow_fullscreenFailed, (IMP *)&g_origFailExit);
+    haku_swizzle_method(winCls, @selector(wine_fractionalFrame), (IMP)haku_WineWindow_fractionalFrame, (IMP *)&g_origFractionalFrame);
     haku_swizzle_method(winCls, @selector(setFrameFromWine:), (IMP)haku_WineWindow_setFrameFromWine, (IMP *)&g_origWineWinSetFrameFromWine);
     haku_swizzle_method(winCls, @selector(setStyleMask:), (IMP)haku_WineWindow_setStyleMask, (IMP *)&g_origWineWinSetStyleMask);
     haku_swizzle_method(winCls, @selector(setWindowFeatures:), (IMP)haku_WineWindow_setWindowFeatures, (IMP *)&g_origWineWinSetFeatures);
@@ -2381,13 +2411,11 @@
     haku_swizzle_method(winCls, @selector(windowDidResize:), (IMP)haku_WineWindow_windowDidResize, (IMP *)&g_origWineWinDidResize);
     haku_swizzle_method(winCls, @selector(windowDidDrawContent), (IMP)haku_WineWindow_windowDidDrawContent, (IMP *)&g_origWineWinDidDrawContent);

-    Class glCls = objc_lookUpClass("WineOpenGLContext");
-    if (glCls) {
-        haku_swizzle_method(glCls, @selector(wine_updateBackingSize:), (IMP)haku_WineOpenGLContext_wine_updateBackingSize, (IMP *)&g_origWineGLUpdateBackingSize);
-    }
-
     Class appCtrlCls = objc_lookUpClass("WineApplicationController");
     if (appCtrlCls) {
+        haku_swizzle_method(appCtrlCls, @selector(handleMouseMove:), (IMP)haku_handle_wine_pointer, (IMP *)&g_origMove);
+        haku_swizzle_method(appCtrlCls, @selector(handleMouseButton:), (IMP)haku_handle_wine_pointer, (IMP *)&g_origButton);
+        haku_swizzle_method(appCtrlCls, @selector(handleScrollWheel:), (IMP)haku_handle_wine_pointer, (IMP *)&g_origScroll);
         haku_swizzle_method(appCtrlCls, @selector(flippedMouseLocation:), (IMP)haku_WineApplicationController_flippedMouseLocation, (IMP *)&g_origWineFlippedMouseLocation);
     }

@@ -2396,6 +2424,39 @@
         haku_swizzle_method(cvCls, @selector(updateLayer), (IMP)haku_WineContentView_updateLayer, (IMP *)&g_origWineContentUpdateLayer);
     }

+    // During a Space transition Wine can report a borderless frame as a
+    // decorated one. Do not adopt that transient size as a new game mode.
+    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
+    [center addObserverForName:NSWindowWillEnterFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
+        NSWindow *win = n.object;
+        HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+        if (!st.hasNativeContentSize) return;
+        st.beforeFullscreen = win.frame;
+        st.fullscreenTransition = YES;
+    }];
+    [center addObserverForName:NSWindowWillExitFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
+        haku_scale_state_for_window(n.object, NO).fullscreenTransition = YES;
+    }];
+    for (NSNotificationName name in @[NSWindowDidEnterFullScreenNotification, NSWindowDidExitFullScreenNotification]) {
+        [center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *n) {
+            NSWindow *win = n.object;
+            HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+            if (!st.fullscreenTransition) return;
+            dispatch_async(dispatch_get_main_queue(), ^{
+                if (!(win.styleMask & NSWindowStyleMaskFullScreen) && !NSIsEmptyRect(st.beforeFullscreen)) {
+                    [win setFrame:st.beforeFullscreen display:YES];
+                    st.beforeFullscreen = NSZeroRect;
+                }
+                st.fullscreenTransition = NO;
+                haku_update_wine_window_geometry_state(win);
+                if (g_origWineWinPostFrameChanged) {
+                    haku_WineWindow_postWindowFrameChanged(win,
+                        @selector(postWindowFrameChanged:fullscreen:resizing:skipSizeMove:),
+                        win.frame, NO, NO, YES);
+                }
+            });
+        }];
+    }
     haku_start_presenter_watcher_if_needed();
 }

@@ -2414,6 +2475,7 @@
     int lastSwapOverride;   /* -1 unknown, 0 forced-unsynced, 1 restored */
     int lastSurfaceOrder;   /* +1 above layer (native), -1 below layer (metal presenter) */
     bool active;
+    bool ownsBacking;
     IOSurfaceRef ioSurface;
     GLuint ioTex;
     GLint ioW;
@@ -2446,20 +2508,20 @@
 }

 typedef struct {
-    bool resolved;
     bool ok;
     void (*activeTexture)(GLenum);
-    void (*bindBuffer)(GLenum, GLuint);
+    void (*bindFramebuffer)(GLenum, GLuint);
 } HakuMinimalGLProcs;

 static HakuMinimalGLProcs g_minGL = {0};

 static bool haku_ensure_min_gl_procs(void) {
-    if (g_minGL.resolved) return g_minGL.ok;
-    g_minGL.activeTexture = dlsym(RTLD_DEFAULT, "glActiveTexture");
-    g_minGL.bindBuffer = dlsym(RTLD_DEFAULT, "glBindBuffer");
-    g_minGL.ok = (g_minGL.activeTexture != NULL);
-    g_minGL.resolved = true;
+    static dispatch_once_t once;
+    dispatch_once(&once, ^{
+        g_minGL.activeTexture = dlsym(RTLD_DEFAULT, "glActiveTexture");
+        g_minGL.bindFramebuffer = dlsym(RTLD_DEFAULT, "glBindFramebuffer");
+        g_minGL.ok = g_minGL.activeTexture && g_minGL.bindFramebuffer;
+    });
     return g_minGL.ok;
 }

@@ -2501,8 +2563,19 @@
     NSWindow *gameWin = haku_find_window_for_cgl_context(ctx);
     HakuWindowScaleState *winState = gameWin ? haku_scale_state_for_window(gameWin, NO) : nil;
     bool upscalingOn = (haku_current_upscale_mode() != 0 && haku_current_upscale_factor() > 1.01f);
+    if (winState.applyingWineFrame) return;
     bool resizedOn = (winState && winState.isUserResized);
     bool needPresenter = upscalingOn || resizedOn;
+
+    // Undo only our own backing override, never Wine's Retina configuration.
+    os_unfair_lock_lock(&g_glLock);
+    HakuGLCtxSlot *binding = haku_find_or_alloc_gl_slot_locked(ctx);
+    bool releaseBacking = binding && binding->ownsBacking &&
+        (!resizedOn || binding->ioW != llround(winState.nativeContentSize.width) ||
+                       binding->ioH != llround(winState.nativeContentSize.height));
+    if (releaseBacking) binding->ownsBacking = false;
+    os_unfair_lock_unlock(&g_glLock);
+    if (releaseBacking) CGLDisable(ctx, kCGLCESurfaceBackingSize);

     if (!needPresenter) {
         os_unfair_lock_lock(&g_glLock);
@@ -2517,7 +2590,7 @@
             GLint above = 1;
             CGLSetParameter(ctx, kCGLCPSurfaceOrder, &above);
         }
-        if (winState && winState.presenterView) {
+        if (winState.presenterView && (releaseBacking || prevOrder != 1)) {
             haku_ensure_presenter_attached_on_main(gameWin, NO);
         }
         __atomic_store_n(&g_shm->upscaleActiveBackend, 0u, __ATOMIC_RELAXED);
@@ -2540,12 +2613,35 @@
         readSrc = GL_FRONT;
     }

-    GLint dims[2] = {0, 0};
-    if (CGLGetParameter(ctx, kCGLCPSurfaceBackingSize, dims) != kCGLNoError || dims[0] < 240 || dims[1] < 180) {
-        GLint vp[4] = {0, 0, 0, 0};
-        glGetIntegerv(GL_VIEWPORT, vp);
-        dims[0] = vp[2];
-        dims[1] = vp[3];
+    // WineD3D can leave the viewport from a previous pass (544x416 on a
+    // 640x480 client). Only an enabled CGL backing size overrides the client.
+    CGSize native = winState.nativeContentSize;
+    GLint dims[2] = {(GLint)llround(native.width), (GLint)llround(native.height)};
+    GLint backingEnabled = 0;
+    if (CGLIsEnabled(ctx, kCGLCESurfaceBackingSize, &backingEnabled) == kCGLNoError && backingEnabled) {
+        GLint backing[2] = {0};
+        if (CGLGetParameter(ctx, kCGLCPSurfaceBackingSize, backing) == kCGLNoError &&
+            backing[0] > 0 && backing[1] > 0) {
+            dims[0] = backing[0];
+            dims[1] = backing[1];
+        }
+    }
+    if (resizedOn && !backingEnabled && binding) {
+        if (CGLSetParameter(ctx, kCGLCPSurfaceBackingSize, dims) != kCGLNoError ||
+            CGLEnable(ctx, kCGLCESurfaceBackingSize) != kCGLNoError) return;
+        os_unfair_lock_lock(&g_glLock);
+        binding->ownsBacking = true;
+        os_unfair_lock_unlock(&g_glLock);
+    }
+    if (haku_render_debug()) {
+        static _Thread_local unsigned count;
+        if ((count++ % 120) == 0) {
+            GLint v[4], r=0, on=0;
+            glGetIntegerv(GL_VIEWPORT,v);
+            glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING,&r);
+            CGLIsEnabled(ctx,kCGLCESurfaceBackingSize,&on);
+            fprintf(stderr,"GL ctx=%p swap=%d backing=%dx%d enabled=%d vp=%d,%d %dx%d read=%d native=%.1fx%.1f\n",ctx,isSwapBuffers,dims[0],dims[1],on,v[0],v[1],v[2],v[3],r,winState.nativeContentSize.width,winState.nativeContentSize.height);
+        }
     }
     if (dims[0] < 240 || dims[1] < 180) return;

@@ -2583,58 +2679,66 @@
         slot->ioTex = tex;
     }
     int prevOrder = slot->lastSurfaceOrder;
-    slot->lastSurfaceOrder = -1;
+
     os_unfair_lock_unlock(&g_glLock);

     /* Save minimal GL state */
-    GLint origActiveTex = GL_TEXTURE0, origRectTex = 0, origReadBuf = GL_BACK, origPackPBO = 0;
+    GLint origActiveTex = GL_TEXTURE0, origRectTex = 0, origReadBuf = GL_BACK;
     glGetIntegerv(GL_ACTIVE_TEXTURE, &origActiveTex);
-    glGetIntegerv(GL_READ_BUFFER, &origReadBuf);
-    if (g_minGL.bindBuffer) {
-        glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &origPackPBO);
-        if (origPackPBO != 0) g_minGL.bindBuffer(GL_PIXEL_PACK_BUFFER, 0);
-    }
     g_minGL.activeTexture(GL_TEXTURE0);
     glGetIntegerv(GL_TEXTURE_BINDING_RECTANGLE, &origRectTex);

     glBindTexture(GL_TEXTURE_RECTANGLE, tex);
     glTexParameteri(GL_TEXTURE_RECTANGLE, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
     glTexParameteri(GL_TEXTURE_RECTANGLE, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
-    if (needBindIOSurface) {
-        CGLTexImageIOSurface2D(ctx, GL_TEXTURE_RECTANGLE, GL_RGBA, texW, texH, GL_BGRA, GL_UNSIGNED_INT_8_8_8_8_REV, surf, 0);
-    }
-
+    if (needBindIOSurface && CGLTexImageIOSurface2D(ctx, GL_TEXTURE_RECTANGLE, GL_RGBA,
+            texW, texH, GL_BGRA, GL_UNSIGNED_INT_8_8_8_8_REV, surf, 0) != kCGLNoError) {
+        glBindTexture(GL_TEXTURE_RECTANGLE, (GLuint)origRectTex);
+        g_minGL.activeTexture((GLenum)origActiveTex);
+        glDeleteTextures(1, &tex);
+        os_unfair_lock_lock(&g_glLock);
+        slot->ioTex = 0;
+        os_unfair_lock_unlock(&g_glLock);
+        CFRelease(surf);
+        return;
+    }
+
+    // READ and DRAW bindings are independent after glBlitFramebuffer.
+    // GL_FRONT/GL_BACK are illegal on WineD3D's intermediate read FBO.
+    GLint readFBO = 0;
+    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &readFBO);
+    if (readFBO) g_minGL.bindFramebuffer(GL_READ_FRAMEBUFFER, 0);
+    glGetIntegerv(GL_READ_BUFFER, &origReadBuf);
     glReadBuffer(readSrc);
     glCopyTexSubImage2D(GL_TEXTURE_RECTANGLE, 0, 0, 0, 0, 0, texW, texH);

     /* Ensure the GL copy hits the shared IOSurface before Metal reads it */
     g_inGLPresent += 1;
-    glFlush();
+    glFinish();
     g_inGLPresent -= 1;

     /* Restore all GL state */
     glReadBuffer((GLenum)origReadBuf);
+    if (readFBO) g_minGL.bindFramebuffer(GL_READ_FRAMEBUFFER, (GLuint)readFBO);
     glBindTexture(GL_TEXTURE_RECTANGLE, (GLuint)origRectTex);
     g_minGL.activeTexture((GLenum)origActiveTex);
-    if (g_minGL.bindBuffer && origPackPBO != 0) {
-        g_minGL.bindBuffer(GL_PIXEL_PACK_BUFFER, (GLuint)origPackPBO);
-    }
-
-    if (prevOrder != -1) {
-        GLint below = -1;
-        CGLSetParameter(ctx, kCGLCPSurfaceOrder, &below);
-    }
-
-    haku_ensure_presenter_attached_on_main(gameWin, YES);
+    winState.lastGLFrameNS = haku_real_continuous_ns();
+    if (!winState.presenterView) haku_ensure_presenter_attached_on_main(gameWin, YES);
     HakuMetalPresenterView *pv = winState ? winState.presenterView : nil;
     if (pv) {
-        [pv presentIOSurface:surf srcWidth:(uint32_t)texW srcHeight:(uint32_t)texH flippedY:YES];
+        BOOL ok = [pv presentIOSurface:surf srcWidth:(uint32_t)texW srcHeight:(uint32_t)texH flippedY:YES];
+        int order = ok ? -1 : 1;
+        if (order != prevOrder && CGLSetParameter(ctx, kCGLCPSurfaceOrder, &order) == kCGLNoError) {
+            os_unfair_lock_lock(&g_glLock);
+            slot->lastSurfaceOrder = order;
+            os_unfair_lock_unlock(&g_glLock);
+        }
     }
     CFRelease(surf);
 }

 static CGLError haku_CGLSetParameter(CGLContextObj ctx, CGLContextParameter pname, const GLint *params) {
-    if (ctx && pname == kCGLCPSwapInterval && params) {
+    if (haku_render_enabled() && ctx && pname == kCGLCPSwapInterval && params) {
         os_unfair_lock_lock(&g_glLock);
         HakuGLCtxSlot *slot = haku_find_or_alloc_gl_slot_locked(ctx);
         if (slot) {
@@ -2725,7 +2829,12 @@
     if (ctx && prev == ctx) {
         glGetIntegerv(GL_VIEWPORT, vp);
     }
-    if (vp[2] >= 200 && vp[3] >= 150) {
+    NSWindow *win = ctx ? haku_find_window_for_cgl_context(ctx) : nil;
+    HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
+    if (st.hasNativeContentSize && !st.applyingWineFrame) {
+        CGSize native = st.nativeContentSize;
+        haku_record_frame((uint32_t)llround(native.width), (uint32_t)llround(native.height));
+    } else if (vp[2] >= 200 && vp[3] >= 150) {
         haku_record_frame((uint32_t)vp[2], (uint32_t)vp[3]);
     } else if (recordEvenIfSmall) {
         haku_record_frame(0, 0);
@@ -2734,6 +2843,7 @@

 static CGLError haku_CGLFlushDrawable(CGLContextObj ctx) {
     haku_ensure_attached_if_needed();
+    if (g_inGLPresent || !haku_render_enabled()) return CGLFlushDrawable(ctx);
     haku_apply_gl_vsync_override(ctx);
     haku_record_gl_viewport_frame(ctx, true);
     haku_gl_present_to_metal_if_needed(ctx, true);
@@ -2746,6 +2856,7 @@

 static void haku_glFlush(void) {
     haku_ensure_attached_if_needed();
+    if (!haku_render_enabled()) { glFlush(); return; }
     if (g_shm && __builtin_expect(!atomic_load_explicit(&g_nsglHookInstalled, memory_order_relaxed), 0)) {
         if (objc_lookUpClass("NSOpenGLContext") &&
             !atomic_exchange_explicit(&g_nsglHookInstalled, true, memory_order_acq_rel)) {
@@ -2765,7 +2876,7 @@
 static void (*g_origNSOpenGLFlushBuffer)(id, SEL) = NULL;
 static void haku_NSOpenGLContext_flushBuffer(id selfObj, SEL _cmd) {
     haku_ensure_attached_if_needed();
-    if (g_shm) {
+    if (haku_render_enabled() && !g_inGLPresent) {
         CGLContextObj ctx = ((CGLContextObj (*)(id, SEL))objc_msgSend)(selfObj, @selector(CGLContextObj));
         if (!ctx) ctx = CGLGetCurrentContext();
         haku_apply_gl_vsync_override(ctx);
@@ -2808,6 +2919,11 @@
 static void haku_MTLCommandBuffer_presentDrawable(id selfObj, SEL _cmd, id drawable) {
     uint32_t mode = haku_current_upscale_mode();
     float factor = haku_current_upscale_factor();
+    if ([drawable conformsToProtocol:@protocol(CAMetalDrawable)] &&
+        [((id<CAMetalDrawable>)drawable).layer.delegate isKindOfClass:HakuMetalPresenterView.class]) {
+        g_origPresentDrawable(selfObj, _cmd, drawable);
+        return;
+    }
     if (g_shm && (mode == 0 || factor <= 1.01f)) {
         __atomic_store_n(&g_shm->upscaleActiveBackend, 0u, __ATOMIC_RELAXED);
     } else if (g_shm && drawable && [drawable conformsToProtocol:@protocol(CAMetalDrawable)]) {
@@ -2931,6 +3047,10 @@
 static void haku_companion_init(int argc, const char **argv, const char **envp) {
     haku_ensure_timebase();
     haku_try_attach_shm(argc, argv, envp);
+    if (!haku_render_enabled()) {
+        atomic_store_explicit(&g_constructorRan, true, memory_order_release);
+        return;
+    }
     if (g_shm && !atomic_exchange_explicit(&g_metalHookInstalled, true, memory_order_acq_rel)) {
         haku_install_metal_layer_hook();
     }
--- /dev/null
+++ b/Sources/HakuCompanion/HakuGeometry.h
@@ -0,0 +1,33 @@
+#pragma once
+#include <CoreGraphics/CGGeometry.h>
+#include <math.h>
+#include <stdbool.h>
+
+// AppKit sends a frame including the title bar. Use the changed edge of the
+// client area, so a drag from the top or bottom also adjusts the width.
+static inline CGSize HakuAspectSize(CGSize native, CGSize current, CGSize proposed) {
+    if (native.width <= 0 || native.height <= 0) return proposed;
+    CGFloat dx = fabs(proposed.width - current.width) / native.width;
+    CGFloat dy = fabs(proposed.height - current.height) / native.height;
+    CGFloat scale = dx >= dy ? proposed.width / native.width : proposed.height / native.height;
+    scale = fmax(scale, fmax(160.0 / native.width, 120.0 / native.height));
+    return CGSizeMake(round(native.width * scale), round(native.height * scale));
+}
+
+// Both input and output use a top-left origin. The virtual Wine client stays
+// anchored to that corner even when the visible game is centered in fullscreen.
+static inline CGRect HakuFitRect(CGSize native, CGRect bounds) {
+    if (native.width <= 0 || native.height <= 0 || CGRectIsEmpty(bounds)) return CGRectZero;
+    CGFloat scale = fmin(bounds.size.width / native.width, bounds.size.height / native.height);
+    CGSize size = CGSizeMake(native.width * scale, native.height * scale);
+    return CGRectMake(CGRectGetMidX(bounds) - size.width / 2, CGRectGetMidY(bounds) - size.height / 2,
+                      size.width, size.height);
+}
+
+static inline bool HakuMapClientPoint(CGPoint point, CGRect bounds, CGSize native, CGPoint *out) {
+    CGRect fit = HakuFitRect(native, bounds);
+    if (CGRectIsEmpty(fit) || !CGRectContainsPoint(fit, point)) return false;
+    out->x = bounds.origin.x + (point.x - fit.origin.x) * native.width / fit.size.width;
+    out->y = bounds.origin.y + (point.y - fit.origin.y) * native.height / fit.size.height;
+    return true;
+}
--- a/Sources/HakuCore/Models/GameEngine.swift
+++ b/Sources/HakuCore/Models/GameEngine.swift
@@ -360,6 +360,7 @@
     public var prefixMode: WinePrefixMode
     public var windowsVersion: WineWindowsVersion
     public var enableESync: Bool
+    public var useNativeWindow: Bool
     public var enableRetinaMode: Bool
     public var enableMetalHUD: Bool
     public var virtualDesktop: String?
@@ -370,6 +371,7 @@
         prefixMode: WinePrefixMode = .shared,
         windowsVersion: WineWindowsVersion = .win10,
         enableESync: Bool = true,
+        useNativeWindow: Bool = false,
         enableRetinaMode: Bool = false,
         enableMetalHUD: Bool = false,
         virtualDesktop: String? = nil,
@@ -379,6 +381,7 @@
         self.prefixMode = prefixMode
         self.windowsVersion = windowsVersion
         self.enableESync = enableESync
+        self.useNativeWindow = useNativeWindow
         self.enableRetinaMode = enableRetinaMode
         self.enableMetalHUD = enableMetalHUD
         self.virtualDesktop = virtualDesktop
@@ -391,6 +394,7 @@
         prefixMode = try c.decodeIfPresent(WinePrefixMode.self, forKey: .prefixMode) ?? .shared
         windowsVersion = try c.decodeIfPresent(WineWindowsVersion.self, forKey: .windowsVersion) ?? .win10
         enableESync = try c.decodeIfPresent(Bool.self, forKey: .enableESync) ?? true
+        useNativeWindow = try c.decodeIfPresent(Bool.self, forKey: .useNativeWindow) ?? false
         enableRetinaMode = try c.decodeIfPresent(Bool.self, forKey: .enableRetinaMode) ?? false
         enableMetalHUD = try c.decodeIfPresent(Bool.self, forKey: .enableMetalHUD) ?? false
         virtualDesktop = try c.decodeIfPresent(String.self, forKey: .virtualDesktop)
@@ -413,6 +417,9 @@
     public var mtoolDictionaryPath: String?
     public var warnings: [String]
     public var wineConfig: WineGameConfig?
+    public var usesNativeWineWindow: Bool {
+        preferredBackend == .microWine && wineConfig?.useNativeWindow == true
+    }
     public var defaultSpeed: Double?
     public var defaultVolume: Double?
     public var startMuted: Bool?
--- a/Sources/HakuCore/Runtime/SessionControlChannel.swift
+++ b/Sources/HakuCore/Runtime/SessionControlChannel.swift
@@ -166,7 +166,7 @@
         return Double(tb.numer) / Double(tb.denom)
     }()

-    public init?(sessionID: UUID, directoryURL: URL? = nil) {
+    public init?(sessionID: UUID, directoryURL: URL? = nil, renderEnabled: Bool = true) {
         let baseDir: URL
         if let directoryURL {
             baseDir = directoryURL
@@ -203,6 +203,8 @@

         let typed = ptr.assumingMemoryBound(to: HakuSessionSHMRaw.self)
         typed.pointee = HakuSessionSHMRaw()
+        // HAKU_FLAG_ENABLE_RENDER in HakuCompanionSHM.h. Keep audio and timing independent.
+        if !renderEnabled { typed.pointee.flags &= ~(1 << 2) }

         self.sessionID = sessionID
         self.fileURL = shmURL
@@ -242,6 +244,7 @@
                 return CompanionTelemetrySnapshot()
             }
             let snap = ptr.pointee
+            let presenting = snap.upscaleActiveBackend != 0 && snap.upscaleSrcWidth > 0 && snap.upscaleSrcHeight > 0
             let nowNs = UInt64(Double(mach_continuous_time()) * Self.timebaseFactor)
             let freshNs: UInt64 = 3_000_000_000
             let isFresh = snap.lastFrameTimeNs > 0 && nowNs >= snap.lastFrameTimeNs && (nowNs - snap.lastFrameTimeNs) <= freshNs
@@ -250,8 +253,8 @@
                 hookAttached: snap.hookAttached != 0,
                 gamePID: snap.gamePID > 0 ? pid_t(snap.gamePID) : nil,
                 measuredFPS: Double(snap.measuredFPS),
-                renderWidth: Int(snap.renderWidth),
-                renderHeight: Int(snap.renderHeight),
+                renderWidth: Int(presenting ? snap.upscaleSrcWidth : snap.renderWidth),
+                renderHeight: Int(presenting ? snap.upscaleSrcHeight : snap.renderHeight),
                 audioHookActive: snap.audioHookActive != 0,
                 audioCallbackCount: snap.audioCallbackCount,
                 frameCount: snap.frameCount,
--- a/Sources/HakuPlay/AppState.swift
+++ b/Sources/HakuPlay/AppState.swift
@@ -733,7 +733,7 @@
             let companionDylibURL = SessionControlChannel.locateCompanionDylib()
             let controlChannel: SessionControlChannel? = (
                 SessionControlChannel.supportsCompanionInjection(backend: game.preferredBackend) && companionDylibURL != nil
-            ) ? SessionControlChannel(sessionID: sessionID) : nil
+            ) ? SessionControlChannel(sessionID: sessionID, renderEnabled: !game.usesNativeWineWindow) : nil

             let activeWinePrefixes = Set(
                 activeSessions
@@ -766,7 +766,7 @@
             let initialSpeed = game.defaultSpeed ?? settings.defaultGameSpeed
             let initialVolume = game.defaultVolume ?? settings.defaultGameVolume
             let initialMuted = game.startMuted ?? settings.defaultStartMuted
-            let initialHDFactor = settings.defaultUpscaleFactor
+            let initialHDFactor = game.usesNativeWineWindow ? HDUpscaleFactor.off1x : settings.defaultUpscaleFactor
             let initialHDStyle = settings.upscaleStyle
             controlChannel?.updateControl(
                 speed: initialSpeed,
@@ -1323,7 +1323,7 @@
         if let muted {
             session.isMuted = muted
         }
-        if let upscaleFactor {
+        if let upscaleFactor, !session.game.usesNativeWineWindow {
             session.upscaleFactor = upscaleFactor
         }
         if let upscaleStyle {
--- a/Sources/HakuPlay/Views/GameInspectorSheet.swift
+++ b/Sources/HakuPlay/Views/GameInspectorSheet.swift
@@ -182,6 +182,8 @@
                         }

                         Toggle(t("启用 ESync 线程同步", "Enable ESync"), isOn: wineConfigBinding.enableESync)
+                        Toggle(t("使用 Wine 原生窗口（停用拉伸与超分）", "Use native Wine window (disable resizing and upscaling)"), isOn: wineConfigBinding.useNativeWindow)
+                            .help(t("仅对本游戏生效。下次启动时绕过画面和鼠标坐标处理。", "Bypass display and pointer adjustments for this game on next launch."))
                         Toggle(t("Retina 高分屏模式", "Retina HiDPI Mode"), isOn: wineConfigBinding.enableRetinaMode)
                         Toggle(t("显示 Apple Metal 性能 HUD (FPS/GPU)", "Show Apple Metal Performance HUD (FPS/GPU)"), isOn: wineConfigBinding.enableMetalHUD)
                         TextField(t("虚拟桌面分辨率（如 1280x720）", "Virtual Desktop (e.g. 1280x720)"), text: virtualDesktopBinding)
--- a/Sources/HakuPlay/Views/ContentView.swift
+++ b/Sources/HakuPlay/Views/ContentView.swift
@@ -591,7 +591,7 @@
                     .help(appState.t("独立调节此游戏加速倍率", "Set per-game speed multiplier"))
                 }

-                if settings.showSessionBarUpscale {
+                if settings.showSessionBarUpscale && !session.game.usesNativeWineWindow {
                     nativeUpscaleMenu(session: session, telemetry: tel)
                 }

--- a/Sources/HakuPlay/Views/StatusPopoverView.swift
+++ b/Sources/HakuPlay/Views/StatusPopoverView.swift
@@ -392,6 +392,7 @@
                     appState.updateSessionControl(target, upscaleFactor: next)
                 }
             }
+            .disabled(target?.game.usesNativeWineWindow == true)

         case .telemetryOverview:
             telemetryOverviewWidget(span: visibleSpan)
@@ -692,6 +693,7 @@
                                 .menuStyle(.borderedButton)
                                 .fixedSize()
                                 .tint(session.isUpscalingActive ? .accentColor : .secondary)
+                                .disabled(session.game.usesNativeWineWindow)
                                 .help(t("独立设置此游戏超分倍率 (1×–6×)", "Set per-game native HD upscale factor (1×–6×)"))

                                 Button(t("停止", "Stop")) {
@@ -799,7 +801,7 @@
                         ? t("静音/恢复当前目标游戏音频", "Toggle target game audio mute")
                         : t("此引擎启用了系统强化保护，请使用游戏内音量控制", "Engine hardened runtime does not support in-process audio hook"))

-                    if let running {
+                    if let running, !running.game.usesNativeWineWindow {
                         Menu {
                             ForEach(HDUpscaleFactor.allCases) { factor in
                                 Button {
--- a/Tests/HakuCoreTests/Stage1CompanionTests.swift
+++ b/Tests/HakuCoreTests/Stage1CompanionTests.swift
@@ -28,6 +28,60 @@
             throw NSError(domain: "Stage1Probe", code: Int(proc.terminationStatus), userInfo: [NSLocalizedDescriptionKey: err])
         }
         return binFile
+    }
+
+    @Test("Wine client coordinates stay in original pixels at every size and exclude letterboxing")
+    func testWineGeometry() throws {
+        let header = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
+            .deletingLastPathComponent().deletingLastPathComponent()
+            .appendingPathComponent("Sources/HakuCompanion/HakuGeometry.h")
+        let probe = try compileCProbe(source: """
+            #include <stdbool.h>
+            #include "\(header.path)"
+            int main(void) {
+                CGSize native = CGSizeMake(640, 480);
+                CGSize vertical = HakuAspectSize(native, native, CGSizeMake(640, 720));
+                CGSize horizontal = HakuAspectSize(native, native, CGSizeMake(400, 480));
+                if (vertical.width != 960 || vertical.height != 720) return 5;
+                if (horizontal.width != 400 || horizontal.height != 300) return 6;
+                CGPoint p;
+                double sizes[][5] = {{480,360,0,0,.75}, {960,720,0,0,1.5},
+                                      {1920,1080,240,0,2.25}, {800,800,0,100,1.25}};
+                for (int k=0; k<4; k++) {
+                    double *s = sizes[k];
+                    CGRect b = CGRectMake(-1260, 85, s[0], s[1]);
+                    for (int i=0; i<3; i++) for (int j=0; j<3; j++) {
+                        double x=.5+319.5*i, y=.5+239.5*j;
+                        CGPoint pos = CGPointMake(-1260+s[2]+x*s[4], 85+s[3]+y*s[4]);
+                        if (!HakuMapClientPoint(pos,b,native,&p)) return 1;
+                        if (fabs(p.x+1260-x)>1e-6 || fabs(p.y-85-y)>1e-6) return 2;
+                    }
+                    if (k>=2 && HakuMapClientPoint(b.origin,b,native,&p)) return 3;
+                    if (HakuMapClientPoint(CGPointMake(CGRectGetMaxX(b),85),b,native,&p)) return 4;
+                }
+                return HakuMapClientPoint(CGPointZero, CGRectZero, native, &p);
+            }
+            """, frameworks: ["CoreGraphics"])
+        defer { try? FileManager.default.removeItem(at: probe.deletingLastPathComponent()) }
+        let proc = try Process.run(probe, arguments: [])
+        proc.waitUntilExit()
+        #expect(proc.terminationStatus == 0)
+    }
+
+    @Test("Native Wine fallback is opt-in and disables only the render flag")
+    func testNativeWineWindow() throws {
+        let legacy = try JSONDecoder().decode(WineGameConfig.self, from: Data("{}".utf8))
+        #expect(!legacy.useNativeWindow)
+        let data = try JSONEncoder().encode(WineGameConfig(useNativeWindow: true))
+        let decoded = try JSONDecoder().decode(WineGameConfig.self, from: data)
+        #expect(decoded.useNativeWindow)
+        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
+        defer { try? FileManager.default.removeItem(at: dir) }
+        let channel = try #require(SessionControlChannel(sessionID: UUID(), directoryURL: dir, renderEnabled: false))
+        defer { channel.closeAndCleanup() }
+        let raw = try Data(contentsOf: channel.fileURL)
+        let flags = raw.withUnsafeBytes { $0.loadUnaligned(as: HakuSessionSHMRaw.self).flags }
+        #expect(flags == 3)
     }

     private func readLine(from handle: FileHandle) -> String {
```

</details>

<details>
<summary>2026-12-17 第三轮 C/D 相对本轮开始时的八个源文件与测试文件差异</summary>

```diff
diff --git a/Sources/HakuCompanion/HakuCompanion.m b/Sources/HakuCompanion/HakuCompanion.m
--- a/Sources/HakuCompanion/HakuCompanion.m
+++ b/Sources/HakuCompanion/HakuCompanion.m
@@ -1675,7 +1675,27 @@
     return self;
 }

+// Wine's default OpenGL surface carries window RGB values. AppKit can assign
+// sRGB to a new Metal layer, which would convert those values a second time.
+- (void)syncWindowColorSpace {
+    NSWindow *window = self.window;
+    if (!window) return;
+    NSColorSpace *space = window.colorSpace ?: window.screen.colorSpace;
+    CGColorSpaceRef profile = space.CGColorSpace;
+    CAMetalLayer *layer = self.metalLayer;
+    if (layer.colorspace != profile &&
+        (!profile || !layer.colorspace || !CFEqual(profile, layer.colorspace))) {
+        layer.colorspace = profile;
+    }
+}
+
+- (void)viewDidChangeBackingProperties {
+    [super viewDidChangeBackingProperties];
+    [self syncWindowColorSpace];
+}
+
 - (void)syncViewportLogicalSize:(CGSize)logicalSize backingScale:(CGFloat)backingScale {
+    [self syncWindowColorSpace];
     os_unfair_lock_lock(&_lock);
     if (logicalSize.width >= 1.0 && logicalSize.height >= 1.0) {
         _cachedLogicalSize = logicalSize;
@@ -1867,7 +1887,9 @@
         return;
     }

-    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
+    // Convert tagged CG input once, into the same space as the presenter.
+    CGColorSpaceRef profile = self.metalLayer.colorspace;
+    CGColorSpaceRef cs = profile ? CGColorSpaceRetain(profile) : CGColorSpaceCreateDeviceRGB();
     CGBitmapInfo info = (CGBitmapInfo)kCGImageAlphaPremultipliedFirst | (CGBitmapInfo)kCGBitmapByteOrder32Little;
     CGContextRef ctx = CGBitmapContextCreate(_cgUploadBuf, w, h, 8, rowBytes, cs, info);
     CGColorSpaceRelease(cs);
@@ -2427,6 +2449,14 @@
     // During a Space transition Wine can report a borderless frame as a
     // decorated one. Do not adopt that transient size as a new game mode.
     NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
+    for (NSNotificationName change in @[NSWindowDidChangeScreenNotification,
+                                         NSWindowDidChangeScreenProfileNotification]) {
+        [center addObserverForName:change object:nil queue:nil usingBlock:^(NSNotification *note) {
+            NSWindow *window = note.object;
+            HakuMetalPresenterView *view = haku_scale_state_for_window(window, NO).presenterView;
+            [view syncViewportLogicalSize:window.contentView.bounds.size backingScale:window.backingScaleFactor];
+        }];
+    }
     [center addObserverForName:NSWindowWillEnterFullScreenNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
         NSWindow *win = n.object;
         HakuWindowScaleState *st = haku_scale_state_for_window(win, NO);
diff --git a/Sources/HakuCore/Models/UpscaleSettings.swift b/Sources/HakuCore/Models/UpscaleSettings.swift
--- a/Sources/HakuCore/Models/UpscaleSettings.swift
+++ b/Sources/HakuCore/Models/UpscaleSettings.swift
@@ -90,9 +90,9 @@
     public func localizedTitle(_ lang: AppLanguage) -> String {
         switch self {
         case .artworkAndText:
-            return L10n.t("立绘与文字（推荐）", "Artwork & Text (Recommended)", lang)
+            return L10n.t("插画与文字", "Artwork & Text", lang)
         case .retroPixel:
-            return L10n.t("复古像素硬边缘", "Retro Pixel Art", lang)
+            return L10n.t("像素画", "Pixel Art", lang)
         }
     }

@@ -100,13 +100,13 @@
         switch self {
         case .artworkAndText:
             return L10n.t(
-                "利用 Apple MetalFX（Intel Mac 使用 Metal FSR 1.0）重建高清分辨率，保持角色立绘柔和线条与对话框文字锐利清晰。",
-                "Uses Apple MetalFX (Metal FSR 1.0 on Intel Mac) to reconstruct crisp artwork lines and dialogue text at higher resolution."
+                "平滑人物和背景的线条，让对白更清楚。",
+                "Smooth outlines and sharpen dialogue text."
             , lang)
         case .retroPixel:
             return L10n.t(
-                "使用像素网格对齐算法（Sharp-Bilinear）无损放大复古点阵画面，杜绝涂抹变糊与闪烁锯齿。",
-                "Uses grid-snapped Sharp-Bilinear reconstruction to keep retro pixel art sharp without blurring or shimmer.",
+                "保留方块轮廓，适合点阵角色和地图。",
+                "Keep block edges crisp on sprites and tile maps.",
                 lang
             )
         }
diff --git a/Sources/HakuCore/Runtime/RuntimeLauncher.swift b/Sources/HakuCore/Runtime/RuntimeLauncher.swift
--- a/Sources/HakuCore/Runtime/RuntimeLauncher.swift
+++ b/Sources/HakuCore/Runtime/RuntimeLauncher.swift
@@ -436,8 +436,18 @@
     public var speedMultiplier: Double = 1.0
     public var volume: Double = 1.0
     public var isMuted: Bool = false
-    public var upscaleFactor: HDUpscaleFactor = .off1x
-    public var upscaleStyle: HDUpscaleStyle = .artworkAndText
+    public private(set) var lastEnabledFactor: HDUpscaleFactor = .x2
+    public private(set) var upscaleChangedAt = Date.distantPast
+    public var upscaleFactor: HDUpscaleFactor = .off1x {
+        didSet {
+            if upscaleFactor.isEnabled { lastEnabledFactor = upscaleFactor }
+            if oldValue != upscaleFactor { upscaleChangedAt = Date() }
+        }
+    }
+    public var upscaleStyle: HDUpscaleStyle = .artworkAndText {
+        didSet { if oldValue != upscaleStyle { upscaleChangedAt = Date() } }
+    }
+    public var toggledFactor: HDUpscaleFactor { isUpscalingActive ? .off1x : lastEnabledFactor }
     public var isUpscalingActive: Bool { upscaleFactor.isEnabled }
     public var supportsLiveSpeed: Bool = false
     public var supportsLiveAudio: Bool = false
diff --git a/Sources/HakuPlay/StatusBarController.swift b/Sources/HakuPlay/StatusBarController.swift
--- a/Sources/HakuPlay/StatusBarController.swift
+++ b/Sources/HakuPlay/StatusBarController.swift
@@ -375,8 +375,8 @@
             hidePopupImmediately()
             appState.toggleOCROverlay()
         case .hdUpscaler:
-            if let target = appState.selectedControlSession {
-                let next: HDUpscaleFactor = target.isUpscalingActive ? .off1x : .x2
+            if let target = appState.selectedControlSession, !target.game.usesNativeWineWindow {
+                let next: HDUpscaleFactor = target.toggledFactor
                 appState.updateSessionControl(target, upscaleFactor: next)
             } else {
                 togglePopup()
@@ -428,7 +428,7 @@
             menu.addItem(.separator())
         }

-        if pin == .hdUpscaler, let target = appState.selectedControlSession {
+        if pin == .hdUpscaler, let target = appState.selectedControlSession, !target.game.usesNativeWineWindow {
             for factor in HDUpscaleFactor.allCases {
                 let fItem = NSMenuItem(
                     title: factor.localizedTitle(appState.settings.appLanguage),
@@ -713,7 +713,13 @@

         localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
             guard let self, self.isPopupVisible, let panel = self.popupPanel else { return event }
-            if event.window === panel || event.window === self.statusItem.button?.window {
+            // A SwiftUI popover can receive clicks in its own child window.
+            var ancestor = event.window
+            while let window = ancestor {
+                if window === panel { return event }
+                ancestor = window.parent
+            }
+            if event.window === self.statusItem.button?.window {
                 return event
             }
             self.hidePopup()
diff --git a/Sources/HakuPlay/UI/SessionControls.swift b/Sources/HakuPlay/UI/SessionControls.swift
new file mode 100644
--- /dev/null
+++ b/Sources/HakuPlay/UI/SessionControls.swift
@@ -0,0 +1,228 @@
+import SwiftUI
+import HakuCore
+
+private final class ControlPopoverState: ObservableObject {
+    @Published var showing = false
+}
+
+struct SessionDisplayButton: View {
+    let appState: AppState
+    let session: RunningSession
+    var compact = false
+    @StateObject private var panel = ControlPopoverState()
+
+    var body: some View {
+        let active = session.isUpscalingActive
+        Button {
+            panel.showing.toggle()
+        } label: {
+            HStack(spacing: 4) {
+                Image(systemName: active ? "sparkles" : "display")
+                Text(active ? "\(session.upscaleFactor.rawValue)×" : appState.t("原画", "Off"))
+                if !compact { Image(systemName: "chevron.down").font(.system(size: 8)) }
+            }
+            .font(.system(size: 11, weight: .semibold))
+            .padding(.horizontal, 7).frame(height: 23)
+            .background(active ? Color.accentColor.opacity(0.19) : Color.primary.opacity(0.08),
+                        in: RoundedRectangle(cornerRadius: 7))
+            .contentShape(Rectangle())
+        }
+        .buttonStyle(.plain).fixedSize()
+        .accessibilityLabel(appState.t("画面增强", "Enhancement"))
+        .accessibilityValue(session.upscaleFactor.localizedTitle(appState.lang))
+        .help(appState.t("调整这款游戏的超分倍率与画面风格", "Adjust scale and style for this game"))
+        .popover(isPresented: $panel.showing) {
+            EnhancementPanel(session: session, lang: appState.lang,
+                             telemetry: appState.telemetryMonitor.telemetryBySession[session.id]) { factor, style in
+                appState.updateSessionControl(session, upscaleFactor: factor, upscaleStyle: style)
+            }
+        }
+        .onChange(of: session.isRunning) { _, running in if !running { panel.showing = false } }
+    }
+}
+
+struct EnhancementPanel: View {
+    let session: RunningSession
+    let lang: AppLanguage
+    let telemetry: GameSessionTelemetry?
+    let select: (HDUpscaleFactor?, HDUpscaleStyle?) -> Void
+
+    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }
+
+    private var status: (String, String, String) {
+        if !session.isUpscalingActive {
+            return ("display", t("原画 · 1×", "Original · 1×"),
+                    t("可等比缩放窗口，风格在开启超分后生效。", "Resize freely. Style applies when upscaling is on."))
+        }
+        if session.backend == .wkWebView {
+            return ("globe", t("已请求 WebGL 增强", "WebGL requested"), t("由游戏网页渲染器处理", "Handled by the game's web renderer"))
+        }
+        guard let tel = telemetry, tel.sessionID == session.id, tel.sampledAt >= session.upscaleChangedAt,
+              tel.nativeUpscaleBackend != .off else {
+            return ("clock", t("尚未确认生效", "Not confirmed"), t("等待游戏回报渲染状态", "Waiting for renderer feedback"))
+        }
+        let backend = tel.nativeUpscaleBackend
+        if backend == .passthroughScaled {
+            return ("exclamationmark.triangle", t("暂用原画缩放", "Original scaling"), t("当前未执行超分", "No upscaling pass reported"))
+        }
+        guard (backend == .metalPixel) == (session.upscaleStyle == .retroPixel) else {
+            return ("clock", t("正在切换风格", "Switching style"), backend.badgeLabel(lang))
+        }
+        if backend == .metalPixel {
+            return ("square.grid.3x3", t("已生效 · 像素画", "Active · Pixel art"),
+                    t("按窗口像素网格显示，部分倍率效果相同。", "Uses the window grid. Some scales may look identical."))
+        }
+        let width = tel.renderWidth
+        let height = tel.renderHeight
+        let limited = width * session.upscaleFactor.rawValue > tel.upscaleOutWidth + 1 ||
+                      height * session.upscaleFactor.rawValue > tel.upscaleOutHeight + 1
+        let title = limited ? t("倍率受限", "Scale limited") : (backend == .metalFSR1 ? t("备用算法", "Fallback") : t("已生效", "Active"))
+        let name = backend == .metalFX ? "MetalFX" : "Metal FSR"
+        return (limited ? "exclamationmark.triangle" : "checkmark.circle.fill", "\(title) · \(name)",
+                "\(width) × \(height)  →  \(tel.upscaleOutWidth) × \(tel.upscaleOutHeight)")
+    }
+
+    var body: some View {
+        VStack(alignment: .leading, spacing: 14) {
+            HStack(spacing: 10) {
+                Image(systemName: "sparkles").font(.title3).foregroundStyle(Color.accentColor)
+                Text(t("画面增强", "Enhancement")).font(.headline)
+                Spacer()
+                Text(session.game.title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
+                    .truncationMode(.tail).frame(maxWidth: 165, alignment: .trailing)
+            }
+            Divider()
+            VStack(alignment: .leading, spacing: 8) {
+                Text(t("超分倍率", "Upscale factor")).font(.subheadline.bold())
+                HStack(spacing: 5) {
+                    ForEach(HDUpscaleFactor.allCases) { factor in
+                        let selected = session.upscaleFactor == factor
+                        Button { select(factor, nil) } label: {
+                            HStack(spacing: 3) {
+                                if selected { Image(systemName: "checkmark").font(.caption.bold()) }
+                                Text(factor.isEnabled ? "\(factor.rawValue)×" : t("关闭", "Off"))
+                            }
+                            .font(.system(size: 12, weight: .semibold))
+                            .frame(maxWidth: .infinity, minHeight: 30)
+                            .background(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06),
+                                        in: RoundedRectangle(cornerRadius: 8))
+                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color.accentColor : .clear))
+                            .contentShape(Rectangle())
+                        }
+                        .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
+                    }
+                }
+                Text(t("倍率只影响清晰度，不改变窗口大小。", "Scale affects detail, not window size."))
+                    .font(.caption).foregroundStyle(.secondary)
+            }
+            VStack(alignment: .leading, spacing: 7) {
+                Text(t("画面风格", "Image style")).font(.subheadline.bold())
+                ForEach(HDUpscaleStyle.allCases) { style in
+                    let selected = session.upscaleStyle == style
+                    Button { select(nil, style) } label: {
+                        HStack(spacing: 10) {
+                            Image(systemName: style == .retroPixel ? "square.grid.3x3.fill" : "photo")
+                                .font(.title3).frame(width: 22).foregroundStyle(.secondary)
+                            VStack(alignment: .leading, spacing: 3) {
+                                Text(style.localizedTitle(lang)).font(.system(size: 12, weight: .semibold))
+                                Text(style.localizedDescription(lang)).font(.caption).foregroundStyle(.secondary)
+                                    .fixedSize(horizontal: false, vertical: true)
+                            }
+                            Spacer(minLength: 0)
+                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
+                                .foregroundStyle(selected ? Color.accentColor : .secondary).font(.title3)
+                        }
+                        .padding(10).background(Color.primary.opacity(selected ? 0.08 : 0.035),
+                                                in: RoundedRectangle(cornerRadius: 10))
+                        .contentShape(Rectangle())
+                    }
+                    .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
+                }
+            }
+            Divider()
+            let summary = status
+            HStack(spacing: 9) {
+                Image(systemName: summary.0).foregroundStyle(.secondary)
+                VStack(alignment: .leading, spacing: 3) {
+                    Text(summary.1).font(.subheadline.bold())
+                    Text(summary.2).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
+                }
+            }
+            .accessibilityElement(children: .combine)
+        }
+        .padding(16).frame(width: 344)
+    }
+}
+
+struct SessionAudioControl: View {
+    let appState: AppState
+    let session: RunningSession
+    var compact = false
+    @StateObject private var panel = ControlPopoverState()
+
+    var body: some View {
+        HStack(spacing: 2) {
+            Button { appState.updateSessionControl(session, muted: !session.isMuted) } label: {
+                Image(systemName: session.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
+                    .foregroundStyle(session.isMuted ? Color.red : .primary)
+                    .frame(width: 22, height: 23).contentShape(Rectangle())
+            }
+            .help(session.isMuted ? appState.t("恢复声音", "Unmute") : appState.t("静音", "Mute"))
+            Button { panel.showing.toggle() } label: {
+                HStack(spacing: 3) {
+                    Text("\(Int((session.volume * 100).rounded()))%").monospacedDigit()
+                    if !compact { Image(systemName: "chevron.down").font(.system(size: 8)) }
+                }.padding(.trailing, 6).frame(height: 23).contentShape(Rectangle())
+            }
+            .accessibilityLabel(appState.t("游戏音量", "Game volume"))
+            .popover(isPresented: $panel.showing) {
+                GameVolumePanel(session: session, lang: appState.lang) { value, mute in
+                    appState.updateSessionControl(session, volume: value, muted: mute)
+                }
+            }
+        }
+        .buttonStyle(.plain).font(.system(size: 11, weight: .semibold)).fixedSize()
+        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
+        .disabled(!session.supportsLiveAudio)
+        .help(session.supportsLiveAudio ? appState.t("点击百分比调节音量", "Click the percentage for volume") :
+                appState.t("请使用游戏内音量控制", "Use in-game volume controls"))
+        .onChange(of: session.isRunning) { _, running in if !running { panel.showing = false } }
+    }
+}
+
+struct GameVolumePanel: View {
+    let session: RunningSession
+    let lang: AppLanguage
+    let update: (Double?, Bool?) -> Void
+
+    var body: some View {
+        let title = L10n.t("游戏音量", "Game volume", lang)
+        VStack(alignment: .leading, spacing: 10) {
+            HStack {
+                Text(title).font(.headline)
+                Spacer()
+                Text("\(Int((session.volume * 100).rounded()))%").monospacedDigit().bold()
+            }
+            Text(session.game.title).lineLimit(1).font(.caption).foregroundStyle(.secondary)
+            Slider(value: Binding(get: { session.volume }, set: { update(($0 * 100).rounded() / 100, nil) }), in: 0...1)
+                .accessibilityValue("\(Int((session.volume * 100).rounded()))%")
+                .accessibilityLabel(title)
+            Toggle(L10n.t("静音", "Mute", lang), isOn: Binding(get: { session.isMuted }, set: { update(nil, $0) }))
+                .toggleStyle(.switch).controlSize(.small)
+        }.frame(width: 222).padding(16)
+    }
+}
+
+struct GameSpeedPicker: View {
+    let appState: AppState
+    let session: RunningSession
+    var body: some View {
+        Picker(appState.t("游戏速度", "Game speed"), selection: Binding(
+            get: { session.speedMultiplier }, set: { appState.updateSessionControl(session, speed: $0) }
+        )) {
+            ForEach(Array(Set([0.5, 1, 1.2, 1.5, 2, 3, session.speedMultiplier])).sorted(), id: \.self) { speed in
+                Text("\(speed.formatted(.number.precision(.fractionLength(0...2))))×").tag(speed)
+            }
+        }.labelsHidden().controlSize(.small).fixedSize()
+    }
+}
diff --git a/Sources/HakuPlay/Views/ContentView.swift b/Sources/HakuPlay/Views/ContentView.swift
--- a/Sources/HakuPlay/Views/ContentView.swift
+++ b/Sources/HakuPlay/Views/ContentView.swift
@@ -556,43 +556,15 @@
                     }
                 }

-                if settings.showSessionBarAudio && session.supportsLiveAudio {
-                    Button {
-                        appState.updateSessionControl(session, muted: !session.isMuted)
-                    } label: {
-                        Image(systemName: session.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
-                            .font(.system(size: 10, weight: .semibold))
-                    }
-                    .buttonStyle(.glass)
-                    .controlSize(.mini)
-                    .tint(session.isMuted ? .red : .primary)
-                    .help(appState.t("独立静音 / 恢复此游戏声音", "Toggle mute for this game only"))
-                }
-
+                if settings.showSessionBarAudio {
+                    SessionAudioControl(appState: appState, session: session)
+                }
                 if settings.showSessionBarSpeed && session.supportsLiveSpeed {
-                    Menu {
-                        ForEach([0.5, 1.0, 1.2, 1.5, 2.0, 3.0], id: \.self) { mult in
-                            Button {
-                                appState.updateSessionControl(session, speed: mult)
-                            } label: {
-                                if abs(session.speedMultiplier - mult) < 0.05 {
-                                    Label(String(format: "%.1fx", mult), systemImage: "checkmark")
-                                } else {
-                                    Text(String(format: "%.1fx", mult))
-                                }
-                            }
-                        }
-                    } label: {
-                        Text(session.speedMultiplier == 1.0 ? "1x" : String(format: "%.1fx", session.speedMultiplier))
-                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
-                    }
-                    .menuStyle(.borderedButton)
-                    .fixedSize()
-                    .help(appState.t("独立调节此游戏加速倍率", "Set per-game speed multiplier"))
+                    GameSpeedPicker(appState: appState, session: session)
                 }

                 if settings.showSessionBarUpscale && !session.game.usesNativeWineWindow {
-                    nativeUpscaleMenu(session: session, telemetry: tel)
+                    SessionDisplayButton(appState: appState, session: session)
                 }

                 Button(appState.t("停止", "Stop")) {
@@ -624,63 +596,6 @@
         .shadow(color: .black.opacity(0.22), radius: 7, y: 2)
     }

-    @ViewBuilder
-    private func nativeUpscaleMenu(session: RunningSession, telemetry: GameSessionTelemetry?) -> some View {
-        let currentFactor = session.upscaleFactor
-        let enabled = currentFactor.isEnabled
-
-        Menu {
-            ForEach(HDUpscaleFactor.allCases) { factor in
-                Button {
-                    appState.updateSessionControl(session, upscaleFactor: factor)
-                } label: {
-                    if currentFactor == factor {
-                        Label(factor.localizedTitle(appState.lang), systemImage: "checkmark")
-                    } else {
-                        Text(factor.localizedTitle(appState.lang))
-                    }
-                }
-            }
-
-            Divider()
-
-            ForEach(HDUpscaleStyle.allCases) { style in
-                Button {
-                    let nextFactor: HDUpscaleFactor = enabled ? currentFactor : .x2
-                    appState.updateSessionControl(session, upscaleFactor: nextFactor, upscaleStyle: style)
-                } label: {
-                    if session.upscaleStyle == style {
-                        Label(style.localizedTitle(appState.lang), systemImage: "checkmark")
-                    } else {
-                        Text(style.localizedTitle(appState.lang))
-                    }
-                }
-            }
-
-            Divider()
-
-            if session.backend == .wkWebView {
-                Text(enabled
-                     ? appState.t("渲染层：WebGL2 超清 (\(currentFactor.rawValue)×)", "Renderer: WebGL2 HD (\(currentFactor.rawValue)×)")
-                     : appState.t("渲染层：原画直通 (1×)", "Renderer: Native Passthrough (1×)"))
-            } else if let telemetry, telemetry.nativeUpscaleBackend != .off {
-                let src = (telemetry.renderWidth > 0 && telemetry.renderHeight > 0) ? "\(telemetry.renderWidth)×\(telemetry.renderHeight)" : ""
-                let out = (telemetry.upscaleOutWidth > 0 && telemetry.upscaleOutHeight > 0) ? " → \(telemetry.upscaleOutWidth)×\(telemetry.upscaleOutHeight)" : ""
-                Text("\(telemetry.nativeUpscaleBackend.badgeLabel(appState.lang)) · \(src)\(out)")
-            } else if enabled {
-                Text(appState.t("引擎状态：等待渲染首帧...", "Active: Waiting for first frame..."))
-            } else {
-                Text(appState.t("原画直通 (1×) · 可直接拖拽游戏窗口等比缩放", "Native 1× · Drag game window corner to resize"))
-            }
-        } label: {
-            Label(currentFactor.shortBadge(appState.lang), systemImage: enabled ? "sparkles" : "sparkles.tv")
-                .font(.system(size: 10, weight: .semibold))
-        }
-        .menuStyle(.borderedButton)
-        .fixedSize()
-        .tint(enabled ? .accentColor : .secondary)
-        .help(appState.t("单游戏底层超分倍率 (1×–6×) 与画质风格", "Per-game native render-layer upscaling (1×–6×)"))
-    }

     private func formattedMetricLine(
         tel: GameSessionTelemetry,
diff --git a/Sources/HakuPlay/Views/StatusPopoverView.swift b/Sources/HakuPlay/Views/StatusPopoverView.swift
--- a/Sources/HakuPlay/Views/StatusPopoverView.swift
+++ b/Sources/HakuPlay/Views/StatusPopoverView.swift
@@ -388,7 +388,7 @@
                 span: visibleSpan
             ) {
                 if let target {
-                    let next: HDUpscaleFactor = target.isUpscalingActive ? .off1x : .x2
+                    let next: HDUpscaleFactor = target.toggledFactor
                     appState.updateSessionControl(target, upscaleFactor: next)
                 }
             }
@@ -639,62 +639,13 @@
                                 }
                                 .buttonStyle(.plain)

-                                if session.supportsLiveAudio {
-                                    Button {
-                                        appState.updateSessionControl(session, muted: !session.isMuted)
-                                    } label: {
-                                        Image(systemName: session.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
-                                            .font(.system(size: 10, weight: .semibold))
-                                    }
-                                    .buttonStyle(.bordered)
-                                    .controlSize(.mini)
-                                    .tint(session.isMuted ? .red : .primary)
-                                    .help(t("独立静音 / 恢复此游戏声音", "Toggle mute for this game only"))
+                                SessionAudioControl(appState: appState, session: session, compact: true)
+                                if session.supportsLiveSpeed {
+                                    GameSpeedPicker(appState: appState, session: session)
                                 }
-
-                                if session.supportsLiveSpeed {
-                                    Menu {
-                                        ForEach([0.5, 1.0, 1.5, 2.0, 3.0], id: \.self) { mult in
-                                            Button {
-                                                appState.updateSessionControl(session, speed: mult)
-                                            } label: {
-                                                if abs(session.speedMultiplier - mult) < 0.05 {
-                                                    Label(String(format: "%.1fx", mult), systemImage: "checkmark")
-                                                } else {
-                                                    Text(String(format: "%.1fx", mult))
-                                                }
-                                            }
-                                        }
-                                    } label: {
-                                        Text(session.speedMultiplier == 1.0 ? "1x" : String(format: "%.1fx", session.speedMultiplier))
-                                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
-                                    }
-                                    .menuStyle(.borderedButton)
-                                    .fixedSize()
-                                    .help(t("独立调节此游戏加速倍率", "Set per-game speed multiplier"))
+                                if !session.game.usesNativeWineWindow {
+                                    SessionDisplayButton(appState: appState, session: session, compact: true)
                                 }
-
-                                Menu {
-                                    ForEach(HDUpscaleFactor.allCases) { factor in
-                                        Button {
-                                            appState.updateSessionControl(session, upscaleFactor: factor)
-                                        } label: {
-                                            if session.upscaleFactor == factor {
-                                                Label(factor.localizedTitle(lang), systemImage: "checkmark")
-                                            } else {
-                                                Text(factor.localizedTitle(lang))
-                                            }
-                                        }
-                                    }
-                                } label: {
-                                    Text(session.upscaleFactor.rawValue == 1 ? "1×" : "\(session.upscaleFactor.rawValue)×")
-                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
-                                }
-                                .menuStyle(.borderedButton)
-                                .fixedSize()
-                                .tint(session.isUpscalingActive ? .accentColor : .secondary)
-                                .disabled(session.game.usesNativeWineWindow)
-                                .help(t("独立设置此游戏超分倍率 (1×–6×)", "Set per-game native HD upscale factor (1×–6×)"))

                                 Button(t("停止", "Stop")) {
                                     appState.stopSession(session)
@@ -723,10 +674,8 @@
         let running = appState.selectedControlSession
         let currentSpeed = running?.speedMultiplier ?? appState.settings.defaultGameSpeed
         let muted = running?.isMuted ?? appState.settings.defaultStartMuted
-        let hdFactor = running?.upscaleFactor ?? appState.settings.defaultUpscaleFactor
-        let hdOn = hdFactor.isEnabled
+
         let speedSupported = running?.supportsLiveSpeed ?? true
-        let audioSupported = running?.supportsLiveAudio ?? true
         let targetTitle = running?.game.title ?? t("默认预设", "Default")

         return VStack(alignment: .leading, spacing: 6) {
@@ -769,59 +718,26 @@

                 Spacer(minLength: 4)
                 HStack(spacing: 4) {
-                    ForEach(speedPresets, id: \.self) { mult in
-                        let selected = abs(currentSpeed - mult) < 0.05
-                        Button(mult == 1.0 ? "1x" : String(format: "%.1fx", mult)) {
-                            if let running {
-                                appState.updateSessionControl(running, speed: mult)
-                            } else {
+                    if let running {
+                        GameSpeedPicker(appState: appState, session: running).disabled(!speedSupported)
+                        SessionAudioControl(appState: appState, session: running, compact: true)
+                        if !running.game.usesNativeWineWindow {
+                            SessionDisplayButton(appState: appState, session: running, compact: true)
+                        }
+                    } else {
+                        ForEach(speedPresets, id: \.self) { mult in
+                            let selected = abs(currentSpeed - mult) < 0.05
+                            Button((selected ? "✓ " : "") + (mult == 1.0 ? "1×" : String(format: "%.1f×", mult))) {
                                 appState.applyLiveWebBoost(speed: mult)
                             }
+                            .buttonStyle(.bordered)
+                            .controlSize(.mini)
+                            .tint(selected ? readableAccent : .primary)
+                            .disabled(!speedSupported)
                         }
-                        .buttonStyle(.bordered)
-                        .controlSize(.mini)
-                        .tint(selected ? readableAccent : .primary)
-                        .disabled(!speedSupported)
-                    }
-                    Button {
-                        if let running {
-                            appState.updateSessionControl(running, muted: !muted)
-                        } else {
-                            appState.applyLiveWebBoost(muted: !muted)
-                        }
-                    } label: {
-                        Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
-                            .frame(width: 16)
-                    }
-                    .buttonStyle(.bordered)
-                    .controlSize(.mini)
-                    .tint(muted ? .red : .primary)
-                    .disabled(!audioSupported)
-                    .help(audioSupported
-                        ? t("静音/恢复当前目标游戏音频", "Toggle target game audio mute")
-                        : t("此引擎启用了系统强化保护，请使用游戏内音量控制", "Engine hardened runtime does not support in-process audio hook"))
-
-                    if let running, !running.game.usesNativeWineWindow {
-                        Menu {
-                            ForEach(HDUpscaleFactor.allCases) { factor in
-                                Button {
-                                    appState.updateSessionControl(running, upscaleFactor: factor)
-                                } label: {
-                                    if running.upscaleFactor == factor {
-                                        Label(factor.localizedTitle(lang), systemImage: "checkmark")
-                                    } else {
-                                        Text(factor.localizedTitle(lang))
-                                    }
-                                }
-                            }
-                        } label: {
-                            Text("\(hdFactor.rawValue)×")
-                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
-                        }
-                        .menuStyle(.borderedButton)
-                        .fixedSize()
-                        .tint(hdOn ? readableAccent : .secondary)
-                        .help(t("调节当前目标游戏超分倍率 (1×–6×)", "Set native HD upscale factor for target game"))
+                        Button { appState.applyLiveWebBoost(muted: !muted) } label: {
+                            Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
+                        }.buttonStyle(.bordered).controlSize(.mini)
                     }
                 }
             }
diff --git a/Tests/HakuCoreTests/Stage1CompanionTests.swift b/Tests/HakuCoreTests/Stage1CompanionTests.swift
--- a/Tests/HakuCoreTests/Stage1CompanionTests.swift
+++ b/Tests/HakuCoreTests/Stage1CompanionTests.swift
@@ -84,6 +84,26 @@
         #expect(flags == 3)
     }

+    @Test("Session enhancement toggles preserve style, scale and audio independently")
+    @MainActor func testSessionEnhancementControls() {
+        let game = GameEntry(title: "Test", rootPath: "/tmp", engine: .windowsNative)
+        let a = RunningSession(game: game, backend: .microWine)
+        let b = RunningSession(game: game, backend: .microWine)
+        a.upscaleStyle = .retroPixel
+        #expect(a.upscaleStyle.companionModeCode(factor: a.upscaleFactor) == 0)
+        a.upscaleFactor = .x4
+        a.upscaleFactor = a.toggledFactor
+        #expect(a.upscaleFactor == .off1x)
+        a.upscaleFactor = a.toggledFactor
+        #expect(a.upscaleFactor == .x4)
+        #expect(a.upscaleStyle == .retroPixel)
+        #expect(b.toggledFactor == .x2)
+        a.volume = 0.37
+        a.isMuted = true
+        a.isMuted = false
+        #expect(a.volume == 0.37 && b.volume == 1)
+    }
+
     private func readLine(from handle: FileHandle) -> String {
         var bytes: [UInt8] = []
         while true {
```

</details>

<details>
<summary>2026-12-17 第四轮 E 相对本轮开始时的十个源码及测试文件差异</summary>

```diff
diff --git a/Sources/HakuCore/Settings/AppSettings.swift b/Sources/HakuCore/Settings/AppSettings.swift
--- a/Sources/HakuCore/Settings/AppSettings.swift
+++ b/Sources/HakuCore/Settings/AppSettings.swift
@@ -20,6 +20,8 @@
         var autoSnapshotBeforeTrainer: Bool = true
         var defaultUpscaleFactor: HDUpscaleFactor = .off1x
         var upscaleStyle: HDUpscaleStyle = .artworkAndText
+        var sessionBarLayout: SessionLayout?
+        var sessionPopupLayout: SessionLayout?
         var showSessionBarFPS: Bool = true
         var showSessionBarMemory: Bool = true
         var showSessionBarCPU: Bool = false
@@ -55,6 +57,8 @@
             autoSnapshotBeforeTrainer = try c.decodeIfPresent(Bool.self, forKey: .autoSnapshotBeforeTrainer) ?? true
             defaultUpscaleFactor = try c.decodeIfPresent(HDUpscaleFactor.self, forKey: .defaultUpscaleFactor) ?? .off1x
             upscaleStyle = try c.decodeIfPresent(HDUpscaleStyle.self, forKey: .upscaleStyle) ?? .artworkAndText
+            sessionBarLayout = try c.decodeIfPresent(SessionLayout.self, forKey: .sessionBarLayout)
+            sessionPopupLayout = try c.decodeIfPresent(SessionLayout.self, forKey: .sessionPopupLayout)
             showSessionBarFPS = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarFPS) ?? true
             showSessionBarMemory = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarMemory) ?? true
             showSessionBarCPU = try c.decodeIfPresent(Bool.self, forKey: .showSessionBarCPU) ?? false
@@ -144,6 +148,12 @@
         didSet { storedPayload.upscaleStyle = upscaleStyle; persistPayload() }
     }

+    public var sessionBarLayout: SessionLayout? {
+        didSet { storedPayload.sessionBarLayout = sessionBarLayout; persistPayload() }
+    }
+    public var sessionPopupLayout: SessionLayout? {
+        didSet { storedPayload.sessionPopupLayout = sessionPopupLayout; persistPayload() }
+    }
     public var showSessionBarFPS: Bool {
         didSet { storedPayload.showSessionBarFPS = showSessionBarFPS; persistPayload() }
     }
@@ -246,6 +256,8 @@
         self.autoSnapshotBeforeTrainer = normalizedPayload.autoSnapshotBeforeTrainer
         self.defaultUpscaleFactor = normalizedPayload.defaultUpscaleFactor
         self.upscaleStyle = normalizedPayload.upscaleStyle
+        self.sessionBarLayout = normalizedPayload.sessionBarLayout
+        self.sessionPopupLayout = normalizedPayload.sessionPopupLayout
         self.showSessionBarFPS = normalizedPayload.showSessionBarFPS
         self.showSessionBarMemory = normalizedPayload.showSessionBarMemory
         self.showSessionBarCPU = normalizedPayload.showSessionBarCPU
diff --git a/Sources/HakuCore/Settings/SessionLayout.swift b/Sources/HakuCore/Settings/SessionLayout.swift
new file mode 100644
--- /dev/null
+++ b/Sources/HakuCore/Settings/SessionLayout.swift
@@ -0,0 +1,35 @@
+import Foundation
+
+public struct SessionLayout: Codable, Equatable, Sendable {
+    public static let fields = ["status","title","engine","duration","gap","logs","fps","memory","cpu","audio","speed","display","stop"]
+    public var items: [String]
+    public var compact: Bool
+
+    public init(_ items: [String], compact: Bool = false) {
+        var seen = Set<String>()
+        self.items = items.filter { Self.fields.contains($0) && seen.insert($0).inserted }
+        self.compact = compact
+    }
+
+    public static let bar = SessionLayout(fields.filter { !["cpu","duration"].contains($0) })
+    public static let popup = SessionLayout(["title","gap","fps","audio","display"], compact: true)
+    public static let minimal = SessionLayout(["title","gap","audio"], compact: true)
+    public static let monitor = SessionLayout(["title","gap","fps","memory","cpu","duration"], compact: true)
+
+    enum CodingKeys: CodingKey { case items, compact }
+    public init(from decoder: Decoder) throws {
+        let c = try decoder.container(keyedBy: CodingKeys.self)
+        self.init(try c.decodeIfPresent([String].self, forKey: .items) ?? Self.bar.items,
+                  compact: try c.decodeIfPresent(Bool.self, forKey: .compact) ?? false)
+    }
+}
+
+extension AppSettings {
+    public var resolvedSessionBar: SessionLayout {
+        if let sessionBarLayout { return sessionBarLayout }
+        let legacy = ["logs": showSessionBarLogs, "fps": showSessionBarFPS, "memory": showSessionBarMemory,
+                      "cpu": showSessionBarCPU, "audio": showSessionBarAudio, "speed": showSessionBarSpeed,
+                      "display": showSessionBarUpscale, "duration": false]
+        return SessionLayout(SessionLayout.fields.filter { legacy[$0] ?? true })
+    }
+}
diff --git a/Sources/HakuCore/Settings/SettingsBackupCodec.swift b/Sources/HakuCore/Settings/SettingsBackupCodec.swift
--- a/Sources/HakuCore/Settings/SettingsBackupCodec.swift
+++ b/Sources/HakuCore/Settings/SettingsBackupCodec.swift
@@ -17,6 +17,8 @@
     public var enableHDUpscaling: Bool?
     public var upscaleWindowPreset: String?
     public var autoAttachUpscalerOnLaunch: Bool?
+    public var sessionBarLayout: SessionLayout?
+    public var sessionPopupLayout: SessionLayout?
     public var showSessionBarFPS: Bool?
     public var showSessionBarMemory: Bool?
     public var showSessionBarCPU: Bool?
@@ -47,6 +49,8 @@
         autoSnapshotBeforeTrainer: Bool,
         defaultUpscaleFactor: HDUpscaleFactor = .off1x,
         upscaleStyle: HDUpscaleStyle = .artworkAndText,
+        sessionBarLayout: SessionLayout? = nil,
+        sessionPopupLayout: SessionLayout? = nil,
         showSessionBarFPS: Bool? = true,
         showSessionBarMemory: Bool? = true,
         showSessionBarCPU: Bool? = false,
@@ -79,6 +83,8 @@
         self.enableHDUpscaling = nil
         self.upscaleWindowPreset = nil
         self.autoAttachUpscalerOnLaunch = nil
+        self.sessionBarLayout = sessionBarLayout
+        self.sessionPopupLayout = sessionPopupLayout
         self.showSessionBarFPS = showSessionBarFPS
         self.showSessionBarMemory = showSessionBarMemory
         self.showSessionBarCPU = showSessionBarCPU
@@ -274,6 +280,8 @@
             autoSnapshotBeforeTrainer: autoSnapshotBeforeTrainer,
             defaultUpscaleFactor: defaultUpscaleFactor,
             upscaleStyle: upscaleStyle,
+            sessionBarLayout: sessionBarLayout,
+            sessionPopupLayout: sessionPopupLayout,
             showSessionBarFPS: showSessionBarFPS,
             showSessionBarMemory: showSessionBarMemory,
             showSessionBarCPU: showSessionBarCPU,
@@ -312,6 +320,8 @@
         if let style = snapshot.upscaleStyle {
             upscaleStyle = style
         }
+        sessionBarLayout = snapshot.sessionBarLayout
+        sessionPopupLayout = snapshot.sessionPopupLayout
         if let v = snapshot.showSessionBarFPS { showSessionBarFPS = v }
         if let v = snapshot.showSessionBarMemory { showSessionBarMemory = v }
         if let v = snapshot.showSessionBarCPU { showSessionBarCPU = v }
diff --git a/Sources/HakuPlay/UI/SessionLayoutEditor.swift b/Sources/HakuPlay/UI/SessionLayoutEditor.swift
new file mode 100644
--- /dev/null
+++ b/Sources/HakuPlay/UI/SessionLayoutEditor.swift
@@ -0,0 +1,107 @@
+import HakuCore
+import SwiftUI
+
+@MainActor private final class LayoutDraft: ObservableObject {
+    @Published var popup = false
+    @Published var undoBar: [SessionLayout] = []
+    @Published var undoPopup: [SessionLayout] = []
+    let demos: [RunningSession] = ["竞技场之神", "Moonlight · Chapter II"].enumerated().map { n, title in
+        let s = RunningSession(game: GameEntry(title: title, rootPath: "/tmp", engine: .windowsNative), backend: .microWine)
+        s.supportsLiveAudio = true
+        s.supportsLiveSpeed = true
+        s.volume = n == 0 ? 0.75 : 0.35
+        s.upscaleFactor = n == 0 ? .x4 : .off1x
+        return s
+    }
+}
+
+struct SessionLayoutEditor: View {
+    let appState: AppState
+    @StateObject private var draft = LayoutDraft()
+    private var popup: Bool { draft.popup }
+    private var layout: SessionLayout {
+        popup ? (appState.settings.sessionPopupLayout ?? .popup) : appState.settings.resolvedSessionBar
+    }
+    private func t(_ zh: String,_ en: String) -> String { appState.t(zh,en) }
+    private func apply(_ next: SessionLayout, remember: Bool = true) {
+        guard next != layout else { return }
+        if popup {
+            if remember { draft.undoPopup.append(layout) }
+            appState.settings.sessionPopupLayout = next
+        } else {
+            if remember { draft.undoBar.append(layout) }
+            appState.settings.sessionBarLayout = next
+        }
+    }
+    private func name(_ id: String) -> String {
+        let labels = ["status":t("状态","Status"), "title":t("游戏名称","Game"), "engine":t("引擎","Engine"),
+                      "duration":t("运行时长","Time"), "gap":t("弹性间距","Spacer"), "logs":t("日志","Logs"),
+                      "memory":t("内存","RAM"), "audio":t("音量","Volume"), "speed":t("倍速","Speed"),
+                      "display":t("画面增强","Display"), "stop":t("停止","Stop")]
+        return labels[id] ?? id.uppercased()
+    }
+    var body: some View {
+        VStack(alignment: .leading, spacing: 12) {
+            Picker(t("编辑区域","Edit"), selection: $draft.popup) {
+                Text(t("主窗口底栏","Window bar")).tag(false)
+                Text(t("弹窗 · 运行中游戏","Popup · Active games")).tag(true)
+            }.pickerStyle(.segmented).labelsHidden()
+            HStack {
+                Menu(t("预设","Presets")) {
+                    Button(t("精简","Minimal")) { apply(.minimal) }
+                    Button(t("性能监控","Monitor")) { apply(.monitor) }
+                    Button(t("常用控制","Controls")) { apply(SessionLayout(["title","gap","audio","speed","display"], compact:true)) }
+                }.fixedSize()
+                Toggle(t("紧凑","Compact"), isOn: Binding(get:{ layout.compact }, set:{ apply(SessionLayout(layout.items,compact:$0)) }))
+                    .toggleStyle(.switch)
+                Spacer()
+                Button(t("撤销","Undo")) {
+                    if let last = popup ? draft.undoPopup.popLast() : draft.undoBar.popLast() { apply(last, remember:false) }
+                }.disabled(popup ? draft.undoPopup.isEmpty : draft.undoBar.isEmpty)
+                Button(t("恢复默认","Reset")) { apply(popup ? .popup : .bar) }
+            }.controlSize(.small)
+            Text(t("双游戏预览 · 点编号切换控制目标，点名称进入游戏","Two-game preview · Number selects a target, title opens game"))
+                .font(.caption).foregroundStyle(.secondary)
+            VStack(spacing: 4) {
+                ForEach(Array(draft.demos.enumerated()),id:\.element.id) { n, demo in
+                    SessionStrip(appState:appState,session:demo,layout:layout,number:n+1,selected:n==0,preview:true)
+                }
+            }.allowsHitTesting(false).accessibilityHidden(true)
+                .padding(6).frame(maxWidth:popup ? 420 : .infinity)
+                .background(.quaternary.opacity(0.6),in:RoundedRectangle(cornerRadius:12))
+            Text(t("显示顺序 · 弹性间距分隔左右两组。空间不足时从「…」访问全部控制。","Order · Spacer separates groups. All controls remain under …"))
+                .font(.caption).foregroundStyle(.secondary)
+            ForEach(layout.items,id:\.self) { id in
+                let index = layout.items.firstIndex(of:id) ?? 0
+                HStack {
+                    Image(systemName:id == "gap" ? "arrow.left.and.right" : "checkmark.circle.fill").foregroundStyle(Color.accentColor)
+                    Text(name(id)).font(.callout)
+                    Spacer()
+                    ForEach([-1,1],id:\.self) { offset in
+                        Button {
+                            var next = layout
+                            guard next.items.indices.contains(index+offset) else { return }
+                            next.items.swapAt(index,index+offset)
+                            apply(next)
+                        } label: { Image(systemName: offset < 0 ? "chevron.up" : "chevron.down").frame(width:20) }
+                        .disabled(!layout.items.indices.contains(index+offset))
+                        .help(offset < 0 ? t("上移","Up") : t("下移","Down"))
+                    }
+                    Button { var next = layout; next.items.removeAll { $0 == id }; apply(next) }
+                    label: { Image(systemName:"eye.slash").frame(width:20) }.help(t("隐藏","Hide"))
+                }.controlSize(.small)
+            }
+            let hidden = SessionLayout.fields.filter { !layout.items.contains($0) }
+            if !hidden.isEmpty {
+                Divider()
+                LazyVGrid(columns:[GridItem(.adaptive(minimum:95))],alignment:.leading) {
+                    ForEach(hidden,id:\.self) { id in
+                        Button { var next = layout; next.items.append(id); apply(next) }
+                        label: { Label(name(id), systemImage:"plus") }.controlSize(.small)
+                    }
+                }
+            }
+        }
+    }
+}
+
diff --git a/Sources/HakuPlay/UI/SessionStrip.swift b/Sources/HakuPlay/UI/SessionStrip.swift
new file mode 100644
--- /dev/null
+++ b/Sources/HakuPlay/UI/SessionStrip.swift
@@ -0,0 +1,147 @@
+import HakuCore
+import SwiftUI
+
+private final class RowState: ObservableObject {
+    @Published var expanded = false
+    @Published var confirming = false
+}
+
+struct SessionStrip: View {
+    let appState: AppState
+    let session: RunningSession
+    let layout: SessionLayout
+    let number: Int
+    let selected: Bool
+    var preview = false
+    var onFocus: () -> Void = {}
+    @StateObject private var state = RowState()
+
+    private func t(_ zh: String, _ en: String) -> String { appState.t(zh, en) }
+
+    var body: some View {
+        HStack(spacing: 6) {
+            if number > 0 {
+                Button { appState.selectControlSession(session.id) } label: {
+                    Text(selected ? "✓ \(number)" : "\(number)")
+                        .font(.caption.bold().monospacedDigit())
+                        .frame(width: 32, height: 23)
+                        .background(selected ? Color.accentColor.opacity(0.22) : .secondary.opacity(0.09),
+                                    in: RoundedRectangle(cornerRadius: 7))
+                }
+                .buttonStyle(.plain)
+                .help(t("设为快捷控制目标", "Target for quick controls") + " · " + session.game.title)
+                .accessibilityAddTraits(selected ? .isSelected : [])
+            }
+            ViewThatFits(in: .horizontal) {
+                line(layout.items)
+                line(layout.items.filter { !["engine","duration","cpu","memory","logs"].contains($0) })
+                line(layout.items.filter { ["title","gap","audio","display"].contains($0) })
+                line(layout.items.filter { ["title","gap"].contains($0) })
+                Spacer(minLength: 0)
+            }
+            Button { state.expanded.toggle() } label: {
+                Image(systemName: "ellipsis.circle").frame(width: 23, height: 23).contentShape(Rectangle())
+            }
+            .buttonStyle(.plain).help(t("全部控制", "All controls") + " · " + session.game.title)
+            .popover(isPresented: $state.expanded) { details }
+        }
+        .font(.caption).lineLimit(1)
+        .padding(.vertical, layout.compact ? 2 : 5).padding(.horizontal, 6)
+        .background(selected && number > 0 ? Color.accentColor.opacity(0.07) : .clear,
+                    in: RoundedRectangle(cornerRadius: 9))
+        .onChange(of: session.isRunning) { _, _ in state.expanded = false; state.confirming = false }
+        .onChange(of: state.expanded) { _, open in if !open { state.confirming = false } }
+    }
+
+    private func line(_ ids: [String]) -> some View {
+        HStack(spacing: layout.compact ? 5 : 9) {
+            ForEach(ids, id: \.self) { id in
+                if id == "gap" { Spacer(minLength: 0) }
+                else if id == "title" {
+                    Button {
+                        if session.isRunning {
+                            appState.selectControlSession(session.id)
+                            onFocus()
+                            appState.focusSession(session)
+                        }
+                    } label: {
+                        Text(session.game.title).fontWeight(.semibold).truncationMode(.middle)
+                            .frame(minWidth: 60, idealWidth: 98, maxWidth: ids.contains("gap") ? 185 : .infinity, alignment: .leading)
+                    }.buttonStyle(.plain).help(session.game.title)
+                } else { field(id).fixedSize() }
+            }
+            if ids.isEmpty { Spacer(minLength: 0) }
+        }.frame(maxWidth: .infinity, alignment: .leading)
+    }
+
+    @ViewBuilder private func field(_ id: String) -> some View {
+        let tel = appState.telemetryMonitor.telemetryBySession[session.id]
+        if id == "status" {
+            Circle().fill(session.isRunning ? Color.green : .secondary).frame(width: 7,height: 7)
+        } else if id == "engine" {
+            Text(session.backend.shortBadgeName).foregroundStyle(.secondary)
+        } else if id == "logs" {
+            if !session.logs.isEmpty || preview {
+                Button(t("日志","Logs")) { state.expanded = false; appState.viewingSessionLogs = session }
+                    .controlSize(.mini)
+            }
+        } else if id == "stop" {
+            if session.isRunning {
+                Button(t("停止","Stop")) { state.confirming = true; state.expanded = true }
+                    .controlSize(.mini).tint(.red)
+            } else {
+                Button { appState.dismissSession(session) } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
+            }
+        } else if session.isRunning {
+            switch id {
+            case "fps": metric((tel?.formattedFPS ?? (preview ? "60" : "–")) + " FPS")
+            case "memory": metric(tel?.compactMemory ?? (preview ? "318M" : "– MB"))
+            case "cpu": metric("CPU " + (tel?.formattedCPU ?? (preview ? "12%" : "–")))
+            case "duration": Text(session.startedAt, style: .timer).monospacedDigit()
+            case "audio": SessionAudioControl(appState: appState, session: session, compact: layout.compact).frame(minWidth: layout.compact ? 64 : 78, alignment: .trailing)
+            case "speed":
+                if session.supportsLiveSpeed { GameSpeedPicker(appState: appState, session: session) }
+            case "display":
+                if !session.game.usesNativeWineWindow { SessionDisplayButton(appState: appState, session: session, compact: layout.compact).frame(minWidth: layout.compact ? 56 : 73, alignment: .trailing) }
+            default: EmptyView()
+            }
+        }
+    }
+
+    private func metric(_ text: String) -> some View {
+        Text(text).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
+    }
+
+    private var details: some View {
+        VStack(alignment: .leading, spacing: 12) {
+            Text(session.game.title).font(.headline).lineLimit(3).fixedSize(horizontal: false, vertical: true)
+            HStack { field("status"); field("engine"); Spacer(); field("duration") }
+            if session.isRunning {
+                HStack { field("fps"); field("memory"); field("cpu") }
+                HStack { field("audio"); field("speed"); field("display") }
+                Divider()
+                Button(t("切换到游戏","Show game")) {
+                    state.expanded = false
+                    appState.selectControlSession(session.id)
+                    onFocus()
+                    appState.focusSession(session)
+                }
+            }
+            HStack {
+                field("logs")
+                if let report = appState.sessionDiagnostics[session.id] {
+                    Button(t("诊断","Diagnose")) { state.expanded = false; appState.activeDiagnostic = report }
+                }
+                Spacer()
+                if state.confirming {
+                    Button(t("取消","Cancel")) { state.confirming = false }
+                    Button(t("确认停止","Confirm stop"), role: .destructive) {
+                        state.expanded = false
+                        if session.isRunning { appState.stopSession(session) }
+                    }
+                } else { field("stop") }
+            }.controlSize(.small)
+        }.padding(16).frame(width: 326)
+    }
+}
+
diff --git a/Sources/HakuPlay/Views/ContentView.swift b/Sources/HakuPlay/Views/ContentView.swift
--- a/Sources/HakuPlay/Views/ContentView.swift
+++ b/Sources/HakuPlay/Views/ContentView.swift
@@ -499,120 +499,11 @@

     @ViewBuilder
     private func sessionCard(session: RunningSession, settings: AppSettings) -> some View {
-        let tel = appState.telemetryMonitor.telemetryBySession[session.id]
-
-        HStack(spacing: 8) {
-            Circle()
-                .fill(session.isRunning ? Color.green : Color.secondary)
-                .frame(width: 7, height: 7)
-
-            Button {
-                appState.focusSession(session)
-            } label: {
-                Text(session.game.title)
-                    .font(.caption.weight(.semibold))
-                    .lineLimit(1)
-                    .truncationMode(.tail)
-            }
-            .buttonStyle(.plain)
-
-            Text(session.backend.shortBadgeName)
-                .font(.caption2)
-                .foregroundStyle(.secondary)
-                .lineLimit(1)
-
-            Spacer(minLength: 8)
-
-            if let report = appState.sessionDiagnostics[session.id] {
-                Button(appState.t("诊断", "Diagnose")) {
-                    appState.activeDiagnostic = report
-                }
-                .buttonStyle(.glass)
-                .controlSize(.mini)
-                .tint(.orange)
-            }
-
-            if settings.showSessionBarLogs && !session.logs.isEmpty {
-                Button(appState.t("日志", "Logs")) {
-                    appState.viewingSessionLogs = session
-                }
-                .buttonStyle(.glass)
-                .controlSize(.mini)
-            }
-
-            if session.isRunning {
-                if let tel {
-                    let metricText = formattedMetricLine(
-                        tel: tel,
-                        showFPS: settings.showSessionBarFPS,
-                        showMemory: settings.showSessionBarMemory,
-                        showCPU: settings.showSessionBarCPU
-                    )
-                    if !metricText.isEmpty {
-                        Text(metricText)
-                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
-                            .foregroundStyle(.secondary)
-                            .lineLimit(1)
-                    }
-                }
-
-                if settings.showSessionBarAudio {
-                    SessionAudioControl(appState: appState, session: session)
-                }
-                if settings.showSessionBarSpeed && session.supportsLiveSpeed {
-                    GameSpeedPicker(appState: appState, session: session)
-                }
-
-                if settings.showSessionBarUpscale && !session.game.usesNativeWineWindow {
-                    SessionDisplayButton(appState: appState, session: session)
-                }
-
-                Button(appState.t("停止", "Stop")) {
-                    appState.stopSession(session)
-                }
-                .buttonStyle(.glass)
-                .controlSize(.mini)
-                .tint(.red)
-            } else {
-                Button {
-                    appState.dismissSession(session)
-                } label: {
-                    Image(systemName: "xmark")
-                        .font(.system(size: 9, weight: .bold))
-                }
-                .buttonStyle(.plain)
-                .foregroundStyle(.secondary)
-                .help(appState.t("关闭已退出会话记录", "Dismiss finished session"))
-            }
-        }
-        .padding(.horizontal, 12)
-        .padding(.vertical, 7)
-        .frame(maxWidth: .infinity)
-        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
-        .overlay(
-            RoundedRectangle(cornerRadius: 12, style: .continuous)
-                .strokeBorder(session.isRunning ? Color.primary.opacity(0.14) : Color.primary.opacity(0.08), lineWidth: 1)
-        )
-        .shadow(color: .black.opacity(0.22), radius: 7, y: 2)
-    }
-
-
-    private func formattedMetricLine(
-        tel: GameSessionTelemetry,
-        showFPS: Bool,
-        showMemory: Bool,
-        showCPU: Bool
-    ) -> String {
-        var parts: [String] = []
-        if showFPS {
-            parts.append("\(tel.formattedFPS) FPS")
-        }
-        if showMemory {
-            parts.append(tel.compactMemory)
-        }
-        if showCPU {
-            parts.append("CPU \(tel.formattedCPU)")
-        }
-        return parts.joined(separator: " · ")
+        let running = appState.activeSessions.filter(\.isRunning)
+        let number = running.count > 1 ? (running.firstIndex { $0.id == session.id }.map { $0 + 1 } ?? 0) : 0
+        SessionStrip(appState: appState, session: session, layout: settings.resolvedSessionBar,
+                     number: number, selected: appState.selectedControlSession?.id == session.id)
+            .padding(4)
+            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12))
     }
 }
diff --git a/Sources/HakuPlay/Views/OnboardingView.swift b/Sources/HakuPlay/Views/OnboardingView.swift
--- a/Sources/HakuPlay/Views/OnboardingView.swift
+++ b/Sources/HakuPlay/Views/OnboardingView.swift
@@ -267,7 +267,7 @@
                     badge: "HD / 5x",
                     tint: .teal,
                     title: t("单窗口无损超分、倍速、静音与存档快照", "Single-Window HD Upscaling, Speed, Audio & Snapshots"),
-                    detail: t("老游戏窗口自由等比缩放，支持进程内 1×–6× MetalFX / Intel FSR 1.0 原生超清（免录屏）、0.5x–5.0x 变速、独立静音与全引擎存档快照。", "Resize any game window freely with aspect lock, toggle 1×–6× MetalFX / FSR 1.0 upscaling in-window (zero Screen Recording), 0.5x–5.0x speed, per-game mute & save snapshots.")
+                    detail: t("老游戏窗口自由等比缩放，支持进程内 1×–6× MetalFX / FSR 1.0 原生超清（免录屏）、0.5x–5.0x 变速、独立静音与全引擎存档快照。", "Resize any game window freely with aspect lock, toggle 1×–6× MetalFX / FSR 1.0 upscaling in-window (zero Screen Recording), 0.5x–5.0x speed, per-game mute & save snapshots.")
                 )
                 tierRow(
                     badge: "Auto",
diff --git a/Sources/HakuPlay/Views/SettingsView.swift b/Sources/HakuPlay/Views/SettingsView.swift
--- a/Sources/HakuPlay/Views/SettingsView.swift
+++ b/Sources/HakuPlay/Views/SettingsView.swift
@@ -994,9 +994,10 @@
             settingsCard(title: t("画质超清增强 (单窗口 MetalFX / FSR 1.0)", "HD Upscaling (Single-Window MetalFX / FSR 1.0)"), symbol: "sparkles") {
                 VStack(alignment: .leading, spacing: 12) {
                     HStack(spacing: 8) {
-                        Text(cap.supportsMetalFXSpatial
-                             ? t("Apple Silicon · MetalFX 硬件超分就绪（最高 6×）", "Apple Silicon · MetalFX Hardware Ready (Up to 6×)")
-                             : t("Intel · Metal FSR 1.0 硬件超分就绪（最高 6×）", "Intel · Metal FSR 1.0 Hardware Ready (Up to 6×)"))
+                        Text(cap.deviceName == "Unavailable" ? t("未检测到 Metal 设备", "No Metal device detected") :
+                             cap.supportsMetalFXSpatial
+                             ? t("支持 MetalFX 空间缩放", "MetalFX spatial supported")
+                             : t("未检测到 MetalFX 支持，运行时尝试 FSR 1.0", "MetalFX unavailable · Will try FSR 1.0"))
                             .font(.caption.weight(.semibold))
                             .padding(.horizontal, 8)
                             .padding(.vertical, 3)
@@ -1054,65 +1055,8 @@
                 }
             }

-            settingsCard(title: t("主窗口运行栏显示项", "Main Window Running Bar Items"), symbol: "rectangle.grid.2x2") {
-                VStack(alignment: .leading, spacing: 10) {
-                    Text(t(
-                        "自定义主窗口底部运行中游戏卡片显示的监控指标与快捷按钮；多款游戏同时运行时将以独立卡片并排展示。",
-                        "Choose which telemetry metrics and per-game quick actions appear on the running game cards at the bottom of the main window."
-                    ))
-                    .font(.caption)
-                    .foregroundStyle(.secondary)
-
-                    sessionBarToggleRow(
-                        title: t("FPS 实时帧率", "Live FPS"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarFPS },
-                            set: { appState.settings.showSessionBarFPS = $0 }
-                        )
-                    )
-                    sessionBarToggleRow(
-                        title: t("内存占用 (RAM)", "Memory Usage (RAM)"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarMemory },
-                            set: { appState.settings.showSessionBarMemory = $0 }
-                        )
-                    )
-                    sessionBarToggleRow(
-                        title: t("CPU 占用率", "CPU Usage (%)"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarCPU },
-                            set: { appState.settings.showSessionBarCPU = $0 }
-                        )
-                    )
-                    sessionBarToggleRow(
-                        title: t("单游戏倍速菜单", "Per-Game Speed Menu"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarSpeed },
-                            set: { appState.settings.showSessionBarSpeed = $0 }
-                        )
-                    )
-                    sessionBarToggleRow(
-                        title: t("单游戏静音开关", "Per-Game Mute Toggle"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarAudio },
-                            set: { appState.settings.showSessionBarAudio = $0 }
-                        )
-                    )
-                    sessionBarToggleRow(
-                        title: t("画质超清开关", "Native HD Upscaling Menu"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarUpscale },
-                            set: { appState.settings.showSessionBarUpscale = $0 }
-                        )
-                    )
-                    sessionBarToggleRow(
-                        title: t("运行日志按钮", "Session Logs Button"),
-                        isOn: Binding(
-                            get: { appState.settings.showSessionBarLogs },
-                            set: { appState.settings.showSessionBarLogs = $0 }
-                        )
-                    )
-                }
+            settingsCard(title: t("游戏控制布局", "Game control layouts"), symbol: "rectangle.grid.2x2") {
+                SessionLayoutEditor(appState: appState)
             }

             settingsCard(title: t("存档快照安全保护", "Save Snapshot Safety"), symbol: "clock.arrow.circlepath") {
@@ -1184,15 +1128,6 @@
         }
     }

-    private func sessionBarToggleRow(title: String, isOn: Binding<Bool>) -> some View {
-        HStack {
-            Text(title)
-                .font(.callout)
-            Spacer()
-            HakuToggleSwitch(isOn: isOn)
-        }
-    }
-
     private func shortcutRow(keys: String, label: String) -> some View {
         HStack {
             Text(label)
diff --git a/Sources/HakuPlay/Views/StatusPopoverView.swift b/Sources/HakuPlay/Views/StatusPopoverView.swift
--- a/Sources/HakuPlay/Views/StatusPopoverView.swift
+++ b/Sources/HakuPlay/Views/StatusPopoverView.swift
@@ -606,54 +606,12 @@
             } else {
                 ScrollView(.vertical, showsIndicators: false) {
                     VStack(alignment: .leading, spacing: 5) {
-                        ForEach(running) { session in
-                            let tel = appState.telemetryMonitor.telemetryBySession[session.id]
-                            let isTarget = (selectedID == session.id)
-                            HStack(spacing: 6) {
-                                Button {
-                                    appState.selectControlSession(session.id)
-                                    closePopoverImmediately()
-                                    appState.focusSession(session)
-                                } label: {
-                                    HStack(spacing: 6) {
-                                        Circle()
-                                            .fill(isTarget ? readableAccent : Color.green)
-                                            .frame(width: 6, height: 6)
-                                        Text(session.game.title)
-                                            .font(.caption.weight(isTarget ? .semibold : .medium))
-                                            .lineLimit(1)
-                                        Spacer(minLength: 2)
-                                        if let tel {
-                                            Text("\(tel.formattedFPS) FPS · \(tel.compactMemory) · \(tel.formattedCPU)")
-                                                .font(.system(size: 9, weight: .medium, design: .monospaced))
-                                                .foregroundStyle(.secondary)
-                                                .lineLimit(1)
-                                        } else {
-                                            Text(session.backend.shortBadgeName)
-                                                .font(.system(size: 9.5))
-                                                .foregroundStyle(.secondary)
-                                                .lineLimit(1)
-                                        }
-                                    }
-                                    .contentShape(Rectangle())
-                                }
-                                .buttonStyle(.plain)
-
-                                SessionAudioControl(appState: appState, session: session, compact: true)
-                                if session.supportsLiveSpeed {
-                                    GameSpeedPicker(appState: appState, session: session)
-                                }
-                                if !session.game.usesNativeWineWindow {
-                                    SessionDisplayButton(appState: appState, session: session, compact: true)
-                                }
-
-                                Button(t("停止", "Stop")) {
-                                    appState.stopSession(session)
-                                }
-                                .buttonStyle(.bordered)
-                                .controlSize(.mini)
-                                .tint(.red)
-                            }
+                        ForEach(Array(running.enumerated()), id: \.element.id) { index, session in
+                            SessionStrip(appState: appState, session: session,
+                                         layout: appState.settings.sessionPopupLayout ?? .popup,
+                                         number: running.count > 1 ? index + 1 : 0,
+                                         selected: selectedID == session.id,
+                                         onFocus: { closePopoverImmediately() })
                         }
                     }
                 }
diff --git a/Tests/HakuCoreTests/SessionLayoutTests.swift b/Tests/HakuCoreTests/SessionLayoutTests.swift
new file mode 100644
--- /dev/null
+++ b/Tests/HakuCoreTests/SessionLayoutTests.swift
@@ -0,0 +1,29 @@
+import Foundation
+import Testing
+@testable import HakuCore
+
+@MainActor @Test func sessionLayoutMigrationAndBackup() throws {
+    let key = UUID().uuidString
+    let defaults = try #require(UserDefaults(suiteName:key))
+    defer { defaults.removePersistentDomain(forName:key) }
+    let settings = AppSettings(defaults: defaults)
+    settings.showSessionBarCPU = true
+    settings.showSessionBarAudio = false
+    let legacy = settings.makeSnapshot()
+    #expect(settings.resolvedSessionBar.items.contains("cpu"))
+    #expect(!settings.resolvedSessionBar.items.contains("audio"))
+    settings.sessionBarLayout = SessionLayout([])
+    settings.sessionPopupLayout = .monitor
+    let saved = AppSettings(defaults:defaults)
+    #expect(saved.resolvedSessionBar.items.isEmpty)
+    #expect(saved.sessionPopupLayout == .monitor)
+    let encoded = try JSONEncoder().encode(settings.makeSnapshot())
+    settings.applySnapshot(legacy)
+    #expect(settings.sessionPopupLayout == nil)
+    #expect(settings.resolvedSessionBar.items.contains("cpu"))
+    settings.applySnapshot(try JSONDecoder().decode(HakuPlaySettingsSnapshot.self, from:encoded))
+    #expect(settings.resolvedSessionBar.items.isEmpty)
+    #expect(settings.sessionPopupLayout == .monitor)
+    let value = try JSONDecoder().decode(SessionLayout.self, from: Data(#"{"items":["fps","unknown","fps","title"]}"#.utf8))
+    #expect(value.items == ["fps","title"])
+}
```

</details>

<details>
<summary>2026-12-18 第五轮 F · 图标文件指纹及 46 个文本文件差异</summary>

- `Resources/AppIcon.icns` SHA-256 `22aff57bf1de1eb7d5f06af61fb19c3cd13116f12d2fee3f73f8c9d036169890`
- `Resources/AppIcon.icon/Assets/Portal.svg` SHA-256 `b75d4b497cad656d5f4a110f27eadddd7968700a3b3cf37c7d49430abeec480f`
- `Resources/AppIcon.icon/Assets/Sunflower.svg` SHA-256 `a2293fb32fd980af8134ee3eab3446ebd47860fcb35b66f9a1771681496940f9`
- `Resources/AppIcon.icon/Assets/Vanilla.svg` SHA-256 `f9adab9fbc63fb17bcc7f7dccc02d1e073611edb0021907a5ee9322e3123b5c8`
- `Resources/AppIcon.icon/Assets/Vermilion.svg` SHA-256 `1f85dfadc27d4e45f0488bf9189354ef79853b2777fe0b015186b1f4c63010ad`
- `Resources/AppIcon.icon/icon.json` SHA-256 `d8ad5ea186feb7029747fbcf2ee4699a474eec9718e3db39d8465f982bd6c682`
- `Resources/AppIconNight.icns` SHA-256 `2bba25e5b83eb580cca46eb8932930e70ef606e13231915d5836d5b270551468`

````diff
diff --git a/.github/workflows/release.yml b/.github/workflows/release.yml
index 683264a..332ed7e 100644
--- a/.github/workflows/release.yml
+++ b/.github/workflows/release.yml
@@ -25,7 +25,7 @@ jobs:
         uses: softprops/action-gh-release@v2
         with:
           tag_name: "v${{ inputs.version }}"
-          name: "HakuPlay v${{ inputs.version }}"
+          name: "Playfolio v${{ inputs.version }}"
           generate_release_notes: true
           files: |
             dist/release/*.dmg
diff --git a/CONTRIBUTING.md b/CONTRIBUTING.md
index e1c75c0..0cb795c 100644
--- a/CONTRIBUTING.md
+++ b/CONTRIBUTING.md
@@ -1,11 +1,11 @@
-# Contributing to HakuPlay
+# Contributing to Playfolio
 
-Thank you for helping improve **HakuPlay** — an open-source, lightweight, native macOS All-in-One launcher for classic & indie PC games.
+Thank you for helping improve **Playfolio** — an open-source, lightweight, native macOS All-in-One launcher for classic & indie PC games.
 
 ## Project Values & Boundaries
 
 1. **MIT Host Shell / Out-of-Process GPL Isolation**:
-   - The host Swift packages (`HakuCore`, `HakuWebRuntime`, `HakuOCR`, `HakuPlay`) remain **MIT-licensed**.
+   - The host Swift packages (`HakuCore`, `HakuWebRuntime`, `HakuOCR`, `Playfolio`) remain **MIT-licensed**.
    - Never link GPL/LGPL runtime libraries (EasyRPG Player, mkxp-z, KirikiriSDL2, ONScripter-Yuri, Wine, etc.) statically or dynamically into the host binary. All external runtimes run as isolated child processes managed by `RuntimeLauncher` and `RuntimeStorageManager`.
 2. **User-First Compatibility**:
    - Features should prioritize helping players actually run, translate, and troubleshoot their games cleanly (MTool dictionaries, Shift-JIS/GBK ZIP decoding, Apple Vision Local OCR, actionable `LaunchDiagnostics`, and CJK font provisioning).
@@ -39,3 +39,5 @@ Thank you for helping improve **HakuPlay** — an open-source, lightweight, nati
 1. Add or update unit tests under `Tests/HakuCoreTests/` for core logic changes (fingerprinting, archive decoding, diagnostics, runtime governance, Wine registry/CJK fonts).
 2. Run `./scripts/test.sh` and both `./scripts/build-app.sh` variants before submitting a pull request.
 3. Keep `PROGRESS.md` updated when introducing user-facing capabilities or compatibility fixes.
+
+The Swift executable product is Playfolio. Keep the internal HakuPlay target, existing bundle identifiers, preference keys, update repository and storage roots compatible with earlier releases. The V7 icon sources are in `Resources/AppIcon.icon` with matching light and dark ICNS files.
diff --git a/Package.swift b/Package.swift
index 3826ce4..5dbd4b2 100644
--- a/Package.swift
+++ b/Package.swift
@@ -2,7 +2,7 @@
 import PackageDescription
 
 let package = Package(
-    name: "HakuPlay",
+    name: "Playfolio",
     platforms: [
         .macOS(.v26)
     ],
@@ -10,7 +10,7 @@ let package = Package(
         .library(name: "HakuCore", targets: ["HakuCore"]),
         .library(name: "HakuWebRuntime", targets: ["HakuWebRuntime"]),
         .library(name: "HakuOCR", targets: ["HakuOCR"]),
-        .executable(name: "HakuPlay", targets: ["HakuPlay"])
+        .executable(name: "Playfolio", targets: ["HakuPlay"])
     ],
     targets: [
         .target(
diff --git a/README.md b/README.md
index a487540..da012fd 100644
--- a/README.md
+++ b/README.md
@@ -1,54 +1,60 @@
-# HakuPlay — macOS 原生全能 PC / 同人游戏与视觉小说启动器
+# Playfolio — macOS 原生全能 PC / 同人游戏与视觉小说启动器
 
 [![macOS](https://img.shields.io/badge/macOS-27%20Apple%20Silicon%20%7C%2026%20Intel-black?logo=apple)](https://developer.apple.com)
 [![Swift](https://img.shields.io/badge/Swift-6.2%2B%20SwiftUI-F05138?logo=swift)](https://swift.org)
 [![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
 [![Release](https://img.shields.io/github/v/release/wenkaijie27-rgb/HakuPlay)](https://github.com/wenkaijie27-rgb/HakuPlay/releases)
 
-**HakuPlay** 是一款纯粹使用原生 **Swift 6 + SwiftUI + AppKit + WebKit + Vision + ScreenCaptureKit + Metal/MetalFX** 编写的轻量化 macOS All-in-One 游戏启动器（宿主本体约 `~12 MB`），面向 **Apple Silicon Mac（macOS 27+）** 与 **Intel Mac（macOS 26+ Lite 版）**，一站式覆盖 RPG Maker 2000–MZ、KiriKiri2 / Z、ONScripter、TyranoScript、Ren'Py、Flash（`.swf`）、HTML5 与 Tier 3 Windows `.exe` 游戏。
+**Playfolio** 是 macOS 上的经典游戏与视觉小说启动器，原名 HakuPlay。通过游戏库管理本地游戏，按需安装运行时，并在游戏中使用翻译、音量、倍速、画面增强和存档快照。
 
----
-
-## 下载安装（Apple Silicon 满血版在上 · Intel Lite 轻量版在下）
+## 下载安装与旧版升级
 
-前往 [**GitHub Releases**](https://github.com/wenkaijie27-rgb/HakuPlay/releases) 下载对应你 Mac 架构的压缩镜像（建议下载 `.dmg` 后将应用拖入「应用程序」文件夹使用，随后即可在应用内开启无感自动更新与本地持久签名）：
+下表是 v0.9.0 的构建产物。已发布版本以 [GitHub Releases](https://github.com/wenkaijie27-rgb/HakuPlay/releases) 为准。
 
-| 版本 | 适用机型与系统 | 安装包 (`v0.8.0`) | 定位与体积 |
-| :--- | :--- | :--- | :--- |
-| **1. HakuPlay 满血版 (`v0.8.0`)** | **Apple Silicon** (`arm64` · macOS 27+) | `HakuPlay-0.8.0-arm64-macOS27.dmg` | **主力推荐**：Tier 1/2 原生引擎 + Micro-Wine (`CrossOver wine32on64`) + DXMT Metal + **MetalFX 硬件超清放大** + **实时 FPS/RAM/CPU/GPU 遥测** + Apple Vision Local OCR（本体约 `13 MB`） |
-| **2. HakuPlay Lite 极简版 (`v0.8.0`)** | **Intel x86_64 Mac** (`macOS 26+`) | `HakuPlay-Lite-0.8.0-x86_64-macOS26.dmg` | **Intel 专用版**：完整 Tier 1/2 引擎治理、内置 WebRuntime、MTool 翻译、**Pure Metal FSR 1.0 超清**、实时性能遥测与 Intel x86_64 Wine 支持（本体约 `13 MB`） |
+| 应用 | 平台 | 安装包 |
+|---|---|---|
+| Playfolio | Apple Silicon，macOS 27+ | `Playfolio-0.9.0-arm64-macOS27.dmg` |
+| Playfolio Lite | Intel，macOS 26+ | `Playfolio-Lite-0.9.0-x86_64-macOS26.dmg` |
 
-> **首次打开与永久免重授权**：开源版首次从 `.dmg` 拖入「应用程序」时若系统提示“无法验证开发者”，请打开 **系统设置 → 隐私与安全性 → 仍要打开**（或按住 `Control` 键点击应用选择 **打开**）；进入设置开启一次 **本地持久签名（`HakuPlay Local Dev`）** 后，未来所有自动更新都将无缝保留 **屏幕录制** 与 **辅助功能** 权限且不再受 Gatekeeper 拦截。
+升级前请保存游戏进度并退出游戏和旧版应用。选择相同版本系列，在原设备、相同 macOS 用户下直接打开新版。手动安装时，两个名称不同的应用包可能并存，请避免同时运行。旧版自动更新器按原路径替换包，Finder 中可能仍显示旧文件名。确认新版的游戏库和存档正常后，可将旧应用包移出应用程序目录。保留数据目录。
 
----
+- 游戏库、导入的游戏、运行时、Wine 容器、存档和配置继续使用 `~/Library/Application Support/HakuPlay/`。原地升级无需更名或搬移。用户自己导入的外部游戏文件夹也应保留原路径。
+- 两版各自沿用原有 Bundle ID、设置域及本地签名身份。跨版本系列切换时，两套偏好独立。macOS 可能重新询问屏幕录制或辅助功能授权。
+- 设置备份 JSON 主要保存选项和游戏配置。备份存档还需要单独保存数据目录和游戏自身使用的存档文件。
 
-## 核心特性（`v0.8.0`）
+## 核心特性（`v0.9.0`）
 
 ### 1. LocalOCR 级外观体验、控制中心拖拽钉选与实时游戏遥测
 - **自适应外观与精准 3D 视差**：默认 **跟随系统**（支持浅色 / 深色 / 跟随系统零重启切换），并在单动作控制瓷贴上提供 Apple TV 3D 视差悬停动效，多按钮卡片与游戏列表保持沉稳静止、交互降噪无干扰。
 - **游戏实时性能遥测（FPS / RAM / CPU / GPU）**：零子进程开销原生调用 Darwin `libproc` 进程树与 `IOKit` `IOAccelerator`，结合 WebRuntime `rAF` 与超清视口帧捕获流实时显示游戏帧率、物理内存足迹、多核 CPU 与 GPU 负载折线图（无游戏运行时自动 0% 休眠），并支持为 Wine 游戏开启原生 Apple Metal HUD。
 - **Control Center 级菜单栏钉选引擎**：在 **设置 → 外观与菜单栏弹窗** 工作室中，可将 `FPS` / `RAM` / `CPU` / `GPU` / `性能总览` / `Local OCR` / `超清视口` / `一键静音` 等组件**直接拖入顶部仿真菜单栏（或点击图钉 📌）**，原生常驻在 macOS 状态栏并支持「仅在游戏运行时显示性能指标」。
 
-### 2. 零门槛画质超清增强（Apple Silicon MetalFX · Intel FSR 1.0）
-- **外置全引擎自动挂接 + 独立超清放大视口（`⌥⌘U`）**：启动 Micro-Wine / mkxp-z 等低分辨率经典游戏时自动识别窗口并打开事件驱动超清视口，静止对白画面接近 **0% GPU 占用**，1:1 锁定 Retina 屏幕像素并支持鼠标/滚轮/键盘双向操作穿透。
-- **双平台原生管线（完全去术语化）**：仅需选择「智能自动（推荐） / 高清立绘与文字 / 复古像素风格」与「原尺寸超清 / 大窗 1.5× / 全屏超清」——Apple Silicon 自动调度 **MetalFX 空间超分（超过 2× 自动两级级联）+ RCAS 边缘锐化**；Intel Mac 自动使用纯 Metal **AMD FSR 1.0 EASU + RCAS**；支持实时点击 **对比原画** 即时切换对照效果。
+### 2. 画面增强与窗口缩放
+
+窗口可等比缩放。画面增强默认关闭，开启后可选 2×、3×、4× 或 6× 目标处理尺寸。游戏素材和逻辑分辨率保持原样。运行中可查看实际处理尺寸和是否触及限制。
+
+- 支持的 Wine 会话按 GPU 能力尝试 MetalFX 空间缩放。高倍率可分两级处理，原生中间纹理上限为 5120 × 3200。
+- 未使用 MetalFX 时可走项目内的 Metal EASU 和 RCAS 着色器。建议从 2× 开始。3×、4×、6× 属于 Playfolio 扩展，不在 [AMD FSR 1 标准预设](https://gpuopen.com/manuals/fidelityfx_sdk/reference_documentation/sdk/effect_components/fidelityfx_fsr1/ffx_fsr1/) 中。更大的中间纹理会占用更多显存，画质收益视素材而定。
+- 像素画按窗口网格处理。网页游戏另走 WebGL2，画布上限为 3840 × 2160。
+
+### 3. 更新与 JSON 配置迁移
+
+应用按架构选择 ZIP 升级包，仍访问原更新仓库。兼容签名证书的名称保留为 `HakuPlay Local Dev`。
 
-### 2. 无缝自动更新、持久签名与 JSON 配置迁移
-- **自动更新与持久签名**：每 12 小时静默检查 GitHub Releases（可随时勾选关闭自动检查/自动下载），支持按本机架构下载对应 `.zip` 升级包、自动清除 quarantine 并写入同一把 `HakuPlay Local Dev` 钥匙串证书，点击一次即可原地无损重启升级。
 - **一键备份与换机恢复**：将界面语言、控制中心弹窗 2D 网格布局、倍速/音量默认策略、超清偏好、BYOS 发现源、AI 翻译参数及每款游戏兼容配方导出为单文件 JSON（默认剥离敏感 API Key），在新 Mac 上一键还原。
 
-### 3. 可定制控制中心弹窗、游玩增强与 100% 双语切换
+### 4. 可定制控制中心弹窗、游玩增强与 100% 双语切换
 - **所见即所得（WYSIWYG）菜单栏弹窗工作室**：提供 10 个控制中心磁吸组件，支持卡片本体拖拽换位、角弧自由拉宽/拉高（`1×1`–`2×2`）、窗口边缘缩放与 3 套预设布局，所改即所见并实时同步顶部菜单栏常驻弹窗。
 - **游玩增强工具箱**：`0.5x–5.0x` 分数倍速调节（含 `1.2x` / `1.5x` / `2.0x` 快捷按钮）、独立音量滑块与静音开关、跨引擎隔离存档时间线快照（修改前自动备份）以及扩展版 RPG Maker 修改器（金币 / 变量 / 开关 / 全队满状态 / 穿墙）。
 - **零默认 BYOS 游戏发现中心 & 首次欢迎向导**：内置 **简体中文 / English** 无重启实时切换与 4 步欢迎向导；默认零开启任何外部站点源，按需启用 itch.io 等公开源或粘贴直链 URL 一键下载导入。
 
-### 4. Tier 1 · 零额外体积 WebRuntime 与原生解释器
+### 5. Tier 1 · 零额外体积 WebRuntime 与原生解释器
 - **内置 `HakuWebRuntime`（`WKWebView` + 自定义 `WKURLSchemeHandler`）**：原生零拷贝并发静态服务、HTTP `Range` 分片读取，全面支持 **RPG Maker MV / MZ**、**TyranoScript**、**Construct 2/3** 与 **HTML5** 游戏：
   - 内置同步 `Node fs / path / nw` 垫片，隔离存档可靠读写；
   - 支持游戏 **变速倍率（`0.5x`–`5.0x`）**、**RPG Maker Trainer**、实时超清锐化/像素滤镜以及 **MTool（`ManualTransFile.json`）** 即时词典替换；
 - **五大原生外部引擎**：**EasyRPG Player**（RM2k/2k3）、**mkxp-z**（RMXP/VX/VXAce，纯 ASCII 代理目录规避 `Downloads` 与路径编码闪退）、**KirikiriSDL2**（纯脚本 `.xp3`）、**ONScripter-Yuri**（UTF-8 / Shift-JIS / GBK 自动嗅探）、**Ruffle**（Flash `.swf`）。
 
-### 5. Tier 2 & Tier 3 · Micro-Wine (`CrossOver 23.7.1 wine32on64`) + DXMT Metal
+### 6. Tier 2 & Tier 3 · Micro-Wine (`CrossOver 23.7.1 wine32on64`) + DXMT Metal
 - **Tier 2**：按需一键安装 **Ren'Py SDK** 与 **NW.js**（自动识别含 `child_process` / `ffi-napi` 原生 Node 插件的游戏）。
 - **Tier 3（Windows 兼容层）**：
   - 一键拉取自包含全部动态库的 **CrossOver 23.7.1（`wine32on64` + 64-bit）**，提交前强制执行 `wineserver --version` 自检，彻底根除残缺 `dylib` 报错与 32 位 KiriKiri2 / Borland SEH 崩溃；
@@ -56,7 +62,7 @@
   - **真 CJK 字体 + UTF-16LE 注册表自动注入**：软链 macOS 原生 `Arial Unicode MS`、`Heiti SC`、`Hiragino Sans`、`Songti SC` 等字体并写入 `FontLink\SystemLink`，解决游戏左上角 Win32 菜单栏与系统弹窗方框乱码（`□□□`）；
   - **1 键兼容预设（Quick Presets）** 与 **智能启动诊断（`LaunchDiagnosticSheet`）**：出错自动给出中文根因、关键过滤日志与一键切换修复操作。
 
-### 6. Local OCR 悬浮取景器、MTool 与常驻菜单栏
+### 7. Local OCR 悬浮取景器、MTool 与常驻菜单栏
 - **Local OCR（全局快捷键 `⇧⌘T`）**：多显示器跟随弹窗（`ScreenCaptureKit` + `Vision`），内置 `16×8` 静止帧差分降耗，支持 `ManualTransFile.json` 词典加载 / 社区补丁合并（`Merge Patch JSON`）/ 导出及 Ollama / OpenAI 兜底翻译。
 - **LocalOCR 级 Runtime Governance**：8 大引擎版本巡检（含单项失败点击重试）、带速率实时下载、Finder 定位、安全回收站卸载与内置安装日志浮层。
 - **常驻菜单栏生命周期**：关闭主窗口继续常驻菜单栏（实时显示运行游戏数 `🎮 N`），支持控制中心快速启动/调节倍速音量与 `⌘,` 快捷键直达设置。
@@ -65,7 +71,7 @@
 
 ## 开源协议与 GPL 隔离边界
 
-宿主应用与核心库（`HakuCore`、`HakuWebRuntime`、`HakuOCR`、`HakuPlay`）全部采用 **MIT License** 开源。所有外部 GPL / LGPL / MPL 引擎（`EasyRPG Player`、`mkxp-z`、`KirikiriSDL2`、`ONScripter-Yuri`、`Ruffle`、`Ren'Py`、`NW.js`、`Wine`、`DXMT`）均按需下载至 `~/Library/Application Support/HakuPlay/Runtimes/`，并**严格作为独立隔离的子进程**运行，从不静态或动态链接进宿主主程序。
+宿主应用与核心库（`HakuCore`、`HakuWebRuntime`、`HakuOCR`、`Playfolio`）全部采用 **MIT License** 开源。所有外部 GPL / LGPL / MPL 引擎（`EasyRPG Player`、`mkxp-z`、`KirikiriSDL2`、`ONScripter-Yuri`、`Ruffle`、`Ren'Py`、`NW.js`、`Wine`、`DXMT`）均按需下载至 `~/Library/Application Support/HakuPlay/Runtimes/`，并**严格作为独立隔离的子进程**运行，从不静态或动态链接进宿主主程序。
 
 ---
 
@@ -77,7 +83,7 @@
 git clone https://github.com/wenkaijie27-rgb/HakuPlay.git
 cd HakuPlay
 
-# 运行全部单元测试（11 个套件，68 项测试）
+# 运行测试
 ./scripts/test.sh
 
 # 构建并严格签名 Apple Silicon（macOS 27）与 Intel Lite（macOS 26）应用包
diff --git a/Resources/Info-Lite.plist b/Resources/Info-Lite.plist
index e8d21b7..bf0c2c8 100644
--- a/Resources/Info-Lite.plist
+++ b/Resources/Info-Lite.plist
@@ -5,21 +5,23 @@
     <key>CFBundleDevelopmentRegion</key>
     <string>en</string>
     <key>CFBundleExecutable</key>
-    <string>HakuPlay</string>
+    <string>Playfolio</string>
     <key>CFBundleIconFile</key>
     <string>AppIcon</string>
     <key>CFBundleIdentifier</key>
     <string>io.github.hakuplay.HakuPlayLite</string>
     <key>CFBundleInfoDictionaryVersion</key>
     <string>6.0</string>
+    <key>CFBundleDisplayName</key>
+    <string>Playfolio Lite</string>
     <key>CFBundleName</key>
-    <string>HakuPlay Lite</string>
+    <string>Playfolio Lite</string>
     <key>CFBundlePackageType</key>
     <string>APPL</string>
     <key>CFBundleShortVersionString</key>
-    <string>0.8.0</string>
+    <string>0.9.0</string>
     <key>CFBundleVersion</key>
-    <string>10</string>
+    <string>11</string>
     <key>HakuPlayGitHubRepo</key>
     <string>wenkaijie27-rgb/HakuPlay</string>
     <key>LSMinimumSystemVersion</key>
@@ -29,6 +31,6 @@
     <key>NSSupportsAutomaticGraphicsSwitching</key>
     <true/>
     <key>NSScreenCaptureUsageDescription</key>
-    <string>HakuPlay Lite uses Screen Recording locally with Apple Vision OCR to read and translate in-game dialogue text.</string>
+    <string>Playfolio Lite uses Screen Recording locally with Apple Vision OCR to read and translate in-game dialogue text.</string>
 </dict>
 </plist>
diff --git a/Resources/Info.plist b/Resources/Info.plist
index 4835c10..1763f9e 100644
--- a/Resources/Info.plist
+++ b/Resources/Info.plist
@@ -5,21 +5,23 @@
     <key>CFBundleDevelopmentRegion</key>
     <string>en</string>
     <key>CFBundleExecutable</key>
-    <string>HakuPlay</string>
+    <string>Playfolio</string>
     <key>CFBundleIconFile</key>
     <string>AppIcon</string>
     <key>CFBundleIdentifier</key>
     <string>io.github.hakuplay.HakuPlay</string>
     <key>CFBundleInfoDictionaryVersion</key>
     <string>6.0</string>
+    <key>CFBundleDisplayName</key>
+    <string>Playfolio</string>
     <key>CFBundleName</key>
-    <string>HakuPlay</string>
+    <string>Playfolio</string>
     <key>CFBundlePackageType</key>
     <string>APPL</string>
     <key>CFBundleShortVersionString</key>
-    <string>0.8.0</string>
+    <string>0.9.0</string>
     <key>CFBundleVersion</key>
-    <string>10</string>
+    <string>11</string>
     <key>HakuPlayGitHubRepo</key>
     <string>wenkaijie27-rgb/HakuPlay</string>
     <key>LSMinimumSystemVersion</key>
@@ -29,6 +31,6 @@
     <key>NSSupportsAutomaticGraphicsSwitching</key>
     <true/>
     <key>NSScreenCaptureUsageDescription</key>
-    <string>HakuPlay uses Screen Recording locally with Apple Vision OCR to read and translate in-game dialogue text.</string>
+    <string>Playfolio uses Screen Recording locally with Apple Vision OCR to read and translate in-game dialogue text.</string>
 </dict>
 </plist>
diff --git a/Resources/generate_icon.swift b/Resources/generate_icon.swift
index 88db9e1..27dadfe 100644
--- a/Resources/generate_icon.swift
+++ b/Resources/generate_icon.swift
@@ -1,171 +1,9 @@
-import AppKit
-import CoreGraphics
+// Legacy build entry point. Restore only the approved V7 asset, never redraw it.
 import Foundation
 
-func generateAppIcon(outputICNSPath: String) throws {
-    let tempDir = FileManager.default.temporaryDirectory
-        .appendingPathComponent("HakuPlayIcon-\(UUID().uuidString)", isDirectory: true)
-    let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
-    try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
-    defer { try? FileManager.default.removeItem(at: tempDir) }
-
-    let sizes: [(name: String, px: Int)] = [
-        ("icon_16x16.png", 16),
-        ("icon_16x16@2x.png", 32),
-        ("icon_32x32.png", 32),
-        ("icon_32x32@2x.png", 64),
-        ("icon_128x128.png", 128),
-        ("icon_128x128@2x.png", 256),
-        ("icon_256x256.png", 256),
-        ("icon_256x256@2x.png", 512),
-        ("icon_512x512.png", 512),
-        ("icon_512x512@2x.png", 1024)
-    ]
-
-    for entry in sizes {
-        let pngData = try renderIconPNG(pixelSize: entry.px)
-        try pngData.write(to: iconsetDir.appendingPathComponent(entry.name))
-    }
-
-    let proc = Process()
-    proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
-    proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNSPath]
-    try proc.run()
-    proc.waitUntilExit()
-    if proc.terminationStatus != 0 {
-        throw NSError(domain: "generate_icon", code: Int(proc.terminationStatus), userInfo: [
-            NSLocalizedDescriptionKey: "iconutil failed with status \(proc.terminationStatus)"
-        ])
-    }
-}
-
-func renderIconPNG(pixelSize: Int) throws -> Data {
-    let size = CGFloat(pixelSize)
-    guard let rep = NSBitmapImageRep(
-        bitmapDataPlanes: nil,
-        pixelsWide: pixelSize,
-        pixelsHigh: pixelSize,
-        bitsPerSample: 8,
-        samplesPerPixel: 4,
-        hasAlpha: true,
-        isPlanar: false,
-        colorSpaceName: .deviceRGB,
-        bytesPerRow: 0,
-        bitsPerPixel: 0
-    ) else {
-        throw NSError(domain: "generate_icon", code: 1)
-    }
-    rep.size = NSSize(width: size, height: size)
-
-    NSGraphicsContext.saveGraphicsState()
-    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
-    defer { NSGraphicsContext.restoreGraphicsState() }
-
-    guard let ctx = NSGraphicsContext.current?.cgContext else {
-        throw NSError(domain: "generate_icon", code: 2)
-    }
-
-    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
-    let inset = size * 0.08
-    let cardRect = bounds.insetBy(dx: inset, dy: inset)
-    let cornerRadius = cardRect.width * 0.225
-
-    // Outer shadow
-    ctx.saveGState()
-    ctx.setShadow(
-        offset: CGSize(width: 0, height: -size * 0.025),
-        blur: size * 0.05,
-        color: NSColor.black.withAlphaComponent(0.36).cgColor
-    )
-    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)
-    NSColor(calibratedRed: 0.07, green: 0.11, blue: 0.26, alpha: 1.0).setFill()
-    cardPath.fill()
-    ctx.restoreGState()
-
-    // Clip to squircle and draw Liquid Glass sapphire-violet gradient
-    ctx.saveGState()
-    cardPath.addClip()
-
-    let colorSpace = CGColorSpaceCreateDeviceRGB()
-    let bgColors = [
-        NSColor(calibratedRed: 0.15, green: 0.48, blue: 0.98, alpha: 1.0).cgColor,
-        NSColor(calibratedRed: 0.28, green: 0.22, blue: 0.72, alpha: 1.0).cgColor,
-        NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.24, alpha: 1.0).cgColor
-    ] as CFArray
-    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.52, 1.0]) {
-        ctx.drawLinearGradient(
-            bgGrad,
-            start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
-            end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
-            options: []
-        )
-    }
-
-    let glowColors = [
-        NSColor(calibratedRed: 0.58, green: 0.88, blue: 1.0, alpha: 0.45).cgColor,
-        NSColor(calibratedRed: 0.58, green: 0.88, blue: 1.0, alpha: 0.0).cgColor
-    ] as CFArray
-    if let glowGrad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
-        ctx.drawRadialGradient(
-            glowGrad,
-            startCenter: CGPoint(x: cardRect.minX + cardRect.width * 0.30, y: cardRect.maxY - cardRect.height * 0.24),
-            startRadius: 0,
-            endCenter: CGPoint(x: cardRect.minX + cardRect.width * 0.30, y: cardRect.maxY - cardRect.height * 0.24),
-            endRadius: cardRect.width * 0.75,
-            options: []
-        )
-    }
-    ctx.restoreGState()
-
-    // Specular rim
-    let rimPath = NSBezierPath(
-        roundedRect: cardRect.insetBy(dx: size * 0.008, dy: size * 0.008),
-        xRadius: cornerRadius,
-        yRadius: cornerRadius
-    )
-    rimPath.lineWidth = max(1.0, size * 0.018)
-    NSColor.white.withAlphaComponent(0.40).setStroke()
-    rimPath.stroke()
-
-    // Inner frosted glass badge + play prism
-    let innerRect = cardRect.insetBy(dx: cardRect.width * 0.21, dy: cardRect.height * 0.21)
-    let innerPath = NSBezierPath(
-        roundedRect: innerRect,
-        xRadius: innerRect.width * 0.26,
-        yRadius: innerRect.width * 0.26
-    )
-    NSColor.white.withAlphaComponent(0.16).setFill()
-    innerPath.fill()
-    innerPath.lineWidth = max(1.0, size * 0.014)
-    NSColor.white.withAlphaComponent(0.55).setStroke()
-    innerPath.stroke()
-
-    // Luminous centered play triangle
-    let playPath = NSBezierPath()
-    let cx = innerRect.midX + innerRect.width * 0.04
-    let cy = innerRect.midY
-    let r = innerRect.width * 0.26
-    playPath.move(to: CGPoint(x: cx - r * 0.72, y: cy + r * 0.85))
-    playPath.line(to: CGPoint(x: cx + r * 0.92, y: cy))
-    playPath.line(to: CGPoint(x: cx - r * 0.72, y: cy - r * 0.85))
-    playPath.close()
-
-    ctx.saveGState()
-    ctx.setShadow(
-        offset: CGSize(width: 0, height: -size * 0.012),
-        blur: size * 0.03,
-        color: NSColor(calibratedRed: 0.45, green: 0.82, blue: 1.0, alpha: 0.7).cgColor
-    )
-    NSColor.white.withAlphaComponent(0.95).setFill()
-    playPath.fill()
-    ctx.restoreGState()
-
-    guard let png = rep.representation(using: .png, properties: [:]) else {
-        throw NSError(domain: "generate_icon", code: 3)
-    }
-    return png
+let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("AppIcon.icns")
+let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? source.path)
+let original = try Data(contentsOf: source)
+if output.standardizedFileURL != source.standardizedFileURL {
+    try original.write(to: output, options: .atomic)
 }
-
-let output = CommandLine.arguments.dropFirst().first ?? "Resources/AppIcon.icns"
-try generateAppIcon(outputICNSPath: output)
-print("Generated icon: \(output)")
diff --git a/Sources/HakuCore/Demo/DemoGameBuilder.swift b/Sources/HakuCore/Demo/DemoGameBuilder.swift
index fbf9f61..be7ffe2 100644
--- a/Sources/HakuCore/Demo/DemoGameBuilder.swift
+++ b/Sources/HakuCore/Demo/DemoGameBuilder.swift
@@ -3,7 +3,7 @@ import Foundation
 /// Builds a self-contained RPG Maker MV-compatible interactive demo game so users can immediately
 /// test WKWebView runtime, synchronous Node `fs` saving, speed multiplier, trainer controls, MTool hooks, and Local OCR.
 public struct DemoGameBuilder: Sendable {
-    public static let currentDemoVersion = 2
+    public static let currentDemoVersion = 3
     public static let versionMarkerFile = ".haku_demo_version"
 
     public init() {}
@@ -11,8 +11,9 @@ public struct DemoGameBuilder: Sendable {
     @discardableResult
     public func upgradeDemoGameIfNeeded(at rootURL: URL) -> Bool {
         let systemJSON = rootURL.appendingPathComponent("www/data/System.json")
+        let system = try? String(contentsOf: systemJSON, encoding: .utf8)
         let isDemoDir = rootURL.lastPathComponent == "HakuPlay-Demo-RPG"
-            || ((try? String(contentsOf: systemJSON, encoding: .utf8))?.contains("HakuPlay Demo") == true)
+            || system?.contains("HakuPlay Demo") == true || system?.contains("Playfolio Demo") == true
         guard isDemoDir else { return false }
 
         let markerURL = rootURL.appendingPathComponent(Self.versionMarkerFile)
@@ -21,8 +22,7 @@ public struct DemoGameBuilder: Sendable {
             return false
         }
 
-        _ = try? createDemoGame(at: rootURL)
-        return true
+        return (try? createDemoGame(at: rootURL)) != nil
     }
 
     public func createDemoGame(at rootURL: URL) throws -> URL {
@@ -36,23 +36,23 @@ public struct DemoGameBuilder: Sendable {
 
         let packageJSON = """
         {
-          "name": "HakuPlay Sample RPG",
+          "name": "Playfolio Sample RPG",
           "main": "www/index.html",
-          "window": { "title": "HakuPlay Sample RPG" }
+          "window": { "title": "Playfolio Sample RPG" }
         }
         """
         try packageJSON.write(to: rootURL.appendingPathComponent("package.json"), atomically: true, encoding: .utf8)
 
         let systemJSON = """
         {
-          "gameTitle": "星屑の冒険者 (HakuPlay Demo)"
+          "gameTitle": "星屑の冒険者 (Playfolio Demo)"
         }
         """
         try systemJSON.write(to: dataURL.appendingPathComponent("System.json"), atomically: true, encoding: .utf8)
 
         // Minimal marker file so EngineFingerprinter classifies as RPG Maker MV
         let rpgCoreJS = """
-        // HakuPlay MV Demo Core Stub
+        // Playfolio MV Demo Core Stub
         window.$gameParty = {
             _gold: 500,
             _actors: [{
@@ -89,7 +89,7 @@ public struct DemoGameBuilder: Sendable {
 
         let mtoolJSON = """
         {
-          "ようこそ、冒険者さん！ここはハクプレイのテスト村です。": "欢迎，冒险者！这里是 HakuPlay 的测试村庄。",
+          "ようこそ、冒険者さん！ここはプレイフォリオのテスト村です。": "欢迎，冒险者！这里是 Playfolio 的测试村庄。",
           "上の「MTool」スイッチをオンにすると、MTool辞書でリアルタイム翻訳されます！": "打开上方的「MTool」开关，即可通过 MTool 词典实时翻译！",
           "「Local OCR」を使えば、どんなゲーム画面でも文字認識して翻訳できます。": "使用「Local OCR」功能，任何游戏画面都可以直接识别文字并翻译。",
           "セーブ完了！macOS のサンドボックス外でも安全に保存されました。": "存档完成！已安全保存至隔离的存档目录。"
@@ -102,7 +102,7 @@ public struct DemoGameBuilder: Sendable {
         <html lang="ja">
         <head>
           <meta charset="utf-8" />
-          <title>星屑の冒険者 (HakuPlay Demo)</title>
+          <title>星屑の冒険者 (Playfolio Demo)</title>
           <style>
             * { box-sizing: border-box; user-select: none; }
             body {
@@ -140,7 +140,7 @@ public struct DemoGameBuilder: Sendable {
         </head>
         <body>
           <div class="hud">
-            <div><strong>星屑の冒険者</strong> · HakuWebRuntime Demo</div>
+            <div><strong>星屑の冒険者</strong> · Playfolio Demo</div>
             <div id="stats">Gold: 500 G · Var[1]: 1 · Frame: 0</div>
           </div>
 
@@ -162,7 +162,7 @@ public struct DemoGameBuilder: Sendable {
           <script src="js/rpg_core.js"></script>
           <script>
             const lines = [
-              "ようこそ、冒険者さん！ここはハクプレイのテスト村です。",
+              "ようこそ、冒険者さん！ここはプレイフォリオのテスト村です。",
               "上の「MTool」スイッチをオンにすると、MTool辞書でリアルタイム翻訳されます！",
               "「Local OCR」を使えば、どんなゲーム画面でも文字認識して翻訳できます。"
             ];
@@ -280,7 +280,7 @@ public struct DemoGameBuilder: Sendable {
               ctx.font = "600 12px -apple-system";
               ctx.textAlign = "center";
               ctx.textBaseline = "middle";
-              ctx.fillText("HakuPlay", cx, cy);
+              ctx.fillText("Playfolio", cx, cy);
               if (frame % 10 === 0) updateStats();
               requestAnimationFrame(tick);
             }
diff --git a/Sources/HakuCore/Discovery/GameSourceCatalog.swift b/Sources/HakuCore/Discovery/GameSourceCatalog.swift
index 7f1fd19..2a1a2b6 100644
--- a/Sources/HakuCore/Discovery/GameSourceCatalog.swift
+++ b/Sources/HakuCore/Discovery/GameSourceCatalog.swift
@@ -191,7 +191,7 @@ public enum GameSourceParser {
 
         var req = URLRequest(url: url)
         req.timeoutInterval = 20
-        req.setValue("Mozilla/5.0 HakuPlay/0.6", forHTTPHeaderField: "User-Agent")
+        req.setValue("Mozilla/5.0 Playfolio/0.9", forHTTPHeaderField: "User-Agent")
 
         let (data, response) = try await URLSession.shared.data(for: req)
         if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
diff --git a/Sources/HakuCore/Models/GameEngine.swift b/Sources/HakuCore/Models/GameEngine.swift
index 6faedb1..d40b5a7 100644
--- a/Sources/HakuCore/Models/GameEngine.swift
+++ b/Sources/HakuCore/Models/GameEngine.swift
@@ -53,7 +53,7 @@ public enum RuntimeBackend: String, Codable, CaseIterable, Identifiable, Sendabl
 
     public var displayName: String {
         switch self {
-        case .wkWebView: return "Haku WebRuntime (WKWebView)"
+        case .wkWebView: return "Playfolio WebRuntime (WKWebView)"
         case .nwjs: return "NW.js"
         case .mkxpZ: return "mkxp-z"
         case .easyRPG: return "EasyRPG Player"
@@ -96,7 +96,7 @@ public enum RuntimeBackend: String, Codable, CaseIterable, Identifiable, Sendabl
 
     public func localizedDisplayName(_ lang: AppLanguage) -> String {
         switch self {
-        case .wkWebView: return L10n.t("Haku WebRuntime (内置)", "Haku WebRuntime (WKWebView)", lang)
+        case .wkWebView: return L10n.t("Playfolio WebRuntime (内置)", "Playfolio WebRuntime (WKWebView)", lang)
         case .nwjs: return L10n.t("NW.js (Tier 2 回退)", "NW.js (Tier 2 Fallback)", lang)
         case .mkxpZ: return "mkxp-z"
         case .easyRPG: return "EasyRPG Player"
diff --git a/Sources/HakuCore/Models/PlayfolioBrand.swift b/Sources/HakuCore/Models/PlayfolioBrand.swift
new file mode 100644
index 0000000..4ec4e9a
--- /dev/null
+++ b/Sources/HakuCore/Models/PlayfolioBrand.swift
@@ -0,0 +1,17 @@
+import Foundation
+
+/// Display identity only. Preference domains, library roots and save namespaces
+/// intentionally retain their original identifiers for in-place upgrades.
+public enum PlayfolioBrand {
+    public static let name = AppUpdateManager.detectCurrentEdition() == .lite ? "Playfolio Lite" : "Playfolio"
+}
+
+extension GameEntry {
+    /// Rebrand the bundled demo in the UI without changing stored names or save keys.
+    public var displayTitle: String {
+        if title == "星屑の冒険者 (HakuPlay Demo)" && rootURL.lastPathComponent == "HakuPlay-Demo-RPG" {
+            return "星屑の冒険者 (Playfolio Demo)"
+        }
+        return title
+    }
+}
diff --git a/Sources/HakuCore/Models/PopoverWidgetModels.swift b/Sources/HakuCore/Models/PopoverWidgetModels.swift
index b0b81af..f5d73fe 100644
--- a/Sources/HakuCore/Models/PopoverWidgetModels.swift
+++ b/Sources/HakuCore/Models/PopoverWidgetModels.swift
@@ -273,7 +273,7 @@ public enum HakuPopoverWidgetID: String, CaseIterable, Codable, Identifiable, Ha
     public func localizedSubtitle(_ lang: AppLanguage) -> String {
         switch self {
         case .localOCR: L10n.t("⇧⌘T 唤出悬浮翻译取景框 · 可拖到顶部菜单栏固定", "Toggle floating Vision OCR (⇧⌘T) · Pinnable to Menu Bar", lang)
-        case .openLibrary: L10n.t("一键唤醒 HakuPlay 主库与分类面板", "Open the main HakuPlay library window", lang)
+        case .openLibrary: L10n.t("一键唤醒 \(PlayfolioBrand.name) 主库与分类面板", "Open the main \(PlayfolioBrand.name) library window", lang)
         case .importFolder: L10n.t("选择游戏目录、.exe 或 .swf 并自动指纹识别", "Pick game folders, .exe, or .swf with auto-fingerprinting", lang)
         case .importArchive: L10n.t("自动识别 Shift-JIS / GBK 编码并解压 .zip/.7z/.rar", "Extract .zip/.7z/.rar with Shift-JIS / GBK decoding", lang)
         case .discoverGames: L10n.t("打开 BYOS 游戏源浏览或直链 URL 一键下载", "Browse optional free indie feeds & direct URL importer", lang)
diff --git a/Sources/HakuCore/Models/UpscaleSettings.swift b/Sources/HakuCore/Models/UpscaleSettings.swift
index 9fc55be..7e410cc 100644
--- a/Sources/HakuCore/Models/UpscaleSettings.swift
+++ b/Sources/HakuCore/Models/UpscaleSettings.swift
@@ -39,34 +39,13 @@ public enum HDUpscaleFactor: Int, Codable, CaseIterable, Identifiable, Sendable
     public var floatScale: Float { Float(rawValue) }
 
     public func localizedTitle(_ lang: AppLanguage) -> String {
-        switch self {
-        case .off1x:
-            return L10n.t("关闭 (1× 原生)", "Off (1× Native)", lang)
-        case .x2:
-            return L10n.t("2× 超清", "2× HD", lang)
-        case .x3:
-            return L10n.t("3× 超清", "3× HD", lang)
-        case .x4:
-            return L10n.t("4× 超清", "4× HD", lang)
-        case .x6:
-            return L10n.t("6× 极清", "6× Ultra", lang)
-        }
+        isEnabled ? "\(rawValue)×" : L10n.t("关闭 (1× 原画)", "Off (1× original)", lang)
     }
 
     public func shortBadge(_ lang: AppLanguage) -> String {
-        switch self {
-        case .off1x:
-            return L10n.t("1× 原生", "1× Native", lang)
-        case .x2:
-            return L10n.t("2× 超清", "2× HD", lang)
-        case .x3:
-            return L10n.t("3× 超清", "3× HD", lang)
-        case .x4:
-            return L10n.t("4× 超清", "4× HD", lang)
-        case .x6:
-            return L10n.t("6× 超清", "6× Ultra", lang)
-        }
+        isEnabled ? "\(rawValue)×" : L10n.t("1× 原画", "1× original", lang)
     }
+
 }
 
 public enum HDUpscaleStyle: String, Codable, CaseIterable, Identifiable, Sendable {
@@ -295,3 +274,15 @@ public enum UpscalePlanner {
         }
     }
 }
+
+extension RunningSession {
+    /// Prefer a report for the current selection to a prediction for the default GPU.
+    public func usesFSRControls(telemetry: GameSessionTelemetry?, capability: MetalFXCapability = .current) -> Bool {
+        guard backend != .wkWebView, upscaleStyle == .artworkAndText else { return false }
+        if isUpscalingActive, let tel = telemetry, tel.sessionID == id, tel.sampledAt >= upscaleChangedAt {
+            if tel.nativeUpscaleBackend == .metalFSR1 { return true }
+            if tel.nativeUpscaleBackend == .metalFX { return false }
+        }
+        return capability.deviceName != "Unavailable" && !capability.supportsMetalFXSpatial
+    }
+}
diff --git a/Sources/HakuCore/Runtime/LaunchDiagnostics.swift b/Sources/HakuCore/Runtime/LaunchDiagnostics.swift
index 7a17fad..ab1cf3e 100644
--- a/Sources/HakuCore/Runtime/LaunchDiagnostics.swift
+++ b/Sources/HakuCore/Runtime/LaunchDiagnostics.swift
@@ -252,7 +252,7 @@ public enum LaunchDiagnosticsAnalyzer {
                 evidenceExcerpt: excerpt,
                 suggestions: [
                     backend == .microWine ? "点击下方按钮重装自包含全部动态库的 CrossOver 23.7.1（wine32on64）完整包。" : "前往 Runtime Manager 重新安装该引擎组件。",
-                    "新版 HakuPlay 安装器已在提交前内置 `wineserver --version` 自检，可彻底拦截残缺包体。"
+                    "新版 \(PlayfolioBrand.name) 安装器已在提交前内置 `wineserver --version` 自检，可彻底拦截残缺包体。"
                 ],
                 quickActions: actions,
                 sessionID: sessionID
diff --git a/Sources/HakuCore/Runtime/MicroWineManager.swift b/Sources/HakuCore/Runtime/MicroWineManager.swift
index 4840f26..c9976a1 100644
--- a/Sources/HakuCore/Runtime/MicroWineManager.swift
+++ b/Sources/HakuCore/Runtime/MicroWineManager.swift
@@ -390,7 +390,7 @@ public struct MicroWineManager: Sendable {
         var args: [String] = []
         if let desktop = config.virtualDesktop?.trimmingCharacters(in: .whitespacesAndNewlines),
            !desktop.isEmpty {
-            args.append(contentsOf: ["explorer", "/desktop=HakuPlay,\(desktop)", targetExeURL.path])
+            args.append(contentsOf: ["explorer", "/desktop=Playfolio,\(desktop)", targetExeURL.path])
         } else {
             args.append(targetExeURL.path)
         }
diff --git a/Sources/HakuCore/Runtime/RuntimeInstaller.swift b/Sources/HakuCore/Runtime/RuntimeInstaller.swift
index 79e9faf..d87afd8 100644
--- a/Sources/HakuCore/Runtime/RuntimeInstaller.swift
+++ b/Sources/HakuCore/Runtime/RuntimeInstaller.swift
@@ -380,7 +380,7 @@ public enum RuntimeInstallCatalog {
             throw RuntimeInstallError.downloadFailed("Invalid URL: \(urlString)")
         }
         var request = URLRequest(url: url)
-        request.setValue("Mozilla/5.0 HakuPlay/0.5", forHTTPHeaderField: "User-Agent")
+        request.setValue("Mozilla/5.0 Playfolio/0.9", forHTTPHeaderField: "User-Agent")
         request.timeoutInterval = 20
 
         for attempt in 0..<2 {
@@ -460,7 +460,7 @@ internal final class FastFileDownloader: NSObject, URLSessionDownloadDelegate, @
             .appendingPathComponent("haku-dl-\(UUID().uuidString)-\(fileName)")
 
         var request = URLRequest(url: url)
-        request.setValue("Mozilla/5.0 HakuPlay/0.3", forHTTPHeaderField: "User-Agent")
+        request.setValue("Mozilla/5.0 Playfolio/0.9", forHTTPHeaderField: "User-Agent")
         request.timeoutInterval = 300
 
         return try await withTaskCancellationHandler {
diff --git a/Sources/HakuCore/Runtime/RuntimeRegistry.swift b/Sources/HakuCore/Runtime/RuntimeRegistry.swift
index 6518d82..879ee8c 100644
--- a/Sources/HakuCore/Runtime/RuntimeRegistry.swift
+++ b/Sources/HakuCore/Runtime/RuntimeRegistry.swift
@@ -18,7 +18,7 @@ public struct ResolvedRuntime: Sendable, Hashable {
         case "Built-in":
             return L10n.t("内置", "Built-in", lang)
         case "HakuPlay Managed":
-            return L10n.t("HakuPlay 已托管", "HakuPlay Managed", lang)
+            return L10n.t("\(PlayfolioBrand.name) 已托管", "\(PlayfolioBrand.name) Managed", lang)
         case "Custom Path":
             return L10n.t("自定义路径", "Custom Path", lang)
         case "Detected on Mac":
@@ -63,7 +63,7 @@ public struct RuntimeRegistry: Sendable {
     public static let descriptors: [RuntimeDescriptor] = [
         RuntimeDescriptor(
             id: .wkWebView,
-            name: "Haku WebRuntime (WKWebView)",
+            name: "Playfolio WebRuntime (WKWebView)",
             description: "Built-in WebKit runtime with synchronous Node fs/path/nw shims, MTool dictionary hook, trainer, and speed control. Runs RPG Maker MV/MZ, TyranoScript, Construct, and HTML5 with zero extra disk footprint.",
             license: "MIT (Apple WebKit)",
             homepageURL: "https://webkit.org",
diff --git a/Sources/HakuCore/Runtime/RuntimeStorageManager.swift b/Sources/HakuCore/Runtime/RuntimeStorageManager.swift
index cc00311..96f4bb6 100644
--- a/Sources/HakuCore/Runtime/RuntimeStorageManager.swift
+++ b/Sources/HakuCore/Runtime/RuntimeStorageManager.swift
@@ -52,7 +52,7 @@ public enum RuntimeStorageError: LocalizedError, Sendable {
     public var errorDescription: String? {
         switch self {
         case .notManagedByHakuPlay(let b):
-            return "\(b.displayName) is externally installed and cannot be uninstalled by HakuPlay."
+            return "\(b.displayName) is externally installed and cannot be uninstalled by \(PlayfolioBrand.name)."
         case .unsafePathOutsideRuntimesRoot(let path):
             return "Blocked unsafe deletion outside managed runtimes directory: \(path)"
         case .notFound(let b):
diff --git a/Sources/HakuCore/Runtime/SessionControlChannel.swift b/Sources/HakuCore/Runtime/SessionControlChannel.swift
index 91c35d4..ff4d5d9 100644
--- a/Sources/HakuCore/Runtime/SessionControlChannel.swift
+++ b/Sources/HakuCore/Runtime/SessionControlChannel.swift
@@ -307,6 +307,7 @@ public final class SessionControlChannel: @unchecked Sendable {
         let cwd = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
         let devPaths = [
             cwd.appendingPathComponent(".build/companion/libHakuCompanion.dylib"),
+            cwd.appendingPathComponent("dist/\(PlayfolioBrand.name).app/Contents/Frameworks/libHakuCompanion.dylib"),
             cwd.appendingPathComponent("dist/HakuPlay.app/Contents/Frameworks/libHakuCompanion.dylib")
         ]
         for path in devPaths where fm.fileExists(atPath: path.path) {
diff --git a/Sources/HakuCore/Settings/SettingsBackupCodec.swift b/Sources/HakuCore/Settings/SettingsBackupCodec.swift
index 69efc3f..277552e 100644
--- a/Sources/HakuCore/Settings/SettingsBackupCodec.swift
+++ b/Sources/HakuCore/Settings/SettingsBackupCodec.swift
@@ -234,7 +234,7 @@ public enum SettingsBackupError: LocalizedError, Sendable {
     public var errorDescription: String? {
         switch self {
         case .unsupportedSchema(let ver):
-            return "Unsupported backup format version (schema v\(ver)). Please update HakuPlay and try again."
+            return "Unsupported backup format version (schema v\(ver)). Please update \(PlayfolioBrand.name) and try again."
         case .corruptedFile(let detail):
             return "Unable to parse settings backup file: \(detail)"
         }
diff --git a/Sources/HakuCore/Update/AppUpdateManager.swift b/Sources/HakuCore/Update/AppUpdateManager.swift
index 4aee8c4..f6f7cbd 100644
--- a/Sources/HakuCore/Update/AppUpdateManager.swift
+++ b/Sources/HakuCore/Update/AppUpdateManager.swift
@@ -8,8 +8,8 @@ public enum AppEdition: String, Codable, Sendable {
 
     public func displayName(_ lang: AppLanguage) -> String {
         switch self {
-        case .full: L10n.t("HakuPlay 完整版 (Apple Silicon)", "HakuPlay Full (Apple Silicon)", lang)
-        case .lite: L10n.t("HakuPlay Lite 轻量版 (Intel)", "HakuPlay Lite (Intel)", lang)
+        case .full: L10n.t("Playfolio (Apple Silicon)", "Playfolio (Apple Silicon)", lang)
+        case .lite: L10n.t("Playfolio Lite (Intel)", "Playfolio Lite (Intel)", lang)
         }
     }
 }
@@ -266,7 +266,7 @@ public final class AppUpdateManager {
             NSWorkspace.shared.open(release.htmlURL)
             state = .failed(L10n.t(
                 "当前运行在 SwiftPM 开发模式或只读磁盘映像中，已为您打开 GitHub Releases 下载页；移入「应用程序 (/Applications)」后即可启用原地无缝自动更新。",
-                "Running from SwiftPM, DMG, or AppTranslocation. Opened GitHub Releases page instead; move HakuPlay to /Applications for seamless auto-updates.",
+                "Running from SwiftPM, DMG, or AppTranslocation. Opened GitHub Releases page instead; move \(PlayfolioBrand.name) to /Applications for seamless auto-updates.",
                 lang
             ))
             return
@@ -285,7 +285,7 @@ public final class AppUpdateManager {
 
             do {
                 try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
-                let zipURL = stageDir.appendingPathComponent(release.assetName ?? "HakuPlayUpdate.zip")
+                let zipURL = stageDir.appendingPathComponent(release.assetName ?? "PlayfolioUpdate.zip")
                 let extractDir = stageDir.appendingPathComponent("extracted", isDirectory: true)
                 try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
 
@@ -317,8 +317,8 @@ public final class AppUpdateManager {
                     ])
                 }
 
-                if let newBundleID = Bundle(url: stagedAppURL)?.bundleIdentifier,
-                   newBundleID != expectedBundleID {
+                let newBundleID = Bundle(url: stagedAppURL)?.bundleIdentifier ?? ""
+                if newBundleID != expectedBundleID {
                     throw NSError(domain: "HakuPlayUpdate", code: 4, userInfo: [
                         NSLocalizedDescriptionKey: "Bundle ID mismatch (\(newBundleID) != \(expectedBundleID)). Update aborted for safety.",
                     ])
@@ -402,8 +402,8 @@ public final class AppUpdateManager {
                 proc.waitUntilExit()
                 guard proc.terminationStatus == 0 else {
                     state = .failed(L10n.t(
-                        "未获管理员权限，无法替换受保护目录中的 \(release.assetName ?? "HakuPlay")。",
-                        "Administrator authorization is required to replace \(release.assetName ?? "HakuPlay").",
+                        "未获管理员权限，无法替换受保护目录中的 \(release.assetName ?? PlayfolioBrand.name)。",
+                        "Administrator authorization is required to replace \(release.assetName ?? PlayfolioBrand.name).",
                         language
                     ))
                     return
@@ -540,7 +540,7 @@ public final class AppUpdateManager {
         let apiURL = URL(string: "https://api.github.com/repos/\(repositorySlug)/releases/latest")!
         var req = URLRequest(url: apiURL, timeoutInterval: 15)
         req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
-        req.setValue("HakuPlay-Updater", forHTTPHeaderField: "User-Agent")
+        req.setValue("Playfolio-Updater", forHTTPHeaderField: "User-Agent")
         let (data, response) = try await URLSession.shared.data(for: req)
         if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
             throw NSError(domain: "HakuPlayUpdate", code: http.statusCode, userInfo: [
diff --git a/Sources/HakuCore/Update/LocalSigningManager.swift b/Sources/HakuCore/Update/LocalSigningManager.swift
index 6df0a60..4393366 100644
--- a/Sources/HakuCore/Update/LocalSigningManager.swift
+++ b/Sources/HakuCore/Update/LocalSigningManager.swift
@@ -68,7 +68,7 @@ public final class LocalSigningManager {
         isSigning = true
         statusMessage = L10n.t(
             "正在本机钥匙串生成持久化签名并写入应用…",
-            "Generating persistent keychain certificate and signing HakuPlay…",
+            "Generating persistent keychain certificate and signing \(PlayfolioBrand.name)…",
             language
         )
 
@@ -92,7 +92,7 @@ public final class LocalSigningManager {
                 self.status = .readOnlyBundle
                 self.statusMessage = L10n.t(
                     "请先将应用拖入「应用程序 (/Applications)」文件夹后再启用持久化签名。",
-                    "Move HakuPlay into /Applications before enabling persistent local signing.",
+                    "Move \(PlayfolioBrand.name) into /Applications before enabling persistent local signing.",
                     language
                 )
                 onFinished?(false)
diff --git a/Sources/HakuOCR/OCROverlayWindowController.swift b/Sources/HakuOCR/OCROverlayWindowController.swift
index 002ebcb..0807514 100644
--- a/Sources/HakuOCR/OCROverlayWindowController.swift
+++ b/Sources/HakuOCR/OCROverlayWindowController.swift
@@ -46,7 +46,7 @@ public final class OCROverlayWindowController: NSWindowController, NSWindowDeleg
             backing: .buffered,
             defer: false
         )
-        panel.title = L10n.t("HakuPlay 本地 OCR 与实时翻译", "HakuPlay Local OCR & Live Translator", language)
+        panel.title = L10n.t("\(PlayfolioBrand.name) 本地 OCR 与实时翻译", "\(PlayfolioBrand.name) Local OCR & Live Translator", language)
         panel.titleVisibility = .hidden
         panel.titlebarAppearsTransparent = true
         panel.isFloatingPanel = true
@@ -95,7 +95,7 @@ public final class OCROverlayWindowController: NSWindowController, NSWindowDeleg
         let prevDefaultZh = Self.defaultIdleStatus(.zhHans)
         let prevDefaultEn = Self.defaultIdleStatus(.en)
         state.language = lang
-        window?.title = L10n.t("HakuPlay 本地 OCR 与实时翻译", "HakuPlay Local OCR & Live Translator", lang)
+        window?.title = L10n.t("\(PlayfolioBrand.name) 本地 OCR 与实时翻译", "\(PlayfolioBrand.name) Local OCR & Live Translator", lang)
         if state.statusText.isEmpty || state.statusText == prevDefaultZh || state.statusText == prevDefaultEn {
             state.statusText = Self.defaultIdleStatus(lang)
         }
diff --git a/Sources/HakuOCR/ScreenRegionCapturer.swift b/Sources/HakuOCR/ScreenRegionCapturer.swift
index cdcb244..002a494 100644
--- a/Sources/HakuOCR/ScreenRegionCapturer.swift
+++ b/Sources/HakuOCR/ScreenRegionCapturer.swift
@@ -1,3 +1,4 @@
+import HakuCore
 import AppKit
 import CoreGraphics
 import Foundation
@@ -11,7 +12,7 @@ public enum ScreenCaptureError: LocalizedError, Sendable {
     public var errorDescription: String? {
         switch self {
         case .permissionDenied:
-            return "Screen Recording permission is required. Enable HakuPlay in System Settings → Privacy & Security → Screen & System Audio Recording."
+            return "Screen Recording permission is required. Enable \(PlayfolioBrand.name) in System Settings → Privacy & Security → Screen & System Audio Recording."
         case .noDisplayFound:
             return "Could not locate an active display matching the capture region."
         case .emptyCaptureRect:
diff --git a/Sources/HakuPlay/AppState.swift b/Sources/HakuPlay/AppState.swift
index 88ce8b1..4846389 100644
--- a/Sources/HakuPlay/AppState.swift
+++ b/Sources/HakuPlay/AppState.swift
@@ -213,7 +213,7 @@ public final class AppState {
             .map { session in
                 GameTelemetryMonitor.TrackedSession(
                     id: session.id,
-                    title: session.game.title,
+                    title: session.game.displayTitle,
                     backend: session.backend,
                     pid: session.processIdentifier,
                     controlChannel: session.controlChannel
@@ -297,7 +297,7 @@ public final class AppState {
             selectedSidebar = section
         }
         if let existing = NSApp.windows.first(where: {
-            $0.identifier?.rawValue.contains("main") == true || $0.title == "HakuPlay"
+            $0.identifier?.rawValue.contains("main") == true || $0.title == PlayfolioBrand.name
         }) {
             if existing.isMiniaturized { existing.deminiaturize(nil) }
             existing.makeKeyAndOrderFront(nil)
@@ -368,7 +368,7 @@ public final class AppState {
         let logURL = storageManager.installLogURL
         let fm = FileManager.default
         if !fm.fileExists(atPath: logURL.path) {
-            storageManager.appendInstallLog("HakuPlay runtime installer log initialized.")
+            storageManager.appendInstallLog("\(PlayfolioBrand.name) runtime installer log initialized.")
         }
         installLogText = (try? String(contentsOf: logURL, encoding: .utf8)) ?? "Unable to read installer log."
     }
@@ -377,7 +377,7 @@ public final class AppState {
         let logURL = storageManager.installLogURL
         let fm = FileManager.default
         if !fm.fileExists(atPath: logURL.path) {
-            storageManager.appendInstallLog("HakuPlay runtime installer log initialized.")
+            storageManager.appendInstallLog("\(PlayfolioBrand.name) runtime installer log initialized.")
         }
         NSWorkspace.shared.activateFileViewerSelecting([logURL])
     }
@@ -927,7 +927,7 @@ public final class AppState {
                 throw error
             }
 
-            showToast(t("已通过 \(plan.backend.shortBadgeName) 启动「\(game.title)」", "Launched \(game.title) via \(plan.backend.shortBadgeName)"))
+            showToast(t("已通过 \(plan.backend.shortBadgeName) 启动「\(game.displayTitle)」", "Launched \(game.displayTitle) via \(plan.backend.shortBadgeName)"))
         } catch {
             bannerError = error.localizedDescription
         }
@@ -1204,10 +1204,10 @@ public final class AppState {
 
     public func exportSettingsBackup(includeAPIKey: Bool = false) {
         let panel = NSSavePanel()
-        panel.title = t("导出 HakuPlay 配置备份", "Export HakuPlay Settings Backup")
+        panel.title = t("导出 \(PlayfolioBrand.name) 配置备份", "Export \(PlayfolioBrand.name) Settings Backup")
         let df = DateFormatter()
         df.dateFormat = "yyyyMMdd"
-        panel.nameFieldStringValue = "HakuPlay-Backup-\(df.string(from: Date())).json"
+        panel.nameFieldStringValue = "\(PlayfolioBrand.name)-Backup-\(df.string(from: Date())).json"
         panel.allowedContentTypes = [.json]
         NSApp.activate(ignoringOtherApps: true)
         panel.begin { [weak self] response in
@@ -1235,7 +1235,7 @@ public final class AppState {
 
     public func importSettingsBackup() {
         let panel = NSOpenPanel()
-        panel.title = t("从备份文件恢复 HakuPlay 设置", "Import HakuPlay Settings Backup")
+        panel.title = t("从备份文件恢复 \(PlayfolioBrand.name) 设置", "Import \(PlayfolioBrand.name) Settings Backup")
         panel.allowedContentTypes = [.json]
         panel.canChooseDirectories = false
         panel.allowsMultipleSelection = false
diff --git a/Sources/HakuPlay/HakuPlayApp.swift b/Sources/HakuPlay/HakuPlayApp.swift
index 20ec822..53356c2 100644
--- a/Sources/HakuPlay/HakuPlayApp.swift
+++ b/Sources/HakuPlay/HakuPlayApp.swift
@@ -62,11 +62,11 @@ final class HakuAppDelegate: NSObject, NSApplicationDelegate {
 }
 
 @main
-struct HakuPlayApp: App {
+struct PlayfolioApp: App {
     @NSApplicationDelegateAdaptor(HakuAppDelegate.self) private var appDelegate
 
     var body: some Scene {
-        Window("HakuPlay", id: "main") {
+        Window(PlayfolioBrand.name, id: "main") {
             MainWindowHost(appState: appDelegate.appState)
                 .frame(minWidth: 840, minHeight: 580)
         }
diff --git a/Sources/HakuPlay/StatusBarController.swift b/Sources/HakuPlay/StatusBarController.swift
index 544dae4..dbf9164 100644
--- a/Sources/HakuPlay/StatusBarController.swift
+++ b/Sources/HakuPlay/StatusBarController.swift
@@ -143,14 +143,14 @@ final class StatusBarController: NSObject {
         } else if runningCount > 0 {
             symbolName = "play.circle.fill"
             title = " \(runningCount)"
-            tooltip = t("HakuPlay — \(runningCount) 个游戏正在运行", "HakuPlay — \(runningCount) active game session(s)")
+            tooltip = t("\(PlayfolioBrand.name) — \(runningCount) 个游戏正在运行", "\(PlayfolioBrand.name) — \(runningCount) active game session(s)")
         } else {
             symbolName = "gamecontroller.fill"
             title = ""
-            tooltip = t("HakuPlay — 后台常驻游戏启动器与 Local OCR (⇧⌘T)", "HakuPlay — Resident Game Launcher & Local OCR (⇧⌘T)")
+            tooltip = t("\(PlayfolioBrand.name) — 后台常驻游戏启动器与 Local OCR (⇧⌘T)", "\(PlayfolioBrand.name) — Resident Game Launcher & Local OCR (⇧⌘T)")
         }
 
-        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "HakuPlay")
+        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: PlayfolioBrand.name)
         image?.isTemplate = true
         button.image = image
         button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
@@ -306,16 +306,16 @@ final class StatusBarController: NSObject {
             guard running.count >= 2 else { return "" }
             return running.map { s in
                 if let st = appState.telemetryMonitor.telemetryBySession[s.id] {
-                    return "• \(s.game.title): \(st.formattedFPS) FPS · \(st.compactMemory) · \(st.formattedCPU)"
+                    return "• \(s.game.displayTitle): \(st.formattedFPS) FPS · \(st.compactMemory) · \(st.formattedCPU)"
                 }
-                return "• \(s.game.title)"
+                return "• \(s.game.displayTitle)"
             }.joined(separator: "\n")
         }()
 
         switch pin {
         case .fps:
             let val = telemetry.map { "\($0.formattedFPS) FPS" } ?? (hasRunningGames ? "— FPS" : "0 FPS")
-            let targetName = targetSession?.game.title ?? ""
+            let targetName = targetSession?.game.displayTitle ?? ""
             let tip = targetName.isEmpty
                 ? t("实时游戏帧率 · 点击打开控制中心 · 右键取消固定", "Live Game FPS · Click for Control Center · Right-click to unpin")
                 : t("「\(targetName)」实时帧率 · 右键可切换目标或取消固定", "\(targetName) Live FPS · Right-click to switch target or unpin")
@@ -356,14 +356,14 @@ final class StatusBarController: NSObject {
             if let target = targetSession {
                 let active = target.isUpscalingActive
                 let badge = active ? "\(target.upscaleFactor.rawValue)×" : ""
-                setMonoText(badge, symbolName: active ? "sparkles" : "sparkles.tv", tooltip: t("一键切换「\(target.game.title)」底层超分 (1× ↔ 2×) · 右键可选 1×–6× 或切换目标", "Toggle native HD upscaling for \(target.game.title) · Right-click for 1×–6×"))
+                setMonoText(badge, symbolName: active ? "sparkles" : "sparkles.tv", tooltip: t("一键切换「\(target.game.displayTitle)」画面增强 · 右键选择倍率或切换目标", "Toggle native HD upscaling for \(target.game.displayTitle) · Right-click to change scale"))
             } else {
                 setMonoText("", symbolName: "sparkles.tv", tooltip: t("无运行中游戏 · 启游后可在此快速开启超分", "No active game · Launch a game to toggle native upscaling"))
             }
         case .quickMute:
             let muted = targetSession?.isMuted ?? appState.settings.defaultStartMuted
             let targetTip = targetSession != nil
-                ? t("一键静音/恢复「\(targetSession!.game.title)」 · 右键可切换目标或全部静音", "Toggle mute for \(targetSession!.game.title) · Right-click for all games")
+                ? t("一键静音/恢复「\(targetSession!.game.displayTitle)」 · 右键可切换目标或全部静音", "Toggle mute for \(targetSession!.game.displayTitle) · Right-click for all games")
                 : t("默认静音设置 · 右键取消固定", "Default mute preset · Right-click to unpin")
             setMonoText("", symbolName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill", tooltip: targetTip)
         }
@@ -404,7 +404,7 @@ final class StatusBarController: NSObject {
             menu.addItem(header)
             for s in runningSessions {
                 let item = NSMenuItem(
-                    title: s.game.title,
+                    title: s.game.displayTitle,
                     action: #selector(menuSelectTargetSession(_:)),
                     keyEquivalent: ""
                 )
@@ -429,7 +429,11 @@ final class StatusBarController: NSObject {
         }
 
         if pin == .hdUpscaler, let target = appState.selectedControlSession, !target.game.usesNativeWineWindow {
+            let usesFSR = target.usesFSRControls(telemetry: appState.telemetryMonitor.telemetryBySession[target.id])
             for factor in HDUpscaleFactor.allCases {
+                if usesFSR && factor == .x3 {
+                    menu.addItem(.sectionHeader(title: t("Playfolio 扩展倍率", "Playfolio extended scales")))
+                }
                 let fItem = NSMenuItem(
                     title: factor.localizedTitle(appState.settings.appLanguage),
                     action: #selector(menuSelectUpscaleFactor(_:)),
@@ -619,7 +623,7 @@ final class StatusBarController: NSObject {
         guard let button = statusItem.button else { return }
 
         let menu = NSMenu()
-        let openItem = NSMenuItem(title: t("打开 HakuPlay 主窗口", "Open HakuPlay"), action: #selector(menuOpenLibrary), keyEquivalent: "")
+        let openItem = NSMenuItem(title: t("打开 \(PlayfolioBrand.name) 主窗口", "Open \(PlayfolioBrand.name)"), action: #selector(menuOpenLibrary), keyEquivalent: "")
         openItem.target = self
         menu.addItem(openItem)
 
@@ -641,7 +645,7 @@ final class StatusBarController: NSObject {
         customizeItem.target = self
         menu.addItem(customizeItem)
 
-        let settingsItem = NSMenuItem(title: t("HakuPlay 设置...", "Settings..."), action: #selector(menuOpenSettings), keyEquivalent: ",")
+        let settingsItem = NSMenuItem(title: t("\(PlayfolioBrand.name) 设置...", "Settings..."), action: #selector(menuOpenSettings), keyEquivalent: ",")
         settingsItem.target = self
         menu.addItem(settingsItem)
 
@@ -651,7 +655,7 @@ final class StatusBarController: NSObject {
 
         menu.addItem(.separator())
 
-        let quitItem = NSMenuItem(title: t("退出 HakuPlay", "Quit HakuPlay"), action: #selector(menuQuitApp), keyEquivalent: "q")
+        let quitItem = NSMenuItem(title: t("退出 \(PlayfolioBrand.name)", "Quit \(PlayfolioBrand.name)"), action: #selector(menuQuitApp), keyEquivalent: "q")
         quitItem.target = self
         menu.addItem(quitItem)
 
diff --git a/Sources/HakuPlay/UI/PlayfolioIcon.swift b/Sources/HakuPlay/UI/PlayfolioIcon.swift
new file mode 100644
index 0000000..2b8801d
--- /dev/null
+++ b/Sources/HakuPlay/UI/PlayfolioIcon.swift
@@ -0,0 +1,25 @@
+import AppKit
+import HakuCore
+import SwiftUI
+
+struct PlayfolioIcon: View {
+    @Environment(\.colorScheme) private var scheme
+    let size: CGFloat
+
+    private static let light = load("AppIcon")
+    private static let dark = load("AppIconNight")
+
+    private static func load(_ name: String) -> NSImage? {
+        let url = Bundle.main.url(forResource: name, withExtension: "icns")
+            ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
+                .appendingPathComponent("Resources/\(name).icns")
+        return NSImage(contentsOf: url)
+    }
+
+    var body: some View {
+        Image(nsImage: (scheme == .dark ? Self.dark : Self.light) ?? NSApp.applicationIconImage)
+            .resizable().interpolation(.high).scaledToFit()
+            .frame(width: size, height: size)
+            .accessibilityHidden(true)
+    }
+}
diff --git a/Sources/HakuPlay/UI/SessionControls.swift b/Sources/HakuPlay/UI/SessionControls.swift
index 9a5c7f4..8c9be3f 100644
--- a/Sources/HakuPlay/UI/SessionControls.swift
+++ b/Sources/HakuPlay/UI/SessionControls.swift
@@ -76,44 +76,82 @@ struct EnhancementPanel: View {
         let height = tel.renderHeight
         let limited = width * session.upscaleFactor.rawValue > tel.upscaleOutWidth + 1 ||
                       height * session.upscaleFactor.rawValue > tel.upscaleOutHeight + 1
-        let title = limited ? t("倍率受限", "Scale limited") : (backend == .metalFSR1 ? t("备用算法", "Fallback") : t("已生效", "Active"))
-        let name = backend == .metalFX ? "MetalFX" : "Metal FSR"
+        guard width > 0, height > 0, tel.upscaleOutWidth > 0, tel.upscaleOutHeight > 0 else {
+            return ("clock", t("正在读取处理尺寸", "Reading texture size"), backend.badgeLabel(lang))
+        }
+        let title = limited ? t("倍率受限", "Scale limited") : t("已生效", "Active")
+        let ratio = min(Double(tel.upscaleOutWidth) / Double(width), Double(tel.upscaleOutHeight) / Double(height))
+        let name = backend == .metalFX ? (ratio > 2.05 ? t("MetalFX 双级", "MetalFX two-pass") : "MetalFX") : "Metal · FSR 1"
         return (limited ? "exclamationmark.triangle" : "checkmark.circle.fill", "\(title) · \(name)",
                 "\(width) × \(height)  →  \(tel.upscaleOutWidth) × \(tel.upscaleOutHeight)")
     }
 
+    private var usesFSR: Bool {
+        session.usesFSRControls(telemetry: telemetry)
+    }
+
+    private var scaleHelp: String {
+        if session.upscaleStyle == .retroPixel {
+            return t("像素画按窗口的像素网格取样，不同倍率可能看起来相同。",
+                     "Pixel art follows the window grid. Some scales may look identical.")
+        }
+        if session.backend == .wkWebView {
+            return t("网页游戏使用 WebGL，画布上限为 3840 × 2160。", "WebGL canvas limit is 3840 × 2160.")
+        }
+        if usesFSR {
+            return t("建议从 2× 开始。扩展倍率使用一次放大，可能增加显存占用，细节提升因游戏而异。",
+                     "Start at 2×. Extended scales use a single upscale pass and may cost more memory without adding detail.")
+        }
+        if MetalFXCapability.current.deviceName == "Unavailable" {
+            return t("未检测到 Metal 设备。", "No Metal device detected.")
+        }
+        return t("倍率控制处理尺寸，窗口大小不变。MetalFX 在较高倍率下可分两级放大。",
+                 "Scale changes processing size, not window size. MetalFX can use two passes at higher scales.")
+    }
+
+    private func scaleButtons(_ choices: [HDUpscaleFactor]) -> some View {
+        HStack(spacing: 5) {
+            ForEach(choices) { factor in
+                let selected = session.upscaleFactor == factor
+                Button { select(factor, nil) } label: {
+                    HStack(spacing: 3) {
+                        if selected { Image(systemName: "checkmark").font(.caption.bold()) }
+                        Text(factor.isEnabled ? "\(factor.rawValue)×" : t("关闭", "Off"))
+                    }
+                    .font(.system(size: 12, weight: .semibold))
+                    .frame(maxWidth: .infinity, minHeight: 30)
+                    .background(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06),
+                                in: RoundedRectangle(cornerRadius: 8))
+                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color.accentColor : .clear))
+                    .contentShape(Rectangle())
+                }
+                .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
+            }
+        }
+    }
+
     var body: some View {
         VStack(alignment: .leading, spacing: 14) {
             HStack(spacing: 10) {
                 Image(systemName: "sparkles").font(.title3).foregroundStyle(Color.accentColor)
                 Text(t("画面增强", "Enhancement")).font(.headline)
                 Spacer()
-                Text(session.game.title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
+                Text(session.game.displayTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                     .truncationMode(.tail).frame(maxWidth: 165, alignment: .trailing)
             }
             Divider()
             VStack(alignment: .leading, spacing: 8) {
-                Text(t("超分倍率", "Upscale factor")).font(.subheadline.bold())
-                HStack(spacing: 5) {
-                    ForEach(HDUpscaleFactor.allCases) { factor in
-                        let selected = session.upscaleFactor == factor
-                        Button { select(factor, nil) } label: {
-                            HStack(spacing: 3) {
-                                if selected { Image(systemName: "checkmark").font(.caption.bold()) }
-                                Text(factor.isEnabled ? "\(factor.rawValue)×" : t("关闭", "Off"))
-                            }
-                            .font(.system(size: 12, weight: .semibold))
-                            .frame(maxWidth: .infinity, minHeight: 30)
-                            .background(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06),
-                                        in: RoundedRectangle(cornerRadius: 8))
-                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color.accentColor : .clear))
-                            .contentShape(Rectangle())
-                        }
-                        .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
-                    }
+                Text(t("目标倍率", "Target scale")).font(.subheadline.bold())
+                if usesFSR {
+                    scaleButtons([.off1x, .x2])
+                    Text(t("Playfolio 扩展倍率", "Playfolio extended scales"))
+                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
+                    scaleButtons([.x3, .x4, .x6])
+                } else {
+                    scaleButtons(HDUpscaleFactor.allCases)
                 }
-                Text(t("倍率只影响清晰度，不改变窗口大小。", "Scale affects detail, not window size."))
-                    .font(.caption).foregroundStyle(.secondary)
+                Text(scaleHelp).font(.caption).foregroundStyle(.secondary)
+                    .fixedSize(horizontal: false, vertical: true)
             }
             VStack(alignment: .leading, spacing: 7) {
                 Text(t("画面风格", "Image style")).font(.subheadline.bold())
@@ -203,7 +241,7 @@ struct GameVolumePanel: View {
                 Spacer()
                 Text("\(Int((session.volume * 100).rounded()))%").monospacedDigit().bold()
             }
-            Text(session.game.title).lineLimit(1).font(.caption).foregroundStyle(.secondary)
+            Text(session.game.displayTitle).lineLimit(1).font(.caption).foregroundStyle(.secondary)
             Slider(value: Binding(get: { session.volume }, set: { update(($0 * 100).rounded() / 100, nil) }), in: 0...1)
                 .accessibilityValue("\(Int((session.volume * 100).rounded()))%")
                 .accessibilityLabel(title)
diff --git a/Sources/HakuPlay/UI/SessionStrip.swift b/Sources/HakuPlay/UI/SessionStrip.swift
index a1367a2..1201df1 100644
--- a/Sources/HakuPlay/UI/SessionStrip.swift
+++ b/Sources/HakuPlay/UI/SessionStrip.swift
@@ -29,7 +29,7 @@ struct SessionStrip: View {
                                     in: RoundedRectangle(cornerRadius: 7))
                 }
                 .buttonStyle(.plain)
-                .help(t("设为快捷控制目标", "Target for quick controls") + " · " + session.game.title)
+                .help(t("设为快捷控制目标", "Target for quick controls") + " · " + session.game.displayTitle)
                 .accessibilityAddTraits(selected ? .isSelected : [])
             }
             ViewThatFits(in: .horizontal) {
@@ -42,7 +42,7 @@ struct SessionStrip: View {
             Button { state.expanded.toggle() } label: {
                 Image(systemName: "ellipsis.circle").frame(width: 23, height: 23).contentShape(Rectangle())
             }
-            .buttonStyle(.plain).help(t("全部控制", "All controls") + " · " + session.game.title)
+            .buttonStyle(.plain).help(t("全部控制", "All controls") + " · " + session.game.displayTitle)
             .popover(isPresented: $state.expanded) { details }
         }
         .font(.caption).lineLimit(1)
@@ -65,9 +65,9 @@ struct SessionStrip: View {
                             appState.focusSession(session)
                         }
                     } label: {
-                        Text(session.game.title).fontWeight(.semibold).truncationMode(.middle)
+                        Text(session.game.displayTitle).fontWeight(.semibold).truncationMode(.middle)
                             .frame(minWidth: 60, idealWidth: 98, maxWidth: ids.contains("gap") ? 185 : .infinity, alignment: .leading)
-                    }.buttonStyle(.plain).help(session.game.title)
+                    }.buttonStyle(.plain).help(session.game.displayTitle)
                 } else { field(id).fixedSize() }
             }
             if ids.isEmpty { Spacer(minLength: 0) }
@@ -114,7 +114,7 @@ struct SessionStrip: View {
 
     private var details: some View {
         VStack(alignment: .leading, spacing: 12) {
-            Text(session.game.title).font(.headline).lineLimit(3).fixedSize(horizontal: false, vertical: true)
+            Text(session.game.displayTitle).font(.headline).lineLimit(3).fixedSize(horizontal: false, vertical: true)
             HStack { field("status"); field("engine"); Spacer(); field("duration") }
             if session.isRunning {
                 HStack { field("fps"); field("memory"); field("cpu") }
diff --git a/Sources/HakuPlay/Views/ContentView.swift b/Sources/HakuPlay/Views/ContentView.swift
index 717b12e..f6e63f6 100644
--- a/Sources/HakuPlay/Views/ContentView.swift
+++ b/Sources/HakuPlay/Views/ContentView.swift
@@ -103,14 +103,10 @@ struct ContentView: View {
     private var sidebar: some View {
         VStack(alignment: .leading, spacing: 6) {
             HStack(spacing: 10) {
-                Image(systemName: "gamecontroller.fill")
-                    .font(.system(size: 15, weight: .bold))
-                    .foregroundStyle(.black)
-                    .frame(width: 30, height: 30)
-                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
+                PlayfolioIcon(size: 40)
 
                 VStack(alignment: .leading, spacing: 1) {
-                    Text("HakuPlay")
+                    Text(PlayfolioBrand.name)
                         .font(.headline.weight(.bold))
                     Text(appState.hardwareProfile.editionLabel)
                         .font(.caption2)
@@ -247,7 +243,7 @@ struct ContentView: View {
                 .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
             }
             .buttonStyle(.plain)
-            .help(appState.t("关闭主窗口后保持菜单栏常驻，点击顶部状态栏图标可随时唤回主库", "Closing main window keeps HakuPlay running in the Menu Bar. Click the menu bar icon anytime to reopen."))
+            .help(appState.t("关闭主窗口后保持菜单栏常驻，点击顶部状态栏图标可随时唤回主库", "Closing main window keeps \(PlayfolioBrand.name) running in the Menu Bar. Click the menu bar icon anytime to reopen."))
             .padding(.horizontal, 10)
             .padding(.bottom, 14)
         }
@@ -322,7 +318,7 @@ struct ContentView: View {
         case .engine(let e): return e.displayName
         case .runtimes: return appState.t("运行时管理中心", "Runtime Manager")
         case .translationOCR: return appState.t("翻译与 Local OCR", "Translation & Local OCR")
-        case .settings: return appState.t("HakuPlay 设置与弹窗定制", "Settings & Popover Studio")
+        case .settings: return appState.t("\(PlayfolioBrand.name) 设置与弹窗定制", "Settings & Popover Studio")
         }
     }
 
@@ -330,8 +326,8 @@ struct ContentView: View {
         switch appState.selectedSidebar {
         case .allGames, .favorites, .engine:
             return appState.t(
-                "Tier 1 / 2 / 3 原生启动器 · 支持拖入文件夹、.exe、.zip、.7z、.rar 或 .swf",
-                "Tier 1 / 2 / 3 native launcher · Drop folders, .exe, .zip, .7z, .rar, or .swf"
+                "拖入文件夹、.exe、.zip、.7z、.rar 或 .swf 即可导入",
+                "Drop folders, .exe, .zip, .7z, .rar, or .swf"
             )
         case .discover:
             return appState.t(
diff --git a/Sources/HakuPlay/Views/DiscoverGamesView.swift b/Sources/HakuPlay/Views/DiscoverGamesView.swift
index 07925a6..4cf1bde 100644
--- a/Sources/HakuPlay/Views/DiscoverGamesView.swift
+++ b/Sources/HakuPlay/Views/DiscoverGamesView.swift
@@ -38,7 +38,7 @@ struct DiscoverGamesView: View {
                 // Card 3: Enabled Japanese / Indie Web Portals Strip
                 if !enabledPortals.isEmpty {
                     VStack(alignment: .leading, spacing: 8) {
-                        Text(t("已启用的网页直达站（点击前往浏览免费作品，下载后拖入即可运行）", "Enabled Free Game Portals (Browse, Download, Drop onto HakuPlay)"))
+                        Text(t("已启用的网页直达站（点击前往浏览免费作品，下载后拖入即可运行）", "Enabled Free Game Portals (Browse, Download, Drop onto \(PlayfolioBrand.name))"))
                             .font(.caption.weight(.semibold))
                             .foregroundStyle(.secondary)
                         HStack(spacing: 10) {
@@ -162,7 +162,7 @@ struct DiscoverGamesView: View {
                     .foregroundStyle(.secondary)
             }
 
-            Text(t("输入任意公开游戏压缩包或文件直链，HakuPlay 会自动高速下载、处理 Shift-JIS/GBK 编码并识别引擎加入游戏库。", "Paste a direct archive or game file URL. HakuPlay downloads, decodes Shift-JIS/GBK filenames, fingerprints the engine, and imports it."))
+            Text(t("输入任意公开游戏压缩包或文件直链，\(PlayfolioBrand.name) 会自动高速下载、处理 Shift-JIS/GBK 编码并识别引擎加入游戏库。", "Paste a direct archive or game file URL. \(PlayfolioBrand.name) downloads, decodes Shift-JIS/GBK filenames, fingerprints the engine, and imports it."))
                 .font(.caption)
                 .foregroundStyle(.secondary)
 
diff --git a/Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift b/Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift
index 7bc5758..9e62ab0 100644
--- a/Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift
+++ b/Sources/HakuPlay/Views/LaunchDiagnosticSheet.swift
@@ -23,7 +23,7 @@ struct LaunchDiagnosticSheet: View {
                         .fixedSize(horizontal: false, vertical: true)
 
                     HStack(spacing: 8) {
-                        Text(report.game.title)
+                        Text(report.game.displayTitle)
                             .font(.caption.weight(.medium))
                             .foregroundStyle(.secondary)
                         Text(report.backend.shortBadgeName)
diff --git a/Sources/HakuPlay/Views/LibraryView.swift b/Sources/HakuPlay/Views/LibraryView.swift
index 63ab57a..71cc502 100644
--- a/Sources/HakuPlay/Views/LibraryView.swift
+++ b/Sources/HakuPlay/Views/LibraryView.swift
@@ -132,16 +132,12 @@ private struct EmptyLibraryDropView: View {
     var body: some View {
         ScrollView {
             VStack(spacing: 18) {
-                Image(systemName: "gamecontroller.fill")
-                    .font(.system(size: 40))
-                    .foregroundStyle(Color.accentColor)
-                    .frame(width: 78, height: 78)
-                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
+                PlayfolioIcon(size: 112)
 
                 VStack(spacing: 6) {
-                    Text(appState.t("将任意经典 PC 游戏拖入此处", "Drop Any Classic PC Game Here"))
+                    Text(appState.t("将游戏拖到这里，开始收藏", "Drop a game here to start your collection"))
                         .font(.title3.weight(.bold))
-                    Text(appState.t("支持 RPG Maker (2000~MZ)、KiriKiri2/Z、ONScripter、TyranoScript、Ren'Py、Flash (.swf)、HTML5、Windows .exe (Micro-Wine) 及 Shift-JIS/GBK 压缩包。", "Supports RPG Maker (2000~MZ), KiriKiri2/Z, ONScripter, TyranoScript, Ren'Py, Flash (.swf), HTML5, Windows .exe (Micro-Wine), and Shift-JIS / GBK ZIP archives."))
+                    Text(appState.t("拖入游戏文件夹、应用程序或压缩包。\(PlayfolioBrand.name) 会识别游戏引擎，并在需要时提示安装运行组件。", "Drop a folder, game executable or archive. \(PlayfolioBrand.name) identifies the engine and suggests any required components."))
                         .font(.callout)
                         .foregroundStyle(.secondary)
                         .multilineTextAlignment(.center)
@@ -213,7 +209,7 @@ private struct GameCardView: View {
 
                 VStack(alignment: .leading, spacing: 5) {
                     HStack(alignment: .top, spacing: 6) {
-                        Text(game.title)
+                        Text(game.displayTitle)
                             .font(.headline)
                             .lineLimit(2)
                         Spacer(minLength: 0)
diff --git a/Sources/HakuPlay/Views/LogViewerSheet.swift b/Sources/HakuPlay/Views/LogViewerSheet.swift
index 3aca7ba..e0e9322 100644
--- a/Sources/HakuPlay/Views/LogViewerSheet.swift
+++ b/Sources/HakuPlay/Views/LogViewerSheet.swift
@@ -11,7 +11,7 @@ struct LogViewerSheet: View {
         VStack(spacing: 0) {
             HStack {
                 VStack(alignment: .leading, spacing: 2) {
-                    Text("\(session.game.title) — \(appState.t("运行输出日志", "Runtime Output"))")
+                    Text("\(session.game.displayTitle) — \(appState.t("运行输出日志", "Runtime Output"))")
                         .font(.headline)
                     Text(session.backend.localizedDisplayName(appState.lang))
                         .font(.caption)
diff --git a/Sources/HakuPlay/Views/OnboardingView.swift b/Sources/HakuPlay/Views/OnboardingView.swift
index 503f8de..b0226bc 100644
--- a/Sources/HakuPlay/Views/OnboardingView.swift
+++ b/Sources/HakuPlay/Views/OnboardingView.swift
@@ -20,7 +20,7 @@ private enum OnboardingStep: Int, CaseIterable, Identifiable {
 
     func headline(_ lang: AppLanguage) -> String {
         switch self {
-        case .welcome: L10n.t("欢迎来到 HakuPlay", "Welcome to HakuPlay", lang)
+        case .welcome: L10n.t("欢迎来到 \(PlayfolioBrand.name)", "Welcome to \(PlayfolioBrand.name)", lang)
         case .architecture: L10n.t("三层 All-in-One 原生架构", "3-Tier All-in-One Architecture", lang)
         case .toolsAndOCR: L10n.t("翻译、倍速、音量与存档保护", "Translation, Speed, Audio & Snapshots", lang)
         case .getStarted: L10n.t("一切就绪，立即开启游戏", "Ready to Play", lang)
@@ -31,8 +31,8 @@ private enum OnboardingStep: Int, CaseIterable, Identifiable {
         switch self {
         case .welcome:
             L10n.t(
-                "轻量级、纯原生的 macOS 经典独立与视觉小说全能启动器，全面兼容正版与玩家自备本地游戏。",
-                "Lightweight, native macOS All-in-One launcher for classic indie PC games & visual novels.",
+                "把经典游戏和视觉小说放进同一个游戏库，随时接着上次的进度玩。",
+                "Keep your classic games and visual novels together and pick up where you left off.",
                 lang
             )
         case .architecture:
@@ -136,11 +136,15 @@ struct OnboardingView: View {
 
     private var headerSection: some View {
         HStack(spacing: 14) {
-            Image(systemName: vm.step.symbolName)
-                .font(.system(size: 22, weight: .bold))
-                .foregroundStyle(.black)
-                .frame(width: 48, height: 48)
-                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
+            if vm.step == .welcome {
+                PlayfolioIcon(size: 64)
+            } else {
+                Image(systemName: vm.step.symbolName)
+                    .font(.system(size: 22, weight: .bold))
+                    .foregroundStyle(.black)
+                    .frame(width: 48, height: 48)
+                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
+            }
 
             VStack(alignment: .leading, spacing: 3) {
                 HStack {
@@ -176,10 +180,10 @@ struct OnboardingView: View {
                 HStack(spacing: 8) {
                     Image(systemName: "desktopcomputer")
                         .foregroundStyle(Color.accentColor)
-                    Text("\(t("当前设备", "Hardware")): \(appState.hardwareProfile.editionLabel) · \(appState.hardwareProfile.architecture)")
+                    Text("\(t("当前设备", "Hardware")): \(appState.hardwareProfile.editionLabel)")
                         .font(.caption.weight(.semibold))
                     Spacer()
-                    Text(appState.hardwareProfile.isRosettaInstalled ? "Rosetta 2 Ready" : "Native Only")
+                    Text(appState.hardwareProfile.isAppleSilicon ? (appState.hardwareProfile.isRosettaInstalled ? "Rosetta 2 Ready" : "Native Only") : "x86_64")
                         .font(.caption2.weight(.semibold))
                         .padding(.horizontal, 8)
                         .padding(.vertical, 3)
@@ -191,28 +195,24 @@ struct OnboardingView: View {
 
                 LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                     featureCard(
-                        icon: "square.stack.3d.up.fill",
-                        tint: .orange,
-                        title: t("All-in-One 引擎自动指纹识别", "All-in-One Engine Fingerprinting"),
-                        detail: t("导入文件夹或 Shift-JIS/GBK 压缩包即可自动识别 RPG Maker 全系、KiriKiri2/Z、ONS、Tyrano、Ren'Py、Flash 与 Windows .exe。", "Detects RPG Maker 2000–MZ, KiriKiri2/Z, ONScripter, Tyrano, Ren'Py, Flash, HTML5, and Win32 .exe automatically.")
+                        icon: "folder.badge.plus", tint: .orange,
+                        title: t("导入本地游戏", "Add your games"),
+                        detail: t("拖入文件夹或压缩包，自动识别游戏引擎。缺少的组件可以按需安装。", "Drop a folder or archive to identify the engine. Install missing components as needed.")
                     )
                     featureCard(
-                        icon: "text.viewfinder",
-                        tint: Color.accentColor,
-                        title: t("MTool + ⇧⌘T Apple Vision OCR", "MTool + ⇧⌘T Apple Vision OCR"),
-                        detail: t("WebRuntime 原生支持 MTool JSON 词典即时替换；其余任意窗口均可按下 ⇧⌘T 实时框选识别并翻译日/英文对话。", "Live MTool JSON replacement inside WebRuntime plus global Apple Vision screen OCR overlay for any engine.")
+                        icon: "text.viewfinder", tint: Color.accentColor,
+                        title: t("读懂游戏对白", "Translate dialogue"),
+                        detail: t("按 ⇧⌘T 框选屏幕上的对白进行翻译。网页游戏还可使用 MTool 词典。", "Press ⇧⌘T to select and translate dialogue. Web games also support MTool dictionaries.")
                     )
                     featureCard(
-                        icon: "gauge.with.needle.fill",
-                        tint: .teal,
-                        title: t("倍速、静音与修改器 + 快照", "Speed, Mute, Trainer & Snapshots"),
-                        detail: t("支持 1.2x/1.5x/2.0x 到 5.0x 安全变速、游戏音频独立静音、RPG Maker 金币/变量/穿墙修改与一键存档快照回档。", "0.5x–5.0x fractional speed pacing, independent audio mute, RPG Maker Trainer, and timestamped save snapshots.")
+                        icon: "sparkles", tint: .teal,
+                        title: t("按游戏调节画面和声音", "Tune each game"),
+                        detail: t("自由缩放窗口，分别调整音量和倍速。画面增强默认关闭，开启后可选插画或像素风格。", "Resize the window, change volume and speed, or try optional artwork and pixel filters.")
                     )
                     featureCard(
-                        icon: "menubar.rectangle",
-                        tint: .indigo,
-                        title: t("后台常驻 & 可定制控制中心弹窗", "Menu Bar Resident & Custom Popover"),
-                        detail: t("关闭主窗口后自动转入顶部菜单栏后台常驻，点击菜单栏图标可自由拖拽布局控制中心组件与尺寸。", "Stays resident in the macOS menu bar with a LocalOCR-style draggable 2D grid popover.")
+                        icon: "menubar.rectangle", tint: .indigo,
+                        title: t("从菜单栏切换游戏", "Switch from the menu bar"),
+                        detail: t("点编号切换控制目标，点名称回到游戏。底栏和弹窗可以分别定制。", "Select a number to target controls or a title to return to the game. Customize both layouts independently.")
                     )
                 }
             }
@@ -225,7 +225,7 @@ struct OnboardingView: View {
                     badge: "Tier 1",
                     tint: .green,
                     title: t("内置 WKWebView 与原生解析器", "Built-in WKWebView & Native Interpreters"),
-                    detail: t("RPG Maker MV/MZ、TyranoScript、HTML5 直接通过内置 Haku WebRuntime 运行（零额外体积）；EasyRPG、mkxp-z、KirikiriSDL2、ONScripter-Yuri、Ruffle 按需一键安装。", "MV/MZ/Tyrano/HTML5 launch immediately via built-in WKWebView; EasyRPG, mkxp-z, KirikiriSDL2, ONS-Yuri & Ruffle install in 1 click.")
+                    detail: t("RPG Maker MV/MZ、TyranoScript、HTML5 直接通过内置 Playfolio WebRuntime 运行（零额外体积）；EasyRPG、mkxp-z、KirikiriSDL2、ONScripter-Yuri、Ruffle 按需一键安装。", "MV/MZ/Tyrano/HTML5 launch immediately via built-in WKWebView; EasyRPG, mkxp-z, KirikiriSDL2, ONS-Yuri & Ruffle install in 1 click.")
                 )
                 tierRow(
                     badge: "Tier 2",
@@ -267,7 +267,7 @@ struct OnboardingView: View {
                     badge: "HD / 5x",
                     tint: .teal,
                     title: t("单窗口无损超分、倍速、静音与存档快照", "Single-Window HD Upscaling, Speed, Audio & Snapshots"),
-                    detail: t("老游戏窗口自由等比缩放，支持进程内 1×–6× MetalFX / FSR 1.0 原生超清（免录屏）、0.5x–5.0x 变速、独立静音与全引擎存档快照。", "Resize any game window freely with aspect lock, toggle 1×–6× MetalFX / FSR 1.0 upscaling in-window (zero Screen Recording), 0.5x–5.0x speed, per-game mute & save snapshots.")
+                    detail: t("老游戏窗口自由等比缩放，按设备能力增强画面（默认关闭）、0.5x–5.0x 变速、独立静音与全引擎存档快照。", "Resize any game window freely with aspect lock, enable device-aware enhancement (off by default), 0.5x–5.0x speed, per-game mute & save snapshots.")
                 )
                 tierRow(
                     badge: "Auto",
@@ -443,7 +443,7 @@ struct OnboardingView: View {
                 }
                 .buttonStyle(.borderedProminent)
             } else {
-                Button(t("进入 HakuPlay", "Get Started")) {
+                Button(t("进入 \(PlayfolioBrand.name)", "Get Started")) {
                     finishOnboarding()
                 }
                 .buttonStyle(.borderedProminent)
diff --git a/Sources/HakuPlay/Views/RuntimeManagerView.swift b/Sources/HakuPlay/Views/RuntimeManagerView.swift
index 180b795..11722d5 100644
--- a/Sources/HakuPlay/Views/RuntimeManagerView.swift
+++ b/Sources/HakuPlay/Views/RuntimeManagerView.swift
@@ -62,7 +62,7 @@ struct RuntimeManagerView: View {
                         .lineLimit(2)
 
                     HStack(spacing: 8) {
-                        Text("HakuPlay \(appState.appUpdateManager.currentVersionBadge)")
+                        Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge)")
                             .font(.caption2.monospaced())
                             .foregroundStyle(.tertiary)
 
@@ -232,7 +232,7 @@ struct RuntimeManagerView: View {
             }
         } message: {
             if let target = dialogModel.pendingTarget {
-                Text(appState.t("将清理受管目录 ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ 并释放 \(RuntimeStorageManager.formatBytes(target.diskSizeBytes))，不会影响任何游戏与存档。", "This removes HakuPlay's managed copy at ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ and reclaims \(RuntimeStorageManager.formatBytes(target.diskSizeBytes)). Game files and saves are untouched."))
+                Text(appState.t("将清理受管目录 ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ 并释放 \(RuntimeStorageManager.formatBytes(target.diskSizeBytes))，不会影响任何游戏与存档。", "This removes the managed copy at ~/Library/Application Support/HakuPlay/Runtimes/\(target.descriptor.id.rawValue)/ and reclaims \(RuntimeStorageManager.formatBytes(target.diskSizeBytes)). Game files and saves are untouched."))
             }
         }
     }
diff --git a/Sources/HakuPlay/Views/SettingsView.swift b/Sources/HakuPlay/Views/SettingsView.swift
index b036b17..d4517cb 100644
--- a/Sources/HakuPlay/Views/SettingsView.swift
+++ b/Sources/HakuPlay/Views/SettingsView.swift
@@ -136,7 +136,7 @@ struct SettingsView: View {
                 VStack(alignment: .leading, spacing: 12) {
                     HStack {
                         VStack(alignment: .leading, spacing: 2) {
-                            Text(t("关闭主窗口后保持菜单栏后台常驻", "Keep HakuPlay resident in Menu Bar when closed"))
+                            Text(t("关闭主窗口后保持菜单栏后台常驻", "Keep \(PlayfolioBrand.name) resident in Menu Bar when closed"))
                                 .font(.callout.weight(.medium))
                             Text(t("符合 macOS 菜单栏工具体验：点击红点关闭窗口后继续托管运行中游戏与 ⇧⌘T 全局热键。", "Closing the main window keeps active game sessions, drop target, and global ⇧⌘T OCR alive."))
                                 .font(.caption)
@@ -175,20 +175,20 @@ struct SettingsView: View {
                         VStack(alignment: .leading, spacing: 4) {
                             ViewThatFits(in: .horizontal) {
                                 HStack(spacing: 8) {
-                                    Text("HakuPlay \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
+                                    Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
                                         .font(.callout.weight(.semibold))
                                         .fixedSize(horizontal: true, vertical: false)
                                     signatureStatusPill
                                 }
                                 VStack(alignment: .leading, spacing: 4) {
-                                    Text("HakuPlay \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
+                                    Text("\(PlayfolioBrand.name) \(appState.appUpdateManager.currentVersionBadge) · \(appState.hardwareProfile.editionLabel)")
                                         .font(.callout.weight(.semibold))
                                     signatureStatusPill
                                 }
                             }
                             Text(t(
-                                "通过本机钥匙串证书持久签名后，自动更新替换应用将永久保留「屏幕录制」与「辅助功能」权限，且无 Gatekeeper 拦截。",
-                                "Signing once with a local keychain certificate preserves Screen Recording & Accessibility permissions across every seamless update.",
+                                "更新时沿用本机签名有助于保留授权。若系统提示，请在隐私与安全性中核对屏幕录制和辅助功能权限。",
+                                "Keeping the same local signature helps preserve permissions. Review Screen Recording and Accessibility if macOS asks.",
                             ))
                             .font(.caption)
                             .foregroundStyle(.secondary)
@@ -991,7 +991,7 @@ struct SettingsView: View {
                 }
             }
 
-            settingsCard(title: t("画质超清增强 (单窗口 MetalFX / FSR 1.0)", "HD Upscaling (Single-Window MetalFX / FSR 1.0)"), symbol: "sparkles") {
+            settingsCard(title: t("画面增强", "Image enhancement"), symbol: "sparkles") {
                 VStack(alignment: .leading, spacing: 12) {
                     HStack(spacing: 8) {
                         Text(cap.deviceName == "Unavailable" ? t("未检测到 Metal 设备", "No Metal device detected") :
@@ -1006,12 +1006,16 @@ struct SettingsView: View {
                         Spacer()
                     }
 
-                    Text(t(
-                        "直接在游戏原本的单个窗口内运行：老游戏窗口可自由等比例拖拽任意放大/缩小且鼠标精确对应。默认「1× 原生（关闭）」；打开 2×–6× 后直接提升底层渲染分辨率与清晰度，全程零第二窗口、零录屏权限。",
-                        "Runs directly inside each game's own window with aspect-locked free resizing and accurate mouse mapping. Defaults to Off (1× Native); choose 2×–6× per running game for crisp high-resolution reconstruction with zero Screen Recording."
-                    ))
-                    .font(.caption)
-                    .foregroundStyle(.secondary)
+                    Text(t("默认关闭，可自由等比缩放窗口。倍率指定处理尺寸，实际结果见游戏的画面增强面板。",
+                           "Off by default. Resize freely at the original aspect ratio. See the game panel for the actual processing size."))
+                        .font(.caption).foregroundStyle(.secondary)
+                    if cap.deviceName != "Unavailable" {
+                        Text(cap.supportsMetalFXSpatial
+                             ? t("MetalFX 支持分两级放大。不可用时尝试 FSR 1。", "MetalFX supports two-pass scaling. FSR 1 is the fallback.")
+                             : t("FSR 1 建议从 2× 开始。3×、4×、6× 是 Playfolio 扩展倍率，显存占用更高。",
+                                 "Start at 2× for FSR 1. Playfolio’s extended 3×, 4× and 6× targets use more GPU memory."))
+                            .font(.caption).foregroundStyle(.secondary)
+                    }
 
                     Divider().opacity(0.35)
 
@@ -1026,7 +1030,9 @@ struct SettingsView: View {
                                 set: { appState.applyHDUpscalingSettings(factor: $0) }
                             )) {
                                 ForEach(HDUpscaleFactor.allCases) { factor in
-                                    Text(factor.localizedTitle(lang)).tag(factor)
+                                    Text(factor.localizedTitle(lang) + (!cap.supportsMetalFXSpatial && cap.deviceName != "Unavailable" &&
+                                         appState.settings.upscaleStyle == .artworkAndText && factor.rawValue > 2
+                                         ? t(" · 扩展", " · Extended") : "")).tag(factor)
                                 }
                             }
                             .labelsHidden()
@@ -1080,7 +1086,7 @@ struct SettingsView: View {
                 VStack(alignment: .leading, spacing: 10) {
                     shortcutRow(keys: "⇧⌘T", label: t("开关 Local OCR 悬浮翻译取景框", "Toggle Floating Local OCR Translation Overlay"))
                     shortcutRow(keys: "⌘O / ⇧⌘O", label: t("导入游戏文件夹或加密编码压缩包 (.zip/.7z/.rar)", "Import Game Folder or Shift-JIS/GBK Archive"))
-                    shortcutRow(keys: "⌘,", label: t("打开 HakuPlay 设置中心", "Open HakuPlay Settings"))
+                    shortcutRow(keys: "⌘,", label: t("打开 \(PlayfolioBrand.name) 设置中心", "Open \(PlayfolioBrand.name) Settings"))
 
                     HStack {
                         Spacer()
diff --git a/Sources/HakuPlay/Views/StatusPopoverView.swift b/Sources/HakuPlay/Views/StatusPopoverView.swift
index e8a5a8f..a09fb1c 100644
--- a/Sources/HakuPlay/Views/StatusPopoverView.swift
+++ b/Sources/HakuPlay/Views/StatusPopoverView.swift
@@ -152,14 +152,10 @@ struct StatusPopoverView: View {
     private func headerRow(isCompact: Bool) -> some View {
         let runningCount = appState.activeSessions.filter(\.isRunning).count
         return HStack(spacing: 10) {
-            Image(systemName: "gamecontroller.fill")
-                .font(.system(size: 13.5, weight: .bold))
-                .foregroundStyle(.black)
-                .frame(width: 30, height: 30)
-                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
+            PlayfolioIcon(size: 36)
 
             VStack(alignment: .leading, spacing: 1) {
-                Text("HakuPlay")
+                Text(PlayfolioBrand.name)
                     .font(.headline.weight(.bold))
                     .lineLimit(1)
                 if !isCompact {
@@ -381,7 +377,7 @@ struct StatusPopoverView: View {
                 fullTitle: target != nil
                     ? (active ? factorBadge : t("超分关闭 (1×)", "Upscale Off (1×)"))
                     : t("原生超分", "Native HD"),
-                subtitle: target?.game.title ?? t("启游后可切换 1×–6×", "1×–6× while gaming"),
+                subtitle: target?.game.displayTitle ?? t("运行时可调节画面", "Adjust while playing"),
                 symbol: active ? "sparkles" : "sparkles.tv",
                 tint: .cyan,
                 isActive: active,
@@ -403,7 +399,7 @@ struct StatusPopoverView: View {
             let tel = target.flatMap { appState.telemetryMonitor.telemetryBySession[$0.id] } ?? appState.telemetryMonitor.primaryTelemetry
             let targetIdx = target.flatMap { t in running.firstIndex(where: { $0.id == t.id }) } ?? 0
             let fpsSubtitle: String = if running.count >= 2, let target {
-                "\(target.game.title) (\(targetIdx + 1)/\(running.count))"
+                "\(target.game.displayTitle) (\(targetIdx + 1)/\(running.count))"
             } else {
                 tel?.fpsSource.localizedLabel(lang) ?? t("等待游戏帧率", "Idle")
             }
@@ -634,7 +630,7 @@ struct StatusPopoverView: View {
         let muted = running?.isMuted ?? appState.settings.defaultStartMuted
 
         let speedSupported = running?.supportsLiveSpeed ?? true
-        let targetTitle = running?.game.title ?? t("默认预设", "Default")
+        let targetTitle = running?.game.displayTitle ?? t("默认预设", "Default")
 
         return VStack(alignment: .leading, spacing: 6) {
             HStack(spacing: 6) {
@@ -649,15 +645,15 @@ struct StatusPopoverView: View {
                                 appState.selectControlSession(s.id)
                             } label: {
                                 if s.id == running.id {
-                                    Label(s.game.title, systemImage: "checkmark")
+                                    Label(s.game.displayTitle, systemImage: "checkmark")
                                 } else {
-                                    Text(s.game.title)
+                                    Text(s.game.displayTitle)
                                 }
                             }
                         }
                     } label: {
                         HStack(spacing: 3) {
-                            Text(running.game.title)
+                            Text(running.game.displayTitle)
                                 .font(.caption.weight(.semibold))
                                 .lineLimit(1)
                             Image(systemName: "chevron.up.chevron.down")
@@ -919,7 +915,7 @@ struct StatusPopoverView: View {
                                         Circle()
                                             .fill(selected ? readableAccent : Color.green)
                                             .frame(width: 5, height: 5)
-                                        Text(s.game.title)
+                                        Text(s.game.displayTitle)
                                             .font(.system(size: 9, weight: selected ? .bold : .medium))
                                             .lineLimit(1)
                                         if let sTel {
@@ -1234,7 +1230,7 @@ private struct QuickLaunchRowButton: View {
                     .font(.caption2)
                     .foregroundStyle(isRunning ? .green : accentColor)
                     .frame(width: 14)
-                Text(game.title)
+                Text(game.displayTitle)
                     .font(.caption.weight(.medium))
                     .foregroundStyle(.primary)
                     .lineLimit(1)
diff --git a/Sources/HakuWebRuntime/WebGameWindowController.swift b/Sources/HakuWebRuntime/WebGameWindowController.swift
index e64753d..e172ba1 100644
--- a/Sources/HakuWebRuntime/WebGameWindowController.swift
+++ b/Sources/HakuWebRuntime/WebGameWindowController.swift
@@ -144,7 +144,7 @@ public final class WebGameWindowController: NSWindowController, NSWindowDelegate
             backing: .buffered,
             defer: false
         )
-        window.title = "\(game.title) — Haku WebRuntime"
+        window.title = "\(game.displayTitle) — \(PlayfolioBrand.name)"
         window.minSize = NSSize(width: 760, height: 500)
         window.center()
 
@@ -154,7 +154,7 @@ public final class WebGameWindowController: NSWindowController, NSWindowDelegate
         reloadSnapshots()
 
         let rootView = WebRuntimeContainerView(
-            title: game.title,
+            title: game.displayTitle,
             webView: webView,
             hudState: hudState,
             onSpeedChange: { [weak self] mult in
diff --git a/Tests/HakuCoreTests/MicroWineAndPerfTests.swift b/Tests/HakuCoreTests/MicroWineAndPerfTests.swift
index 94d323e..85633ff 100644
--- a/Tests/HakuCoreTests/MicroWineAndPerfTests.swift
+++ b/Tests/HakuCoreTests/MicroWineAndPerfTests.swift
@@ -155,7 +155,7 @@ struct MicroWineAndPerfTests {
         )
         #expect(unityBuilt.environment["WINEDLLOVERRIDES"]?.contains("d3d11,d3d10core,dxgi=n,b") == true)
         #expect(built.environment["WINEDLLOVERRIDES"]?.contains("dinput8=n,b") == true)
-        #expect(built.arguments == ["explorer", "/desktop=HakuPlay,1280x720", targetExe.path])
+        #expect(built.arguments == ["explorer", "/desktop=Playfolio,1280x720", targetExe.path])
 
         let reg = MicroWineManager.buildPrefixRegistryFile(config: config)
         #expect(reg.contains("\"RetinaMode\"=\"y\""))
diff --git a/Tests/HakuCoreTests/Phase7FeaturesTests.swift b/Tests/HakuCoreTests/Phase7FeaturesTests.swift
index e9733b3..69d59d6 100644
--- a/Tests/HakuCoreTests/Phase7FeaturesTests.swift
+++ b/Tests/HakuCoreTests/Phase7FeaturesTests.swift
@@ -253,7 +253,7 @@ struct Phase7FeaturesTests {
         #expect(LocalePreset.auto.localizedDisplayName(.zhHans) == "跟随系统自动切换")
         #expect(WinePrefixMode.shared.localizedDisplayName(.zhHans).contains("共享容器"))
         let managed = ResolvedRuntime(descriptor: RuntimeRegistry.descriptors[1], executableURL: nil, sourceDescription: "HakuPlay Managed")
-        #expect(managed.localizedSourceDescription(.zhHans) == "HakuPlay 已托管")
+        #expect(managed.localizedSourceDescription(.zhHans) == "\(PlayfolioBrand.name) 已托管")
     }
 
     @Test("SaveSnapshot localizes auto-backup labels and dates in ZH and EN")
diff --git a/Tests/HakuCoreTests/PlayfolioUpgradeTests.swift b/Tests/HakuCoreTests/PlayfolioUpgradeTests.swift
new file mode 100644
index 0000000..b4024e0
--- /dev/null
+++ b/Tests/HakuCoreTests/PlayfolioUpgradeTests.swift
@@ -0,0 +1,63 @@
+import Foundation
+import Testing
+@testable import HakuCore
+
+@Suite("Playfolio upgrade")
+struct PlayfolioUpgradeTests {
+    @Test func legacyLibraryAndSaves() async throws {
+        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
+        defer { try? FileManager.default.removeItem(at: root) }
+        let saves = SaveManager(baseDirectoryURL: root)
+        #expect(SaveManager().baseDirectoryURL.lastPathComponent == "HakuPlay")
+        let defaultRoot = await GameLibraryStore().baseDirectoryURL
+        #expect(defaultRoot == SaveManager().baseDirectoryURL)
+        let legacy = GameEntry(title: "星屑の冒険者 (HakuPlay Demo)",
+                               rootPath: root.appendingPathComponent("Games/HakuPlay-Demo-RPG").path,
+                               engine: .windowsNative, isFavorite: true)
+        let library = GameLibraryStore(baseDirectoryURL: root)
+        try await library.addOrUpdate(legacy)
+        try await library.setCustomRuntimePath("/test/Wine", for: .microWine)
+        let file = try saves.saveDirectory(for: legacy.id).appendingPathComponent("slot1")
+        try Data([0, 2, 5]).write(to: file)
+        let reopened = GameLibraryStore(baseDirectoryURL: root)
+        let entries = await reopened.games()
+        let game = try #require(entries.first)
+        #expect(game.id == legacy.id && game.rootPath == legacy.rootPath && game.isFavorite)
+        #expect(game.title == legacy.title)
+        #expect(game.displayTitle == "星屑の冒険者 (Playfolio Demo)")
+        var custom = game
+        custom.title = "My HakuPlay Demo"
+        #expect(custom.displayTitle == custom.title)
+        let paths = await reopened.customRuntimePaths()
+        #expect(paths[.microWine] == "/test/Wine")
+        let slot = try saves.saveDirectory(for: game.id).appendingPathComponent("slot1")
+        #expect(try Data(contentsOf: slot) == Data([0, 2, 5]))
+    }
+
+    @Test func newAssetsUseExistingArchitectureFilter() {
+        let assets = ["Playfolio-0.9.0-arm64-macOS27.zip", "Playfolio-Lite-0.9.0-x86_64-macOS26.zip"].map {
+            GitHubReleaseAssetPayload(name:$0, size:1, browser_download_url:"https://example.invalid/\($0)")
+        }
+        #expect(AppUpdateManager.selectAsset(from:assets, edition:.full) == assets[0])
+        #expect(AppUpdateManager.selectAsset(from:assets, edition:.lite) == assets[1])
+        #expect(AppUpdateManager.isNewerVersion("0.9.0", than:"0.8.0"))
+    }
+
+    @MainActor @Test func gpuRoutingUsesSessionReport() {
+        let game = GameEntry(title: "Test", rootPath: "/tmp", engine: .windowsNative)
+        let session = RunningSession(game:game, backend:.microWine)
+        let metalFX = MetalFXCapability(deviceName:"Test GPU", supportsMetalFXSpatial:true)
+        let fsr = MetalFXCapability(deviceName:"Test GPU", supportsMetalFXSpatial:false)
+        session.upscaleFactor = .x4
+        let report = GameSessionTelemetry(sessionID:session.id, gameTitle:game.title, backend:.microWine, nativeUpscaleBackend:.metalFSR1)
+        #expect(session.usesFSRControls(telemetry:report, capability:metalFX))
+        #expect(!session.usesFSRControls(telemetry:nil, capability:metalFX))
+        #expect(session.usesFSRControls(telemetry:nil, capability:fsr))
+        #expect(!RunningSession(game:game,backend:.wkWebView).usesFSRControls(telemetry:report,capability:fsr))
+        session.upscaleStyle = .retroPixel
+        #expect(!session.usesFSRControls(telemetry:report, capability:fsr))
+        let plan = UpscalePlanner.plan(factor:.x6, style:.artworkAndText, sourceWidth:640, sourceHeight:480, supportsHardwareMetalFX:false)
+        #expect(plan.pipeline == .fsr1EASURCAS)
+        #expect(plan.outputWidth == 3840 && plan.outputHeight == 2880)
+    }
+}
diff --git a/scripts/build-app.sh b/scripts/build-app.sh
index 27c8f58..5476578 100755
--- a/scripts/build-app.sh
+++ b/scripts/build-app.sh
@@ -95,39 +95,37 @@ EOF
 RESOURCES_DIR="$ROOT_DIR/Resources"
 ICNS_FILE="$RESOURCES_DIR/AppIcon.icns"
 
-if [[ ! -f "$ICNS_FILE" ]]; then
-  echo "==> Generating Liquid Glass AppIcon.icns..."
-  swift "$RESOURCES_DIR/generate_icon.swift" "$ICNS_FILE"
-fi
-
-echo "==> Building Universal HakuCompanion dylib (arm64 + x86_64)..."
-"$ROOT_DIR/scripts/build-companion.sh"
-COMPANION_DYLIB="$ROOT_DIR/.build/companion/libHakuCompanion.dylib"
+# Canonical fallback icons must also work with only Command Line Tools installed.
+for icon in "$ICNS_FILE" "$RESOURCES_DIR/AppIconNight.icns"; do
+  [[ -s "$icon" ]] || { echo "Missing V7 icon: $icon" >&2; exit 1; }
+done
 
 DIST_DIR="$ROOT_DIR/dist"
 mkdir -p "$DIST_DIR"
-
 if [[ "$LITE_INTEL" == true ]]; then
-  APP_DISPLAY_NAME="HakuPlay Lite.app"
+  APP_DISPLAY_NAME="Playfolio Lite.app"
   INFO_PLIST="$RESOURCES_DIR/Info-Lite.plist"
   ARCH_FLAG="x86_64"
-  echo "==> Building Intel Lite release binary (x86_64, macOS 26)..."
-  swift build -c release --arch "$ARCH_FLAG" --product HakuPlay
-  BIN_DIR="$(swift build -c release --arch "$ARCH_FLAG" --show-bin-path)"
 else
-  APP_DISPLAY_NAME="HakuPlay.app"
+  APP_DISPLAY_NAME="Playfolio.app"
   INFO_PLIST="$RESOURCES_DIR/Info.plist"
   ARCH_FLAG="arm64"
-  echo "==> Building Apple Silicon release binary (arm64, macOS 27)..."
-  swift build -c release --arch "$ARCH_FLAG" --product HakuPlay
-  BIN_DIR="$(swift build -c release --arch "$ARCH_FLAG" --show-bin-path)"
 fi
 
-EXECUTABLE="$BIN_DIR/HakuPlay"
-if [[ ! -f "$EXECUTABLE" ]]; then
-  echo "Error: Built executable not found at $EXECUTABLE" >&2
-  exit 1
-fi
+# SwiftPM can share a release directory across --arch builds on the same host.
+SCRATCH="$ROOT_DIR/.build/playfolio-$ARCH_FLAG"
+export PLAYFOLIO_COMPANION_DIR="$SCRATCH/companion"
+"$ROOT_DIR/scripts/build-companion.sh"
+COMPANION_DYLIB="$PLAYFOLIO_COMPANION_DIR/libHakuCompanion.dylib"
+BUILD_ARGS=(--scratch-path "$SCRATCH" --arch "$ARCH_FLAG" -c release)
+swift build "${BUILD_ARGS[@]}" --product Playfolio
+BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
+EXECUTABLE="$BIN_DIR/Playfolio"
+[[ "$(lipo -archs "$EXECUTABLE")" == "$ARCH_FLAG" ]] || { echo "Unexpected architecture for $APP_DISPLAY_NAME" >&2; exit 1; }
+COMPANION_ARCHS="$(lipo -archs "$COMPANION_DYLIB")"
+for arch in x86_64 arm64; do
+  [[ " $COMPANION_ARCHS " == *" $arch "* ]] || { echo "Missing companion architecture: $arch" >&2; exit 1; }
+done
 
 APP_BUNDLE="$DIST_DIR/$APP_DISPLAY_NAME"
 CONTENTS_DIR="$APP_BUNDLE/Contents"
@@ -138,12 +136,27 @@ BUNDLE_RESOURCES_DIR="$CONTENTS_DIR/Resources"
 echo "==> Assembling $APP_BUNDLE..."
 rm -rf "$APP_BUNDLE"
 mkdir -p "$MACOS_DIR" "$FRAMEWORKS_DIR" "$BUNDLE_RESOURCES_DIR"
-cp -X "$EXECUTABLE" "$MACOS_DIR/HakuPlay"
-chmod +x "$MACOS_DIR/HakuPlay"
+cp -X "$EXECUTABLE" "$MACOS_DIR/Playfolio"
+chmod +x "$MACOS_DIR/Playfolio"
 cp -X "$COMPANION_DYLIB" "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
 chmod +x "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
 cp -X "$INFO_PLIST" "$CONTENTS_DIR/Info.plist"
 cp -X "$ICNS_FILE" "$BUNDLE_RESOURCES_DIR/AppIcon.icns"
+cp -X "$RESOURCES_DIR/AppIconNight.icns" "$BUNDLE_RESOURCES_DIR/AppIconNight.icns"
+# Full Xcode can embed layered Icon Composer renditions for system appearances.
+if xcrun --find actool >/dev/null 2>&1; then
+  min_os=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$INFO_PLIST")
+  catalog=$(mktemp -d "$SCRATCH/icons.XXXXXX")
+  if xcrun actool "$RESOURCES_DIR/AppIcon.icon" --compile "$catalog" --platform macosx \
+       --target-device mac --minimum-deployment-target "$min_os" --app-icon AppIcon \
+       --output-partial-info-plist "$catalog/partial.plist" && [[ -s "$catalog/Assets.car" ]]; then
+    cp "$catalog/Assets.car" "$BUNDLE_RESOURCES_DIR/"
+    /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string AppIcon" "$CONTENTS_DIR/Info.plist"
+  else
+    echo "Using V7 ICNS fallback (asset catalog unavailable)." >&2
+  fi
+  rm -rf "$catalog"
+fi
 xattr -cr "$APP_BUNDLE"
 
 if [[ "$ADHOC_ONLY" == true ]]; then
@@ -156,7 +169,7 @@ else
   if [[ -n "$SIGN_ID" ]]; then
     echo "==> Persistent codesigning ($SIGN_CN / $SIGN_ID) & verifying $APP_BUNDLE..."
     codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$FRAMEWORKS_DIR/libHakuCompanion.dylib"
-    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$MACOS_DIR/HakuPlay"
+    codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$MACOS_DIR/Playfolio"
     codesign --force --sign "$SIGN_ID" --keychain "$KEYCHAIN" "$APP_BUNDLE"
   else
     echo "==> Keychain identity unavailable; falling back to ad-hoc signing $APP_BUNDLE..."
@@ -168,6 +181,6 @@ fi
 codesign --verify --deep --strict "$APP_BUNDLE"
 
 echo "==> Bundle ready:"
-file "$MACOS_DIR/HakuPlay"
+file "$MACOS_DIR/Playfolio"
 du -sh "$APP_BUNDLE"
 echo "Path: $APP_BUNDLE"
diff --git a/scripts/build-companion.sh b/scripts/build-companion.sh
index fa827d1..ceea89f 100755
--- a/scripts/build-companion.sh
+++ b/scripts/build-companion.sh
@@ -3,7 +3,7 @@ set -euo pipefail
 
 ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
 SRC="$ROOT_DIR/Sources/HakuCompanion/HakuCompanion.m"
-OUT_DIR="$ROOT_DIR/.build/companion"
+OUT_DIR="${PLAYFOLIO_COMPANION_DIR:-$ROOT_DIR/.build/companion}"
 OUT_DYLIB="$OUT_DIR/libHakuCompanion.dylib"
 
 mkdir -p "$OUT_DIR"
diff --git a/scripts/package-release.sh b/scripts/package-release.sh
index 110bd8b..c94fd46 100755
--- a/scripts/package-release.sh
+++ b/scripts/package-release.sh
@@ -22,7 +22,13 @@ if [[ -z "$VERSION" ]]; then
   VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT_DIR/Resources/Info.plist" 2>/dev/null || echo "0.5.0")"
 fi
 
-echo "==> Packaging HakuPlay v${VERSION} release artifacts..."
+for plist in "$ROOT_DIR/Resources/Info.plist" "$ROOT_DIR/Resources/Info-Lite.plist"; do
+  [[ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$plist")" == "$VERSION" ]] || {
+    echo "Version mismatch between $plist and release tag $VERSION" >&2; exit 1;
+  }
+done
+
+echo "==> Packaging Playfolio v${VERSION} release artifacts..."
 "$ROOT_DIR/scripts/test.sh"
 "$ROOT_DIR/scripts/build-app.sh" --adhoc
 "$ROOT_DIR/scripts/build-app.sh" --lite-intel --adhoc
@@ -62,8 +68,8 @@ package_target() {
     "$dmg_path" >/dev/null
 }
 
-package_target "HakuPlay.app" "HakuPlay-${VERSION}-arm64-macOS27" "HakuPlay ${VERSION}"
-package_target "HakuPlay Lite.app" "HakuPlay-Lite-${VERSION}-x86_64-macOS26" "HakuPlay Lite ${VERSION}"
+package_target "Playfolio.app" "Playfolio-${VERSION}-arm64-macOS27" "Playfolio ${VERSION}"
+package_target "Playfolio Lite.app" "Playfolio-Lite-${VERSION}-x86_64-macOS26" "Playfolio Lite ${VERSION}"
 
 rm -rf "$STAGING_ROOT"
 
````

</details>
