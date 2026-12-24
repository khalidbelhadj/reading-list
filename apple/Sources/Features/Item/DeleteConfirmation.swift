#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    extension View {
        /// Asks before deleting `item`, from the control or row this is on.
        func confirmsDelete(
            of item: Item, model: AppModel, isPresented: Binding<Bool>, arrowEdge: Edge = .bottom
        ) -> some View {
            let loss = DeletionLoss(cardCount: model.cardCount(for: item.id), notes: item.notes)
            return confirmPopover(
                "Delete this item?", detail: loss.text, icon: loss.icon, actionTitle: "Delete",
                isPresented: isPresented, arrowEdge: arrowEdge
            ) { model.delete(item.id) }
        }
    }

    /// What goes with a deleted item, in a few words; nothing for a bare link.
    private struct DeletionLoss {
        let text: String?
        let icon: TablerIcon?

        init(cardCount: Int, notes: String?) {
            if cardCount > 0 {
                text = cardCount == 1 ? "Its flashcard goes too" : "Its \(cardCount) flashcards go too"
                icon = .cards
            } else if notes?.isEmpty == false {
                text = "Its notes go too"
                icon = .fileText
            } else {
                text = nil
                icon = nil
            }
        }
    }
#endif
