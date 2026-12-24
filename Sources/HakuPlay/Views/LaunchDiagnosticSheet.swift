import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class LaunchDiagnosticNoticeModel: ObservableObject {
    @Published var message: String?

    func flash(_ text: String) {
        message = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.message == text {
                self?.message = nil
            }
        }
    }
}

struct LaunchDiagnosticSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var notice = LaunchDiagnosticNoticeModel()
    let report: LaunchDiagnosticReport

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.orange)
                    .frame(width: 36, height: 36)
                    .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(report.title)
                        .font(.headline.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Text(report.game.displayTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(report.backend.shortBadgeName)
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                        if let code = report.exitCode {
                            Text("Exit \(code)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.red.opacity(0.18), in: Capsule())
                                .foregroundStyle(.red)
                        }
                    }
                }

                Spacer(minLength: 8)

                Button("Close") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(16)

            Divider().opacity(0.35)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Cause explanation
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ROOT CAUSE ANALYSIS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                        Text(report.explanation)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )

                    // Filtered log evidence
                    if !report.evidenceExcerpt.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("KEY LOG EVIDENCE")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Copy") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(report.evidenceExcerpt, forType: .string)
                                    notice.flash(appState.t("已复制诊断日志", "Copied diagnostic log"))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }

                            Text(report.evidenceExcerpt)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }

                    // Suggestions
                    if !report.suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("RECOMMENDED FIXES")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                            ForEach(report.suggestions, id: \.self) { step in
                                HStack(alignment: .top, spacing: 6) {
                                    Text("•")
                                        .foregroundStyle(Color.accentColor)
                                    Text(step)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                }
                .padding(16)
            }

            Divider().opacity(0.35)

            // Action Bar
            HStack(spacing: 8) {
                ForEach(report.quickActions) { action in
                    if action.isPrimary {
                        Button {
                            Task { await appState.performDiagnosticAction(action, for: report) }
                        } label: {
                            Label(action.title, systemImage: action.symbolName)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else {
                        Button {
                            Task { await appState.performDiagnosticAction(action, for: report) }
                        } label: {
                            Label(action.title, systemImage: action.symbolName)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                Button {
                    let matchingSession = appState.diagnosticsStore.sessions(forGameID: report.game.id).first
                    let res = appState.buildAIDiagnosticPrompt(
                        template: .guideMe,
                        game: report.game,
                        session: matchingSession,
                        liveLogs: report.evidenceExcerpt,
                        filteredErrors: [report.title, report.explanation]
                    )
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(res.prompt, forType: .string)
                    notice.flash(appState.t("已复制给 AI (~\(res.estimatedTokens) tokens)", "Copied for AI (~\(res.estimatedTokens) tokens)"))
                } label: {
                    Label(appState.t("复制给 AI 排障", "Copy for AI"), systemImage: "wand.and.stars")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    let matchingSession = appState.diagnosticsStore.sessions(forGameID: report.game.id).first
                    dismiss()
                    appState.openAITroubleshooter(gameID: report.game.id, sessionID: matchingSession?.id)
                } label: {
                    Label(appState.t("在 AI 排障助手中打开", "Open Troubleshooter"), systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                if let msg = notice.message {
                    Label(msg, systemImage: "checkmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.16), in: Capsule())
                }
                Spacer(minLength: 0)
            }
            .padding(14)
        }
        .frame(width: 620, height: 500)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }
}
