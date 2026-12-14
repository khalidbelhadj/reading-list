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

/// The grades under the card in review: one group of buttons, each showing
/// when the card would come back ("10m", "1d") and, on the Mac, its key.
/// Skip sits above them, available before and after the reveal. Keeps its
/// height when inactive so the stage does not jump.
public struct RatingBar: View {
    var active = true
    var revealed: Bool
    /// Next interval per rating: "10m", "1d", "4d", "9d".
    var intervals: [Rating: String]
    var onSkip: () -> Void
    var onRate: (Rating) -> Void

    public init(
        active: Bool = true, revealed: Bool, intervals: [Rating: String] = [:], onSkip: @escaping () -> Void = {},
        onRate: @escaping (Rating) -> Void = { _ in }
    ) {
        self.active = active
        self.revealed = revealed
        self.intervals = intervals
        self.onSkip = onSkip
        self.onRate = onRate
    }

    public var body: some View {
        VStack(spacing: 8) {
            if active {
                Button(action: onSkip) {
                    Text("Skip")
                    #if os(macOS)
                        Kbd("S")
                    #endif
                }
                .buttonStyle(.kit(.ghost))
                .tooltip("Set this card aside for now")
            }
            if active, revealed {
                HStack(spacing: Theme.isPhone ? 8 : 1) {
                    ForEach(Rating.allCases, id: \.self) { rating in
                        if Theme.isPhone {
                            // One shape per grade: its tint, rounded like every control.
                            Button(action: { onRate(rating) }) {
                                label(rating)
                                    .foregroundStyle(Theme.foreground)
                                    .background(rating.tint.opacity(0.2), in: Theme.controlShape)
                                    .contentShape(Theme.controlShape)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button(action: { onRate(rating) }) { label(rating) }
                                .buttonStyle(.kit(.secondary, .md))
                                .overlay(Rectangle().fill(rating.tint.opacity(0.14)).allowsHitTesting(false))
                        }
                    }
                }
                .modifier(MacGroup())
            }
        }
        .frame(minHeight: Theme.isPhone ? 100 : 36, alignment: .bottom)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func label(_ rating: Rating) -> some View {
        if Theme.isPhone {
            VStack(spacing: 0) {
                Text(rating.label)
                if let interval = intervals[rating] {
                    Text(interval).textStyle(.micro).foregroundStyle(Theme.mutedForeground)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
        } else {
            Text(rating.label)
            if let interval = intervals[rating] {
                Text(interval).textStyle(.small).foregroundStyle(Theme.mutedForeground)
            }
            Kbd(rating.key)
        }
    }
}

/// On the Mac the four grades join into one segmented group.
private struct MacGroup: ViewModifier {
    func body(content: Content) -> some View {
        if Theme.isPhone {
            content
        } else {
            content
                .environment(\.buttonGroupPosition, .middle)
                .background(Theme.background)
                .clipShape(Theme.controlShape)
        }
    }
}
