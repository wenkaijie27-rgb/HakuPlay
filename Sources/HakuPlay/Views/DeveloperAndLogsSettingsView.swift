import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class DeveloperSettingsUIModel: ObservableObject {
    @Published var showingTokenPlaintext: Bool = false
    @Published var confirmingClearAllLogs: Bool = false
}

/// Settings-only Developer, MCP, CLI & Diagnostic Log Retention view.
/// Contains zero duplication of the Main Window's player-facing AI Troubleshooter.
struct DeveloperAndLogsSettingsView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var ui = DeveloperSettingsUIModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        let stats = appState.diagnosticStorageStats

        // Section 1: Diagnostic Logs Storage & Automatic Cleanup
        Section(t("诊断日志与自动清理", "Diagnostic Logs & Auto-Cleanup")) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t(
                        "已保存 \(stats.totalSessions) 条日志（涉及 \(stats.gameCount) 款游戏）· 占用 \(RuntimeStorageManager.formatBytes(stats.totalBytes))",
                        "\(stats.totalSessions) log(s) across \(stats.gameCount) game(s) · \(RuntimeStorageManager.formatBytes(stats.totalBytes))"
                    ))
                    .font(.callout.weight(.medium))
                    Text(appState.diagnosticsStore.rootURL.path)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Button(t("打开目录", "Open Folder")) {
                    appState.revealDiagnosticsFolderInFinder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .id("section-diagnostics-logs")

            LabeledContent {
                Picker("", selection: Binding(
                    get: { appState.settings.diagnosticLogMaxSessionsPerGame },
                    set: { val in
                        appState.recordSettingsChange(
                            scope: .advancedRuntime,
                            titleZh: "修改每游戏日志保留条数",
                            titleEn: "Change Per-Game Log Limit"
                        ) {
                            appState.settings.diagnosticLogMaxSessionsPerGame = val
                        }
                        appState.syncDiagnosticRetentionPolicy()
                    }
                )) {
                    ForEach([3, 5, 10, 20, 50], id: \.self) { count in
                        Text(t("最近 \(count) 条", "Last \(count) runs")).tag(count)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
            } label: {
                SettingRowLabel(
                    t("每款游戏保留条数", "Runs Kept per Game"),
                    hint: t("按游戏独立计额，避免反复运行同一款游戏把其他游戏的崩溃日志挤掉；配额内会优先保留异常退出记录。", "Counted separately per game so one title never evicts another's crash logs. Recent crashes are prioritized.")
                )
            }

            LabeledContent {
                Picker("", selection: Binding(
                    get: { appState.settings.diagnosticLogMaxAgeDays },
                    set: { val in
                        appState.recordSettingsChange(
                            scope: .advancedRuntime,
                            titleZh: "修改日志自动过期天数",
                            titleEn: "Change Log Retention Days"
                        ) {
                            appState.settings.diagnosticLogMaxAgeDays = val
                        }
                        appState.syncDiagnosticRetentionPolicy()
                    }
                )) {
                    ForEach([7, 14, 30, 90], id: \.self) { days in
                        Text(t("\(days) 天", "\(days) days")).tag(days)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
            } label: {
                SettingRowLabel(
                    t("自动清理超过天数", "Auto-Expire After"),
                    hint: t("超过此天数的历史运行日志会在下次启动游戏或保存策略时自动清除。", "Archived logs older than this age are pruned automatically.")
                )
            }

            LabeledContent {
                Picker("", selection: Binding(
                    get: { appState.settings.diagnosticLogMaxSizeMB },
                    set: { val in
                        appState.recordSettingsChange(
                            scope: .advancedRuntime,
                            titleZh: "修改单条日志体积上限",
                            titleEn: "Change Max Log File Size"
                        ) {
                            appState.settings.diagnosticLogMaxSizeMB = val
                        }
                        appState.syncDiagnosticRetentionPolicy()
                    }
                )) {
                    ForEach([2, 5, 10, 20], id: \.self) { mb in
                        Text("\(mb) MB").tag(mb)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
            } label: {
                SettingRowLabel(
                    t("单条日志体积上限", "Max Size per Log"),
                    hint: t("防止个别引擎刷屏撑爆磁盘；超限时自动保留开头和结尾并标注截断。", "Prevents runaway logs from filling disk. Truncates the middle while preserving head and tail.")
                )
            }

            HStack(spacing: 8) {
                Button(t("立即清理过期/超额日志", "Prune Expired Logs")) {
                    appState.pruneExpiredDiagnosticLogs()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(t("清空全部历史日志...", "Clear All Logs..."), role: .destructive) {
                    ui.confirmingClearAllLogs = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(stats.totalSessions == 0)

                Spacer()
            }
        }

        // Section 2: Local Read-Only MCP Server
        Section(t("本地只读 MCP 调试服务", "Local Read-Only MCP Server")) {
            LabeledContent {
                HStack(spacing: 10) {
                    let isRunning = appState.localMCPStatus.isRunning
                    Text(isRunning ? t("运行中", "Running") : t("已关闭", "Off"))
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background((isRunning ? Color.green : Color.secondary).opacity(0.18), in: Capsule())
                        .foregroundStyle(isRunning ? .green : .secondary)

                    HakuToggleSwitch(isOn: Binding(
                        get: { appState.settings.enableLocalMCPServer },
                        set: { val in
                            appState.recordSettingsChange(
                                scope: .general,
                                titleZh: "切换本地 MCP 调试服务",
                                titleEn: "Toggle Local MCP Server"
                            ) {
                                appState.settings.enableLocalMCPServer = val
                            }
                            appState.syncLocalMCPServerState()
                        }
                    ))
                }
            } label: {
                SettingRowLabel(
                    t("启用本地 MCP 服务（默认关闭）", "Enable Local MCP Server (Opt-In)"),
                    hint: t("仅监听 127.0.0.1，强制 Bearer Token 鉴权与 Host 校验。AI Agent 可读取诊断并提交待审提案，绝不会静默修改任何设置。", "Binds strictly to 127.0.0.1 with Bearer token & Host check. Read-only tools + proposal approval queue only.")
                )
            }
            .id("section-local-mcp")

            if let err = appState.localMCPStatus.lastError, !err.isEmpty {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if appState.localMCPStatus.isRunning, let endpoint = appState.localMCPStatus.endpointURL {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(endpoint)
                            .font(.caption.monospaced().weight(.semibold))
                            .foregroundStyle(.green)
                            .textSelection(.enabled)
                        Spacer()
                        Button(ui.showingTokenPlaintext ? t("隐藏令牌", "Hide Token") : t("显示令牌", "Show Token")) {
                            ui.showingTokenPlaintext.toggle()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        Button(t("复制令牌", "Copy Token")) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(appState.localMCPAuthToken, forType: .string)
                            appState.flashSettingsNotice(t("已复制 MCP Bearer Token", "Copied MCP bearer token"))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        Button(t("重置令牌", "Rotate")) {
                            _ = appState.rotateLocalMCPToken()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        Button(t("复制配置 JSON", "Copy Config")) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(appState.localMCPServer.clientConfigSnippet(), forType: .string)
                            appState.flashSettingsNotice(t("已复制 MCP 客户端 JSON 配置", "Copied MCP client JSON config"))
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.mini)
                    }

                    if ui.showingTokenPlaintext {
                        Text("Bearer \(appState.localMCPAuthToken)")
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }

                    Text(t(
                        "暴露工具：get_latest_session · list_games · inspect_game · get_override_schema · propose_fix_patch",
                        "Tools: get_latest_session · list_games · inspect_game · get_override_schema · propose_fix_patch"
                    ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
        }

        // Section 3: Developer Options & CLI
        Section(t("开发者选项与命令行", "Developer Options & CLI")) {
            LabeledContent {
                HakuToggleSwitch(isOn: Binding(
                    get: { appState.settings.showAdvancedDeveloperTools },
                    set: { val in
                        appState.recordSettingsChange(
                            scope: .advancedRuntime,
                            titleZh: "切换单游戏开发者字段显示",
                            titleEn: "Toggle Custom Env & UserJS"
                        ) {
                            appState.settings.showAdvancedDeveloperTools = val
                        }
                    }
                ))
            } label: {
                SettingRowLabel(
                    t("在「游戏配置」中显示自定义环境变量与注入脚本", "Show Custom Env & UserJS in Game Config"),
                    hint: t("默认隐藏，避免普通玩家在单游戏设置弹窗中误触底层环境变量或自定义 UserJS。", "Hidden by default so casual players do not accidentally edit low-level env vars or custom UserJS.")
                )
            }
            .id("section-advanced-toggle")

            HStack(spacing: 8) {
                SettingRowLabel(
                    t("本机源码仓库（可选）", "Local Source Repo (Optional)"),
                    hint: t("配置后，「本机 Agent 排查」Prompt 会附带该路径以便 AI 直接读取本地源码；留空则使用 commit 固定 GitHub 链接。", "When set, the Local Agent prompt references this path; otherwise uses commit-pinned GitHub links.")
                )
                Spacer()
                Text(appState.settings.localSourceRepoPath.isEmpty
                     ? t("未配置", "Not set")
                     : appState.settings.localSourceRepoPath)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 220, alignment: .trailing)
                Button(t("选择...", "Choose...")) {
                    pickLocalSourceRepo()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                if !appState.settings.localSourceRepoPath.isEmpty {
                    Button(t("清除", "Clear")) {
                        appState.recordSettingsChange(
                            scope: .advancedRuntime,
                            titleZh: "清除本机源码仓库路径",
                            titleEn: "Clear local source repo path"
                        ) {
                            appState.settings.localSourceRepoPath = ""
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                let cliBin = "\(Bundle.main.bundlePath)/Contents/MacOS/Playfolio"
                let snippet = """
                "\(cliBin)" --cli diagnose latest --json
                "\(cliBin)" --cli list-games --json
                "\(cliBin)" --cli schema overrides
                "\(cliBin)" --cli validate-patch /path/to/playfolio-fix.json
                """
                HStack {
                    Text(t("内置只读命令行接口 (--cli)", "Built-In Read-Only CLI (--cli)"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(t("复制命令", "Copy Commands")) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(snippet, forType: .string)
                        appState.flashSettingsNotice(t("已复制 --cli 调试命令", "Copied --cli commands"))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                Text(snippet)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }

        // Section 4: Pointer to Main Window Troubleshooter
        Section(t("日常游戏排障", "Game Troubleshooting")) {
            HStack {
                Text(t("需要选择某款游戏的运行日志、填写故障现象并复制 Prompt 给大模型？", "Need to pick a game log, describe symptoms, and copy a Prompt for an LLM?"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    appState.openAIStudio(.diagnosticsLLM)
                } label: {
                    Label(t("打开「AI 排障助手」↗", "Open AI Troubleshooter ↗"), systemImage: "wand.and.stars")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .onAppear {
            appState.refreshDiagnosticSessions()
            appState.syncLocalMCPServerState()
        }
        .confirmationDialog(
            t("清空全部历史诊断日志？", "Clear All Archived Logs?"),
            isPresented: $ui.confirmingClearAllLogs,
            titleVisibility: .visible
        ) {
            Button(t("确认清空（保留运行中会话）", "Clear All (Keep Active)"), role: .destructive) {
                appState.clearAllDiagnosticLogs()
            }
            Button(t("取消", "Cancel"), role: .cancel) {}
        } message: {
            Text(t(
                "将删除 \(stats.totalSessions) 条历史日志（约 \(RuntimeStorageManager.formatBytes(stats.totalBytes))）。不会影响游戏库、存档或正在运行的游戏。",
                "Deletes \(stats.totalSessions) archived log(s) (~\(RuntimeStorageManager.formatBytes(stats.totalBytes))). Games, saves, and active runs are untouched."
            ))
        }
    }

    private func pickLocalSourceRepo() {
        let panel = NSOpenPanel()
        panel.title = t("选择本机 Playfolio 源码仓库目录", "Choose Local Playfolio Source Repository")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        FilePanelPresenter.presentOpen(panel) { response, urls in
            guard response == .OK, let url = urls.first else { return }
            Task { @MainActor in
                appState.recordSettingsChange(
                    scope: .advancedRuntime,
                    titleZh: "设置本机源码仓库路径",
                    titleEn: "Set local source repo path"
                ) {
                    appState.settings.localSourceRepoPath = url.path
                }
            }
        }
    }
}
