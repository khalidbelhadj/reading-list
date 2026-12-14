#if DEBUG && os(iOS)
    import DesignKit
    import SwiftUI

    /// `-screen review:autoplay`: plays a scripted run through the real review
    /// stage so it can be screen-recorded without touch input. It injects drag
    /// offsets through the same `dragChanged` / `dragEnded` the gesture calls.
    extension ReviewStage {
        func runAutoplay() async {
            await pause(1.5)
            // Card 1: flip, drag right in steps, throw with velocity.
            review.reveal()
            await pause(1.2)
            await drag(to: CGSize(width: 150, height: 18), seconds: 0.8)
            await pause(0.5)
            release(CGSize(width: 150, height: 18), velocity: CGSize(width: 1400, height: 100))
            await pause(1.4)
            // Card 2: flip, short drag left that springs back, then past the threshold (Again).
            review.reveal()
            await pause(1.0)
            await drag(to: CGSize(width: -28, height: 4), seconds: 0.5)
            await pause(0.3)
            release(CGSize(width: -28, height: 4), velocity: CGSize(width: -120, height: 0))
            await pause(1.0)
            await drag(to: CGSize(width: -150, height: -10), seconds: 0.8)
            await pause(0.5)
            release(CGSize(width: -150, height: -10), velocity: CGSize(width: -1200, height: 0))
            await pause(1.2)
            // Undo flies the card back, skip sends it to the bottom.
            undo()
            await pause(1.5)
            review.skip()
            await pause(1.2)
            // The rest: flip and throw right until the summary.
            while !review.isFinished {
                review.reveal()
                await pause(0.5)
                release(CGSize(width: 100, height: 0), velocity: CGSize(width: 1500, height: 0))
                await pause(0.5)
            }
        }

        private func pause(_ seconds: Double) async {
            try? await Task.sleep(for: .seconds(seconds))
        }

        /// Moves the "finger" from the origin to `target` in 60 Hz steps, eased.
        private func drag(to target: CGSize, seconds: Double) async {
            let steps = Int(seconds * 60)
            for step in 1...steps {
                let t = Double(step) / Double(steps)
                let eased = t * t * (3 - 2 * t)
                dragChanged(CGSize(width: target.width * eased, height: target.height * eased))
                await pause(1.0 / 60)
            }
        }

        private func release(_ translation: CGSize, velocity: CGSize) {
            let predicted = CGSize(
                width: translation.width + velocity.width * 0.25, height: translation.height + velocity.height * 0.25)
            dragEnded(translation: translation, velocity: velocity, predicted: predicted)
        }
    }
#endif
