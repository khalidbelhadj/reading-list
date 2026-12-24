/// The preset colours of lists, by the names the server knows
/// (server/lib/lists.ts). DesignKit holds the shades.
public enum ListColor: String, CaseIterable, Sendable {
    case blue, orange, green, violet, red, teal, pink, amber, indigo, gray

    /// The preset the lists use least, the earliest on a tie: a new list's colour.
    public static func leastUsed(by lists: [Item]) -> ListColor {
        let uses = Dictionary(grouping: lists.compactMap(\.listColor), by: { $0 }).mapValues(\.count)
        return allCases.min { uses[$0, default: 0] < uses[$1, default: 0] } ?? .blue
    }
}

extension Item {
    /// A list's preset; gray for a name from a newer server.
    public var listColor: ListColor? {
        guard isList else { return nil }
        return color.flatMap(ListColor.init) ?? .gray
    }
}
