#if os(macOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The Mac review, a page like the others (its title bar is `MacReviewBar`): one flat card with
    /// its source above it; Skip and the ratings fixed at the bottom. No deck,
    /// no flip, no drag. A short card sits in the middle of the page; a long
    /// one starts at its top and scrolls between the bar and the ratings.
    struct MacReviewStage: View {
        let model: AppModel
        let review: ReviewModel
        @Binding var card: CardPassage
        @FocusState private var keysFocused: Bool

        private var revealed: Binding<Bool> {
            Binding(get: { review.isRevealed }, set: { if $0 { review.reveal() } })
        }

        var body: some View {
            VStack(spacing: 0) {
                content
                MacReviewControls(
                    isRevealed: review.isRevealed, canSkip: review.canSkip,
                    onRate: { review.rate($0.grade) }, onSkip: review.skip, onToggleReveal: toggleReveal,
                    onEdit: { review.openNotes(editing: true) }, onShowNotes: { review.openNotes() }
                )
                .opacity(card.surroundings)
                .padding(.bottom, 16)
            }
            .padding(.horizontal, Theme.pageMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable()
            .focusEffectDisabled()
            .focused($keysFocused)
            .onKeyPress(phases: .down) { press in handleKey(press) }
            .onAppear { keysFocused = true }
            .onChange(of: review.notes == nil) { _, isBack in if isBack { keysFocused = true } }
        }

        @ViewBuilder
        private var content: some View {
            GeometryReader { viewport in
                // Fades at an edge only while more of a long card lies beyond it.
                FadingScroll(clips: card.isAtRest) {
                    if let current = review.current, let text = review.currentText {
                        VStack(alignment: .leading, spacing: 12) {
                            sourceButton(for: current)
                                .opacity(card.surroundings)
                            Flashcard(
                                front: text.front, back: text.back, scale: .review, revealed: revealed,
                                hintOpacity: card.surroundings, drawsSurface: false
                            )
                            .contentShape(Rectangle())
                            .onTapGesture { review.reveal() }
                            .accessibilityIdentifier("review-card")
                            .overlay(alignment: .top) {
                                if !review.isRevealed, review.notes != nil { arrivingAnswer(text) }
                            }
                            .background { CardSurface(card: card) }
                            // One picture, so that over its twin in the notes it fades without dimming.
                            .compositingGroup()
                            .opacity(card.opacity)
                            .offset(y: card.offset)
                            .onGeometryChange(for: CGFloat.self) {
                                $0.frame(in: .global).minY
                            } action: {
                                card.top = $0
                            }
                        }
                        // The question's lines break where they do in the notes, on the same left edge.
                        .frame(maxWidth: NoteEditorView.readingWidth + 20)
                        .padding(.vertical, 24)
                        // At least the page's height, centred in it: a short card sits in the
                        // middle, a long one is taller than this and starts at its top.
                        .frame(maxWidth: .infinity, minHeight: viewport.size.height)
                        .id(current.id)
                        .animation(Theme.layoutMotion, value: review.isRevealed)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }

        /// The answer unfolding with the surface on the way into the notes, where it shows. Over the
        /// card rather than in it: revealing the card would move the question.
        private func arrivingAnswer(_ text: (front: String, back: String)) -> some View {
            Color.clear.overlay(alignment: .top) {
                Flashcard(
                    front: text.front, back: text.back, scale: .review, revealed: .constant(true),
                    drawsSurface: false
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(card.settled)
            .mask { CardSurface(card: card) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }

        /// The item the card is from; a click opens its notes around the card.
        private func sourceButton(for card: Card) -> some View {
            Button {
                review.openNotes()
            } label: {
                HStack(spacing: 6) {
                    if let source = review.faviconSource(for: card) {
                        Favicon(url: source.url, storedFaviconURL: source.stored, size: 12)
                    }
                    Text(review.itemTitle(for: card)).lineLimit(1)
                }
                .foregroundStyle(Theme.mutedForeground)
            }
            .buttonStyle(.kit(.ghost, .sm))
            .tooltip("Show in notes  ⌘O")
            .accessibilityIdentifier("review-open-notes")
        }

        private func toggleReveal() {
            if review.isRevealed { review.hide() } else { review.reveal() }
        }

        private func handleKey(_ press: KeyPress) -> KeyPress.Result {
            if press.key == .escape {
                if review.notes == nil { model.askToEndReview() } else { review.closeNotes() }
                return .handled
            }
            guard review.notes == nil else { return .ignored }
            guard press.modifiers.isEmpty else { return .ignored }
            switch press.characters {
            case " ": toggleReveal()
            case "1", "2", "3", "4":
                if review.isRevealed, let index = Int(press.characters),
                    let rating = DesignKit.Rating.allCases[safe: index - 1]
                {
                    review.rate(rating.grade)
                }
            case "s": review.skip()
            case "e": review.openNotes(editing: true)
            default: return .ignored
            }
            return .handled
        }
    }
#endif
