import AppKit
import HakuCore
import SwiftUI
import UniformTypeIdentifiers

private struct TroubleshooterGameChoice: Identifiable, Hashable {
    let id: UUID
    let title: String
    let runCount: Int
    let hasRecentCrash: Bool
    let isInLibrary: Bool
}

@MainActor
private final class AITroubleshooterViewModel: ObservableObject {
    @Published var selectedGameID: UUID?
    @Published var selectedSessionID: UUID?
    @Published var includeLog: Bool = true
    @Published var selectedSymptoms: Set<DiagnosticSymptom> = []
    @Published var userDescription: String = ""
    @Published var selectedTemplate: AIDiagnosticPromptTemplate = .guideMe
    @Published var viewingLogSession: StoredDiagnosticSession?
    @Published var pendingDeleteSession: StoredDiagnosticSession?
    @Published var showingPatchSheet: Bool = false
    @Published var rawPatchText: String = ""
    @Published var patchPreview: AIFixPatchPreview?
    @Published var patchError: String?
}

/// Player-focused AI Troubleshooter in the Main Window.
/// Zero developer settings (MCP, --cli, local repo path, retention) live here.
struct AITroubleshooterView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var vm = AITroubleshooterViewModel()

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    private var gameChoices: [TroubleshooterGameChoice] {
        let grouped = Dictionary(grouping: appState.recentDiagnosticSessions, by: { $0.manifest.gameID })
        var seen: Set<UUID> = []
        var result: [TroubleshooterGameChoice] = []

        for game in appState.games {
            seen.insert(game.id)
            let runs = grouped[game.id] ?? []
            result.append(TroubleshooterGameChoice(
                id: game.id,
                title: game.displayTitle,
                runCount: runs.count,
                hasRecentCrash: runs.first?.outcome.isAbnormal ?? false,
                isInLibrary: true
            ))
        }

        // Include archived logs for games removed from library, deduplicated by gameID.
        for (gid, runs) in grouped where !seen.contains(gid) {
            if let newest = runs.first {
                result.append(TroubleshooterGameChoice(
                    id: gid,
                    title: newest.manifest.gameTitle,
                    runCount: runs.count,
                    hasRecentCrash: newest.outcome.isAbnormal,
                    isInLibrary: false
                ))
            }
        }

        return result
    }

    private var activeGameChoice: TroubleshooterGameChoice? {
        if let id = vm.selectedGameID,
           let matched = gameChoices.first(where: { $0.id == id }) {
            return matched
        }
        return gameChoices.first
    }

    private var selectedGameEntry: GameEntry? {
        guard let id = activeGameChoice?.id else { return nil }
        return appState.games.first(where: { $0.id == id })
    }

    private var sessionsForSelectedGame: [StoredDiagnosticSession] {
        guard let gid = activeGameChoice?.id else { return [] }
        return appState.recentDiagnosticSessions
            .filter { $0.manifest.gameID == gid }
            .sorted { $0.manifest.startedAt > $1.manifest.startedAt }
    }

    private var selectedSession: StoredDiagnosticSession? {
        guard vm.includeLog else { return nil }
        let list = sessionsForSelectedGame
        if let id = vm.selectedSessionID,
           let matched = list.first(where: { $0.id == id }) {
            return matched
        }
        return list.first
    }

    private var orderedSymptoms: [DiagnosticSymptom] {
        DiagnosticSymptom.allCases.filter { vm.selectedSymptoms.contains($0) }
    }

    var body: some View {
        let promptResult = appState.buildAIDiagnosticPrompt(
            template: vm.selectedTemplate,
            game: selectedGameEntry,
            session: selectedSession,
            userSymptoms: orderedSymptoms,
            userDescription: vm.userDescription,
            allowFallbackToLatestSession: false
        )

        VStack(alignment: .leading, spacing: 14) {
            if let proposal = appState.pendingMCPFixProposal {
                pendingProposalBanner(proposal)
            }

            // Step 1 & 2: Pick Game (deduplicated) + Pick Specific Run Log
            gameAndLogCard

            // Step 3: Tell the AI What Went Wrong
            userSymptomsCard

            // Step 4: Live Prompt Preview & Actions
            promptStudioCard(promptResult: promptResult)
        }
        .onAppear {
            appState.refreshDiagnosticSessions()
            consumePendingJumpTarget()
            if vm.selectedGameID == nil {
                vm.selectedGameID = gameChoices.first?.id
            }
        }
        .onChange(of: appState.pendingTroubleshooterGameID) { _, _ in
            consumePendingJumpTarget()
        }
        .sheet(isPresented: $vm.showingPatchSheet) {
            patchImportSheet
        }
        .sheet(item: $vm.viewingLogSession) { session in
            StoredLogPreviewSheet(session: session)
        }
        .confirmationDialog(
            t("删除此条运行日志？", "Delete This Run Log?"),
            isPresented: Binding(
                get: { vm.pendingDeleteSession != nil },
                set: { if !$0 { vm.pendingDeleteSession = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = vm.pendingDeleteSession {
                Button(t("删除日志（不影响游戏与存档）", "Delete Log (Keep Game & Saves)"), role: .destructive) {
                    let wasSelected = (vm.selectedSessionID == target.id)
                    appState.deleteDiagnosticSession(target)
                    if wasSelected {
                        vm.selectedSessionID = nil
                    }
                    vm.pendingDeleteSession = nil
                }
                Button(t("取消", "Cancel"), role: .cancel) {
                    vm.pendingDeleteSession = nil
                }
            }
        } message: {
            if let target = vm.pendingDeleteSession {
                Text(t(
                    "将删除「\(target.manifest.gameTitle)」于 \(target.formattedExactTimestamp()) 的日志（\(RuntimeStorageManager.formatBytes(target.logFileSizeBytes))）。",
                    "Removes the log for \"\(target.manifest.gameTitle)\" from \(target.formattedExactTimestamp()) (\(RuntimeStorageManager.formatBytes(target.logFileSizeBytes)))."
                ))
            }
        }
    }

    // MARK: - Step 1 & 2 Card

    private var gameAndLogCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label(t("1. 选择游戏与运行日志", "1. Choose Game & Run Log"), systemImage: "doc.text.magnifyingglass")
                    .font(.headline)
                InfoHintButton(
                    title: t("日志如何管理", "How Logs Are Managed"),
                    message: t(
                        "每款游戏各自独立保存带时间戳的运行日志（默认保留 10 条、14 天自动清理、单文件上限 5 MB）。如需调整清理策略或管理开发者工具，请前往「设置 → 开发者与日志」。",
                        "Each game stores its own timestamped logs (default: 10 runs, 14-day expiry, 5 MB cap). Adjust retention or developer tools in Settings → Developer & Logs."
                    )
                )
                Spacer()
                Button {
                    appState.refreshDiagnosticSessions()
                } label: {
                    Label(t("刷新", "Refresh"), systemImage: "arrow.clockwise")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                // Row 1: Game Picker (Strictly deduplicated — one entry per game)
                GridRow {
                    Text(t("游戏", "Game"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 64, alignment: .leading)

                    Menu {
                        if gameChoices.isEmpty {
                            Text(t("游戏库为空，且暂无历史日志", "No games or diagnostic logs yet"))
                        } else {
                            ForEach(gameChoices) { choice in
                                let active = activeGameChoice?.id == choice.id
                                let suffix = gameChoiceSummarySuffix(choice)
                                Button((active ? "✓  " : "    ") + "\(choice.title)\(suffix)") {
                                    vm.selectedGameID = choice.id
                                    vm.selectedSessionID = nil
                                    vm.includeLog = true
                                }
                                .accessibilityAddTraits(active ? .isSelected : [])
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "gamecontroller.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let choice = activeGameChoice {
                                Text(choice.title)
                                    .font(.callout.weight(.medium))
                                    .lineLimit(1)
                                Text(gameChoiceSummarySuffix(choice))
                                    .font(.caption)
                                    .foregroundStyle(choice.hasRecentCrash ? Color.orange : Color.secondary)
                                    .lineLimit(1)
                            } else {
                                Text(t("暂无可选游戏", "No games available"))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .menuStyle(.borderlessButton)
                }

                // Row 2: Run Log Picker (scoped strictly to the chosen game)
                GridRow {
                    Text(t("运行日志", "Run Log"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 64, alignment: .leading)

                    HStack(spacing: 8) {
                        Menu {
                            let runs = sessionsForSelectedGame
                            if !runs.isEmpty {
                                ForEach(runs) { session in
                                    let active = vm.includeLog && selectedSession?.id == session.id
                                    Button((active ? "✓  " : "    ") + runMenuLabel(for: session)) {
                                        vm.includeLog = true
                                        vm.selectedSessionID = session.id
                                    }
                                    .accessibilityAddTraits(active ? .isSelected : [])
                                }
                                Divider()
                            }
                            let configOnly = !vm.includeLog || runs.isEmpty
                            Button((configOnly ? "✓  " : "    ") + t("仅凭当前配置排查（不附带历史日志）", "Config only (no run log attached)")) {
                                vm.includeLog = false
                                vm.selectedSessionID = nil
                            }
                            .accessibilityAddTraits(configOnly ? .isSelected : [])
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: selectedSession != nil ? "clock.fill" : "slider.horizontal.3")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let s = selectedSession {
                                    Circle()
                                        .fill(outcomeColor(s.outcome))
                                        .frame(width: 6.5, height: 6.5)
                                    Text(runMenuLabel(for: s))
                                        .font(.callout)
                                        .lineLimit(1)
                                } else {
                                    Text(sessionsForSelectedGame.isEmpty
                                        ? t("该游戏暂无运行日志（将仅附带当前配置）", "No run logs for this game yet (config only)")
                                        : t("仅凭当前配置排查（未附带历史日志）", "Config only (no run log attached)"))
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .menuStyle(.borderlessButton)

                        if let s = selectedSession {
                            Button {
                                vm.viewingLogSession = s
                            } label: {
                                Image(systemName: "doc.text")
                                    .frame(width: 20, height: 20)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help(t("查看完整日志内容", "View full log"))
                            .accessibilityLabel(t("查看完整日志", "View full log"))

                            Button {
                                NSWorkspace.shared.activateFileViewerSelecting([s.runtimeLogURL])
                            } label: {
                                Image(systemName: "folder")
                                    .frame(width: 20, height: 20)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help(t("在 Finder 中显示该日志文件", "Reveal log file in Finder"))
                            .accessibilityLabel(t("在 Finder 中显示日志", "Reveal log in Finder"))

                            Button(role: .destructive) {
                                vm.pendingDeleteSession = s
                            } label: {
                                Image(systemName: "trash")
                                    .frame(width: 20, height: 20)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(s.outcome == .running)
                            .help(s.outcome == .running
                                ? t("运行中的日志暂不可删除", "Active session log cannot be deleted")
                                : t("删除此条运行日志", "Delete this run log"))
                            .accessibilityLabel(t("删除此条日志", "Delete this log"))
                        }
                    }
                }
            }

            // Compact Run Digest Strip (immediately shows what selecting a log changes)
            if let s = selectedSession {
                let errCount = appState.diagnosticsStore.readErrors(for: s).count
                HStack(spacing: 10) {
                    badgePill(text: s.outcome.localizedBadge(lang), color: outcomeColor(s.outcome))
                    Text(s.userFacingBackendName(lang))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(s.formattedDuration(lang))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(errCount > 0
                        ? t("\(errCount) 条报错", "\(errCount) error(s)")
                        : t("无报错记录", "No errors logged"))
                        .font(.caption2)
                        .foregroundStyle(errCount > 0 ? Color.orange : Color.secondary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(RuntimeStorageManager.formatBytes(s.logFileSizeBytes))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(s.manifest.runtimeLogFileName)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else if sessionsForSelectedGame.isEmpty {
                Text(t("还没有运行过这款游戏，仍可在下方描述你想提前排查或调整的问题。", "No run logs yet for this game — describe your question below to generate a config-based prompt."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Step 3 Card: User Symptoms & Free Description

    private var userSymptomsCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Label(t("2. 说说你遇到的问题", "2. Describe What Happened"), systemImage: "bubble.left.and.text.bubble.right.fill")
                    .font(.headline)
                InfoHintButton(
                    title: t("为什么填写现象很重要", "Why Symptoms Matter"),
                    message: t(
                        "黑屏、卡顿、无声音或操作失灵时，游戏往往不会崩溃报错（日志仍是正常退出）。你勾选的现象和补充说明会放在 Prompt 最顶部，让大模型优先围绕你实际看到的问题排查。",
                        "Issues like black screens, stutter, or missing audio rarely crash the process. Your checked tags and notes are placed at the very top of the Prompt so the LLM focuses on what you actually experienced."
                    )
                )
                Spacer()
                if !vm.selectedSymptoms.isEmpty || !vm.userDescription.isEmpty {
                    Button(t("清空描述", "Clear")) {
                        vm.selectedSymptoms.removeAll()
                        vm.userDescription = ""
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(DiagnosticSymptom.allCases) { symptom in
                    let isSelected = vm.selectedSymptoms.contains(symptom)
                    Button {
                        if isSelected {
                            vm.selectedSymptoms.remove(symptom)
                        } else {
                            vm.selectedSymptoms.insert(symptom)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.caption)
                                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            Image(systemName: symptom.systemImage)
                                .font(.system(size: 11))
                                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            Text(symptom.localizedTitle(lang))
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.045),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityValue(isSelected ? t("已选中", "Selected") : "")
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $vm.userDescription)
                    .font(.callout)
                    .scrollContentBackground(.hidden)
                    .frame(height: 82)
                    .padding(6)

                if vm.userDescription.isEmpty {
                    Text(t(
                        "补充描述（可选）：例如「进入标题界面点击开始后黑屏，但背景音乐还在播放；调整窗口大小后依然没有画面」……",
                        "Optional details: e.g., \"Screen turns black right after clicking Start on the title screen, while BGM keeps playing...\""
                    ))
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 12)
                    .allowsHitTesting(false)
                }
            }
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Step 4 Card: Prompt Preview & Actions

    private func promptStudioCard(promptResult: AIDiagnosticPromptResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label(t("3. 复制排障 Prompt 与导入修复", "3. Copy Prompt & Apply Safe Fix"), systemImage: "wand.and.stars")
                    .font(.headline)
                Spacer()
                Text("Commit \(String(PlayfolioBrand.gitCommit.prefix(7)))")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                    .foregroundStyle(.secondary)
            }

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

            HStack(spacing: 8) {
                badgePill(text: t("\(promptResult.charCount) 字符", "\(promptResult.charCount) chars"), color: .secondary)
                badgePill(text: "~\(promptResult.estimatedTokens) tokens", color: .secondary)
                badgePill(text: t("已脱敏敏感字段 ✓", "Secrets Redacted ✓"), color: .green)
                if !vm.selectedSymptoms.isEmpty || !vm.userDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    badgePill(text: t("已置顶你的问题描述 ✓", "Your Notes Included ✓"), color: Color.accentColor)
                }
                if promptResult.truncatedLogLines > 0 {
                    badgePill(
                        text: t("已折叠 \(promptResult.truncatedLogLines) 行重复/过长日志", "Compacted \(promptResult.truncatedLogLines) lines"),
                        color: .orange
                    )
                }
                Spacer()
            }

            ScrollView {
                Text(promptResult.prompt)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(height: 210)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
            )

            HStack(spacing: 8) {
                Button {
                    appState.copyAIDiagnosticPrompt(
                        template: vm.selectedTemplate,
                        game: selectedGameEntry,
                        session: selectedSession,
                        userSymptoms: orderedSymptoms,
                        userDescription: vm.userDescription,
                        allowFallbackToLatestSession: false
                    )
                } label: {
                    Label(t("一键复制完整 Prompt", "Copy Full Prompt"), systemImage: "doc.on.doc.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    appState.exportDiagnosticBundle(
                        game: selectedGameEntry,
                        session: selectedSession,
                        userSymptoms: orderedSymptoms,
                        userDescription: vm.userDescription,
                        allowFallbackToLatestSession: false
                    )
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
    }

    // MARK: - Pending MCP Proposal Banner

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

    // MARK: - Safe Fix Patch Sheet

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
                                fallbackGameID: selectedGameEntry?.id,
                                sourceLabel: t("手动粘贴", "Manual Paste")
                            )
                            vm.patchError = nil
                            vm.patchPreview = preview
                        } catch {
                            vm.patchError = error.localizedDescription
                        }
                    }
                    .buttonStyle(.borderedProminent)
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

    // MARK: - Helpers

    private func consumePendingJumpTarget() {
        if let gid = appState.pendingTroubleshooterGameID {
            vm.selectedGameID = gid
            vm.includeLog = true
            vm.selectedSessionID = appState.pendingTroubleshooterSessionID
            appState.pendingTroubleshooterGameID = nil
            appState.pendingTroubleshooterSessionID = nil
        }
    }

    private func gameChoiceSummarySuffix(_ choice: TroubleshooterGameChoice) -> String {
        if choice.runCount == 0 {
            return t("（暂无日志）", " (no logs)")
        }
        if choice.hasRecentCrash {
            return t("（\(choice.runCount) 条 · 最近异常）", " (\(choice.runCount) · crashed)")
        }
        return t("（\(choice.runCount) 条日志）", " (\(choice.runCount) logs)")
    }

    private func runMenuLabel(for session: StoredDiagnosticSession) -> String {
        let time = session.formattedLocalTimestamp(lang)
        let dur = session.formattedDuration(lang)
        let status = session.outcome.localizedBadge(lang)
        let size = RuntimeStorageManager.formatBytes(session.logFileSizeBytes)
        return "\(time)（\(dur)）· \(status) · \(size)"
    }

    private func outcomeColor(_ outcome: DiagnosticSessionOutcome) -> Color {
        switch outcome {
        case .running: .green
        case .normalExit: .secondary
        case .stoppedByUser: .blue
        case .crashed: .red
        }
    }

    private func badgePill(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
            .foregroundStyle(color)
    }
}

private struct StoredLogPreviewSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let session: StoredDiagnosticSession

    private var lang: AppLanguage { appState.settings.appLanguage }
    private func t(_ zh: String, _ en: String) -> String { L10n.t(zh, en, lang) }

    var body: some View {
        let logText = appState.diagnosticsStore.readRuntimeLog(for: session, maxBytes: 256_000)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(session.manifest.gameTitle) — \(session.formattedExactTimestamp())")
                        .font(.headline)
                    Text("\(session.userFacingBackendName(lang)) · \(session.outcome.localizedBadge(lang)) · \(session.manifest.runtimeLogFileName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Button(t("复制", "Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(logText, forType: .string)
                    appState.showToast(t("已复制日志文件全文", "Copied log text"))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(t("在 Finder 显示", "Reveal in Finder")) {
                    NSWorkspace.shared.activateFileViewerSelecting([session.runtimeLogURL])
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(t("关闭", "Close")) { dismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(14)

            Divider().opacity(0.35)

            ScrollView {
                Text(logText.isEmpty ? t("该次运行没有输出日志。", "No log output was recorded for this run.") : logText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(14)
            }
        }
        .frame(width: 720, height: 460)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }
}
