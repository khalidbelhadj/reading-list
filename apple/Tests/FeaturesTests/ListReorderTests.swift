#if os(macOS)
    import CoreGraphics
    import Testing

    @testable import Features

    @Suite("Dragging a list among the others")
    struct ListReorderTests {
        private let heights: [String: CGFloat] = ["a": 100, "b": 40, "c": 200]
        private let start = ListReorder(id: "a", order: ["a", "b", "c"], gapTop: 50)

        @Test func itPassesANeighbourAtItsMiddle() {
            var drag = start
            drag.move(to: 69, heights: heights)
            #expect(drag.order == ["a", "b", "c"])
            drag.move(to: 71, heights: heights)
            #expect(drag.order == ["b", "a", "c"])
            #expect(drag.gapTop == 90)
            // Staying put does not bring it back.
            drag.move(to: 71, heights: heights)
            #expect(drag.order == ["b", "a", "c"])
            drag.move(to: 69, heights: heights)
            #expect(drag == start)
        }

        @Test func aFastDragPassesSeveral() {
            var drag = start
            drag.move(to: 1000, heights: heights)
            #expect(drag.order == ["b", "c", "a"])
            #expect(drag.gapTop == 290)
            drag.move(to: -1000, heights: heights)
            #expect(drag == start)
        }

        @Test func scrollingMovesTheGapUnderAStillPointer() {
            var drag = start
            drag.scroll(by: 30)
            #expect(drag.gapTop == 20)
            drag.move(to: 50, heights: heights)
            #expect(drag.order == ["b", "a", "c"])
        }

        @Test func aGroupNotYetOnScreenIsNotPassed() {
            var drag = start
            drag.move(to: 1000, heights: ["a": 100, "b": 40])
            #expect(drag.order == ["b", "a", "c"])
        }

        @Test func theSwayIsBoundedAndTrailsThePointer() {
            #expect(ListSway.offset(pull: 0) == 0)
            #expect(ListSway.offset(pull: 5000) < 5)
            #expect(ListSway.offset(pull: -40) == -ListSway.offset(pull: 40))
            #expect(ListSway.tilt(velocity: CGSize(width: 200, height: 0), grip: 0.5) > 0)
            #expect(ListSway.tilt(velocity: CGSize(width: 0, height: 200), grip: 0) < 0)
            #expect(ListSway.tilt(velocity: CGSize(width: 9000, height: 0), grip: 0.5) == 2)
        }
    }
#endif
