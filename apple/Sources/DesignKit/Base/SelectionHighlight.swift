import SwiftUI

extension EnvironmentValues {
    /// Set by a list whose selection should slide from row to row: every row
    /// draws its highlight in this namespace, so the one highlight moves.
    @Entry public var selectionNamespace: Namespace.ID?
}

extension View {
    /// A row's quiet fill: the selection (sliding between rows inside a
    /// `selectionNamespace`), else a lighter one on hover.
    public func selectionBackground(selected: Bool, hovering: Bool = false, fill: Color = Theme.fg(0.07)) -> some View {
        modifier(SelectionBackground(selected: selected, hovering: hovering, fill: fill))
    }
}

private struct SelectionBackground: ViewModifier {
    let selected: Bool
    let hovering: Bool
    let fill: Color
    @Environment(\.selectionNamespace) private var namespace

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                if hovering, !selected { Theme.controlShape.fill(Theme.fg(0.05)) }
                if selected {
                    if let namespace {
                        Theme.controlShape.fill(fill).matchedGeometryEffect(id: "selection", in: namespace)
                    } else {
                        Theme.controlShape.fill(fill)
                    }
                }
            }
        }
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
