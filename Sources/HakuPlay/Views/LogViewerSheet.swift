import AppKit
import HakuCore
import SwiftUI

struct LogViewerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: RunningSession

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(session.game.title) — Runtime Output")
                        .font(.headline)
                    Text(session.backend.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.logs, forType: .string)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button("Close") { dismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(14)

            Divider().opacity(0.35)

            ScrollView {
                Text(session.logs.isEmpty ? "No output yet." : session.logs)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(14)
            }
        }
        .frame(width: 680, height: 420)
        .preferredColorScheme(.dark)
    }
}

struct InstallLogSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Runtime Installer Log")
                        .font(.headline)
                    Text(appState.storageManager.installLogURL.path)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Button("Refresh") {
                    appState.reloadInstallLog()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(appState.installLogText, forType: .string)
                    appState.showToast("Copied installer log")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Reveal in Finder") {
                    appState.revealInstallLogInFinder()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Close") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
            .padding(14)

            Divider().opacity(0.35)

            ScrollView {
                Text(appState.installLogText.isEmpty ? "No installer entries recorded yet." : appState.installLogText)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(14)
            }
        }
        .frame(width: 720, height: 440)
        .preferredColorScheme(.dark)
    }
}
