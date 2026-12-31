#if os(macOS)
    import Foundation
    import ReadingCore

    /// The rows the sidebar shows, all or those a search keeps, worked out once for the
    /// screen and for the keyboard, so both agree on what is there.
    @MainActor
    struct SidebarContent {
        /// A row the keyboard can land on: its own id (an item can be listed
        /// more than once) and where it goes.
        struct Entry {
            let id: String
            let destination: AppModel.Destination
            /// The group the row is in, or heads, when the keyboard can fold it.
            var list: ItemGroup?
        }

        struct Group: Identifiable {
            let group: ItemGroup
            let isExpanded: Bool
            /// The items shown, before "Show all".
            let shown: [Item]
            var id: String { group.id }
            var hasMore: Bool { shown.count < group.items.count }
        }

        static let starredLimit = 8
        static let listLimit = 20
        static let recentLimit = 60

        let openTabs: [Item]
        let starred: [Item]
        let shownStarred: [Item]
        let groups: [Group]
        /// How many items there are in all, when the date groups leave some out.
        let recentTotal: Int?
        /// The search's matches by item; nil while browsing.
        private let hits: [String: SearchHit]?
        private let model: AppModel

        /// `unabridged`: the groups whose "Show all" was pressed. A `query` keeps only
        /// the rows that match, all of them, and looks inside folded groups too.
        init(model: AppModel, unabridged: Set<String>, query: String) {
            self.model = model
            let isFiltering = !query.trimmingCharacters(in: .whitespaces).isEmpty
            let hits =
                isFiltering
                ? Dictionary(model.hits(for: query).map { ($0.item.id, $0) }, uniquingKeysWith: { first, _ in first })
                : nil
            self.hits = hits
            func matching(_ items: [Item]) -> [Item] {
                guard let hits else { return items }
                return items.filter { hits[$0.id] != nil }
            }
            func isWhole(_ group: String) -> Bool { isFiltering || unabridged.contains(group) }

            openTabs = matching(model.openTabItems.map(\.item))
            starred = matching(model.starredItems(in: .sidebar))
            shownStarred = isWhole("starred") ? starred : Array(starred.prefix(Self.starredLimit))
            let recent = matching(model.recentItems(in: .sidebar))
            let isByList = model.listOptions(in: .sidebar).groupBy == .list
            // Dates share one limit; each list has its own.
            let cuts = !isByList && !isWhole("recent") && recent.count > Self.recentLimit
            recentTotal = cuts ? recent.count : nil
            let listed = cuts ? Array(recent.prefix(Self.recentLimit)) : recent
            groups = model.groups(of: listed, in: .sidebar, everything: "Recent")
                // A list found by its own name stays, even with nothing in it that matches.
                .filter { !isFiltering || !$0.items.isEmpty || $0.list.map { hits?[$0.id] != nil } == true }
                .map {
                    let limit =
                        !isByList || isWhole($0.id) ? Int.max : $0.list == nil ? Self.recentLimit : Self.listLimit
                    return Group(
                        group: $0, isExpanded: isFiltering || model.isExpanded($0.id, in: .sidebar),
                        shown: Array($0.items.prefix(limit)))
                }
        }

        var isFiltering: Bool { hits != nil }

        var isEmpty: Bool { openTabs.isEmpty && starred.isEmpty && groups.isEmpty }

        /// The text that matched, when the title doesn't show why the row is there.
        func snippet(for item: Item) -> String? { hits?[item.id]?.snippet }

        func isExpanded(_ group: String) -> Bool { isFiltering || model.isExpanded(group, in: .sidebar) }

        /// The rows that can be chosen together, in the order shown: every item, not the lists.
        var itemRows: [RowSelection.Row] {
            var rows: [RowSelection.Row] = []
            func add(_ items: [Item], to group: String, id: (Item) -> String) {
                rows += items.filter { !$0.isList }.map { RowSelection.Row(id: id($0), itemId: $0.id, group: group) }
            }
            if isExpanded("open-tabs") { add(openTabs, to: "open-tabs") { "tab-\($0.id)" } }
            if isExpanded("starred") { add(shownStarred, to: "starred") { "starred-\($0.id)" } }
            for section in groups where section.isExpanded {
                add(section.shown, to: section.id, id: section.group.rowId)
            }
            return rows
        }

        /// Every row in the order shown: the pages, then each section's. A search
        /// goes through its matches only.
        var entries: [Entry] {
            var rows =
                isFiltering
                ? [] : [Entry(id: "items", destination: .items), Entry(id: "deck", destination: .deck)]
            if isExpanded("open-tabs") {
                rows += openTabs.map { Entry(id: "tab-\($0.id)", destination: .item($0.id)) }
            }
            if isExpanded("starred") {
                rows += shownStarred.map { Entry(id: "starred-\($0.id)", destination: .item($0.id)) }
            }
            for section in groups {
                let group = section.group
                let list = group.list.map { _ in group }
                if let item = group.list { rows.append(Entry(id: group.id, destination: .item(item.id), list: list)) }
                guard section.isExpanded else { continue }
                rows += section.shown.map { Entry(id: group.rowId($0), destination: .item($0.id), list: list) }
            }
            return rows
        }
    }
#endif
