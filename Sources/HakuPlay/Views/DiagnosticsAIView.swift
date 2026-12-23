import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private final class DiagnosticsAIViewModel: ObservableObject {
    @Published var selectedTemplate: AIDiagnosticPromptTemplate = .guideMe
    @Published var selectedSessionID: UUID?
    @Published var showingPatchSheet: Bool = false
    @Published var rawPatchText: String = ""
    @Published var patchPreview: AIFixPatchPreview?
    @Published var patchError: String?
    @Published var showingTokenPlaintext: Bool = false
}

struct DiagnosticsAIView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var vm = DiagnosticsAIViewModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private var selectedSession: StoredDiagnosticSession? {
        if let id = vm.selectedSessionID,
           let matched = appState.recentDiagnosticSessions.first(where: { $0.id == id }) {
            return matched
        }
        return appState.recentDiagnosticSessions.first
    }

    private var selectedGame: GameEntry? {
        if let s = selectedSession,
           let matched = appState.games.first(where: { $0.id == s.manifest.gameID }) {
            return matched
        }
        return appState.games.first
    }

    var body: some View {
        let promptResult = appState.buildAIDiagnosticPrompt(
            template: vm.selectedTemplate,
            game: selectedGame,
            session: selectedSession
        )

        VStack(alignment: .leading, spacing: 14) {
            // Pending MCP proposal approval banner
            if let proposal = appState.pendingMCPFixProposal {
                pendingProposalBanner(proposal)
            }

            // Card 1: AI Prompt Studio
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(
                            t("AI 排障提示词工作台 (Prompt Studio)", "AI Diagnostic Prompt Studio"),
                            systemImage: "wand.and.stars"
                        )
                        .font(.callout.weight(.semibold))
                        Text(t(
                            "自动汇总本机路径、硬件架构、commit 固定源码链接、去重脱敏日志与安全修复 Schema，一键复制给大模型排查。",
                            "Bundles real local paths, hardware info, commit-pinned source URLs, redacted compacted logs & safe fix schema."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("Commit \(String(PlayfolioBrand.gitCommit.prefix(7)))")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                        .foregroundStyle(.secondary)
                }

                // Target session selector
                HStack(spacing: 10) {
                    Text(t("诊断目标", "Target Session"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Menu {
                        if appState.recentDiagnosticSessions.isEmpty {
                            Text(t("暂无历史运行记录（将使用当前游戏配置）", "No diagnostic sessions yet (using current game config)"))
                        } else {
                            ForEach(appState.recentDiagnosticSessions) { session in
                                let active = selectedSession?.id == session.id
                                let exitText = session.manifest.exitCode.map { "Exit \($0)" } ?? t("运行中", "Running")
                                Button((active ? "✓  " : "    ") + "\(session.manifest.gameTitle) · \(exitText) · \(session.manifest.backend)") {
                                    vm.selectedSessionID = session.id
                                }
                                .accessibilityAddTraits(active ? .isSelected : [])
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.caption)
                            Text(selectedSession.map { "\($0.manifest.gameTitle) · \($0.manifest.backend)" }
                                 ?? (selectedGame?.displayTitle ?? t("暂无会话", "No session")))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: 360, alignment: .leading)

                    Button {
                        appState.refreshDiagnosticSessions()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(t("刷新最近诊断记录", "Refresh recent diagnostic sessions"))

                    Spacer()

                    Button(t("打开诊断目录", "Open Diagnostics")) {
                        appState.revealDiagnosticsFolderInFinder()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                // 3 Template Pills with visible checkmarks
                HStack(spacing: 8) {
                    ForEach(AIDiagnosticPromptTemplate.allCases) { template in
                        let isSelected = vm.selectedTemplate == template
                        Button {
                            vm.selectedTemplate = template
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                                Image(systemName: template.systemImage)
                                    .font(.caption2)
                                Text(template.shortTitle(lang))
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.65) : Color.primary.opacity(0.10), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .help(template.localizedSubtitle(lang))
                    }
                    Spacer()
                }

                Text(vm.selectedTemplate.localizedSubtitle(lang))
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                // Local source repository optional override
                HStack(spacing: 8) {
                    Text(t("本机源码仓库（可选）", "Local Source Repo (Optional)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(appState.settings.localSourceRepoPath.isEmpty
                         ? t("未配置（使用 GitHub Commit 固定链接）", "Not set (uses commit-pinned GitHub links)")
                         : appState.settings.localSourceRepoPath)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(t("选择目录...", "Choose...")) {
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
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                // Live stats & redaction badges
                HStack(spacing: 8) {
                    badgePill(
                        text: t("\(promptResult.charCount) 字符", "\(promptResult.charCount) chars"),
                        color: .secondary
                    )
                    badgePill(
                        text: "~\(promptResult.estimatedTokens) tokens",
                        color: .secondary
                    )
                    badgePill(
                        text: promptResult.redactionApplied
                            ? t("已脱敏敏感字段 ✓", "Secrets Redacted ✓")
                            : t("脱敏保护已启用 ✓", "Redaction Active ✓"),
                        color: .green
                    )
                    if promptResult.truncatedLogLines > 0 {
                        badgePill(
                            text: t("已折叠 \(promptResult.truncatedLogLines) 行日志", "Compacted \(promptResult.truncatedLogLines) lines"),
                            color: .orange
                        )
                    }
                    Spacer()
                }

                // Live scrollable Prompt preview
                ScrollView {
                    Text(promptResult.prompt)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(height: 220)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
                )

                // 4 primary actions
                HStack(spacing: 8) {
                    Button {
                        appState.copyAIDiagnosticPrompt(
                            template: vm.selectedTemplate,
                            game: selectedGame,
                            session: selectedSession
                        )
                    } label: {
                        Label(t("一键复制完整 Prompt", "Copy Full Prompt"), systemImage: "doc.on.doc.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button {
                        appState.exportDiagnosticBundle(game: selectedGame, session: selectedSession)
                    } label: {
                        Label(t("导出诊断包 (.zip)...", "Export Bundle (.zip)..."), systemImage: "archivebox.fill")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        vm.patchError = nil
                        vm.patchPreview = nil
                        vm.showingPatchSheet = true
                    } label: {
                        Label(t("粘贴 / 导入 AI 修复方案...", "Paste / Import AI Fix..."), systemImage: "square.and.arrow.down.fill")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .id("section-ai-studio")

            // Card 2: Opt-in Local Read-Only MCP Server & CLI Reference
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Label(
                                t("本地只读 MCP 调试服务（可选 · 默认关闭）", "Local Read-Only MCP Server (Opt-In)"),
                                systemImage: "network.badge.shield.half.filled"
                            )
                            .font(.callout.weight(.semibold))

                            let isRunning = appState.localMCPStatus.isRunning
                            Text(isRunning ? t("运行中", "Running") : t("已关闭", "Off"))
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background((isRunning ? Color.green : Color.secondary).opacity(0.18), in: Capsule())
                                .foregroundStyle(isRunning ? .green : .secondary)
                        }
                        Text(t(
                            "仅监听 127.0.0.1，强制 Bearer Token 鉴权与 Host 校验。AI Agent 可读取诊断与提交修复提案，绝不会静默修改任何设置。",
                            "Binds strictly to 127.0.0.1 with Bearer token & Host check. Read-only + proposal queue only; never mutates settings silently."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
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
                            Button(vm.showingTokenPlaintext ? t("隐藏令牌", "Hide Token") : t("显示令牌", "Show Token")) {
                                vm.showingTokenPlaintext.toggle()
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
                            Button(t("复制 MCP 客户端配置", "Copy Client Config")) {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(appState.localMCPServer.clientConfigSnippet(), forType: .string)
                                appState.flashSettingsNotice(t("已复制 MCP 客户端 JSON 配置", "Copied MCP client JSON config"))
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                        }

                        if vm.showingTokenPlaintext {
                            Text("Bearer \(appState.localMCPAuthToken)")
                                .font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled)
                                .padding(6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }

                        Text(t(
                            "已暴露工具：get_latest_session · list_games · inspect_game · get_override_schema · propose_fix_patch",
                            "Tools: get_latest_session · list_games · inspect_game · get_override_schema · propose_fix_patch"
                        ))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(Color.green.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.green.opacity(0.25), lineWidth: 1)
                    )
                }

                Divider().opacity(0.3)

                // Built-in --cli quick reference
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
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .id("section-local-mcp")
        }
        .onAppear {
            appState.refreshDiagnosticSessions()
            appState.syncLocalMCPServerState()
        }
        .sheet(isPresented: $vm.showingPatchSheet) {
            patchImportSheet
        }
    }

    @ViewBuilder
    private func pendingProposalBanner(_ proposal: AIFixPatchPreview) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(t(
                    "待审查：来自「\(proposal.sourceLabel)」的修复提案",
                    "Pending Review: Proposal from \(proposal.sourceLabel)"
                ))
                .font(.callout.weight(.semibold))
                Text(t(
                    "目标游戏：\(proposal.targetGameTitle) · \(proposal.diffs.count) 项变更（未自动应用）",
                    "Target: \(proposal.targetGameTitle) · \(proposal.diffs.count) change(s) (not yet applied)"
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button(t("审查变更...", "Review Diff...")) {
                vm.patchPreview = proposal
                vm.patchError = nil
                vm.showingPatchSheet = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            Button(t("忽略", "Dismiss")) {
                appState.pendingMCPFixProposal = nil
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(12)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.4), lineWidth: 1)
        )
    }

    private var patchImportSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("导入与审查 AI 修复方案 (playfolio-fix.json)", "Import & Review AI Fix Patch"))
                        .font(.headline)
                    Text(t(
                        "可直接粘贴大模型完整回复（自动提取 ```json 代码块）。危险字段会被强制拦截并告警，应用后仍可按 ⌘Z 一键撤回。",
                        "Paste a full AI reply (```json block auto-extracted). Unsafe fields are stripped with warnings. Undoable with ⌘Z."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Button(t("关闭", "Close")) {
                    vm.showingPatchSheet = false
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut(.escape, modifiers: [])
            }

            if vm.patchPreview == nil {
                HStack(spacing: 8) {
                    Button(t("从剪贴板粘贴", "Paste Clipboard")) {
                        if let str = NSPasteboard.general.string(forType: .string) {
                            vm.rawPatchText = str
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(t("从 JSON 文件导入...", "Import JSON File...")) {
                        let panel = NSOpenPanel()
                        panel.title = t("选择 playfolio-fix.json", "Choose playfolio-fix.json")
                        panel.allowedContentTypes = [.json, .plainText]
                        FilePanelPresenter.presentOpen(panel) { response, urls in
                            guard response == .OK, let url = urls.first,
                                  let data = try? Data(contentsOf: url) else { return }
                            Task { @MainActor in
                                vm.rawPatchText = String(decoding: data, as: UTF8.self)
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Spacer()
                }

                TextEditor(text: $vm.rawPatchText)
                    .font(.system(size: 11.5, design: .monospaced))
                    .frame(height: 190)
                    .padding(6)
                    .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                    )

                if let err = vm.patchError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack {
                    Spacer()
                    Button(t("解析并预览 Diff", "Parse & Preview Diff")) {
                        do {
                            let preview = try appState.previewAIFixPatch(
                                rawInput: vm.rawPatchText,
                                fallbackGameID: selectedGame?.id,
                                sourceLabel: t("手动粘贴", "Manual Paste")
                            )
                            vm.patchError = nil
                            vm.patchPreview = preview
                        } catch {
                            vm.patchError = error.localizedDescription
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(vm.rawPatchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } else if let preview = vm.patchPreview {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(
                            t("目标游戏：\(preview.targetGameTitle)", "Target: \(preview.targetGameTitle)"),
                            systemImage: "gamecontroller.fill"
                        )
                        .font(.callout.weight(.semibold))
                        Spacer()
                        Text(preview.sourceLabel)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }

                    if let summary = preview.document.summary, !summary.isEmpty {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !preview.rejectedFields.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "shield.slash.fill")
                                .foregroundStyle(.orange)
                            Text(t(
                                "已自动拦截并忽略不安全/未知字段：\(preview.rejectedFields.joined(separator: ", "))",
                                "Blocked unsafe or unknown fields: \(preview.rejectedFields.joined(separator: ", "))"
                            ))
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }

                    ScrollView {
                        VStack(spacing: 6) {
                            if preview.diffs.isEmpty {
                                Text(t("未检测到与当前设置不同的安全字段变更。", "No effective changes detected against current settings."))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 20)
                            } else {
                                ForEach(preview.diffs) { diff in
                                    HStack(spacing: 8) {
                                        Text(diff.localizedLabel(lang))
                                            .font(.caption.weight(.semibold))
                                            .frame(width: 170, alignment: .leading)
                                        Text(diff.beforeValue)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 5))
                                        Image(systemName: "arrow.right")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Text(diff.afterValue)
                                            .font(.system(size: 11, design: .monospaced).weight(.semibold))
                                            .foregroundStyle(.green)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                                        Spacer()
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
                                }
                            }
                        }
                    }
                    .frame(height: 170)

                    HStack {
                        Button(t("返回编辑", "Back")) {
                            vm.patchPreview = nil
                        }
                        .buttonStyle(.bordered)
                        Spacer()
                        Button(t("安全应用变更（可 ⌘Z 撤回）", "Apply Safe Changes (Undoable)")) {
                            appState.applyAIFixPatch(preview)
                            vm.patchPreview = nil
                            vm.rawPatchText = ""
                            vm.showingPatchSheet = false
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(preview.diffs.isEmpty)
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 640)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }

    private func badgePill(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
            .foregroundStyle(color)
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
