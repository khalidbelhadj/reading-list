#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// A card on its way off the screen after it was rated: it carries on from
    /// where the finger left it while the next card is already in place.
    private struct FlyingCard: Identifiable {
        let id = UUID()
        let front: String
        let back: String
        /// Where the card lay, before any drag.
        let frame: CGRect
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
            SwipeCard(
                front: card.front, back: card.back, isRevealed: true, dragOffset: offset, preview: card.preview
            )
            .frame(width: card.frame.width, height: card.frame.height, alignment: .top)
            .offset(x: card.frame.minX, y: card.frame.minY)
            .opacity(fade)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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

    /// The iPhone review, the Mac's (`MacReviewStage`) for a thumb: one flat
    /// card with its source above it, in the middle of the page or, when it is
    /// long, scrolling between the bar and the controls. The answer unfolds
    /// under the question; after that a drag rates (right Good, left Again, up
    /// Easy, down Hard).
    struct ReviewStage: View {
        let model: AppModel
        let review: ReviewModel
        /// The card's way into its notes and back.
        @Binding var card: CardPassage
        @State private var drag = CGSize.zero
        @State private var tickedRating: DesignKit.Rating?
        @State private var flying: [FlyingCard] = []
        /// Where the last card was thrown, so Undo can bring it back from there.
        @State private var lastThrow: CGSize?
        /// The card's place in the card area, wherever it has been dragged.
        @State private var cardFrame = CGRect.zero
        @State private var contentHeight: CGFloat = 0
        @FocusState private var keysFocused: Bool

        private static let area = "review-card-area"
        private static let maxWidth: CGFloat = 560

        var body: some View {
            VStack(spacing: 0) {
                PhoneReviewTopBar(
                    title: review.title, detail: review.countLine, canUndo: review.canUndo,
                    onClose: { model.endReview() }, onUndo: undo
                )
                .opacity(card.surroundings)
                .frame(maxWidth: Self.maxWidth)
                .padding(.horizontal, Theme.pageMargin)
                cardArea
                    // A card dragged down passes over the controls.
                    .zIndex(1)
                controls
                    .opacity(card.surroundings)
                    .frame(maxWidth: Self.maxWidth)
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .focusable()
            .focusEffectDisabled()
            .focused($keysFocused)
            .onKeyPress(phases: .down) { press in handleKey(press) }
            .onChange(of: review.notes == nil) { _, isBack in if isBack { keysFocused = true } }
            .onAppear {
                keysFocused = true
                Haptics.prepare()
                applyDebugDrag()
                #if DEBUG
                    if model.route.argument == "autoplay" { Task { await runAutoplay() } }
                #endif
            }
        }

        private var cardArea: some View {
            GeometryReader { viewport in
                let size = viewport.size
                ZStack(alignment: .topLeading) {
                    swipeLabel(in: size)
                    // Clips and fades only a long card; a short one is dragged past the edges.
                    FadingScroll(clips: false) {
                        ZStack {
                            if let current = review.current, let text = review.currentText {
                                column(current, text, scrolls: contentHeight > size.height + 1)
                                    .id(current.id)
                                    // The last card is gone at once: it flies off on its own.
                                    .transition(
                                        .asymmetric(
                                            insertion: .opacity.combined(with: .offset(y: 12)), removal: .identity))
                            }
                        }
                        // At least the page's height, centred in it, as on the Mac.
                        .frame(maxWidth: .infinity, minHeight: size.height)
                    }
                    ForEach(flying) { card in
                        FlyingCardView(card: card) { flying.removeAll { $0.id == card.id } }
                            .frame(width: size.width, height: size.height, alignment: .topLeading)
                            // A long card stays between the bar and the controls, as it was.
                            .mask { Rectangle().padding(card.frame.height > size.height ? 0 : -4000) }
                    }
                }
                .coordinateSpace(.named(Self.area))
            }
        }

        private func column(_ current: Card, _ text: (front: String, back: String), scrolls: Bool) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                sourceButton(for: current)
                    .opacity(card.surroundings)
                SwipeCard(
                    front: text.front, back: text.back, isRevealed: review.isRevealed, dragOffset: drag,
                    preview: preview, drawsSurface: false
                )
                .overlay(alignment: .top) {
                    if !review.isRevealed, review.notes != nil { ArrivingAnswer(text: text, card: card) }
                }
                .background { CardSurface(card: card).offset(drag) }
                // One picture, so that over its twin in the notes it fades without dimming.
                .compositingGroup()
                .opacity(card.opacity)
                .offset(y: card.offset)
                .onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .global).minY
                } action: {
                    card.top = $0
                }
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .named(Self.area))
                } action: {
                    cardFrame = $0
                }
                .onTapGesture { review.reveal() }
                .gesture(
                    CardPan(scrolls: scrolls) {
                        dragChanged($0)
                    } ended: { translation, velocity in
                        dragEnded(translation: translation, velocity: velocity)
                    } cancelled: {
                        settle()
                    }
                )
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("review-card")
            }
            .frame(maxWidth: Self.maxWidth)
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 4)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                contentHeight = $0
            }
            // The answer appears under the question wherever that is on its way up, not where it will be.
            .geometryGroup()
            .animation(Theme.layoutMotion, value: review.isRevealed)
        }

        /// In the part of the card's place that is on screen: a long card's middle may not be.
        private func swipeLabel(in size: CGSize) -> some View {
            let place = cardFrame.intersection(CGRect(origin: .zero, size: size))
            return CardSwipeLabel(preview: preview, dragOffset: drag)
                .frame(width: max(place.width, 0), height: place.isNull ? 0 : place.height)
                .offset(x: place.isNull ? 0 : place.minX, y: place.isNull ? 0 : place.minY)
        }

        /// The item the card is from; a tap opens its notes at the card.
        private func sourceButton(for card: Card) -> some View {
            Button {
                review.openNotes()
            } label: {
                HStack(spacing: 8) {
                    if let source = review.source(of: card) { ItemIcon(item: source, size: 16) }
                    Text(review.itemTitle(for: card)).lineLimit(1)
                }
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 4)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(card.itemId == nil)
            .accessibilityLabel("Open notes for \(review.itemTitle(for: card))")
            .accessibilityIdentifier("review-open-notes")
        }

        private var controls: some View {
            PhoneReviewControls(
                isRevealed: review.isRevealed, intervals: intervals, highlighted: preview?.rating,
                canSkip: review.canSkip, hasNotes: review.current?.itemId != nil,
                onReveal: review.reveal, onRate: { throwCard($0, toward: nil) }, onSkip: skip,
                onEdit: { review.openNotes(editing: true) }, onShowNotes: { review.openNotes() }
            )
        }

        private var intervals: [DesignKit.Rating: String] {
            var result: [DesignKit.Rating: String] = [:]
            for grade in DesignKit.Rating.allCases { result[grade] = review.interval(grade.grade) }
            return result
        }

        private var preview: RatingPreview? {
            guard review.isRevealed, let rating = SwipeCard.rating(for: drag) else { return nil }
            return RatingPreview(rating: rating, interval: review.interval(rating.grade))
        }

        // MARK: Gestures

        /// The finger moved. Also the entry point the debug autoplay drives.
        func dragChanged(_ translation: CGSize) {
            drag = review.isRevealed ? translation : SwipeCard.rubberBand(translation)
            let crossed = review.isRevealed ? SwipeCard.rating(for: drag) : nil
            if crossed != tickedRating {
                if crossed != nil { Haptics.thresholdTick() }
                tickedRating = crossed
            }
        }

        /// The finger lifted. Also the entry point the debug autoplay drives.
        func dragEnded(translation: CGSize, velocity: CGSize) {
            tickedRating = nil
            // Where the card would come to rest on its own.
            let predicted = CGSize(
                width: translation.width + velocity.width * 0.25, height: translation.height + velocity.height * 0.25)
            // A quick flick counts even when it travelled less than the threshold.
            let flick = max(abs(velocity.width), abs(velocity.height)) > 900
            let rating =
                SwipeCard.rating(for: translation) ?? (flick ? SwipeCard.rating(for: predicted) : nil)
            if review.isRevealed, let rating {
                throwCard(rating, toward: predicted)
            } else {
                settle()
            }
        }

        private func settle() {
            tickedRating = nil
            withAnimation(.spring(duration: 0.35, bounce: 0.3)) { drag = .zero }
        }

        func skip() {
            // Undoing a skip has no throw to come back from.
            lastThrow = nil
            withAnimation(Theme.layoutMotion) { review.skip() }
        }

        func undo() {
            let origin = lastThrow.map { CGSize(width: $0.width * 0.3, height: $0.height * 0.3) }
            lastThrow = nil
            review.undo()
            guard let origin else { return }
            // The card re-enters from where it left, then settles.
            drag = origin
            Task { @MainActor in withAnimation(.spring(duration: 0.4, bounce: 0.15)) { drag = .zero } }
        }

        /// `-screen review:drag` (or `drag-again`, `drag-easy`, `drag-hard`) freezes the card
        /// mid-drag so its colour and label can be shot.
        private func applyDebugDrag() {
            #if DEBUG
                guard let argument = model.route.argument, argument.hasPrefix("drag") else { return }
                let rating = DesignKit.Rating(rawValue: String(argument.dropFirst("drag-".count))) ?? .good
                let direction = SwipeCard.direction(of: rating)
                review.reveal()
                drag = CGSize(width: direction.width * 120, height: direction.height * 120)
            #endif
        }

        /// Sends the card off in the rating's direction (or along the finger's
        /// way) and rates it; the next card is already in place.
        private func throwCard(_ rating: DesignKit.Rating, toward target: CGSize?) {
            guard review.isRevealed, let text = review.currentText else { return }
            let distance: CGFloat = 700
            let direction = SwipeCard.direction(of: rating)
            var end = CGSize(width: direction.width * distance, height: direction.height * distance)
            if let target, SwipeCard.rating(for: target) == rating {
                let scale = max(1, distance / max(abs(target.width), abs(target.height)))
                end = CGSize(width: target.width * scale, height: target.height * scale)
            }
            flying.append(
                FlyingCard(
                    front: text.front, back: text.back, frame: cardFrame, start: drag, end: end,
                    preview: RatingPreview(rating: rating, interval: review.interval(rating.grade))))
            lastThrow = end
            drag = .zero
            withAnimation(Theme.layoutMotion) { review.rate(rating.grade) }
        }

        private func handleKey(_ press: KeyPress) -> KeyPress.Result {
            if press.key == .escape {
                if review.notes == nil { model.endReview() } else { review.closeNotes() }
                return .handled
            }
            guard review.notes == nil else { return .ignored }
            guard press.modifiers.isEmpty else { return .ignored }
            switch press.characters {
            case " ":
                review.reveal()
            case "1", "2", "3", "4":
                guard review.isRevealed, let index = Int(press.characters),
                    let rating = DesignKit.Rating.allCases[safe: index - 1]
                else { return .handled }
                throwCard(rating, toward: nil)
            case "s": skip()
            case "e": review.openNotes(editing: true)
            default: return .ignored
            }
            return .handled
        }
    }
#endif

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
