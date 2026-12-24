#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The review's part of the title bar. The review's title and buttons and
    /// the notes' share their places and fade into each other with the card:
    /// swapping toolbar items made the bar blink at either end of the way.
    struct MacReviewBar: ToolbarContent {
        let model: AppModel
        let review: ReviewModel
        /// 1 around the card, 0 in its notes.
        let surroundings: Double
        /// The room for a title.
        let titleWidth: CGFloat

        var body: some ToolbarContent {
            ToolbarItem(placement: .navigation) {
                ZStack(alignment: .leading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(review.title).textStyle(
                            .body, .semibold
                        ).foregroundStyle(Theme.foreground)
                        Text(review.countLine)
                            .textStyle(.micro).monospacedDigit().foregroundStyle(Theme.mutedForeground)
                    }
                    .modifier(Handover(progress: surroundings))
                    if let card = review.current {
                        HStack(spacing: 8) {
                            if let source = review.faviconSource(for: card) {
                                Favicon(url: source.url, storedFaviconURL: source.stored, size: 14)
                            }
                            Text(review.itemTitle(for: card))
                                .textStyle(.body, .semibold).foregroundStyle(Theme.foreground)
                        }
                        .modifier(Handover(progress: 1 - surroundings))
                        .accessibilityHidden(surroundings > 0.5)
                    }
                }
                .lineLimit(1)
                // A toolbar item never shortens to fit, and a wide one sends the buttons beside it into
                // the system's "»" menu. It is only measured when it is made, so a new width is a new
                // title.
                .frame(maxWidth: titleWidth, alignment: .leading)
                .id(titleWidth)
                .padding(.leading, 12)
                .allowsHitTesting(false)
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarSpacer(.flexible, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                ZStack(alignment: .trailing) {
                    HStack(spacing: 4) {
                        barButton(.arrowBackUp, "Undo last rating", shortcut: "⌘Z", enabled: review.canUndo) {
                            review.undo()
                        }
                        barButton(.x, "End review", shortcut: "Esc") { model.askToEndReview() }
                            .modifier(EndConfirmation(model: model, review: review))
                    }
                    .modifier(Handover(progress: surroundings))
                    .allowsHitTesting(review.notes == nil)
                    .accessibilityHidden(review.notes != nil)
                    ItemMenu(model: model)
                        .modifier(Handover(progress: 1 - surroundings))
                }
                .padding(.trailing, 8)
            }
            .sharedBackgroundVisibility(.hidden)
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
    }

    private struct EndConfirmation: ViewModifier {
        let model: AppModel
        @Bindable var review: ReviewModel

        func body(content: Content) -> some View {
            content.confirmPopover(
                "End this review?",
                detail: review.remaining.count == 1 ? "1 card left" : "\(review.remaining.count) cards left",
                icon: .cards, actionTitle: "End review", isPresented: $review.isConfirmingEnd
            ) { model.endReview() }
        }
    }

    /// Gone by halfway, so that two titles in one place are never read through each other.
    private struct Handover: ViewModifier, Animatable {
        var progress: Double

        nonisolated var animatableData: Double {
            get { progress }
            set { progress = newValue }
        }

        func body(content: Content) -> some View { content.opacity(max(0, progress * 2 - 1)) }
    }
#endif
