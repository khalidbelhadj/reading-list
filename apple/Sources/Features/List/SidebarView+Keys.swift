#if os(macOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The keyboard in the sidebar, and choosing rows with the pointer.
    extension SidebarView {
        private typealias Entry = SidebarContent.Entry

        /// Keys typed in the search field reach here too: moves and Return go
        /// through the matches, / and Escape stay with the field.
        func handle(_ key: ListKey) -> Bool {
            let content = content
            let rows = content.entries
            switch key {
            case .search:
                guard listFocused else { return false }
                model.focusSearch()
                return true
            case .back:
                if listDrag.isDragging {
                    listDrag.cancel(to: model.library?.lists.map(\.id) ?? [])
                    return true
                }
                guard listFocused, model.selection.isActive(in: .sidebar) else { return false }
                model.selection.clear()
                return true
            case .fold, .unfold:
                // In the search field, the arrows move the caret.
                // While searching nothing is folded.
                guard listFocused, !content.isFiltering, let row = currentRow(in: rows) else { return false }
                return fold(key == .fold, at: row)
            case .open:
                // The open row; typing in the search field with none open, the first match.
                guard let target = currentRow(in: rows) ?? (listFocused ? nil : rows.first) else { return false }
                go(to: target)
                if case .item = target.destination {
                    // After the item's view is in place, or the notes are not there to focus.
                    Task { @MainActor in NoteEditorFocus.focus(in: NSApp.keyWindow) }
                } else {
                    model.focusPage()
                }
                return true
            case .previous, .next, .first, .last:
                guard let id = ListKey.step(key, in: rows.map(\.id), from: currentRow(in: rows)?.id),
                    let target = rows.first(where: { $0.id == id })
                else { return true }
                cursor = id
                go(to: target)
                return true
            }
        }

        /// Left folds the list, from its header or any row in it, and lands on
        /// the header; Right unfolds it.
        private func fold(_ isFolded: Bool, at row: Entry) -> Bool {
            guard let group = row.list, let list = group.list else { return false }
            guard isFolded || row.id == group.id else { return true }
            withAnimation(Theme.layoutMotion) {
                model.expanded(group.id, in: .sidebar).wrappedValue = !isFolded
            }
            if row.id != group.id {
                cursor = group.id
                model.openItem(list.id)
            }
            return true
        }

        /// The row showing the open page: the cursor's, if it still does, else the first that does.
        private func currentRow(in rows: [Entry]) -> Entry? {
            rows.first { $0.id == cursor && matches($0) } ?? rows.first { matches($0) }
        }

        private func matches(_ entry: Entry) -> Bool {
            entry.destination == model.destination || (entry.destination == .deck && model.destination == .review)
        }

        private func go(to entry: Entry) {
            switch entry.destination {
            case .item(let id): model.openItem(id)
            case .items: model.showAllItems()
            case .deck: model.showDeck()
            case .none, .review: break
            }
        }

        // MARK: Choosing rows

        /// A click on a row with ⌘ or shift held.
        func chooses(_ rowId: String) -> Bool {
            let content = content
            let visible = content.itemRows
            let current = currentRow(in: content.entries)?.id
            return model.chooses(
                rowId, in: .sidebar, among: visible, current: visible.first { $0.id == current })
        }
    }
#endif
