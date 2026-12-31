import SwiftUI

extension EnvironmentValues {
    /// Set by a list whose selection should slide from row to row: every row
    /// draws its highlight in this namespace, so the one highlight moves.
    @Entry public var selectionNamespace: Namespace.ID?
    /// How a selected row's highlight meets its neighbours'.
    @Entry public var selectionJoin = SelectionJoin()
}

/// Selected rows next to each other share one highlight: their corners are square where
/// they meet, and the fill runs on through the `gap` the list leaves between them.
public struct SelectionJoin: Equatable, Sendable {
    public var above: Bool
    public var below: Bool
    public var gap: CGFloat

    public init(above: Bool = false, below: Bool = false, gap: CGFloat = 0) {
        self.above = above
        self.below = below
        self.gap = gap
    }
}

extension View {
    /// A row's quiet fill: the selection (sliding between rows inside a
    /// `selectionNamespace`), else a lighter one on hover.
    public func selectionBackground(selected: Bool, hovering: Bool = false, fill: Color = Theme.fg(0.07)) -> some View {
        modifier(SelectionBackground(selected: selected, hovering: hovering, fill: fill))
    }
}

extension View {
    /// On a header something is held over, about to go in: a deeper fill than a selection's.
    public func dropHighlight(_ isTargeted: Bool) -> some View {
        background { if isTargeted { Theme.controlShape.fill(Theme.fg(0.12)) } }
            .animation(Theme.stateMotion, value: isTargeted)
    }
}

private struct SelectionBackground: ViewModifier {
    let selected: Bool
    let hovering: Bool
    let fill: Color
    @Environment(\.selectionNamespace) private var namespace
    @Environment(\.selectionJoin) private var join

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                if hovering, !selected { Theme.controlShape.fill(Theme.fg(0.05)) }
                if selected {
                    if let namespace {
                        Theme.controlShape.fill(fill).matchedGeometryEffect(id: "selection", in: namespace)
                    } else {
                        joined.fill(fill).padding(.bottom, join.below ? -join.gap : 0)
                    }
                }
            }
        }
    }

    private var joined: UnevenRoundedRectangle {
        let top = join.above ? 0 : Theme.radiusControl
        let bottom = join.below ? 0 : Theme.radiusControl
        return UnevenRoundedRectangle(
            topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top,
            style: .continuous)
    }
}

extension Theme {
    /// The selection moving between rows: quick, settling without a bounce.
    public static let selectionMotion = Animation.snappy(duration: 0.2)
    /// A star or a badge arriving: a small overshoot, then rest.
    public static let popMotion = Animation.bouncy(duration: 0.35, extraBounce: 0.25)
}

extension AnyTransition {
    /// Grows from small with a bounce (paired with `Theme.popMotion`).
    public static var pop: AnyTransition { .scale(scale: 0.3).combined(with: .opacity) }
}
