#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// All items on the Mac: the keyboard, choosing rows, and dragging a list.
    extension ItemsPage {
        func keys(_ trimmed: String) -> PageKeys {
            let rows = visibleRows(trimmed)
            return PageKeys(
                model: model, ids: rows.map(\.id), cursor: $place.cursor, query: $place.searchQuery,
                focusSearch: { searchFocus += 1 },
                open: { id in if let row = rows.first(where: { $0.id == id }) { model.openItem(row.itemId) } },
                fold: { id, isFolded in
                    guard trimmed.isEmpty, let group = rows.first(where: { $0.id == id })?.list else { return false }
                    // Left on a row lands on its list's header; Right only unfolds from there.
                    guard isFolded || id == group.id else { return true }
                    withAnimation(Theme.layoutMotion) {
                        model.expanded(group.id, in: .page).wrappedValue = !isFolded
                    }
                    place.cursor = group.id
                    return true
                },
                cancel: {
                    if listDrag.isDragging {
                        listDrag.cancel(to: model.library?.lists.map(\.id) ?? [])
                        return true
                    }
                    guard model.selection.isActive(in: .page) else { return false }
                    model.selection.clear()
                    return true
                })
        }

        /// A list's header and rows as one view, which is what a drag lifts.
        func listGroup(_ group: ItemGroup, _ trimmed: String) -> some View {
            VStack(alignment: .leading, spacing: Self.rowGap) { section(group, trimmed, afterStarred: true) }
                .padding(.vertical, 6)
        }

        /// The list being dragged, over everything else.
        @ViewBuilder
        func liftedList(_ trimmed: String) -> some View {
            if let id = listDrag.id, let group = shown(trimmed).groups.first(where: { $0.list?.id == id }) {
                LiftedList(drag: listDrag, foot: 0) { listGroup(group, trimmed) }
            }
        }

        /// The rows in the order shown: Starred, then the groups one after another.
        func visibleRows(_ trimmed: String) -> [Row] {
            let shown = shown(trimmed)
            var rows: [Row] = []
            if isExpanded("starred", trimmed) {
                rows += shown.starred.map { Row(id: "starred-\($0.id)", itemId: $0.id) }
            }
            for group in shown.groups {
                let list = group.list.map { _ in group }
                if let item = group.list { rows.append(Row(id: group.id, itemId: item.id, list: list)) }
                guard isExpanded(group.id, trimmed) else { continue }
                rows += group.items.map { Row(id: group.rowId($0), itemId: $0.id, list: list) }
            }
            return rows
        }

        /// The rows that can be chosen together: every item, not the lists.
        func itemRows(_ trimmed: String) -> [RowSelection.Row] {
            let shown = shown(trimmed)
            var rows: [RowSelection.Row] = []
            if isExpanded("starred", trimmed) {
                rows += shown.starred.filter { !$0.isList }.map {
                    RowSelection.Row(id: "starred-\($0.id)", itemId: $0.id, group: "starred")
                }
            }
            for group in shown.groups
            where isExpanded(group.id, trimmed) || (group.id == "everything" && shown.starred.isEmpty) {
                rows += group.items.map { RowSelection.Row(id: group.rowId($0), itemId: $0.id, group: group.id) }
            }
            return rows
        }

        /// A click on a row with ⌘ or shift held. The keyboard comes along, for Escape.
        func chooses(_ rowId: String, _ trimmed: String) -> Bool {
            let visible = itemRows(trimmed)
            let current = visible.first { $0.id == place.cursor }
            guard model.chooses(rowId, in: .page, among: visible, current: current) else { return false }
            place.cursor = rowId
            model.focusPage()
            return true
        }
    }
#endif
