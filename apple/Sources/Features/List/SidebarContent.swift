#if os(macOS)
    import ReadingCore

    /// The rows the sidebar shows while browsing, worked out once for the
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
        private let model: AppModel

        /// `unabridged`: the groups whose "Show all" was pressed.
        init(model: AppModel, unabridged: Set<String>) {
            self.model = model
            openTabs = model.openTabItems.map(\.item)
            starred = model.starredItems
            shownStarred = unabridged.contains("starred") ? starred : Array(starred.prefix(Self.starredLimit))
            let recent = model.recentItems
            let isByList = model.library?.settings.groupBy == .list
            // Dates share one limit; each list has its own.
            let cuts = !isByList && !unabridged.contains("recent") && recent.count > Self.recentLimit
            recentTotal = cuts ? recent.count : nil
            groups = model.groups(of: cuts ? Array(recent.prefix(Self.recentLimit)) : recent, everything: "Recent").map
            {
                let limit =
                    !isByList || unabridged.contains($0.id)
                    ? Int.max : $0.list == nil ? Self.recentLimit : Self.listLimit
                return Group(
                    group: $0, isExpanded: model.isExpanded($0.id, in: .sidebar), shown: Array($0.items.prefix(limit)))
            }
        }

        /// Every row in the order shown: the pages, then each section's.
        var entries: [Entry] {
            var rows = [Entry(id: "items", destination: .items), Entry(id: "deck", destination: .deck)]
            if model.isExpanded("open-tabs", in: .sidebar) {
                rows += openTabs.map { Entry(id: "tab-\($0.id)", destination: .item($0.id)) }
            }
            if model.isExpanded("starred", in: .sidebar) {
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
