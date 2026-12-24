# Playfolio 专属规范（APP_PROFILE）

本文件与 [MAC_APP_CHANGE_GATE.md](MAC_APP_CHANGE_GATE.md)（通用变更核查规范 2.0）配套使用。优先级：**用户最新指示 > 本文件 > `MAC_APP_CHANGE_GATE.md`**。

## 1. 产品身份与规范路径

| 项目 | Playfolio（Apple Silicon） | Playfolio Lite（Intel） |
|---|---|---|
| 系统最低要求 | macOS 27+（`arm64`） | macOS 26+（`x86_64`） |
| Bundle ID | `io.github.hakuplay.HakuPlay` | `io.github.hakuplay.HakuPlayLite` |
| 规范交付包 | `dist/Playfolio.app` | `dist/Playfolio Lite.app` |
| 通用伴生动态库 | `libHakuCompanion.dylib`（`x86_64 arm64` 通用二进制） | 同左 |
| 内部数据根目录 | `~/Library/Application Support/HakuPlay/`（历史兼容保留原目录名） | 同左 |
| 诊断日志根目录 | `~/Library/Application Support/HakuPlay/Diagnostics/`（按游戏子目录 `games/<slug>-<id>/` 存放，兼容读取旧版 `sessions/`） | 同左 |
| 汉化副本默认目录 | `~/Library/Application Support/HakuPlay/TranslatedGames/` | 同左 |
| 受管运行时目录 | `~/Library/Application Support/HakuPlay/Runtimes/` | 同左 |
| GitHub 仓库 | `https://github.com/wenkaijie27-rgb/HakuPlay` | 同左 |

## 2. 双架构对等与硬件决策

- 除硬件专属路径（Apple Silicon MetalFX / Rosetta 2 vs Intel FSR 1.0）外，`arm64` 与 `x86_64` 功能 **100% 对等**，双端同源编译通过。
- 性能与增强策略必须按运行时硬件能力决策（`MetalFXCapability` / `HardwareProfile`），严禁按本机 M2 写死策略。

## 3. 持久签名与单包交付纪律

- `dist/` 目录下**仅保留**规范路径 `Playfolio.app` 与 `Playfolio Lite.app`，严禁遗留多份同 Bundle ID 的候选旧包干扰 LaunchServices 与 TCC。
- 每次打包必须确认无运行中进程（禁止覆盖正在运行的 `.app`），并核验：
  - `codesign --verify --deep --strict` 通过
  - 持久签名证书指纹一致（重签失败必须中止更新，绝不静默降级为 ad-hoc）
  - `lipo -archs` 确认 `libHakuCompanion.dylib` 为 `x86_64 arm64`
  - `Info.plist` 内 `PlayfolioGitCommit` 与 `CFBundleVersion` 匹配最新提交
  - 执行 `lsregister -f` 重新注册规范包

## 4. 代码与产品红线

- **零 `@State`**：视图内临时状态一律使用 `@StateObject` / `@Observable` ViewModel。
- **零 `runModal()`**：文件面板统一经 `FilePanelPresenter` 以 Sheet 模态展示并显式 `orderOut(nil)`。
- **零 `xcrun metal`** / **零捆绑 AI 模型** / **零 LocalOCR 依赖** / **零 `"Safari"` 营销类比文案**。
- **零绕过反爬 / 验证码 / HTTP 429**：限流时如实提示用户。
- **数据安全**：永不修改用户原始游戏目录、真实存档或默认 Wine 前缀；敏感 Key/Token 默认不写入备份、日志或诊断 Prompt。

## 5. 标准快捷键总表

| 快捷键 | 功能 | 入口 |
|---|---|---|
| `⌘,` | 打开设置 | App 菜单 / 主窗左下角 |
| `⇧⌘,` | 自定义菜单栏弹窗 | App 菜单 |
| `⌥⌘U` | 检查应用更新 | App 菜单 |
| `⇧⌘F` | 在设置中搜索 | 编辑菜单 |
| `⇧⌘T` | 切换 Local OCR 侧边实时翻译窗 | 工具菜单 / 全局热键 / 顶栏 |
| `⌥⌘M` | 全部运行中游戏静音 / 恢复 | 工具菜单 |
| `⌘O` / `⇧⌘O` | 导入游戏文件夹 / 压缩包 | 文件菜单 |
| `⌘D` | 发现免费游戏 / URL 导入 | 文件菜单 |
| `⌘1`–`⌘5` | 切换主窗口侧栏视图 | 前往菜单 |
| `⌘Z` / `⇧⌘Z` | 撤回 / 重做设置变更 | 编辑菜单 / 设置工具栏 |

## 6. 交接、Git 与发布纪律

- 每次对话结束前按洛杉矶本地时间（`date "+%Y-%m-%d %H:%M %Z"`）更新 [CODEX_HANDOFF.md](CODEX_HANDOFF.md) 与 [PROGRESS.md](PROGRESS.md)，保留历史并写明本轮 `MAC_APP_CHANGE_GATE.md` 第五节格式的核对记录。
- 历史未跟踪文件 `docs/F1*`、`docs/G*`、`scripts/qa/` 严禁误暂存。
- 未经用户明确授权，**禁止** `git push` 或创建 GitHub Release。

## 7. 诊断日志默认保留策略

- 每款游戏最多保留：**10 条**（优先保留异常退出记录）
- 自动清理过期天数：**14 天**
- 单条日志体积上限：**5 MB**（超限保留首尾并标记截断）
- 均可在 `设置 → 高级 → 开发者与日志` 手动调整与一键清理。
