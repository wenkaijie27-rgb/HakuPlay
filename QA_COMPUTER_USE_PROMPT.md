# HakuPlay Computer-Use 像素级 QA 审阅 Prompt

你可以把下面这段 Prompt 直接复制给具备 Computer Use（桌面操控与视觉审阅）能力的 Gemini，对打包产物 `/Users/wenkaijie/HY/dist/HakuPlay.app` 进行端到端实机像素级核验与交互审计。

---

```markdown
你现在是一名资深 macOS 产品体验设计师兼 QA 测试工程师，拥有当前 Mac 桌面的 Computer Use 操作权限。请对本地应用 **HakuPlay**（位于 `/Users/wenkaijie/HY/dist/HakuPlay.app`）进行一次全面、真实、像素级严格的端到端桌面实测与视觉体验审阅。

请严格按以下 6 个场景逐步操作并截图观察（不要跳过，不要脑补）：

### 场景 1：克制原生的 macOS 暗色视觉、极窄防折行与卡片对齐
1. 启动 `/Users/wenkaijie/HY/dist/HakuPlay.app`。
2. 审阅主窗口视觉层次与对齐：
   - 检查左上角交通灯与侧边栏顶部 HakuPlay 品牌区、侧边栏 `36pt` 统一行高、底部 `Menu Bar Resident`（`Stays active when closed`）完整无截断。
   - 切换到 **Translation & OCR** 页面，将主窗口拖拽缩小到最小尺寸 **`840×580`**，检查顶部 `Import Folder`、`Import Archive`、`Local OCR` 三个按钮是否严格保持 **28pt 单行不折行**，优先由左侧标题区省略收缩。
   - 再放大到 `1400×900` 与全屏，检查表单宽度约束（`maxWidth: 860`）与开关右对齐。

### 场景 2：常驻后台生命周期、等高卡片与底部安全区隔离
1. 在主窗口点击 **Try Built-in Demo** 并观察游戏库卡片：若有含黄色警告横幅卡片与普通卡片并排，确认同行卡片**顶部与底部边缘严格齐平**；同时确认已切换到 **Micro-Wine** 的 KiriKiri2 / RGSS 游戏卡片**不再显示**“KirikiriSDL2 cannot load x86 DLL...”等过时黄色警告。
2. 启动多款游戏并点击 **Stop** 停止外部游戏：确认**不会**误弹 Exit 15 异常诊断卡片；切换到 `846×612` 极窄窗口下的 **Translation & OCR** 页面滚动到底端，确认底部悬浮胶囊**绝不压盖** `Test Endpoint` 按钮或左侧 `Menu Bar Resident` 卡片；当累积多条已退出会话时，确认最右侧的 `Clear` 按钮始终固定可见，左侧滚动列表在 `1pt` 竖线前呈现平滑右侧渐变遮罩而非生硬截断文字；单条 `×` 关闭与 `Clear` 清空均可直接生效。
3. 尝试按下 `⌘,` 快捷键，确认主窗口切换至 `Translation & Local OCR` 设置页；关闭主窗口确认 App 保持后台常驻且菜单栏图标显示运行中计数，重新激活后主窗口正常恢复。

### 场景 3：内置 Demo RPG 全链路（Reload 同步 + 即时 MTool 翻译 + Trainer + 变速）
1. 在游戏窗口中测试：
   - 切至第 2 句日语台词直接打开 `MTool (4)` → 原地即时刷新为中文；
   - 保持开启点击 `↻` 刷新 → 开关维持开启且首句自动显示中文；
   - 验证 `Test Sync fs.writeFileSync Save` / `Load`、`Trainer`（Gold/Var/Switch）与 `3x Speed`。

### 场景 4：多屏/当前活动屏幕 Local OCR 悬浮窗与占位文案
1. 在当前活动显示器点击 **Local OCR**（或按 `⇧⌘T`）呼出悬浮取景框。
2. 核对下方原文区与译文区占位文案分别为 `Original OCR text appears here...` 与 `Translated output appears here...`，控件无截断与遮挡。

### 场景 5：Tier 1/2/3 Runtime Governance、内置日志浮层与弹窗稳定性
1. 切换到 **Runtime Manager**，核对顶部汇总条（`X / 8 Installed · Y MB Managed`）与 `Check Updates` / `Open Folder` / `Install Log` / `Rescan` 按钮对齐与单行展示；点击 **Install Log** 验证直接弹出**内置深色只读日志 Sheet**（含 Refresh / Copy / Reveal in Finder / Close）。
2. 点击 **Check Updates**，验证并发探测包含 `Micro-Wine (CrossOver 23.7 wine32on64)` 在内的全部 8 个外部运行时最新版本，并核对顶部显示 `HakuPlay v0.5.1` 与 `Check App Release`；若任意单项受网络波动出现 `Check failed · Retry`，核对鼠标悬停可看具体原因且点击可直接单独重试该项。
3. 点击 `EasyRPG Player` 或 `Micro-Wine (CrossOver 23.7 wine32on64)` 的 `One-Click Install` → 下载进度与速度（`MB/s`）出现后点击 `Cancel`，验证**静默回到初始态且不出现红色报错**。
4. 点击 `Uninstall` 弹窗与游戏卡片的 `Game Configuration` 设置 Sheet：测试顶部 **Quick Preset**（如 `KiriKiri2 Chinese (DLL + WineD3D)`）一键应用后，下拉框右侧出现绿色 `✓ Applied` 反馈徽章；切换 `Runtime Backend` 到 `Micro-Wine (CrossOver wine32on64)` 后确认表单自动延展至足够高度、下方 `Container Prefix` 等所有 Tier 3 选项无需滚动即可完整呈现。
5. 滚动到底部 **Tier 3 · Windows Compatibility Layer (Micro-Wine)**：
   - 检查 `Micro-Wine (CrossOver 23.7 wine32on64)` 主卡片具备完整治理按钮（若当前已安装旧版 Wine WoW64，底部容器卡片右侧应显示橙色 `Wine WoW64 (Upgrade Available)`；升级后变为绿色 `CrossOver wine32on64`）；
   - 检查下方 `Micro-Wine Container & DXMT Tools` 卡片与 `Default Container Prefix` 状态胶囊（自动完成 CJK 字体迁移后应显示绿色 `Initialized (CJK Fonts Ready)`）以及全部容器按钮布局清晰无截断；
   - 运行含 Win32 菜单栏的游戏时确认左上角菜单文字清晰渲染，不再显示 `□□□` 方框；若启动任意兼容受限的外部游戏失败，确认 **LaunchDiagnosticSheet** 正文术语一致并正常展示根因分析与一键修复按钮。

### 场景 6：输出像素级缺陷审阅报告
请按以下格式输出最终审阅报告：
1. **总体评分（1~10 分）与一句话体验总结**
2. **已通过的关键验证项**
3. **发现的像素级 / 交互问题（按 P0 / P1 / P2 分级）**
4. **最值得优先打磨的 3 个视觉或体验细节**
```
