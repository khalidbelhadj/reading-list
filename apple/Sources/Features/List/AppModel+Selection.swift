import DesignKit
import Foundation
import ReadingCore
import SwiftUI

/// What can be switched on and off for one item or for several.
enum ItemFlag {
    case starred, read, hiddenFromReview

    func isSet(_ item: Item) -> Bool {
        switch self {
        case .starred: item.starred
        case .read: item.read
        case .hiddenFromReview: item.hiddenFromReview
        }
    }

    func patch(_ value: Bool) -> ItemPatch {
        switch self {
        case .starred: ItemPatch(starred: value)
        case .read: ItemPatch(read: value)
        case .hiddenFromReview: ItemPatch(hiddenFromReview: value)
        }
    }

    /// For Edit, Undo.
    func actionName(_ value: Bool) -> String {
        switch self {
        case .starred: value ? "Star" : "Unstar"
        case .read: value ? "Mark as Read" : "Mark as Unread"
        case .hiddenFromReview: value ? "Hide from Review" : "Show in Review"
        }
    }
}

extension AppModel {
    /// What a command acts on: the chosen rows' items, else the open one.
    var commandItems: [Item] {
        selection.isEmpty ? currentItem.map { [$0] } ?? [] : selection.itemIds.compactMap { item($0) }
    }

    // MARK: Acting on several

    /// Whether they all have it, so that the action offered is the opposite.
    func allHave(_ flag: ItemFlag, _ ids: [String]) -> Bool {
        ids.compactMap { item($0) }.allSatisfy(flag.isSet)
    }

    /// Off when they all have it, else on for all.
    func toggle(_ flag: ItemFlag, of ids: [String]) { set(flag, of: ids, to: !allHave(flag, ids)) }

    /// ⌘Z puts back only the ones this changed.
    func set(_ flag: ItemFlag, of ids: [String], to value: Bool) {
        let changing = ids.compactMap { item($0) }.filter { flag.isSet($0) != value }.map(\.id)
        guard !changing.isEmpty else { return }
        library?.update(Dictionary(uniqueKeysWithValues: changing.map { ($0, flag.patch(value)) }))
        Haptics.toggled()
        if flag == .starred { value ? Sounds.shared.itemStarred() : Sounds.shared.itemUnstarred() }
        undoable(flag.actionName(value)) { $0.set(flag, of: changing, to: !value) }
    }

    /// Puts items in a list or takes them out. ⌘Z leaves alone the ones that already were.
    func setItems(_ ids: [String], inList listId: String, _ isMember: Bool) {
        guard let library else { return }
        let members = library.listMembers[listId] ?? []
        let changing = ids.filter { members.contains($0) != isMember }
        guard !changing.isEmpty else { return }
        library.setItems(changing, inList: listId, isMember)
        Haptics.toggled()
        undoable(isMember ? "Add to List" : "Remove from List") { $0.setItems(changing, inList: listId, !isMember) }
    }

    /// The Mac's Edit, Undo; what `action` does registers its own way back, which is Redo.
    func undoable(_ name: String, _ action: @escaping @MainActor (AppModel) -> Void) {
        #if os(macOS)
            guard let manager = Platform.undoManager else { return }
            manager.registerUndo(withTarget: self) { model in MainActor.assumeIsolated { action(model) } }
            // Undoing keeps the name of what it undoes, for Redo.
            if !manager.isUndoing, !manager.isRedoing { manager.setActionName(name) }
        #endif
    }

    #if os(macOS)
        // MARK: Clicks

        /// A click on a row with ⌘ or shift held chooses rows. False for a plain click, which opens the row
        /// and ends the choice.
        func chooses(
            _ rowId: String, in place: ListPlace, among visible: [RowSelection.Row], current: RowSelection.Row?
        ) -> Bool {
            // A list among the starred is a page to open, not an item to act on.
            guard let row = visible.first(where: { $0.id == rowId }) else {
                selection.clear()
                return false
            }
            if Platform.isShiftClick {
                selection.extend(to: row, in: place, among: visible, current: current)
            } else if Platform.isCommandClick {
                selection.toggle(row, in: place, among: visible, current: current)
            } else {
                selection.clear()
                return false
            }
            return true
        }
    #endif
}

#if os(macOS)
    extension View {
        /// On a list whose rows can be chosen: one that leaves it, folded away or filtered out, is not chosen.
        func keepsSelection(
            model: AppModel, in place: ListPlace, rows: @autoclosure () -> [RowSelection.Row]
        ) -> some View {
            onChange(of: model.selection.isActive(in: place) ? rows() : []) { _, rows in
                model.selection.keep(rows, in: place)
            }
        }
    }
#endif
