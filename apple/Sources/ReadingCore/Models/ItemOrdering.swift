import Foundation

/// Items created in the same instant have equal timestamps, so the sort
/// breaks ties by title, then id, mirroring the server (lib/item-sort.ts).
public enum ItemSort {
    public enum Key: Sendable { case createdAt, updatedAt }

    /// By date, then title, then id, so equal timestamps never swap between
    /// refetches. Titles compare the way the web's localeCompare does (a
    /// before B before b), not by code point.
    public static func compare(_ a: Item, _ b: Item, key: Key = .createdAt, descending: Bool = true) -> Bool {
        let (left, right) = key == .createdAt ? (a.createdAt, b.createdAt) : (a.updatedAt, b.updatedAt)
        if left != right { return descending ? left > right : left < right }
        let titles = a.title.compare(b.title, locale: Locale(identifier: "en"))
        if titles != .orderedSame { return titles == .orderedAscending }
        return a.id.compare(b.id, locale: Locale(identifier: "en")) == .orderedAscending
    }
}

public struct DateGroup: Hashable, Comparable, Sendable {
    public let key: String
    public let label: String
    public let sortKey: Int

    public static func < (lhs: DateGroup, rhs: DateGroup) -> Bool { lhs.sortKey < rhs.sortKey }

    /// Today, Yesterday, This week, This month, then one group per month.
    public static func of(_ date: Date, now: Date, calendar: Calendar = .current) -> DateGroup {
        let start = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        if days == 0 { return DateGroup(key: "today", label: "Today", sortKey: 1_000_000) }
        if days == 1 { return DateGroup(key: "yesterday", label: "Yesterday", sortKey: 999_999) }
        if days < 7 { return DateGroup(key: "this-week", label: "This week", sortKey: 999_998) }
        let month = calendar.component(.month, from: date)
        let year = calendar.component(.year, from: date)
        if month == calendar.component(.month, from: now), year == calendar.component(.year, from: now) {
            return DateGroup(key: "this-month", label: "This month", sortKey: 999_997)
        }
        // The key counts months from zero, as JavaScript's getMonth does; the
        // label uses English month names, as the web's `toLocaleString("en-GB")`.
        var english = calendar
        english.locale = Locale(identifier: "en_GB")
        return DateGroup(
            key: "month-\(year)-\(month - 1)", label: "\(english.monthSymbols[month - 1]) \(year)",
            sortKey: year * 12 + month)
    }

    /// Groups newest first, entries within a group newest first.
    public static func group(_ items: [Item], now: Date, calendar: Calendar = .current) -> [(
        group: DateGroup, items: [Item]
    )] {
        var buckets: [DateGroup: [Item]] = [:]
        for item in items {
            buckets[of(item.createdAt, now: now, calendar: calendar), default: []].append(item)
        }
        return buckets.keys.sorted(by: >).map { key in
            (key, (buckets[key] ?? []).sorted { $0.createdAt > $1.createdAt })
        }
    }
}
