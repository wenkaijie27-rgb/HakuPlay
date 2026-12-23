import HakuCore
import SwiftUI

private final class RowState: ObservableObject {
    @Published var expanded = false
    @Published var confirming = false
    @Published var widthBucket: Int = 12
}

struct SessionStrip: View {
    let appState: AppState
    let session: RunningSession
    let layout: SessionLayout
    let number: Int
    let selected: Bool
    var preview = false
    var onFocus: () -> Void = {}
    @StateObject private var state = RowState()

    private func t(_ zh: String, _ en: String) -> String { appState.t(zh, en) }

    var body: some View {
        HStack(spacing: 6) {
            if number > 0 {
                Button { appState.selectControlSession(session.id) } label: {
                    Text(selected ? "✓ \(number)" : "\(number)")
                        .font(.caption.bold().monospacedDigit())
                        .frame(width: 32, height: 23)
                        .background(selected ? Color.accentColor.opacity(0.22) : .secondary.opacity(0.09),
                                    in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help(t("设为快捷控制目标", "Target for quick controls") + " · " + session.game.displayTitle)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            line(visibleItems)
            Button { state.expanded.toggle() } label: {
                Image(systemName: "ellipsis.circle").frame(width: 23, height: 23).contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(t("全部控制", "All controls") + " · " + session.game.displayTitle)
            .popover(isPresented: $state.expanded) { details }
        }
        .font(.caption).lineLimit(1)
        .onGeometryChange(for: Int.self) { proxy in
            max(1, Int((proxy.size.width / 24.0).rounded()))
        } action: { bucket in
            if state.widthBucket != bucket {
                state.widthBucket = bucket
            }
        }
        .padding(.vertical, layout.compact ? 2 : 5).padding(.horizontal, 6)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
        .background(selected && number > 0 ? Color.accentColor.opacity(0.07) : .clear,
                    in: RoundedRectangle(cornerRadius: 9))
        .onChange(of: session.isRunning) { _, _ in state.expanded = false; state.confirming = false }
        .onChange(of: state.expanded) { _, open in if !open { state.confirming = false } }
    }

    private var visibleItems: [String] {
        let estWidth = state.widthBucket * 24
        if estWidth >= 680 {
            return layout.items
        }
        if estWidth >= 500 {
            return layout.items.filter { !["engine", "duration", "cpu", "memory", "logs"].contains($0) }
        }
        if estWidth >= 340 {
            return layout.items.filter { ["title", "gap", "audio", "display"].contains($0) }
        }
        return layout.items.filter { ["title", "gap"].contains($0) }
    }

    private static func formatElapsed(since start: Date, now: Date) -> String {
        let total = max(0, Int(now.timeIntervalSince(start)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    private func line(_ ids: [String]) -> some View {
        HStack(spacing: layout.compact ? 5 : 9) {
            ForEach(ids, id: \.self) { id in
                if id == "gap" { Spacer(minLength: 0) }
                else if id == "title" {
                    Button {
                        if session.isRunning {
                            appState.selectControlSession(session.id)
                            onFocus()
                            appState.focusSession(session)
                        }
                    } label: {
                        Text(session.game.displayTitle).fontWeight(.semibold).truncationMode(.middle)
                            .frame(minWidth: 60, idealWidth: 98, maxWidth: ids.contains("gap") ? 185 : .infinity, alignment: .leading)
                    }.buttonStyle(.plain).help(session.game.displayTitle)
                } else { field(id).fixedSize() }
            }
            if ids.isEmpty { Spacer(minLength: 0) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func field(_ id: String) -> some View {
        let tel = appState.telemetryMonitor.telemetryBySession[session.id]
        if id == "status" {
            Circle().fill(session.isRunning ? Color.green : .secondary).frame(width: 7,height: 7)
        } else if id == "engine" {
            Text(session.backend.shortBadgeName).foregroundStyle(.secondary)
        } else if id == "logs" {
            if !session.logs.isEmpty || preview {
                Button(t("日志","Logs")) { state.expanded = false; appState.viewingSessionLogs = session }
                    .controlSize(.mini)
            }
        } else if id == "stop" {
            if session.isRunning {
                Button(t("停止","Stop")) { state.confirming = true; state.expanded = true }
                    .controlSize(.mini).tint(.red)
            } else {
                Button { appState.dismissSession(session) } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
            }
        } else if session.isRunning {
            switch id {
            case "fps": metric((tel?.formattedFPS ?? (preview ? "60" : "–")) + " FPS", minWidth: 44)
            case "memory": metric(tel?.compactMemory ?? (preview ? "318M" : "– MB"), minWidth: 42)
            case "cpu": metric("CPU " + (tel?.formattedCPU ?? (preview ? "12%" : "–")), minWidth: 52)
            case "duration":
                Text(Self.formatElapsed(since: session.startedAt, now: tel?.sampledAt ?? Date()))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 40, alignment: .trailing)
            case "audio": SessionAudioControl(appState: appState, session: session, compact: layout.compact).frame(minWidth: layout.compact ? 64 : 78, alignment: .trailing)
            case "speed":
                if session.supportsLiveSpeed { GameSpeedPicker(appState: appState, session: session) }
            case "display":
                if !session.game.usesNativeWineWindow { SessionDisplayButton(appState: appState, session: session, compact: layout.compact).frame(minWidth: layout.compact ? 56 : 73, alignment: .trailing) }
            default: EmptyView()
            }
        }
    }

    private func metric(_ text: String, minWidth: CGFloat = 0) -> some View {
        Text(text)
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
            .frame(minWidth: minWidth, alignment: .trailing)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(session.game.displayTitle).font(.headline).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            HStack { field("status"); field("engine"); Spacer(); field("duration") }
            if session.isRunning {
                HStack { field("fps"); field("memory"); field("cpu") }
                HStack { field("audio"); field("speed"); field("display") }
                Divider()
                Button(t("切换到游戏","Show game")) {
                    state.expanded = false
                    appState.selectControlSession(session.id)
                    onFocus()
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(90))
                        appState.focusSession(session)
                    }
                }
            }
            HStack {
                field("logs")
                if let report = appState.sessionDiagnostics[session.id] {
                    Button(t("诊断","Diagnose")) { state.expanded = false; appState.activeDiagnostic = report }
                }
                Spacer()
                if state.confirming {
                    Button(t("取消","Cancel")) { state.confirming = false }
                    Button(t("确认停止","Confirm stop"), role: .destructive) {
                        state.expanded = false
                        if session.isRunning { appState.stopSession(session) }
                    }
                } else { field("stop") }
            }.controlSize(.small)
        }.padding(16).frame(width: 326)
    }
}

