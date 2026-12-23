#if os(macOS)
    import DesignKit
    import SwiftUI

    /// The controls anchored to the bottom of the Mac review pane, as the web
    /// app has them: Skip, Reveal (Hide once the answer shows), Edit and Notes side by side,
    /// and after the reveal the four ratings as small ghost buttons with their
    /// keys.
    struct MacReviewControls: View {
        let isRevealed: Bool
        let canSkip: Bool
        let onRate: (DesignKit.Rating) -> Void
        let onSkip: () -> Void
        let onToggleReveal: () -> Void
        let onEdit: () -> Void
        let onShowNotes: () -> Void

        var body: some View {
            VStack(spacing: 4) {
                HStack(spacing: 2) {
                    Button(action: onSkip) {
                        Text("Skip")
                        Kbd("S")
                    }
                    .disabled(!canSkip)
                    .tooltip("Set this card aside for now")
                    Button(action: onToggleReveal) {
                        // As wide as the longer word, so nothing shifts when it changes.
                        ZStack {
                            Text("Reveal").opacity(isRevealed ? 0 : 1)
                            Text("Hide").opacity(isRevealed ? 1 : 0)
                        }
                        Kbd("Space")
                    }
                    .accessibilityLabel(isRevealed ? "Hide" : "Reveal")
                    .accessibilityIdentifier("review-toggle-answer")
                    Button(action: onEdit) {
                        Text("Edit")
                        Kbd("E")
                    }
                    .tooltip("Edit this card in its notes")
                    .accessibilityIdentifier("review-edit")
                    Button(action: onShowNotes) {
                        Text("Notes")
                        Kbd("⌘O")
                    }
                    .tooltip("Show this card in its notes")
                    .accessibilityIdentifier("review-notes")
                }
                .buttonStyle(.kit(.ghost, .sm))
                .foregroundStyle(Theme.mutedForeground)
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
