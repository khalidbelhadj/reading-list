import DesignKit
import ReadingCore
import SwiftUI

/// A list's menu: on its page and on its header wherever it groups items.
struct ListMenuContent: View {
    let model: AppModel
    let list: Item
    /// Asks first: from the row or button the menu is on.
    let onDelete: () -> Void

    var body: some View {
        // Not in a review's notes: a review of just these would end that one.
        if model.cardCount(shownFor: list) > 0, !model.isInReviewNotes {
            let due = model.dueCount(inList: list.id)
            if due > 0 {
                Button {
                    model.reviewDueCards(inList: list.id)
                } label: {
                    MenuLabel(due == 1 ? "Review 1 due card" : "Review \(due) due cards", .cards)
                }
            }
            Button {
                model.reviewCards(of: list)
            } label: {
                MenuLabel("Review all cards", due > 0 ? .cardsFilled : .cards)
            }
        }
        Button {
            model.chatWithClaude(list)
        } label: {
            MenuLabel("Chat with Claude", .claude, iconTint: Theme.claude)
        }
        #if os(macOS)
            Button {
                model.core.windows.open(.item(list.id))
            } label: {
                MenuLabel("Open in new window", .appWindow)
            }
        #endif
        Divider()
        Button {
            model.toggleStar(list.id)
        } label: {
            MenuLabel(list.starred ? "Unstar" : "Star", list.starred ? .starOff : .star, iconTint: Theme.starred)
        }
        Picker(
            selection: Binding(
                get: { list.listColor ?? .gray }, set: { model.library?.setColor($0, ofList: list.id) })
        ) {
            ForEach(ListColor.allCases, id: \.self) { color in
                MenuDotLabel(color.rawValue.capitalized, Theme.listColor(color.rawValue)).tag(color)
            }
        } label: {
            MenuLabel("Colour", .palette)
        }
        .pickerStyle(.menu)
        #if os(macOS)
            Button {
                model.moveList(list.id, by: -1)
            } label: {
                MenuLabel("Move up", .chevronUp)
            }
            .disabled(!model.canMoveList(list.id, by: -1))
            Button {
                model.moveList(list.id, by: 1)
            } label: {
                MenuLabel("Move down", .chevronDown)
            }
            .disabled(!model.canMoveList(list.id, by: 1))
        #else
            Button {
                model.isReorderingLists = true
            } label: {
                MenuLabel("Reorder lists", .arrowsSort)
            }
        #endif
        Button {
            model.toggleHidden(list.id)
        } label: {
            MenuLabel(
                list.hiddenFromReview ? "Show in review" : "Hide from review",
                list.hiddenFromReview ? .cardsFilled : .cards)
        }
        Divider()
        Button {
            model.newList()
        } label: {
            MenuLabel("New list", .plus)
        }
        Button(role: .destructive) {
            onDelete()
        } label: {
            MenuLabel("Delete list", .trash, destructive: true)
        }
    }
}
