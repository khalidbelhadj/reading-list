#if os(iOS)
    import DesignKit
    import NoteEditor
    import SwiftUI

    /// The iPhone review and the notes its card comes from, as one place
    /// (`NotesPassage`), as on the Mac. The way back is a round button where
    /// an item's own page has its menu.
    struct PhoneReviewPage: View {
        let model: AppModel
        let review: ReviewModel
        @State private var passage: NotesPassage

        init(model: AppModel, review: ReviewModel) {
            self.model = model
            self.review = review
            _passage = State(initialValue: NotesPassage(review: review))
        }

        var body: some View {
            ZStack(alignment: .topLeading) {
                if let notes = review.notes {
                    ItemView(
                        model: model, itemId: notes.itemId, cardAnchor: passage.anchor, isLeaving: notes.isClosing
                    )
                    .id(notes.cardId)
                    .opacity(passage.card.notesOpacity)
                }
                ReviewStage(model: model, review: review, card: $passage.card)
                    // Its card waits where it was while the notes have the keyboard.
                    .ignoresSafeArea(.keyboard)
                    .allowsHitTesting(review.notes == nil)
                    .accessibilityHidden(review.notes != nil)
                if review.notes != nil {
                    GlassIconButton(.chevronLeft, label: "Back to review", action: review.closeNotes)
                        .accessibilityIdentifier("review-return")
                        .opacity(1 - passage.card.surroundings)
                        .padding(.leading, 16)
                        .padding(.top, 4)
                }
            }
            .onAppear(perform: passage.arrive)
            .onChange(of: review.notes) { passage.notesChanged(from: $0, to: $1) }
        }
    }
#endif
