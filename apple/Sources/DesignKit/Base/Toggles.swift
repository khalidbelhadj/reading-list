import SwiftUI

/// A checkbox in the app's accent: the native one on the Mac, a drawn one
/// on iPhone (there is no system checkbox). For choosing several of a set;
/// a single yes/no setting is a Switch.
public struct Checkbox: View {
    @Binding var isOn: Bool
    var disabled = false

    public init(isOn: Binding<Bool>, disabled: Bool = false) {
        _isOn = isOn
        self.disabled = disabled
    }

    public var body: some View {
        #if os(macOS)
            Toggle("", isOn: $isOn)
                .toggleStyle(.checkbox)
                .labelsHidden()
                .tint(Theme.primary)
                .disabled(disabled)
        #else
            Button {
                isOn.toggle()
            } label: {
                Theme.shape(6)
                    .fill(isOn ? Theme.primary : Theme.fg(0.08))
                    .frame(width: 22, height: 22)
                    .overlay {
                        if isOn { Icon(.checkBold, size: 14).foregroundStyle(Theme.primaryForeground) }
                    }
            }
            .buttonStyle(.plain)
            .disabled(disabled)
            .opacity(disabled ? 0.5 : 1)
            .accessibilityAddTraits(.isToggle)
        #endif
    }
}

/// The native switch in the app's accent. On/off for a setting that takes
/// effect immediately.
public struct KitSwitch: View {
    @Binding var isOn: Bool
    var disabled = false

    public init(isOn: Binding<Bool>, disabled: Bool = false) {
        _isOn = isOn
        self.disabled = disabled
    }

    public var body: some View {
        Toggle("", isOn: $isOn)
            .toggleStyle(.switch)
            .labelsHidden()
            .tint(Theme.primary)
            .disabled(disabled)
    }
}
