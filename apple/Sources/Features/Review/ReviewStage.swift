import DesignKit
import ReadingCore
import SwiftUI

/// A card in flight after it was rated: it keeps the finger's offset and
/// carries on off screen while the next card is already in place.
struct FlyingCard: Identifiable {
    let id = UUID()
    let front: String
    let back: String
    let itemTitle: String
    let start: CGSize
    let end: CGSize
    let preview: RatingPreview
}

private struct FlyingCardView: View {
    let card: FlyingCard
    let onDone: () -> Void
    @State private var offset: CGSize
    @State private var fade = 1.0

    init(card: FlyingCard, onDone: @escaping () -> Void) {
        self.card = card
        self.onDone = onDone
        _offset = State(initialValue: card.start)
    }

    var body: some View {
        ReviewDeckCard(
            front: card.front, back: card.back, itemTitle: card.itemTitle, isRevealed: true, flipProgress: 1,
            dragOffset: offset, ratingPreview: card.preview
        )
        .opacity(fade)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeIn(duration: 0.28)) {
                offset = card.end
                fade = 0
            }
            Task {
                try? await Task.sleep(for: .milliseconds(320))
                onDone()
            }
        }
    }
}

/// The review itself: header, the deck with its top card, the grading
/// buttons. Tap flips; on iPhone a drag after the flip rates (right Good,
/// left Again, up Easy, down Hard).
struct ReviewStage: View {
    let model: AppModel
    let review: ReviewModel
    @State private var flip = 0.0
    @State private var drag = CGSize.zero
    @State private var tickedRating: DesignKit.Rating?
    @State private var flying: [FlyingCard] = []
    @FocusState private var keysFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            topBar
            ZStack {
                ReviewDeck(behind: review.remaining.count - 1) { topCard }
                ForEach(flying) { card in
                    FlyingCardView(card: card) { flying.removeAll { $0.id == card.id } }
                        .padding(.bottom, review.remaining.count > 1 ? 24 : 0)
                }
            }
            .frame(maxWidth: 560, maxHeight: Theme.isPhone ? .infinity : 420)
            controls
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.top, 8)
        .padding(.bottom, Theme.isPhone ? 12 : 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .focusable()
        .focusEffectDisabled()
        .focused($keysFocused)
        .onKeyPress(phases: .down) { press in handleKey(press) }
        .onAppear {
            keysFocused = true
            flip = review.isRevealed ? 1 : 0
        }
        .onChange(of: review.isRevealed) { _, revealed in
            if revealed {
                withAnimation(.spring(duration: 0.3, bounce: 0)) { flip = 1 }
            } else {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { flip = 0 }
            }
        }
        .onChange(of: review.showsNotes) { _, showing in if !showing { keysFocused = true } }
    }

    private var topBar: some View {
        HStack(alignment: .top, spacing: 8) {
            ReviewHeader(position: review.position, total: review.totalCount, onClose: { model.endReview() })
            Button(action: review.undo) { Icon(.arrowBackUp) }
                .buttonStyle(.kit(.ghost, .iconSm))
                .disabled(!review.canUndo)
                .accessibilityLabel("Undo last rating")
        }
        .frame(maxWidth: 560)
    }

    @ViewBuilder
    private var topCard: some View {
        if let card = review.current, let text = review.currentText {
            ReviewDeckCard(
                front: text.front, back: text.back, itemTitle: review.itemTitle(for: card),
                isRevealed: review.isRevealed, flipProgress: flip, dragOffset: drag, ratingPreview: preview,
                onTapTitle: openNotes
            )
            .id(card.id)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
            .contentShape(Rectangle())
            .onTapGesture { review.reveal() }
            #if os(iOS)
                .gesture(dragGesture)
            #endif
        }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            if !review.isRevealed {
                Button(action: review.reveal) {
                    Text("Show answer")
                    #if os(macOS)
                        Kbd("Space", variant: .onPrimary)
                    #endif
                }
                .buttonStyle(.kit(.primary, Theme.isPhone ? .lg : .md))
            }
            RatingBar(
                revealed: review.isRevealed, intervals: intervals, onSkip: review.skip,
                onRate: { throwCard($0, toward: nil) })
        }
        .frame(maxWidth: 560)
    }

    private var intervals: [DesignKit.Rating: String] {
        var result: [DesignKit.Rating: String] = [:]
        for grade in DesignKit.Rating.allCases { result[grade] = review.interval(grade.grade) }
        return result
    }

    private var preview: RatingPreview? {
        guard review.isRevealed, let rating = ReviewDeckCard.rating(for: drag) else { return nil }
        return RatingPreview(rating: rating, interval: review.interval(rating.grade))
    }

    private func openNotes() {
        #if os(macOS)
            review.showsNotes.toggle()
        #else
            review.showsNotesSheet = true
        #endif
    }

    // MARK: Gestures

    #if os(iOS)
        private var dragGesture: some Gesture {
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    drag = review.isRevealed ? value.translation : ReviewDeckCard.rubberBand(value.translation)
                    let crossed = review.isRevealed ? ReviewDeckCard.rating(for: drag) : nil
                    if crossed != tickedRating {
                        if crossed != nil { Haptics.thresholdTick() }
                        tickedRating = crossed
                    }
                }
                .onEnded { value in
                    tickedRating = nil
                    if review.isRevealed, let rating = ReviewDeckCard.rating(for: value.translation) {
                        throwCard(rating, toward: value.predictedEndTranslation)
                    } else {
                        withAnimation(.spring(duration: 0.35, bounce: 0.3)) { drag = .zero }
                    }
                }
        }
    #endif

    /// Sends the top card off in the rating's direction (or along the
    /// release velocity) and rates it; the next card is already in place.
    private func throwCard(_ rating: DesignKit.Rating, toward velocityTarget: CGSize?) {
        guard review.isRevealed, let card = review.current, let text = review.currentText else { return }
        let direction = Self.direction(of: rating)
        var end = CGSize(width: direction.width * 700, height: direction.height * 700)
        if let target = velocityTarget, max(abs(target.width), abs(target.height)) > 1 {
            let scale = max(1, 700 / max(abs(target.width), abs(target.height)))
            end = CGSize(width: target.width * scale, height: target.height * scale)
        }
        let flyer = FlyingCard(
            front: text.front, back: text.back, itemTitle: review.itemTitle(for: card), start: drag, end: end,
            preview: RatingPreview(rating: rating, interval: review.interval(rating.grade)))
        flying.append(flyer)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { drag = .zero }
        withAnimation(Theme.layoutMotion) { review.rate(rating.grade) }
    }

    private static func direction(of rating: DesignKit.Rating) -> CGSize {
        switch rating {
        case .good: CGSize(width: 1, height: 0)
        case .again: CGSize(width: -1, height: 0)
        case .easy: CGSize(width: 0, height: -1)
        case .hard: CGSize(width: 0, height: 1)
        }
    }

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .escape {
            model.endReview()
            return .handled
        }
        guard press.modifiers.isEmpty else { return .ignored }
        switch press.characters {
        case " ":
            review.reveal()
        case "1", "2", "3", "4":
            guard review.isRevealed, let index = Int(press.characters),
                let rating = DesignKit.Rating.allCases[safe: index - 1]
            else { return .handled }
            throwCard(rating, toward: nil)
        case "s": review.skip()
        default: return .ignored
        }
        return .handled
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
