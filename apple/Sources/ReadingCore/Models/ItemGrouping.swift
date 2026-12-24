import Foundation

extension DateGroup {
    /// Items cut into date groups, keeping the order they came in. The date
    /// is the one the list is sorted by, so a list sorted by update time is
    /// grouped by update time.
    public static func sections(
        of items: [Item], key: ItemSort.Key, now: Date, calendar: Calendar = .current
    ) -> [(group: DateGroup, items: [Item])] {
        var sections: [(group: DateGroup, items: [Item])] = []
        for item in items {
            let date = key == .createdAt ? item.createdAt : item.updatedAt
            let group = DateGroup.of(date, now: now, calendar: calendar)
            if let last = sections.last, last.group == group {
                sections[sections.count - 1].items.append(item)
            } else {
                sections.append((group, [item]))
            }
        }
        return sections
    }
}

/// The items under one list, or under none (`list` is nil).
public struct ListSection: Identifiable, Equatable, Sendable {
    public let list: Item?
    public let items: [Item]
    public var id: String { list?.id ?? "no-list" }

    /// Every list in its order, empty ones too, then the items in no list.
    /// Items keep the order they came in, and one in two lists is in both.
    public static func sections(of items: [Item], lists: [Item], members: [String: Set<String>]) -> [ListSection] {
        let listed = lists.reduce(into: Set<String>()) { $0.formUnion(members[$1.id] ?? []) }
        let grouped = lists.map { list in
            let ids = members[list.id] ?? []
            return ListSection(list: list, items: items.filter { ids.contains($0.id) })
        }
        let rest = items.filter { !listed.contains($0.id) }
        return grouped + (rest.isEmpty ? [] : [ListSection(list: nil, items: rest)])
    }
}
