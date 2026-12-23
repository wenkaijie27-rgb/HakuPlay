import SwiftUI

/// Native macOS 26/27.3 Liquid Glass toggle switch wrapper keeping existing call sites clean.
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
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(isMini ? .mini : .regular)
            .disabled(isDisabled)
    }
}
