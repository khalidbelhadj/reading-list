import SwiftUI

/// A small round icon button that answers the pointer: the glyph darkens
/// and a soft fill shows behind it. For controls that sit inside something
/// else (a row's end, a preview's title bar) where a kit button is too big.
public struct RoundIconButton: View {
    let icon: TablerIcon
    let label: String
    let size: CGFloat
    var tint: Color?
    let action: () -> Void
    @State private var hovering = false

    public init(icon: TablerIcon, label: String, size: CGFloat, tint: Color? = nil, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.size = size
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Icon(icon, size: size * 0.6)
                .foregroundStyle(tint ?? (hovering ? Theme.foreground : Theme.mutedForeground))
                .frame(width: size, height: size)
                .background(Theme.fg(hovering ? 0.08 : 0), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.stateMotion, value: hovering)
        .accessibilityLabel(label)
        .tooltip(label)
    }
}
