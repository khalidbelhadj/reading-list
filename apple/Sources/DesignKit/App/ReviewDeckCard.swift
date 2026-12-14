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
            frontFace.modifier(FlipModifier(angle: angle, showsBack: false))
            backFace.modifier(FlipModifier(angle: angle, showsBack: true))
        }
        .overlay { tint }
        // The top edge swings with the finger, as if held at the bottom.
        .rotationEffect(.degrees(Double(dragOffset.width) / 18), anchor: .bottom)
        .offset(dragOffset)
    }

    /// A soft wash of the rating's colour over the card, and its label on a
    /// solid pill straddling the top edge, so it never covers the text.
    @ViewBuilder
    private var tint: some View {
        if let preview = ratingPreview {
            ZStack(alignment: pillAlignment(for: preview.rating)) {
                Theme.surfaceShape.fill(preview.rating.tint.opacity(0.05 + 0.13 * strength))
                Text(preview.text)
                    .textStyle(.body, .semibold)
                    .foregroundStyle(preview.rating.tint)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(Theme.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(preview.rating.tint.opacity(0.35), lineWidth: 1))
                    .shadow(color: Theme.shadowSoft, radius: 3, y: 1)
                    .padding(.horizontal, 20)
                    .offset(y: -18)
                    .opacity(min(1, strength * 1.6))
                    .scaleEffect(0.9 + 0.1 * strength)
            }
            .allowsHitTesting(false)
        }
    }

    /// The label sits on the part of the card that stays on screen: a card
    /// dragged right shows its left edge, so the label goes there.
    private func pillAlignment(for rating: Rating) -> Alignment {
        switch rating {
        case .good: .topLeading
        case .again: .topTrailing
        case .easy, .hard: .top
        }
    }

    /// Short fronts read large; a long one drops to the next size down.
    private var frontStyle: TextStyle { front.count <= 90 ? .heading : .title }

    private var frontFace: some View {
        face(centered: true) {
            MarkdownView(text: front, showsCards: false)
                .textStyle(frontStyle, .medium)
                .foregroundStyle(Theme.foreground)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    /// After the flip: the question small and quiet above a hairline, the
    /// answer below it. The card takes the height it is given and the answer
    /// scrolls inside it when it is longer.
    private var backFace: some View {
        face(centered: false) {
            VStack(alignment: .leading, spacing: 16) {
                MarkdownView(text: front, showsCards: false)
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .lineLimit(3)
                Rectangle().fill(Theme.fg(0.1)).frame(height: 1)
                MarkdownView(text: back, showsCards: false)
                    .textStyle(.body)
                    .foregroundStyle(Theme.foreground)
            }
        }
    }

    private func face<Content: View>(centered: Bool, @ViewBuilder _ content: @escaping () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            FadingScroll {
                content()
                    .frame(maxWidth: .infinity, alignment: centered ? .center : .topLeading)
                    .padding(.vertical, 4)
            }
            .frame(maxHeight: .infinity)
            .defaultScrollAnchor(.top, for: .initialOffset)
            .defaultScrollAnchor(centered ? .center : .top, for: .alignment)
            Button(action: { onTapTitle?() }) {
                HStack(spacing: 6) {
                    Icon(.fileText, size: 14)
                    Text(itemTitle).lineLimit(1)
                    Icon(.chevronRight, size: 12)
                }
                .textStyle(.small, .medium)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Theme.fg(0.05), in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Open notes for \(itemTitle)")
            .accessibilityIdentifier("review-open-notes")
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.surface, in: Theme.surfaceShape)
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
            .rotation3DEffect(.degrees(showsBack ? angle - 180 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.3)
            .opacity(visible ? 1 : 0)
    }
}

/// The deck behind the top card: up to two more cards peeking out beneath
/// it, slightly smaller and lower, so the stack reads as a deck. `behind` is
/// how many cards remain after the top one; `next` is what the nearest of
/// them shows, so a card dragged away reveals the one that follows.
public struct ReviewDeck<Top: View, Next: View>: View {
    let behind: Int
    @ViewBuilder let next: () -> Next
    @ViewBuilder let top: () -> Top

    public init(behind: Int, @ViewBuilder next: @escaping () -> Next, @ViewBuilder top: @escaping () -> Top) {
        self.behind = behind
        self.next = next
        self.top = top
    }

    public var body: some View {
        ZStack {
            ForEach((0..<min(max(behind, 0), 2)).reversed(), id: \.self) { depth in
                let level = CGFloat(depth + 1)
                Group {
                    if depth == 0, Next.self != EmptyView.self {
                        next().allowsHitTesting(false)
                    } else {
                        Theme.surfaceShape.fill(Theme.surface).surfaceEdge()
                    }
                }
                .scaleEffect(1 - 0.05 * level, anchor: .bottom)
                .offset(y: 12 * level)
                .opacity(1 - 0.25 * Double(depth))
            }
            top()
        }
        .padding(.bottom, behind > 0 ? 24 : 0)
    }
}

extension ReviewDeck where Next == EmptyView {
    public init(behind: Int, @ViewBuilder top: @escaping () -> Top) {
        self.init(behind: behind, next: { EmptyView() }, top: top)
    }
}
