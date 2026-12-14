#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The Mac review, a page like the others: its title and count in the
    /// window's bar with Notes, Undo and End beside them; one flat card with
    /// its source above it; Skip and the ratings fixed at the bottom. No deck,
    /// no flip, no drag. A short card sits in the middle of the page; a long
    /// one starts at its top and scrolls between the bar and the ratings.
    struct MacReviewStage: View {
        let model: AppModel
        let review: ReviewModel
        @FocusState private var keysFocused: Bool

        private var revealed: Binding<Bool> {
            Binding(get: { review.isRevealed }, set: { if $0 { review.reveal() } })
        }

        var body: some View {
            VStack(spacing: 0) {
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
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    barButton(.fileText, review.showsNotes ? "Hide notes" : "Show notes", shortcut: "⌘O") {
                        review.showsNotes.toggle()
                    }
                    barButton(.arrowBackUp, "Undo last rating", shortcut: "⌘Z", enabled: review.canUndo) {
                        review.undo()
                    }
                    barButton(.x, "End review", shortcut: "Esc") { model.endReview() }
                        .padding(.trailing, 8)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }

        private func barButton(
            _ icon: TablerIcon, _ label: String, shortcut: String, enabled: Bool = true,
            action: @escaping () -> Void
        ) -> some View {
            Button(action: action) { Icon(icon) }
                .buttonStyle(.kit(.ghost, .iconMd))
                .disabled(!enabled)
                .accessibilityLabel(label)
                .tooltip("\(label)  \(shortcut)")
        }

        @ViewBuilder
        private var content: some View {
            GeometryReader { viewport in
                // Fades at an edge only while more of a long card lies beyond it.
                FadingScroll {
                    if let card = review.current, let text = review.currentText {
                        VStack(alignment: .leading, spacing: 12) {
                            sourceButton(for: card)
                            Flashcard(front: text.front, back: text.back, scale: .review, revealed: revealed)
                                .contentShape(Rectangle())
                                .onTapGesture { review.reveal() }
                                .accessibilityIdentifier("review-card")
                        }
                        .frame(maxWidth: 576)
                        .padding(.vertical, 24)
                        // At least the page's height, centred in it: a short card sits in the
                        // middle, a long one is taller than this and starts at its top.
                        .frame(maxWidth: .infinity, minHeight: viewport.size.height)
                        .id(card.id)
                        .animation(Theme.layoutMotion, value: review.isRevealed)
                    }
                }
            }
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
