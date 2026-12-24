import AppKit
import HakuCore
import SwiftUI

@MainActor
private final class SheetNoticeModel: ObservableObject {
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

struct LogViewerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var notice = SheetNoticeModel()
    let session: RunningSession

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(session.game.displayTitle) — \(appState.t("运行输出日志", "Runtime Output"))")
                        .font(.headline)
                    Text(session.backend.localizedDisplayName(appState.lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let msg = notice.message {
                    Label(msg, systemImage: "checkmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.16), in: Capsule())
                        .transition(.opacity)
                }
                Button {
                    let matchingSession = appState.diagnosticsStore.sessions(forGameID: session.game.id).first
                    let res = appState.buildAIDiagnosticPrompt(
                        template: .guideMe,
                        game: session.game,
                        session: matchingSession,
                        liveLogs: session.logs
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
                    let matchingSession = appState.diagnosticsStore.sessions(forGameID: session.game.id).first
                    dismiss()
                    appState.openAITroubleshooter(gameID: session.game.id, sessionID: matchingSession?.id)
                } label: {
                    Label(appState.t("AI 排障助手", "Troubleshooter"), systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(appState.t("复制", "Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.logs, forType: .string)
                    notice.flash(appState.t("已复制运行日志", "Copied runtime logs"))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(appState.t("关闭", "Close")) { dismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(14)

            Divider().opacity(0.35)

            ScrollView {
                Text(session.logs.isEmpty ? appState.t("暂无输出日志。", "No output yet.") : session.logs)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(14)
            }
        }
        .frame(width: 680, height: 420)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }
}

struct InstallLogSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var notice = SheetNoticeModel()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.t("运行时安装日志", "Runtime Installer Log"))
                        .font(.headline)
                    Text(appState.storageManager.installLogURL.path)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                if let msg = notice.message {
                    Label(msg, systemImage: "checkmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.16), in: Capsule())
                        .transition(.opacity)
                }
                Button(appState.t("刷新", "Refresh")) {
                    appState.reloadInstallLog()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    let res = appState.buildAIDiagnosticPrompt(
                        template: .guideMe,
                        liveLogs: appState.installLogText
                    )
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(res.prompt, forType: .string)
                    notice.flash(appState.t("已复制给 AI (~\(res.estimatedTokens) tokens)", "Copied for AI (~\(res.estimatedTokens) tokens)"))
                } label: {
                    Label(appState.t("复制给 AI 排障", "Copy for AI"), systemImage: "wand.and.stars")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(appState.t("复制", "Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(appState.installLogText, forType: .string)
                    notice.flash(appState.t("已复制安装日志", "Copied installer log"))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(appState.t("在 Finder 显示", "Reveal in Finder")) {
                    appState.revealInstallLogInFinder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(appState.t("关闭", "Close")) { dismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(14)

            Divider().opacity(0.35)

            ScrollView {
                Text(appState.installLogText.isEmpty ? appState.t("暂无安装记录。", "No installer entries recorded yet.") : appState.installLogText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(14)
            }
        }
        .frame(width: 760, height: 440)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }
}
