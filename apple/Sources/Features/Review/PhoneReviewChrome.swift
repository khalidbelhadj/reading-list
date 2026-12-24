#if os(iOS)
    import DesignKit
    import SwiftUI

    /// The iPhone's top of a review, as the Mac's title bar: what is being
    /// reviewed and how much is left, then Undo and close.
    struct PhoneReviewTopBar: View {
        let title: String
        let detail: String
        let canUndo: Bool
        let onClose: () -> Void
        let onUndo: () -> Void

        var body: some View {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .textStyle(.body, .semibold)
                        .foregroundStyle(Theme.foreground)
                        .accessibilityAddTraits(.isHeader)
                    Text(detail)
                        .textStyle(.micro)
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedForeground)
                        .accessibilityIdentifier("review-count")
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onUndo) { RoundGlassLabel(.arrowBackUp, diameter: 44) }
                    .buttonStyle(.plain)
                    .disabled(!canUndo)
                    .accessibilityLabel("Undo last rating")
                    .accessibilityIdentifier("review-undo")
                Button(action: onClose) { RoundGlassLabel(.x, diameter: 44) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("End review")
                    .accessibilityIdentifier("review-close")
            }
        }
    }

    /// Under the card on iPhone, as on the Mac: Skip, Edit and Notes side by
    /// side, and beneath them Show answer, which gives its place to the
    /// grades, so nothing moves at the reveal.
    struct PhoneReviewControls: View {
        let isRevealed: Bool
        let intervals: [DesignKit.Rating: String]
        /// The grade a swipe is about to give.
        let highlighted: DesignKit.Rating?
        let canSkip: Bool
        /// False for a card with no item behind it.
        let hasNotes: Bool
        let onReveal: () -> Void
        let onRate: (DesignKit.Rating) -> Void
        let onSkip: () -> Void
        let onEdit: () -> Void
        let onShowNotes: () -> Void

        var body: some View {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    quietButton("Skip", identifier: "review-skip", action: onSkip).disabled(!canSkip)
                    quietButton("Edit", identifier: "review-edit", action: onEdit).disabled(!hasNotes)
                    quietButton("Notes", identifier: "review-notes", action: onShowNotes).disabled(!hasNotes)
                }
                ZStack {
                    if isRevealed {
                        RatingBar(intervals: intervals, highlighted: highlighted, onRate: onRate)
                            .transition(.opacity)
                    } else {
                        Button(action: onReveal) { Text("Show answer").frame(maxWidth: .infinity) }
                            .buttonStyle(.kit(.secondary, .xl))
                            .accessibilityIdentifier("show-answer")
                            .transition(.opacity)
                    }
                }
                .frame(height: RatingBar.height)
            }
            .animation(Theme.stateMotion, value: isRevealed)
        }

        private func quietButton(_ label: String, identifier: String, action: @escaping () -> Void) -> some View {
            Button(action: action) { Text(label).frame(minWidth: 56) }
                .buttonStyle(.kit(.ghost, .sm))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityIdentifier(identifier)
        }
    }
#endif
