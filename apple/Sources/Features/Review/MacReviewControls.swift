#if os(macOS)
    import DesignKit
    import SwiftUI

    /// A tall button for the review's main moments: 50pt, filled with a
    /// rating's colour (soft) or the accent (solid). The kit's buttons top
    /// out at 36pt on the Mac, too small a target for the thing you press
    /// a hundred times a session.
    private struct TallButtonStyle: ButtonStyle {
        let tint: Color
        var isSolid = false
        @State private var hovering = false

        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 8) { configuration.label }
                .textStyle(.body, .medium)
                .foregroundStyle(isSolid ? Theme.primaryForeground : Theme.foreground)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(fill(pressed: configuration.isPressed), in: Theme.controlShape)
                .contentShape(Theme.controlShape)
                .onHover { hovering = $0 }
                .animation(Theme.stateMotion, value: hovering)
        }

        private func fill(pressed: Bool) -> Color {
            if isSolid { return tint.opacity(pressed ? 0.85 : hovering ? 0.92 : 1) }
            return tint.opacity(pressed ? 0.3 : hovering ? 0.22 : 0.14)
        }
    }

    /// The controls anchored to the bottom of the Mac review pane: Show
    /// answer before the reveal, the four ratings after it, Skip beneath.
    struct MacReviewControls: View {
        let isRevealed: Bool
        let intervals: [DesignKit.Rating: String]
        let onReveal: () -> Void
        let onRate: (DesignKit.Rating) -> Void
        let onSkip: () -> Void

        var body: some View {
            VStack(spacing: 8) {
                if isRevealed {
                    HStack(spacing: 8) {
                        ForEach(DesignKit.Rating.allCases, id: \.self) { rating in
                            Button {
                                onRate(rating)
                            } label: {
                                ratingLabel(rating)
                            }
                            .buttonStyle(TallButtonStyle(tint: rating.tint))
                        }
                    }
                } else {
                    Button(action: onReveal) {
                        Text("Show answer")
                        Kbd("Space", variant: .onPrimary)
                    }
                    .buttonStyle(TallButtonStyle(tint: Theme.primary, isSolid: true))
                }
                Button(action: onSkip) {
                    Text("Skip")
                    Kbd("S")
                }
                .buttonStyle(.kit(.ghost, .md))
                .tooltip("Set this card aside for now")
            }
        }

        private func ratingLabel(_ rating: DesignKit.Rating) -> some View {
            HStack(spacing: 6) {
                VStack(spacing: 0) {
                    Text(rating.label)
                    if let interval = intervals[rating] {
                        Text(interval).textStyle(.small).foregroundStyle(Theme.mutedForeground)
                    }
                }
                Kbd(rating.key)
            }
        }
    }
#endif
