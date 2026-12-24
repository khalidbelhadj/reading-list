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

/// The group under the pointer: its rows on a pane of glass that swings as it is moved.
struct LiftedList<Rows: View>: View {
    let drag: ListDrag
    /// Glass under the last row, where the group has no room of its own there.
    var foot: CGFloat = 4
    @ViewBuilder let rows: Rows
    private static var room: CGFloat { 24 }

    var body: some View {
        rows
            .frame(width: drag.width)
            .padding(.horizontal, 4)
            .padding(.bottom, foot)
            .rotationEffect(.degrees(drag.tilt), anchor: drag.grip)
            .background {
                // The tilt is in the glass's shape: turned as a view, glass grows to its bounding box.
                // The room around it is for its corners.
                Color.clear
                    .glassEffect(
                        .regular.tint(Theme.surface.opacity(0.4)),
                        in: TiltedPane(tilt: drag.tilt, grip: drag.grip, room: Self.room)
                    )
                    .padding(-Self.room)
                    .opacity(drag.isLifted ? 1 : 0)
            }
            // A little smaller, so there is room in a sidebar for it to swing.
            .scaleEffect(drag.isLifted ? 0.97 : 1, anchor: drag.grip)
            .offset(x: drag.left - 4 + drag.offset, y: drag.top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { drag.lift() }
    }
}
