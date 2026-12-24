import SwiftUI

public enum Rating: String, CaseIterable, Sendable {
    case again, hard, good, easy

    public var label: String { rawValue.capitalized }

    /// The key that grades with it on the Mac.
    public var key: String {
        switch self {
        case .again: "1"
        case .hard: "2"
        case .good: "3"
        case .easy: "4"
        }
    }

    /// The colour the review card tints toward while it is dragged this way.
    public var tint: Color {
        switch self {
        case .again: Theme.ratingAgain
        case .hard: Theme.ratingHard
        case .good: Theme.ratingGood
        case .easy: Theme.ratingEasy
        }
    }
}

/// The iPhone's grades: one capsule in four tinted parts, red to green, each
/// with when the card would come back ("10m", "4d"). `highlighted` is the
/// one a swipe is about to give.
public struct RatingBar: View {
    let intervals: [Rating: String]
    let highlighted: Rating?
    let onRate: (Rating) -> Void

    public static let height: CGFloat = 56

    public init(intervals: [Rating: String], highlighted: Rating? = nil, onRate: @escaping (Rating) -> Void) {
        self.intervals = intervals
        self.highlighted = highlighted
        self.onRate = onRate
    }

    public var body: some View {
        HStack(spacing: 1) {
            ForEach(Rating.allCases, id: \.self) { rating in
                Button {
                    onRate(rating)
                } label: {
                    VStack(spacing: 0) {
                        Text(rating.label).textStyle(.body, .medium).foregroundStyle(Theme.foreground)
                        if let interval = intervals[rating] {
                            Text(interval).textStyle(.micro).monospacedDigit().foregroundStyle(Theme.fg(0.7))
                        }
                    }
                }
                .buttonStyle(SegmentStyle(tint: rating.tint, isHighlighted: highlighted == rating))
                .accessibilityIdentifier("rate-\(rating.rawValue)")
            }
        }
        .frame(height: Self.height)
        .clipShape(Capsule())
    }

    private struct SegmentStyle: ButtonStyle {
        let tint: Color
        let isHighlighted: Bool

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(tint.opacity(isHighlighted || configuration.isPressed ? 0.42 : 0.18))
                .contentShape(Rectangle())
                .animation(Theme.stateMotion, value: isHighlighted)
        }
    }
}
