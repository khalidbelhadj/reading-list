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
