import SwiftUI

/// Lightweight pure-SwiftUI switch replacing AppKit `NSSwitch` to eliminate
/// macOS 27.3 Liquid Glass tracking-loop stalls inside SwiftUI `ScrollView` / `@Observable` forms.
public struct HakuToggleSwitch: View {
    @Binding public var isOn: Bool
    public var isDisabled: Bool = false
    public var isMini: Bool = false

    public init(isOn: Binding<Bool>, isDisabled: Bool = false, isMini: Bool = false) {
        self._isOn = isOn
        self.isDisabled = isDisabled
        self.isMini = isMini
    }

    public var body: some View {
        let trackW: CGFloat = isMini ? 28 : 36
        let trackH: CGFloat = isMini ? 16 : 20
        let knobSize: CGFloat = isMini ? 12 : 16
        let inset: CGFloat = 2

        Button {
            guard !isDisabled else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(isOn ? Color.accentColor : Color.primary.opacity(0.18))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isOn ? Color.white.opacity(0.18) : Color.primary.opacity(0.14),
                                lineWidth: 0.75
                            )
                    )
                    .frame(width: trackW, height: trackH)

                Circle()
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.26), radius: 1.5, y: 0.8)
                    .frame(width: knobSize, height: knobSize)
                    .padding(inset)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1.0)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}
