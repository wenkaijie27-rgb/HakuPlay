import AppKit
import HakuCore
import SwiftUI

struct StatusPopoverView: View {
    @Bindable var appState: AppState
    let closePopover: () -> Void
    let closePopoverImmediately: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack(spacing: 10) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 32, height: 32)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("HakuPlay")
                            .font(.headline.weight(.bold))
                        Text(appState.hardwareProfile.editionLabel)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 5) {
                        Circle()
                            .fill(appState.activeSessions.contains(where: \.isRunning) ? Color.green : Color.blue)
                            .frame(width: 7, height: 7)
                        Text(appState.activeSessions.contains(where: \.isRunning) ? "Running" : "Resident")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .glassEffect(.clear, in: Capsule())
                }

                // 2x2 Quick Actions
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    PopoverActionTile(title: "Local OCR", subtitle: "⇧⌘T Overlay", symbol: "text.viewfinder", tint: Color.accentColor) {
                        closePopoverImmediately()
                        appState.toggleOCROverlay()
                    }
                    PopoverActionTile(title: "Open Library", subtitle: "\(appState.games.count) Games", symbol: "square.grid.2x2.fill", tint: .indigo) {
                        closePopoverImmediately()
                        appState.showMainWindow(section: .allGames)
                    }
                    PopoverActionTile(title: "Import Folder", subtitle: "Auto Detect", symbol: "folder.badge.plus", tint: .teal) {
                        closePopoverImmediately()
                        appState.pickAndImportFolder()
                    }
                    PopoverActionTile(title: "Import Archive", subtitle: "Shift-JIS / GBK", symbol: "archivebox.fill", tint: .purple) {
                        closePopoverImmediately()
                        appState.pickAndImportArchive()
                    }
                }

                // Active Sessions
                let running = appState.activeSessions.filter(\.isRunning)
                if !running.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ACTIVE SESSIONS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)

                        ForEach(running.prefix(3)) { session in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 6, height: 6)
                                Text(session.game.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                Spacer()
                                Text(session.backend.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                if session.backend != .wkWebView {
                                    Button("Stop") {
                                        session.terminate()
                                    }
                                    .buttonStyle(.glass)
                                    .controlSize(.mini)
                                    .tint(.red)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                // Quick Launch Recent Games
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("QUICK LAUNCH")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if appState.games.isEmpty {
                            Button("Demo RPG") {
                                closePopover()
                                Task { await appState.createAndImportDemoGame() }
                            }
                            .buttonStyle(.glass)
                            .controlSize(.mini)
                        }
                    }

                    if appState.games.isEmpty {
                        Text("Drop a game folder or .zip onto the menu bar icon anytime.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        ForEach(appState.games.prefix(4)) { game in
                            Button {
                                closePopoverImmediately()
                                Task { await appState.launch(game) }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: game.engine.symbolName)
                                        .font(.caption)
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 18)
                                    Text(game.title)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(game.engine.shortBadge)
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                                    Image(systemName: "play.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.clear.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                Spacer(minLength: 0)

                Divider()

                // Footer controls
                HStack(spacing: 8) {
                    Button {
                        closePopoverImmediately()
                        appState.showMainWindow(section: .runtimes)
                    } label: {
                        Label("Runtimes", systemImage: "cpu")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)

                    Button {
                        closePopoverImmediately()
                        appState.showMainWindow(section: .translationOCR)
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)

                    Spacer()

                    Button("Quit") {
                        NSApp.terminate(nil)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                    .tint(.red)
                }
            }
            .padding(16)
            .frame(width: 368, height: 500)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .preferredColorScheme(.dark)
    }
}

private struct PopoverActionTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(.clear.interactive(), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
