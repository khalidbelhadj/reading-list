#if os(iOS)
    import SwiftUI
    import UIKit

    /// The finger on a review card. A card that fits its page follows it any
    /// way; one that scrolls takes only sideways drags, and the rest scroll it.
    struct CardPan: UIGestureRecognizerRepresentable {
        let scrolls: Bool
        let changed: (_ translation: CGSize) -> Void
        let ended: (_ translation: CGSize, _ velocity: CGSize) -> Void
        let cancelled: () -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let recognizer = UIPanGestureRecognizer()
            recognizer.maximumNumberOfTouches = 1
            recognizer.delegate = context.coordinator
            context.coordinator.scrolls = scrolls
            return recognizer
        }

        func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
            context.coordinator.scrolls = scrolls
        }

        func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
            let translation = travel(recognizer.translation(in: recognizer.view))
            switch recognizer.state {
            case .began, .changed: changed(translation)
            case .ended: ended(translation, travel(recognizer.velocity(in: recognizer.view)))
            case .cancelled, .failed: cancelled()
            default: break
            }
        }

        private func travel(_ point: CGPoint) -> CGSize { CGSize(width: point.x, height: scrolls ? 0 : point.y) }

        final class Coordinator: NSObject, UIGestureRecognizerDelegate {
            var scrolls = false

            func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
                guard scrolls, let pan = recognizer as? UIPanGestureRecognizer else { return true }
                let velocity = pan.velocity(in: pan.view)
                return abs(velocity.x) > abs(velocity.y)
            }

            /// The scroll view waits to hear whether the drag is the card's. The screen's edge,
            /// which opens the list, does not.
            func gestureRecognizer(
                _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
            ) -> Bool { other.view is UIScrollView }
        }
    }
#endif
