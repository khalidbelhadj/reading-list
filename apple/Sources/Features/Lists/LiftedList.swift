import DesignKit
import SwiftUI

/// A pane `room` inside its frame, turned about the point it is held by.
private struct TiltedPane: Shape {
    var tilt: Double
    let grip: UnitPoint
    let room: CGFloat

    var animatableData: Double {
        get { tilt }
        set { tilt = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let pane = rect.insetBy(dx: room, dy: room)
        // Concentric with the rows inside it.
        return Theme.shape(Theme.radiusControl + 4)
            .rotation(.degrees(tilt), anchor: grip)
            .path(in: pane)
    }
}

/// What is picked up, on a pane of glass that turns about the point it is held by.
private struct LiftedPane: ViewModifier {
    let tilt: Double
    let grip: UnitPoint
    let isLifted: Bool
    let tint: Double
    private static let room: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(tilt), anchor: grip)
            .background {
                // The tilt is in the glass's shape: turned as a view, glass grows to its bounding box.
                // The room around it is for its corners.
                Color.clear
                    .glassEffect(
                        .regular.tint(Theme.surface.opacity(tint)),
                        in: TiltedPane(tilt: tilt, grip: grip, room: Self.room)
                    )
                    .padding(-Self.room)
                    .opacity(isLifted ? 1 : 0)
            }
            // A little smaller, so there is room in a sidebar for it to swing.
            .scaleEffect(isLifted ? 0.97 : 1, anchor: grip)
    }
}

extension View {
    /// `tint`: how much of the surface's own colour is in the glass.
    func liftedPane(tilt: Double, grip: UnitPoint, isLifted: Bool, tint: Double = 0.4) -> some View {
        modifier(LiftedPane(tilt: tilt, grip: grip, isLifted: isLifted, tint: tint))
    }
}

/// The group under the pointer: its rows on a pane of glass that swings as it is moved.
struct LiftedList<Rows: View>: View {
    let drag: ListDrag
    /// Glass under the last row, where the group has no room of its own there.
    var foot: CGFloat = 4
    @ViewBuilder let rows: Rows

    var body: some View {
        rows
            .frame(width: drag.width)
            .padding(.horizontal, 4)
            .padding(.bottom, foot)
            .liftedPane(tilt: drag.tilt, grip: drag.grip, isLifted: drag.isLifted)
            .offset(x: drag.left - 4 + drag.offset, y: drag.top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { drag.lift() }
    }
}
