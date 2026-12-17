#if os(iOS)
    import UIKit

    /// A number moving to a new value once per screen frame on SwiftUI's
    /// `.smooth` curve (a critically damped spring): the notes' top edge
    /// following the item header as the link preview unfolds. Driven by hand
    /// rather than by a UIKit animation, which would also catch the header's
    /// own hosted layers in its layout pass and move them.
    @MainActor
    final class FollowMotion: NSObject {
        /// The value to show now; nil once the motion is over.
        private(set) var value: CGFloat?
        private let duration: CFTimeInterval
        private let onFrame: () -> Void
        private var link: CADisplayLink?
        private var start: CFTimeInterval = 0
        private var from: CGFloat = 0
        private var target: CGFloat = 0

        init(duration: CFTimeInterval, onFrame: @escaping () -> Void) {
            self.duration = duration
            self.onFrame = onFrame
        }

        /// From where it is now (mid-motion) or `from`, to `target`.
        func run(from: CGFloat, to target: CGFloat) {
            self.from = value ?? from
            self.target = target
            value = self.from
            start = CACurrentMediaTime()
            if link == nil {
                let link = CADisplayLink(target: self, selector: #selector(step))
                link.add(to: .main, forMode: .common)
                self.link = link
            }
        }

        @objc private func step(_ link: CADisplayLink) {
            let elapsed = link.targetTimestamp - start
            // SwiftUI's smooth spring: its duration is the perceived one, the tail settles after.
            let omega = 2 * Double.pi / duration
            let progress = 1 - (1 + omega * elapsed) * exp(-omega * elapsed)
            if elapsed >= duration * 1.5 {
                value = nil
                link.invalidate()
                self.link = nil
            } else {
                value = from + (target - from) * CGFloat(progress)
            }
            onFrame()
        }
    }
#endif
