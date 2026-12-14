import SwiftUI

/// A round icon button: the menu and compose buttons at a screen's corners and
/// the settings and New buttons in the bottom bar. `prominent` fills it with
/// the accent for the one primary action. Liquid Glass. Use as a Button's label, or as a Menu's label with
/// `.buttonStyle(.plain)`.
public struct RoundGlassLabel: View {
    let icon: TablerIcon
    var prominent = false
    var diameter = Theme.roundButtonSize

    public init(_ icon: TablerIcon, prominent: Bool = false, diameter: CGFloat = Theme.roundButtonSize) {
        self.icon = icon
        self.prominent = prominent
        self.diameter = diameter
    }

    @Environment(\.isEnabled) private var isEnabled

    public var body: some View {
        Icon(icon, size: diameter * 0.56)
            .foregroundStyle(
                !isEnabled ? Theme.disabledForeground : prominent ? Theme.primaryForeground : Theme.foreground
            )
            .frame(width: diameter, height: diameter)
            .modifier(RoundSurface(prominent: prominent))
            .contentShape(Circle())
    }
}

private struct RoundSurface: ViewModifier {
    let prominent: Bool

    func body(content: Content) -> some View {
        content.glassEffect(
            prominent ? .regular.tint(Theme.primary).interactive() : .regular.interactive(), in: Circle())
    }
}

/// A round glass icon button (48pt by default).
public struct GlassIconButton: View {
    let icon: TablerIcon
    let label: String
    var prominent = false
    let action: () -> Void

    public init(_ icon: TablerIcon, label: String, prominent: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.prominent = prominent
        self.action = action
    }

    public var body: some View {
        Button(action: action) { RoundGlassLabel(icon, prominent: prominent) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }
}

/// The iPhone's bottom bar: a round button at the left, a capsule in the
/// middle (usually the search field) and a round button at the right,
/// floating over the content on Liquid Glass.
public struct BottomBar<Leading: View, Center: View, Trailing: View>: View {
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let center: () -> Center
    @ViewBuilder let trailing: () -> Trailing

    public init(
        @ViewBuilder leading: @escaping () -> Leading, @ViewBuilder center: @escaping () -> Center,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.leading = leading
        self.center = center
        self.trailing = trailing
    }

    public var body: some View {
        // No GlassEffectContainer: inside one, the round buttons' interactive
        // glass took the touch and their actions never ran.
        HStack(spacing: 10) {
            leading()
            center().frame(maxWidth: .infinity)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}
