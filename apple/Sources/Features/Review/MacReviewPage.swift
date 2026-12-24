#if os(macOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The Mac review and the notes its card comes from, as one place (`NotesPassage`).
    struct MacReviewPage: View {
        let model: AppModel
        let review: ReviewModel
        @State private var passage: NotesPassage
        @State private var titleWidth: CGFloat = 120
        @State private var hidesPill = false
        /// What lies under the notes themselves ("Linked from"), which the pill stays clear of.
        @State private var pillGap: CGFloat = 0

        init(model: AppModel, review: ReviewModel) {
            self.model = model
            self.review = review
            _passage = State(initialValue: NotesPassage(review: review))
        }

        var body: some View {
            ZStack(alignment: .bottom) {
                if let notes = review.notes {
                    ItemView(
                        model: model, itemId: notes.itemId, cardAnchor: passage.anchor, isLeaving: notes.isClosing
                    )
                    .id(notes.cardId)
                    .opacity(passage.card.notesOpacity)
                }
                MacReviewStage(model: model, review: review, card: $passage.card)
                    .allowsHitTesting(review.notes == nil)
                if passage.isOpen, !hidesPill {
                    ReturnPill(
                        title: "Back to review", detail: review.countLine, key: "Esc",
                        onReturn: review.closeNotes, onDismiss: { hidesPill = true }
                    )
                    .padding(.bottom, pillGap + 20)
                    .transition(.opacity.combined(with: .offset(y: 12)))
                }
            }
            .animation(.smooth(duration: 0.2), value: passage.isOpen && !hidesPill)
            // The system's glass comes and goes at once, and stalled the motion for three frames. The
            // notes bring a soft edge of their own (`ItemView`), which fades with them.
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .onGeometryChange(for: CGFloat.self) {
                Self.titleWidth(in: $0.frame(in: .global))
            } action: {
                titleWidth = $0
            }
            .toolbar {
                MacReviewBar(
                    model: model, review: review, surroundings: passage.card.surroundings, titleWidth: titleWidth)
            }
            .onAppear(perform: passage.arrive)
            .onChange(of: review.notes) { before, notes in
                if before == nil { hidesPill = false }
                passage.notesChanged(from: before, to: notes)
            }
            .onChange(of: passage.isOpen) { if passage.isOpen { pillGap = passage.anchor.spaceBelowNotes } }
        }

        /// What the title bar's buttons leave for a title, the window's own too when the sidebar is
        /// closed. In steps, so that resizing the window does not remake it all the way.
        private static func titleWidth(in page: CGRect) -> CGFloat {
            let room = page.width - (page.minX < 1 ? 510 : 280)
            return min(max((room / 20).rounded(.down) * 20, 120), 640)
        }
    }
#endif
