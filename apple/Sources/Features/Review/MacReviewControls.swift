#if os(macOS)
    import DesignKit
    import SwiftUI

    /// The controls anchored to the bottom of the Mac review pane, as the web
    /// app has them: a quiet Skip, and after the reveal the four ratings as
    /// small ghost buttons with their keys. Nothing is drawn before the reveal
    /// beyond Skip; the card carries its own "Show answer".
    struct MacReviewControls: View {
        let isRevealed: Bool
        let canSkip: Bool
        let onRate: (DesignKit.Rating) -> Void
        let onSkip: () -> Void

        var body: some View {
            VStack(spacing: 4) {
                Button(action: onSkip) {
                    Text("Skip")
                    Kbd("S")
                }
                .buttonStyle(.kit(.ghost, .sm))
                .foregroundStyle(Theme.mutedForeground)
                .disabled(!canSkip)
                .tooltip("Set this card aside for now")
                HStack(spacing: 2) {
                    ForEach(DesignKit.Rating.allCases, id: \.self) { rating in
                        Button {
                            onRate(rating)
                        } label: {
                            Text(rating.label)
                            Kbd(rating.key)
                        }
                        .buttonStyle(.kit(.ghost, .sm))
                    }
                }
                // Keeps its height before the reveal so the page does not jump.
                .opacity(isRevealed ? 1 : 0)
                .allowsHitTesting(isRevealed)
            }
            .animation(Theme.stateMotion, value: isRevealed)
        }
    }
#endif
