#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    extension View {
        /// Asks before deleting `item`, from the control or row this is on.
        func confirmsDelete(
            of item: Item, model: AppModel, isPresented: Binding<Bool>, arrowEdge: Edge = .bottom
        ) -> some View {
            let loss = DeletionLoss(cardCount: model.cardCount(for: item.id), notes: item.notes, isList: item.isList)
            return confirmPopover(
                item.isList ? "Delete this list?" : "Delete this item?", detail: loss.text, icon: loss.icon,
                actionTitle: "Delete",
                isPresented: isPresented, arrowEdge: arrowEdge
            ) { model.delete(item.id) }
        }

        /// Asks before deleting several, from the row this is on.
        func confirmsDelete(
            of ids: [String], model: AppModel, isPresented: Binding<Bool>, arrowEdge: Edge = .bottom
        ) -> some View {
            let losesMore = ids.contains { model.cardCount(for: $0) > 0 || model.item($0)?.notes?.isEmpty == false }
            return confirmPopover(
                "Delete \(ids.count) items?", detail: losesMore ? "Their notes and flashcards go too" : nil,
                icon: losesMore ? .fileText : nil, actionTitle: "Delete", isPresented: isPresented,
                arrowEdge: arrowEdge
            ) { model.delete(ids) }
        }
    }

    /// What goes with a deleted item, in a few words; nothing for a bare link.
    private struct DeletionLoss {
        let text: String?
        let icon: TablerIcon?

        init(cardCount: Int, notes: String?, isList: Bool) {
            if isList {
                let hasNote = cardCount > 0 || notes?.isEmpty == false
                text = hasNote ? "Its note and cards go too, its items stay" : "Its items stay"
                icon = .listDetails
            } else if cardCount > 0 {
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
