import DesignKit
import Foundation
import ReadingCore

/// The list picker's rows: the lists in their order, ticked where the item is
/// in them (every item, for several), or the ones matching what is typed; and the offer to make a list
/// of that name when there is none.
enum ListPickerResults {
    static let createId = "create"

    static func rows(lists: [Item], chosen: Set<String>, query: String) -> [PaletteRow] {
        let name = query.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return lists.map { row($0, chosen: chosen, matches: []) } }
        let matches = Fuzzy.rank(lists, query: name, text: \.displayTitle).map {
            row($0.element, chosen: chosen, matches: $0.match.ranges)
        }
        let exists = lists.contains { $0.title.localizedCaseInsensitiveCompare(name) == .orderedSame }
        return matches + (exists ? [] : [PaletteRow(id: createId, title: "New list “\(name)”", icon: .plus)])
    }

    private static func row(_ list: Item, chosen: Set<String>, matches: [Range<Int>]) -> PaletteRow {
        PaletteRow(
            id: list.id, title: list.displayTitle, matches: matches, dot: list.dot,
            isChecked: chosen.contains(list.id))
    }
}

extension AppModel {
    /// What the picker says it is about.
    func subject(of itemIds: [String]) -> String? {
        itemIds.count > 1 ? "\(itemIds.count) items" : itemIds.first.flatMap { item($0)?.displayTitle }
    }

    func listPickerRows(for itemIds: [String], query: String) -> [PaletteRow] {
        guard let library else { return [] }
        let chosen = library.listMembers.filter { itemIds.allSatisfy($0.value.contains) }.keys
        return ListPickerResults.rows(
            lists: library.lists, chosen: Set(chosen), query: query)
    }

    /// Ticks or unticks the list of that row, or makes the one typed.
    func pickList(_ rowId: String, for itemIds: [String], query: String) {
        if rowId == ListPickerResults.createId {
            createList(named: query.trimmingCharacters(in: .whitespaces), adding: itemIds)
        } else {
            toggle(itemIds, inList: rowId)
        }
    }
}
