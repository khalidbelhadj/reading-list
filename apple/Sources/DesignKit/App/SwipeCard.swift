import SwiftUI

/// What releasing the drag now would do: the rating and the interval it
/// would give ("Good, 4d").
public struct RatingPreview: Sendable, Equatable {
    public var rating: Rating
    public var interval: String?

    public init(rating: Rating, interval: String? = nil) {
        self.rating = rating
        self.interval = interval
    }

    var text: String { interval.map { "\(rating.label), \($0)" } ?? rating.label }
}

/// The iPhone's review card: the flat `Flashcard` the Mac shows, as tall as
/// its text, that slides with the finger. With a `preview` it takes on the
/// rating's colour. The gesture lives in Features.
public struct SwipeCard: View {
    let front: String
    let back: String
    let isRevealed: Bool
    let dragOffset: CGSize
    let preview: RatingPreview?
    /// False when the review draws the surface itself, to turn it into the block's.
    let drawsSurface: Bool

    /// Drag distance before a rating shows.
    public static let threshold: CGFloat = 40
    /// Drag distance at which the colour and the label are at full strength.
    static let fullDistance: CGFloat = 100

    public init(
        front: String, back: String, isRevealed: Bool, dragOffset: CGSize = .zero, preview: RatingPreview? = nil,
        drawsSurface: Bool = true
    ) {
        self.front = front
        self.back = back
        self.isRevealed = isRevealed
        self.dragOffset = dragOffset
        self.preview = preview
        self.drawsSurface = drawsSurface
    }

    /// The rating a release at `offset` would give: right Good, left Again,
    /// up Easy, down Hard; none inside the threshold.
    public static func rating(for offset: CGSize) -> Rating? {
        guard max(abs(offset.width), abs(offset.height)) >= threshold else { return nil }
        if abs(offset.width) >= abs(offset.height) { return offset.width > 0 ? .good : .again }
        return offset.height < 0 ? .easy : .hard
    }

    /// The way a card goes when it gets `rating`.
    public static func direction(of rating: Rating) -> CGSize {
        switch rating {
        case .good: CGSize(width: 1, height: 0)
        case .again: CGSize(width: -1, height: 0)
        case .easy: CGSize(width: 0, height: -1)
        case .hard: CGSize(width: 0, height: 1)
        }
    }

    /// Before the reveal a drag only gives a little: the offset, damped.
    public static func rubberBand(_ offset: CGSize) -> CGSize {
        CGSize(width: offset.width * 0.15, height: offset.height * 0.15)
    }

    /// 0 at the threshold, 1 at the full distance.
    static func strength(of offset: CGSize) -> Double {
        let distance = max(abs(offset.width), abs(offset.height))
        return Double(min(max((distance - threshold) / (fullDistance - threshold), 0), 1))
    }

    public var body: some View {
        Flashcard(front: front, back: back, scale: .review, revealed: .constant(isRevealed), drawsSurface: false)
            .background {
                if let preview {
                    Theme.surfaceShape.fill(preview.rating.tint.opacity(0.08 + 0.12 * Self.strength(of: dragOffset)))
                }
            }
            .background(Theme.fg(drawsSurface ? 0.03 : 0), in: Theme.surfaceShape)
            // Opaque: the label waits beneath the card.
            .background(drawsSurface ? Theme.background : .clear, in: Theme.surfaceShape)
            // The answer unfolds with the surface rather than ahead of it.
            .clipShape(Theme.surfaceShape)
            .contentShape(Theme.surfaceShape)
            .offset(dragOffset)
    }
}

/// The rating a swipe would give, in the space the card leaves behind. Goes
/// beneath a `SwipeCard`, in the card's own place.
public struct CardSwipeLabel: View {
    let preview: RatingPreview?
    let dragOffset: CGSize

    public init(preview: RatingPreview?, dragOffset: CGSize) {
        self.preview = preview
        self.dragOffset = dragOffset
    }

    public var body: some View {
        if let preview {
            content(preview)
                .foregroundStyle(preview.rating.tint)
                .padding(4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(for: preview.rating))
                .opacity(SwipeCard.strength(of: dragOffset))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func content(_ preview: RatingPreview) -> some View {
        switch preview.rating {
        case .good, .again:
            VStack(alignment: preview.rating == .good ? .leading : .trailing, spacing: 0) {
                Text(preview.rating.label).textStyle(.heading, .semibold)
                if let interval = preview.interval { Text(interval).textStyle(.body).monospacedDigit() }
            }
        case .easy, .hard:
            // One line: a card moved up or down leaves a low, wide space.
            Text(preview.text).textStyle(.title, .semibold).monospacedDigit()
        }
    }

    /// The side of the card's place that it has moved away from.
    private func alignment(for rating: Rating) -> Alignment {
        switch rating {
        case .good: .leading
        case .again: .trailing
        case .easy: .bottom
        case .hard: .top
        }
    }
}
