import SwiftUI

/// What releasing the drag now would do, shown on the card: the rating and
/// the interval it would give ("Good, 4d").
public struct RatingPreview: Sendable, Equatable {
    public var rating: Rating
    public var interval: String?

    public init(rating: Rating, interval: String? = nil) {
        self.rating = rating
        self.interval = interval
    }

    var text: String { interval.map { "\(rating.label), \($0)" } ?? rating.label }
}

/// The top card of a review stack. Pure presentation of two gestures that
/// live in Features: the flip (`flipProgress`, 0 front to 1 back, animated
/// by the caller, or derived from `isRevealed` when nil) and the drag
/// (`dragOffset`, which tilts the card a few degrees and, with a
/// `ratingPreview`, fades in a soft tint and its label). The item's title
/// sits small and quiet at the bottom.
public struct ReviewDeckCard: View {
    let front: String
    let back: String
    let itemTitle: String
    var isRevealed: Bool
    var flipProgress: Double?
    var dragOffset: CGSize
    var ratingPreview: RatingPreview?
    var onTapTitle: (() -> Void)?

    /// Drag distance before a rating shows.
    public static let threshold: CGFloat = 40
    /// Drag distance at which the tint is at full strength.
    public static let fullDistance: CGFloat = 120

    public init(
        front: String, back: String, itemTitle: String, isRevealed: Bool = false, flipProgress: Double? = nil,
        dragOffset: CGSize = .zero, ratingPreview: RatingPreview? = nil, onTapTitle: (() -> Void)? = nil
    ) {
        self.front = front
        self.back = back
        self.itemTitle = itemTitle
        self.isRevealed = isRevealed
        self.flipProgress = flipProgress
        self.dragOffset = dragOffset
        self.ratingPreview = ratingPreview
        self.onTapTitle = onTapTitle
    }

    /// The rating a release at `offset` would give: right Good, left Again,
    /// up Easy, down Hard; none inside the threshold.
    public static func rating(for offset: CGSize) -> Rating? {
        guard max(abs(offset.width), abs(offset.height)) >= threshold else { return nil }
        if abs(offset.width) >= abs(offset.height) { return offset.width > 0 ? .good : .again }
        return offset.height < 0 ? .easy : .hard
    }

    /// Before the reveal a drag only gives a little: the offset, damped.
    public static func rubberBand(_ offset: CGSize) -> CGSize {
        CGSize(width: offset.width * 0.15, height: offset.height * 0.15)
    }

    private var angle: Double { (flipProgress ?? (isRevealed ? 1 : 0)) * 180 }
    private var strength: Double {
        min(1, Double(max(abs(dragOffset.width), abs(dragOffset.height)) / Self.fullDistance))
    }

    public var body: some View {
        ZStack {
            face(text: front, isBack: false).modifier(FlipModifier(angle: angle, showsBack: false))
            face(text: back, isBack: true).modifier(FlipModifier(angle: angle, showsBack: true))
        }
        .overlay { tint }
        .rotationEffect(.degrees(Double(dragOffset.width) / 16))
        .offset(dragOffset)
    }

    @ViewBuilder
    private var tint: some View {
        if let preview = ratingPreview {
            ZStack {
                Theme.surfaceShape.fill(preview.rating.tint.opacity(0.07 + 0.13 * strength))
                Text(preview.text)
                    .textStyle(.heading, .semibold)
                    .foregroundStyle(preview.rating.tint)
                    .opacity(min(1, strength * 1.6))
            }
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }

    private func face(text: String, isBack: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            MarkdownView(text: text, showsCards: false)
                .textStyle(isBack ? .body : .title, isBack ? .regular : .medium)
            Spacer(minLength: 0)
            Text(itemTitle)
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground.opacity(0.8))
                .lineLimit(1)
                .onTapGesture { onTapTitle?() }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.card, in: Theme.surfaceShape)
        .surfaceEdge()
    }
}

/// A turn about the vertical axis that shows one face and hides the other
/// once the card passes edge-on; animatable, so the swap lands mid-flip.
private struct FlipModifier: ViewModifier, Animatable {
    var angle: Double
    let showsBack: Bool

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let visible = showsBack ? angle > 90 : angle <= 90
        content
            .rotation3DEffect(.degrees(showsBack ? angle - 180 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .opacity(visible ? 1 : 0)
    }
}

/// The deck behind the top card: up to two more cards peeking out beneath
/// it, slightly smaller and lower, so the stack reads as a deck. `behind` is
/// how many cards remain after the top one.
public struct ReviewDeck<Top: View>: View {
    let behind: Int
    @ViewBuilder let top: () -> Top

    public init(behind: Int, @ViewBuilder top: @escaping () -> Top) {
        self.behind = behind
        self.top = top
    }

    public var body: some View {
        ZStack {
            ForEach((0..<min(max(behind, 0), 2)).reversed(), id: \.self) { depth in
                let level = CGFloat(depth + 1)
                Theme.surfaceShape
                    .fill(Theme.card)
                    .surfaceEdge()
                    .scaleEffect(1 - 0.05 * level, anchor: .bottom)
                    .offset(y: 12 * level)
                    .opacity(1 - 0.25 * Double(depth))
            }
            top()
        }
        .padding(.bottom, behind > 0 ? 24 : 0)
    }
}
