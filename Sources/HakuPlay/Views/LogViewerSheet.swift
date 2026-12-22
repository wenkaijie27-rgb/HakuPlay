import AppKit
import HakuCore
import SwiftUI

struct LogViewerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let session: RunningSession

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(session.game.displayTitle) — \(appState.t("运行输出日志", "Runtime Output"))")
                        .font(.headline)
                    Text(session.backend.localizedDisplayName(appState.lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    let matchingSession = appState.diagnosticsStore.listRecentSessions(limit: 20)
                        .first(where: { $0.manifest.gameID == session.game.id })
                    appState.copyAIDiagnosticPrompt(
                        template: .guideMe,
                        game: session.game,
                        session: matchingSession,
                        liveLogs: session.logs
                    )
                } label: {
                    Label(appState.t("复制给 AI 排障", "Copy for AI"), systemImage: "wand.and.stars")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(appState.t("复制", "Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.logs, forType: .string)
                    appState.showToast(appState.t("已复制运行日志", "Copied runtime logs"))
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

    var body: some View {
        VStack(spacing: 0) {
            HStack {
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
                Button(appState.t("刷新", "Refresh")) {
                    appState.reloadInstallLog()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    appState.copyAIDiagnosticPrompt(
                        template: .guideMe,
                        liveLogs: appState.installLogText
                    )
                } label: {
                    Label(appState.t("复制给 AI 排障", "Copy for AI"), systemImage: "wand.and.stars")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(appState.t("复制", "Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(appState.installLogText, forType: .string)
                    appState.showToast(appState.t("已复制安装日志", "Copied installer log"))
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
        .frame(width: 720, height: 440)
        .preferredColorScheme(appState.settings.appAppearanceMode.colorScheme)
    }
}
