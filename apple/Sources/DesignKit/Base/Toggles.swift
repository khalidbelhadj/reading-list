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

/// The app's switch, drawn here so the on track always carries the accent
/// (the native one greys out in a window that is not key). On/off for a
/// setting that takes effect immediately.
public struct KitSwitch: View {
    @Binding var isOn: Bool
    var disabled = false

    public init(isOn: Binding<Bool>, disabled: Bool = false) {
        _isOn = isOn
        self.disabled = disabled
    }

    private var width: CGFloat { Theme.isPhone ? 51 : 38 }
    private var height: CGFloat { Theme.isPhone ? 31 : 22 }

    public var body: some View {
        Button {
            withAnimation(Theme.stateMotion) { isOn.toggle() }
        } label: {
            Capsule()
                .fill(isOn ? Theme.primary : Theme.fg(0.2))
                .frame(width: width, height: height)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        // White in both states and themes, as the system switch draws it.
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
                        .padding(2)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(disabled ? 0.4 : 1)
        .disabled(disabled)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}
