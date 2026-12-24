import Foundation

/// The user's settings, the same blob the web keeps on the server. Keys this
/// app does not model (the web's own) are kept in `extras` and sent back
/// untouched.
public struct Settings: Codable, Equatable, Sendable {
    public enum Theme: String, Sendable, CaseIterable { case system, light, dark }
    public enum GroupBy: String, Sendable, CaseIterable { case none, day, list }
    public enum SortBy: String, Sendable, CaseIterable {
        case createdDescending = "created-desc"
        case createdAscending = "created-asc"
        case updatedDescending = "updated-desc"
        case updatedAscending = "updated-asc"

        public var key: ItemSort.Key {
            self == .createdDescending || self == .createdAscending ? .createdAt : .updatedAt
        }
        public var descending: Bool { self == .createdDescending || self == .updatedDescending }
    }
    public enum Density: String, Sendable, CaseIterable { case compact, cozy }

    /// How a list of items is shown. The sidebar and All items each have their own.
    public struct ListOptions: Equatable, Sendable {
        public var showRead = false
        public var groupBy: GroupBy = .day
        public var sortBy: SortBy = .createdDescending

        public init() {}
    }

    public var theme: Theme = .system
    public var sounds = true
    /// An item's sticky under its title in the lists. The notes always show it.
    public var showStickies = true
    /// All items and the lists' own pages.
    public var page = ListOptions()
    /// The Mac's sidebar and the iPhone's panel.
    public var sidebar = ListOptions()
    public var density: Density = .cozy
    public var extras: [String: JSONValue] = [:]

    public init() {}

    private static let knownKeys: Set<String> = [
        "theme", "sounds", "showStickies", "density", "showRead", "groupBy", "sortBy", "sidebarShowRead",
        "sidebarGroupBy", "sidebarSortBy",
    ]

    /// The whole blob, known and unknown keys together.
    var json: [String: JSONValue] {
        var blob = extras
        blob["theme"] = .string(theme.rawValue)
        blob["sounds"] = .bool(sounds)
        blob["showStickies"] = .bool(showStickies)
        blob["showRead"] = .bool(page.showRead)
        blob["groupBy"] = .string(page.groupBy.rawValue)
        blob["sortBy"] = .string(page.sortBy.rawValue)
        blob["sidebarShowRead"] = .bool(sidebar.showRead)
        blob["sidebarGroupBy"] = .string(sidebar.groupBy.rawValue)
        blob["sidebarSortBy"] = .string(sidebar.sortBy.rawValue)
        blob["density"] = .string(density.rawValue)
        return blob
    }

    init(json blob: [String: JSONValue]) {
        theme = blob["theme"]?.stringValue.flatMap(Theme.init) ?? .system
        sounds = blob["sounds"]?.boolValue ?? true
        showStickies = blob["showStickies"]?.boolValue ?? true
        page.showRead = blob["showRead"]?.boolValue ?? false
        page.groupBy = blob["groupBy"]?.stringValue.flatMap(GroupBy.init) ?? .day
        page.sortBy = blob["sortBy"]?.stringValue.flatMap(SortBy.init) ?? .createdDescending
        sidebar.showRead = blob["sidebarShowRead"]?.boolValue ?? false
        sidebar.groupBy = blob["sidebarGroupBy"]?.stringValue.flatMap(GroupBy.init) ?? .day
        sidebar.sortBy = blob["sidebarSortBy"]?.stringValue.flatMap(SortBy.init) ?? .createdDescending
        density = blob["density"]?.stringValue.flatMap(Density.init) ?? .cozy
        extras = blob.filter { !Self.knownKeys.contains($0.key) }
    }

    public init(from decoder: any Decoder) throws {
        self.init(json: try [String: JSONValue](from: decoder))
    }

    public func encode(to encoder: any Encoder) throws {
        try json.encode(to: encoder)
    }

    /// The keys whose values differ, as the patch to send.
    func changes(from old: Settings) -> [String: JSONValue] {
        let before = old.json
        return json.filter { before[$0.key] != $0.value }
    }
}
