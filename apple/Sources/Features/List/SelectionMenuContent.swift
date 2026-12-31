import DesignKit
import ReadingCore
import SwiftUI

/// The menu on a row chosen with others: what can be done to all of them at once.
struct SelectionMenuContent: View {
    let model: AppModel
    let ids: [String]
    /// The list whose rows the clicked one is among, to take them out of.
    var inList: Item?
    let onDelete: () -> Void

    var body: some View {
        Button {
            model.chooseLists(for: ids)
        } label: {
            MenuLabel("Lists", .listCheck)
        }
        if let inList {
            Button {
                model.setItems(ids, inList: inList.id, false)
            } label: {
                MenuLabel("Remove from \(inList.displayTitle)", .circleMinus)
            }
        }
        Divider()
        flag(.starred, on: "Star", .star, off: "Unstar", .starOff, tint: Theme.starred)
        flag(.read, on: "Mark as read", .circleCheck, off: "Mark as unread", .circleMinus)
        flag(.hiddenFromReview, on: "Hide from review", .cards, off: "Show in review", .cardsFilled)
        Divider()
        Button(role: .destructive, action: onDelete) {
            MenuLabel("Delete \(ids.count) items", .trash, destructive: true)
        }
    }

    private func flag(
        _ flag: ItemFlag, on: String, _ onIcon: TablerIcon, off: String, _ offIcon: TablerIcon, tint: Color? = nil
    ) -> some View {
        let isSet = model.allHave(flag, ids)
        return Button {
            model.toggle(flag, of: ids)
        } label: {
            MenuLabel(isSet ? off : on, isSet ? offIcon : onIcon, iconTint: tint)
        }
    }
}
