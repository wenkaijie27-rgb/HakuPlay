import SwiftUI

@MainActor
private final class InfoHintState: ObservableObject {
    @Published var isPresented = false
    @Published var isPinned = false
    var hoverTask: Task<Void, Never>?

    func scheduleShow() {
        hoverTask?.cancel()
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled, let self else { return }
            self.isPresented = true
        }
    }

    func scheduleHide() {
        hoverTask?.cancel()
        guard !isPinned else { return }
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self, !self.isPinned else { return }
            self.isPresented = false
        }
    }

    func togglePin() {
        hoverTask?.cancel()
        if isPinned {
            isPinned = false
            isPresented = false
        } else {
            isPinned = true
            isPresented = true
        }
    }

    func dismissed() {
        hoverTask?.cancel()
        isPinned = false
    }
}

/// Compact `ⓘ` popover button revealing detailed setting explanations on hover (180 ms) or click.
public struct InfoHintButton: View {
    public let title: String?
    public let message: String

    @StateObject private var state = InfoHintState()

    public init(title: String? = nil, message: String) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        Button {
            state.togglePin()
        } label: {
            Image(systemName: state.isPinned ? "info.circle.fill" : "info.circle")
                .font(.system(size: 12.5))
                .foregroundStyle(state.isPinned || state.isPresented ? Color.accentColor : Color.secondary)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                state.scheduleShow()
            } else {
                state.scheduleHide()
            }
        }
        .popover(
            isPresented: Binding(
                get: { state.isPresented },
                set: { shown in
                    state.isPresented = shown
                    if !shown { state.dismissed() }
                }
            ),
            arrowEdge: .trailing
        ) {
            VStack(alignment: .leading, spacing: 6) {
                if let title, !title.isEmpty {
                    Text(title)
                        .font(.callout.weight(.semibold))
                }
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(width: 280, alignment: .leading)
        }
        .accessibilityLabel(title ?? message)
        .help(message)
    }
}

/// Concise setting row label with an optional `ⓘ` popover hint.
public struct SettingRowLabel: View {
    public let title: String
    public let hintTitle: String?
    public let hint: String?

    public init(_ title: String, hintTitle: String? = nil, hint: String? = nil) {
        self.title = title
        self.hintTitle = hintTitle
        self.hint = hint
    }

    public var body: some View {
        HStack(spacing: 5) {
            Text(title)
            if let hint, !hint.isEmpty {
                InfoHintButton(title: hintTitle ?? title, message: hint)
            }
        }
    }
}
