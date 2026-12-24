#if os(macOS)
    import CoreGraphics

    /// A list on its way to another place: the order the lists would be in, and the gap
    /// kept for it. The gap is worked out from the groups' heights, not read off the
    /// screen, where the groups are still sliding.
    struct ListReorder: Equatable {
        let id: String
        private(set) var order: [String]
        /// The top of the gap, where the group lands when it is let go.
        private(set) var gapTop: CGFloat

        /// The dragged group's top is now at `top`. It changes places with a neighbour once
        /// its leading edge is past that neighbour's middle. A group with no height has not
        /// been on screen yet, so nothing goes past it.
        mutating func move(to top: CGFloat, heights: [String: CGFloat]) {
            guard var index = order.firstIndex(of: id) else { return }
            while index + 1 < order.count, let next = heights[order[index + 1]], next > 0, top > gapTop + next / 2 {
                order.swapAt(index, index + 1)
                gapTop += next
                index += 1
            }
            while index > 0, let previous = heights[order[index - 1]], previous > 0, top < gapTop - previous / 2 {
                order.swapAt(index, index - 1)
                gapTop -= previous
                index -= 1
            }
        }

        /// The list scrolled on by `distance` under the pointer.
        mutating func scroll(by distance: CGFloat) { gapTop -= distance }
    }

    /// How the lifted group hangs from the pointer.
    enum ListSway {
        private static let reach: CGFloat = 5
        private static let steepest: Double = 2

        /// It gives a little sideways, less the further it is pulled, and stays inside the sidebar.
        static func offset(pull: CGFloat) -> CGFloat {
            let give = reach * (1 - 1 / (abs(pull) * 0.15 / reach + 1))
            return pull < 0 ? -give : give
        }

        /// Its weight trails the pointer: pulled right, its foot swings left; held near one
        /// end and moved up or down, the other end lags. `grip` is 0 to 1 across the group.
        static func tilt(velocity: CGSize, grip: CGFloat) -> Double {
            let angle = velocity.width * 0.005 + velocity.height * (grip - 0.5) * 0.006
            return min(max(angle, -steepest), steepest)
        }
    }
#endif
