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
    /// Where the last card was thrown, so Undo can fly it back from there.
    @State private var lastThrow: CGSize?
    @FocusState private var keysFocused: Bool

    var body: some View {
        VStack(spacing: Theme.isPhone ? 0 : 16) {
            topBar
            ZStack {
                ReviewDeck(
                    behind: review.remaining.count - 1,
                    next: {
                        if let next = review.upcoming {
                            ReviewDeckCard(front: next.front, back: next.back, itemTitle: next.itemTitle)
                        }
                    }
                ) { topCard }
                ForEach(flying) { card in
                    FlyingCardView(card: card) { flying.removeAll { $0.id == card.id } }
                        .padding(.bottom, review.remaining.count > 1 ? 24 : 0)
                }
            }
            .frame(maxWidth: 560, maxHeight: Theme.isPhone ? .infinity : 420)
            .padding(.top, Theme.isPhone ? 8 : 0)
            controls
                .padding(.top, Theme.isPhone ? 12 : 0)
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.top, Theme.isPhone ? 0 : 8)
        .padding(.bottom, Theme.isPhone ? 8 : 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .focusable()
        .focusEffectDisabled()
        .focused($keysFocused)
        .onKeyPress(phases: .down) { press in handleKey(press) }
        .onAppear {
            keysFocused = true
            flip = review.isRevealed ? 1 : 0
            Haptics.prepare()
            applyDebugDrag()
            #if DEBUG && os(iOS)
                if model.route.argument == "autoplay" { Task { await runAutoplay() } }
            #endif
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

    @ViewBuilder
    private var topBar: some View {
        if Theme.isPhone {
            PhoneReviewTopBar(
                position: review.position, total: review.totalCount, canUndo: review.canUndo,
                onClose: { model.endReview() }, onUndo: undo
            )
            .frame(maxWidth: 560)
        } else {
            HStack(alignment: .top, spacing: 8) {
                ReviewHeader(position: review.position, total: review.totalCount, onClose: { model.endReview() })
                Button(action: undo) { Icon(.arrowBackUp) }
                    .buttonStyle(.kit(.ghost, .iconSm))
                    .disabled(!review.canUndo)
                    .accessibilityLabel("Undo last rating")
            }
            .frame(maxWidth: 560)
        }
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
            .transition(.scale(scale: 0.95, anchor: .bottom).combined(with: .offset(y: 12)))
            .contentShape(Rectangle())
            .onTapGesture { review.reveal() }
            .accessibilityIdentifier("review-card")
            #if os(iOS)
                .gesture(dragGesture)
            #endif
        }
    }

    @ViewBuilder
    private var controls: some View {
        if Theme.isPhone {
            PhoneReviewControls(
                isRevealed: review.isRevealed, intervals: intervals, canSkip: review.canSkip,
                onReveal: review.reveal, onRate: { throwCard($0, toward: nil) }, onSkip: review.skip
            )
            .animation(Theme.stateMotion, value: review.isRevealed)
            .frame(maxWidth: 560)
        } else {
            VStack(spacing: 8) {
                if !review.isRevealed {
                    Button(action: review.reveal) {
                        Text("Show answer")
                        #if os(macOS)
                            Kbd("Space", variant: .onPrimary)
                        #endif
                    }
                    .buttonStyle(.kit(.primary, .md))
                }
                RatingBar(
                    revealed: review.isRevealed, intervals: intervals, onSkip: review.skip,
                    onRate: { throwCard($0, toward: nil) })
            }
            .frame(maxWidth: 560)
        }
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
                .onChanged { value in dragChanged(value.translation) }
                .onEnded { value in
                    dragEnded(
                        translation: value.translation, velocity: value.velocity,
                        predicted: value.predictedEndTranslation)
                }
        }

        /// The finger moved. Also the entry point the debug autoplay drives.
        func dragChanged(_ translation: CGSize) {
            drag = review.isRevealed ? translation : ReviewDeckCard.rubberBand(translation)
            let crossed = review.isRevealed ? ReviewDeckCard.rating(for: drag) : nil
            if crossed != tickedRating {
                if crossed != nil { Haptics.thresholdTick() }
                tickedRating = crossed
            }
        }

        /// The finger lifted. Also the entry point the debug autoplay drives.
        func dragEnded(translation: CGSize, velocity: CGSize, predicted: CGSize) {
            tickedRating = nil
            // A quick flick counts even when it travelled less than the threshold.
            let flick = max(abs(velocity.width), abs(velocity.height)) > 900
            let rating =
                ReviewDeckCard.rating(for: translation)
                ?? (flick ? ReviewDeckCard.rating(for: predicted) : nil)
            if review.isRevealed, let rating {
                throwCard(rating, toward: predicted)
            } else {
                withAnimation(.spring(duration: 0.35, bounce: 0.3)) { drag = .zero }
            }
        }
    #endif

    func undo() {
        let origin = lastThrow.map { CGSize(width: $0.width * 0.3, height: $0.height * 0.3) }
        review.undo()
        guard let origin else { return }
        // The card re-enters from where it left, then settles.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { drag = origin }
        Task { @MainActor in withAnimation(.spring(duration: 0.4, bounce: 0.15)) { drag = .zero } }
    }

    /// `-screen review:drag` freezes the card mid-drag so the tint and its label can be shot.
    private func applyDebugDrag() {
        #if DEBUG
            guard model.route.argument == "drag" else { return }
            review.reveal()
            flip = 1
            drag = CGSize(width: 120, height: 14)
        #endif
    }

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
        lastThrow = end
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
