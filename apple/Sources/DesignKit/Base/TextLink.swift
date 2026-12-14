import SwiftUI

/// An inline text link. Default is underlined in the running text; `quiet`
/// is for secondary links in meta rows (muted, foreground on hover);
/// `accent` for the one link that is the point of the sentence.
public struct TextLink<Content: View>: View {
    public enum Variant: Sendable { case standard, quiet, accent }

    var variant: Variant = .standard
    let action: () -> Void
    @ViewBuilder let content: () -> Content
    @State private var hovering = false

    public init(
        variant: Variant = .standard, action: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content
    ) {
        self.variant = variant
        self.action = action
        self.content = content
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 2) { content() }
                .foregroundStyle(color)
                .underline(underlined, color: underlineColor)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.stateMotion, value: hovering)
    }

    private var color: Color {
        switch variant {
        case .standard: Theme.foreground
        case .quiet: hovering ? Theme.foreground : Theme.mutedForeground
        case .accent: Theme.link
        }
    }

    private var underlined: Bool {
        switch variant {
        case .standard: true
        case .quiet: false
        case .accent: hovering
        }
    }

    private var underlineColor: Color {
        variant == .standard ? Theme.foreground.opacity(hovering ? 1 : 0.3) : Theme.link
    }
}

extension TextLink where Content == Text {
    public init(_ title: String, variant: Variant = .standard, action: @escaping () -> Void) {
        self.init(variant: variant, action: action) { Text(title) }
    }
}
