#if os(macOS)
    import CoreGraphics
    import Testing

    @testable import DesignKit

    @Suite("Menu placement")
    struct MenuPlacementTests {
        private let window = CGRect(x: 100, y: 100, width: 1000, height: 800)
        private let menu = CGSize(width: 180, height: 120)

        private func frame(from button: CGRect) -> CGRect {
            let corner = MenuPlacement.topLeft(of: menu, from: button, in: window)
            return CGRect(x: corner.x, y: corner.y - menu.height, width: menu.width, height: menu.height)
        }

        @Test func opensUnderItsButtonWhenThereIsRoom() {
            let button = CGRect(x: 400, y: 600, width: 28, height: 28)
            #expect(frame(from: button).minX == button.minX)
            #expect(frame(from: button).maxY == button.minY - MenuPlacement.gap)
        }

        @Test func opensOverAButtonAtTheBottom() {
            let button = CGRect(x: 340, y: 108, width: 28, height: 28)
            #expect(frame(from: button).minY == button.maxY + MenuPlacement.gap)
            #expect(window.contains(frame(from: button)))
        }

        @Test func slidesInFromTheRightEdge() {
            let button = CGRect(x: 1064, y: 860, width: 28, height: 28)
            #expect(frame(from: button).maxX == window.maxX - MenuPlacement.margin)
            #expect(window.contains(frame(from: button)))
        }
    }
#endif
