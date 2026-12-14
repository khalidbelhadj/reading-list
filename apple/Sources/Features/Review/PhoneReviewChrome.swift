import DesignKit
import SwiftUI

/// The iPhone's top of a review: close and Undo as 44pt-plus targets with
/// "3 of 20" between them, and a thin progress line exactly as wide as the
/// card beneath.
struct PhoneReviewTopBar: View {
    let position: Int
    let total: Int
    let canUndo: Bool
    let onClose: () -> Void
    let onUndo: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Button(action: onClose) { RoundGlassLabel(.x, diameter: 44) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("End review")
                    .accessibilityIdentifier("review-close")
                Spacer(minLength: 0)
                Text("\(position) of \(total)")
                    .textStyle(.small, .medium)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
                Spacer(minLength: 0)
                Button(action: onUndo) { RoundGlassLabel(.arrowBackUp, diameter: 44) }
                    .buttonStyle(.plain)
                    .opacity(canUndo ? 1 : 0.4)
                    .disabled(!canUndo)
                    .accessibilityLabel("Undo last rating")
                    .accessibilityIdentifier("review-undo")
            }
            ProgressLine(value: total == 0 ? 0 : Double(position - 1) / Double(total))
                .padding(.horizontal, 2)
        }
    }
}

/// Under the card on iPhone: Show answer, or the four grades with their
/// next intervals, in one 56pt slot so nothing jumps at the flip; Skip sits
/// apart below.
struct PhoneReviewControls: View {
    let isRevealed: Bool
    let intervals: [DesignKit.Rating: String]
    let canSkip: Bool
    let onReveal: () -> Void
    let onRate: (DesignKit.Rating) -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                if isRevealed {
                    HStack(spacing: 8) {
                        ForEach(DesignKit.Rating.allCases, id: \.self) { rating in
                            Button {
                                onRate(rating)
                            } label: {
                                gradeLabel(rating)
                            }
                            .buttonStyle(.kit(.secondary, .xl))
                            .overlay(
                                Theme.controlShape.fill(rating.tint.opacity(0.14)).allowsHitTesting(false)
                            )
                            .accessibilityIdentifier("rate-\(rating.rawValue)")
                        }
                    }
                    .transition(.opacity)
                } else {
                    Button(action: onReveal) { Text("Show answer").frame(maxWidth: .infinity) }
                        .buttonStyle(.kit(.primary, .xl))
                        .accessibilityIdentifier("show-answer")
                        .transition(.opacity)
                }
            }
            .frame(height: 56)
            Button(action: onSkip) { Text("Skip").frame(minWidth: 88) }
                .buttonStyle(.kit(.ghost, .md))
                .frame(minHeight: 44)
                .disabled(!canSkip)
                .accessibilityIdentifier("review-skip")
        }
    }

    private func gradeLabel(_ rating: DesignKit.Rating) -> some View {
        VStack(spacing: 1) {
            Text(rating.label).foregroundStyle(Theme.foreground)
            Text(intervals[rating] ?? " ")
                .textStyle(.micro)
                .foregroundStyle(Theme.mutedForeground)
        }
        .frame(maxWidth: .infinity)
    }
}
