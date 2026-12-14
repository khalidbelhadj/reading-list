#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The Mac review, as the web app had it: a quiet header, one flat card
    /// centred in the page with its source above it, Skip and the ratings at
    /// the bottom. No deck, no flip, no drag. The card takes its content's
    /// height; a long answer scrolls the page.
    struct MacReviewStage: View {
        let model: AppModel
        let review: ReviewModel
        @FocusState private var keysFocused: Bool

        private var revealed: Binding<Bool> {
            Binding(get: { review.isRevealed }, set: { if $0 { review.reveal() } })
        }

        var body: some View {
            VStack(spacing: 0) {
                header
                content
                MacReviewControls(
                    isRevealed: review.isRevealed, canSkip: review.canSkip,
                    onRate: { review.rate($0.grade) }, onSkip: review.skip
                )
                .padding(.bottom, 16)
            }
            .padding(.horizontal, Theme.pageMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable()
            .focusEffectDisabled()
            .focused($keysFocused)
            .onKeyPress(phases: .down) { press in handleKey(press) }
            .onAppear { keysFocused = true }
            .onChange(of: review.showsNotes) { _, showing in if !showing { keysFocused = true } }
        }

        private var header: some View {
            HStack(spacing: 4) {
                Text("\(max(review.totalCount - review.reviewedCount, 0)) left")
                    .textStyle(.small)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
                Spacer(minLength: 0)
                Button {
                    review.undo()
                } label: {
                    Icon(.arrowBackUp)
                }
                .buttonStyle(.kit(.ghost, .iconSm))
                .disabled(!review.canUndo)
                .accessibilityLabel("Undo last rating")
                Button {
                    model.endReview()
                } label: {
                    Icon(.x)
                }
                .buttonStyle(.kit(.ghost, .iconSm))
                .accessibilityLabel("End review")
            }
            .padding(.top, 8)
        }

        @ViewBuilder
        private var content: some View {
            ScrollView {
                if let card = review.current, let text = review.currentText {
                    VStack(alignment: .leading, spacing: 12) {
                        sourceButton(for: card)
                        Flashcard(front: text.front, back: text.back, scale: .review, revealed: revealed)
                            .contentShape(Rectangle())
                            .onTapGesture { review.reveal() }
                            .accessibilityIdentifier("review-card")
                    }
                    .frame(maxWidth: 576)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .id(card.id)
                    .animation(Theme.layoutMotion, value: review.isRevealed)
                }
            }
            .defaultScrollAnchor(.center)
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.never)
            .frame(maxHeight: .infinity)
        }

        private func sourceButton(for card: Card) -> some View {
            let title = review.itemTitle(for: card)
            let source = review.faviconSource(for: card)
            return Button {
                review.showsNotes.toggle()
            } label: {
                HStack(spacing: 6) {
                    if let source { Favicon(url: source.url, storedFaviconURL: source.stored, size: 12) }
                    Text(title).lineLimit(1)
                }
                .textStyle(.small)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 4)
                .frame(height: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open notes for \(title)")
            .accessibilityIdentifier("review-open-notes")
        }

        private func handleKey(_ press: KeyPress) -> KeyPress.Result {
            if press.key == .escape {
                model.endReview()
                return .handled
            }
            guard press.modifiers.isEmpty else { return .ignored }
            switch press.characters {
            case " ": review.reveal()
            case "1", "2", "3", "4":
                if review.isRevealed, let index = Int(press.characters),
                    let rating = DesignKit.Rating.allCases[safe: index - 1]
                {
                    review.rate(rating.grade)
                }
            case "s": review.skip()
            default: return .ignored
            }
            return .handled
        }
    }
#endif
