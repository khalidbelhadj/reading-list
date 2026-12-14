import SwiftUI

/// The kit button. One accent (primary), two quiet tiers (secondary, ghost),
/// destructive, and the two Liquid Glass tiers for buttons that float over
/// content. Heights follow the density: 24 / 28 / 32 on the Mac, 32 / 40 /
/// 48 on iPhone, where a finger needs the room.
public enum ButtonVariant: Sendable { case primary, secondary, ghost, destructive, glass, glassProminent }

public enum ButtonSize: Sendable {
    case sm, md, lg, xl, iconSm, iconMd, iconLg

    var height: CGFloat {
        switch self {
        case .sm, .iconSm: Theme.isPhone ? 32 : 24
        case .md, .iconMd: Theme.isPhone ? 40 : 28
        case .lg, .iconLg: Theme.isPhone ? 48 : 32
        case .xl: Theme.isPhone ? 56 : 36
        }
    }
    var horizontalPadding: CGFloat {
        switch self {
        case .sm: Theme.isPhone ? 12 : 8
        case .md: Theme.isPhone ? 16 : 10
        case .lg: Theme.isPhone ? 20 : 12
        case .xl: Theme.isPhone ? 8 : 14
        case .iconSm, .iconMd, .iconLg: 0
        }
    }
    var textStyle: TextStyle { self == .sm ? .small : .body }
    var iconSize: CGFloat {
        switch self {
        case .sm, .iconSm: Theme.isPhone ? 14 : 12
        case .md, .iconMd: Theme.isPhone ? 18 : 14
        case .lg, .iconLg, .xl: Theme.isPhone ? 20 : 16
        }
    }
    var isIconOnly: Bool {
        switch self {
        case .iconSm, .iconMd, .iconLg: true
        default: false
        }
    }
}

/// Where a button sits in a ButtonGroup: corners join accordingly.
enum ButtonGroupPosition { case none, middle }

private struct ButtonGroupPositionKey: EnvironmentKey {
    static let defaultValue = ButtonGroupPosition.none
}

private struct ButtonGroupGlassKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var buttonGroupPosition: ButtonGroupPosition {
        get { self[ButtonGroupPositionKey.self] }
        set { self[ButtonGroupPositionKey.self] = newValue }
    }

    /// Inside a glass ButtonGroup the group is the one glass shape; the
    /// buttons draw no glass of their own.
    var buttonGroupGlass: Bool {
        get { self[ButtonGroupGlassKey.self] }
        set { self[ButtonGroupGlassKey.self] = newValue }
    }

    /// Buttons stacked in a column take its full width.
    @Entry var buttonFillsWidth = false
}

public struct KitButtonStyle: ButtonStyle {
    var variant: ButtonVariant = .secondary
    var size: ButtonSize = .md

    public func makeBody(configuration: Configuration) -> some View {
        KitButtonBody(configuration: configuration, variant: variant, size: size)
    }
}

private struct KitButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let variant: ButtonVariant
    let size: ButtonSize
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.buttonGroupPosition) private var groupPosition
    @Environment(\.buttonGroupGlass) private var groupGlass
    @Environment(\.buttonFillsWidth) private var fillsWidth
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) { configuration.label }
            .textStyle(size.textStyle, .medium)
            .foregroundStyle(foreground)
            .padding(.horizontal, size.horizontalPadding)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .frame(height: size.height)
            .frame(minWidth: size.isIconOnly ? size.height : nil)
            .background(background, in: shape)
            .glassEffect(glass, in: shape, when: isGlass)
            .shadow(color: .black.opacity(isEnabled ? shadowOpacity : 0), radius: 1, y: 1)
            .contentShape(shape)
            .onHover { hovering = $0 }
            .environment(\.iconSize, size.iconSize)
            .animation(Theme.stateMotion, value: hovering)
    }

    private var pressed: Bool { configuration.isPressed }

    private var isGlass: Bool { (variant == .glass || variant == .glassProminent) && !groupGlass }

    private var glass: Glass {
        variant == .glassProminent && isEnabled ? .regular.tint(Theme.primary).interactive() : .regular.interactive()
    }

    private var shape: UnevenRoundedRectangle {
        // iPhone buttons are capsules, as the system's are.
        let alone = Theme.isPhone ? size.height / 2 : Theme.radiusControl
        let radius = groupPosition == .none ? alone : 0
        return UnevenRoundedRectangle(
            cornerRadii: .init(
                topLeading: radius, bottomLeading: radius, bottomTrailing: radius, topTrailing: radius),
            style: .continuous)
    }

    /// Disabled is a different surface, not a faded one: a neutral field fill
    /// with secondary text (icons and quiet buttons just dim to 40%).
    private var foreground: Color {
        if !isEnabled {
            switch variant {
            case .primary, .secondary, .destructive: return Theme.mutedForeground
            case .ghost, .glass, .glassProminent: return Theme.disabledForeground
            }
        }
        switch variant {
        case .primary: return Theme.primaryForeground
        case .secondary: return Theme.foreground
        case .ghost: return hovering ? Theme.foreground : Theme.mutedForeground
        case .destructive: return Theme.destructiveForeground
        case .glass: return Theme.foreground
        case .glassProminent: return Theme.primaryForeground
        }
    }

    private var background: Color {
        if !isEnabled {
            switch variant {
            case .primary, .secondary, .destructive: return Theme.fg(0.06)
            case .ghost, .glass, .glassProminent: return .clear
            }
        }
        switch variant {
        case .primary: return Theme.primary.opacity(pressed ? 0.85 : hovering ? 0.9 : 1)
        case .secondary: return Theme.fg(pressed ? 0.11 : hovering ? 0.09 : 0.06)
        case .ghost: return pressed ? Theme.fg(0.08) : hovering ? Theme.fg(0.05) : .clear
        case .destructive: return Theme.destructive.opacity(hovering ? 0.9 : 1)
        case .glass, .glassProminent: return groupGlass ? Theme.fg(pressed ? 0.12 : hovering ? 0.07 : 0) : .clear
        }
    }

    private var shadowOpacity: Double {
        switch variant {
        case .primary: 0.12
        case .destructive: 0.1
        case .secondary, .ghost, .glass, .glassProminent: 0
        }
    }
}

extension ButtonStyle where Self == KitButtonStyle {
    public static func kit(_ variant: ButtonVariant = .secondary, _ size: ButtonSize = .md) -> KitButtonStyle {
        KitButtonStyle(variant: variant, size: size)
    }
}

/// Buttons that act as one control: a primary action with an options
/// chevron, a pair of toggles. Children keep their own variant; the group
/// joins the corners and separates them with a hairline of page colour.
/// `glass` makes the group one glass shape, the buttons separated by a
/// hairline.
public struct ButtonGroup<Content: View>: View {
    var glass = false
    @ViewBuilder let content: () -> Content

    public init(glass: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.glass = glass
        self.content = content
    }

    public var body: some View {
        Group(subviews: content()) { subviews in
            HStack(spacing: glass ? 0 : 1) {
                ForEach(subviews.indices, id: \.self) { index in
                    if glass, index > 0 {
                        Rectangle()
                            .fill(Theme.fg(0.12))
                            .frame(width: 1)
                            .padding(.vertical, 6)
                    }
                    subviews[index]
                }
            }
        }
        // Every child draws square and the group's own clip rounds the ends.
        .environment(\.buttonGroupPosition, .middle)
        .environment(\.buttonGroupGlass, glass)
        .background(glass ? Color.clear : Theme.background)
        .clipShape(Theme.controlShape)
        .glassEffect(.regular.interactive(), in: Theme.controlShape, when: glass)
    }
}
