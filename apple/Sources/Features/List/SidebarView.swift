#if os(macOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The Mac sidebar: Flashcards with its due count, Open tabs (items
    /// open in a browser tab, when Connections allows reading them), Starred and Recent
    /// (grouped by date when the settings say so) as one-line rows that swipe
    /// to star or mark read. Search and New are buttons in the window's title
    /// bar; searching shows a field at the top. Paste a link with ⌘V to save it.
    /// The keyboard moves through it too (`ListKey`): a move opens the row,
    /// Return goes into the page or the notes, / searches.
    public struct SidebarView: View {
        @Bindable private var model: AppModel
        @State private var starredExpanded = true
        @State private var openTabsExpanded = true
        @State private var showsAllRecent = false
        @State private var showsAllStarred = false
        @State private var isSearching = false
        /// The keyboard is on the list itself, not its search field.
        @FocusState private var listFocused: Bool
        /// The row the keyboard last moved to: a starred item is listed twice, so its
        /// destination alone does not say which copy.
        @State private var cursor: String?
        /// The one selection highlight, sliding from row to row as the selection moves.
        @Namespace private var selectionSpace

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 60

        public var body: some View {
            // Pinned above the list rather than over it, so the pinned rows sit on
            // the sidebar itself; the list fades out just under their edge.
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    VStack(spacing: 2) {
                        if isSearching || !model.searchQuery.isEmpty { searchBar }
                        pinned
                    }
                    .padding(.bottom, 2)
                    if isBrowsing { browse } else { results }
                }
                .onChange(of: cursor) { _, id in
                    if let id { withAnimation(Theme.selectionMotion) { proxy.scrollTo(id) } }
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .listKeys { handle($0) }
            .onChange(of: model.sidebarFocusToken) { listFocused = true }
            .onAppear { if model.pendingFocus == nil { listFocused = true } }
            .environment(\.selectionNamespace, selectionSpace)
            .animation(Theme.selectionMotion, value: model.destination)
            // Rows close up over a deleted item, and a starred one slides into Starred.
            .animation(Theme.layoutMotion, value: model.library?.items.map(\.id))
            .animation(Theme.layoutMotion, value: model.starredItems.map(\.id))
            .animation(Theme.layoutMotion, value: model.openTabItems.map(\.item.id))
            .onChange(of: model.searchFocusToken) { isSearching = true }
            .onPasteCommand(of: [.plainText]) { providers in paste(providers) }
        }

        // MARK: Browsing

        private var isBrowsing: Bool { model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty }

        private var shownRecent: [Item] {
            let recent = model.recentItems
            return showsAllRecent ? recent : Array(recent.prefix(Self.recentLimit))
        }

        private var shownStarred: [Item] {
            let starred = model.starredItems
            return showsAllStarred ? starred : Array(starred.prefix(8))
        }

        /// Recent as shown: in date groups when the settings group by day.
        private var recentSectionsShown: [(title: String, items: [Item])] {
            let items = shownRecent
            if model.library?.settings.groupBy == .day, let sort = model.library?.settings.sortBy {
                return DateGroup.sections(of: items, key: sort.key, now: Date()).map { ($0.group.label, $0.items) }
            }
            return [("Recent", items)]
        }

        private var browse: some View {
            let open = model.openTabItems.map(\.item)
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = shownRecent
            return SidebarScroll {
                if !open.isEmpty { openTabsSection(open) }
                if !starred.isEmpty { starredSection(starred, first: open.isEmpty) }
                recentSections
                if !showsAllRecent, recent.count > shown.count {
                    Button("Show all \(recent.count)") { showsAllRecent = true }
                        .buttonStyle(.kit(.ghost, .sm))
                }
            }
        }

        /// The items open in a browser tab, in the browsers' order. Each is in
        /// its date group too, so only that copy slides, as with Starred.
        private func openTabsSection(_ open: [Item]) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader("Open tabs", icon: .appWindow, count: open.count, expanded: $openTabsExpanded)
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                if openTabsExpanded {
                    ForEach(open) { itemRow($0, entry: "tab-\($0.id)") }
                        .environment(\.selectionNamespace, nil)
                }
            }
        }

        /// Each group is one child of the lazy stack. A starred item is also
        /// in its date group, and the same item twice among the stack's own
        /// children left blanks where headers should be.
        private func starredSection(_ starred: [Item], first: Bool) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader(
                    "Starred", icon: .starFilled, iconTint: Theme.starred, count: starred.count,
                    expanded: $starredExpanded
                )
                .padding(.horizontal, 8)
                // Under another section, the room the date groups have.
                .padding(.top, first ? 4 : 18)
                if starredExpanded {
                    // A starred item is in its date group too; only that copy slides,
                    // as one highlight cannot be in two places.
                    ForEach(shownStarred) { itemRow($0, entry: "starred-\($0.id)", showsStar: false) }
                        .environment(\.selectionNamespace, nil)
                    if !showsAllStarred, starred.count > 8 {
                        // The header already shows the count.
                        Button("Show all") { showsAllStarred = true }
                            .buttonStyle(.kit(.ghost, .sm))
                    }
                }
            }
        }

        /// Recent, as one list or as Today, Yesterday and so on.
        private var recentSections: some View {
            ForEach(recentSectionsShown, id: \.title) { section in
                VStack(alignment: .leading, spacing: 0) {
                    sectionTitle(section.title)
                    ForEach(section.items) { itemRow($0, entry: "recent-\($0.id)") }
                }
            }
        }

        private func sectionTitle(_ title: String) -> some View {
            Text(title)
                .textStyle(.small, .medium)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 8)
                .frame(height: 24)
                // Room above each heading, so the groups read as groups.
                .padding(.top, 18)
        }

        @ViewBuilder
        private var results: some View {
            let hits = model.hits(for: model.searchQuery)
            SidebarScroll {
                if hits.isEmpty {
                    Text("No matches")
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(8)
                }
                ForEach(hits) { hit in itemRow(hit.item, entry: "hit-\(hit.item.id)", snippet: hit.snippet) }
            }
        }

        private func itemRow(_ item: Item, entry: String, snippet: String? = nil, showsStar: Bool = true) -> some View {
            SidebarItemRow(model: model, item: item, snippet: snippet, showsStar: showsStar) {
                cursor = entry
                listFocused = true
                model.follow(.item(item.id))
            }
            .dragsToWindow(.item(item.id), title: item.displayTitle, model: model)
            .id(entry)
        }

        // MARK: Pinned

        /// The main pages and New, as on the web.
        private var pinned: some View {
            VStack(spacing: 2) {
                SidebarRow(icon: .circlePlus, label: "New item", action: model.createNote) { hovering in
                    // As on the web: on hover, a link on the clipboard can be added in one click.
                    if hovering, let link = Platform.clipboardLink() {
                        Button {
                            model.createFromLink(link)
                        } label: {
                            Icon(.clipboard, size: 14)
                        }
                        .buttonStyle(.kit(.ghost, .iconSm))
                        .tooltip("Add from clipboard")
                        .accessibilityLabel("Add from clipboard")
                    }
                }
                SidebarRow(
                    icon: .list, label: "All items", count: model.allItemsCount,
                    active: model.destination == .items
                ) {
                    cursor = "items"
                    listFocused = true
                    model.follow(.items)
                }
                .dragsToWindow(.items, title: "All items", model: model)
                .id("items")
                SidebarRow(
                    icon: .cards, label: "Flashcards", count: model.dueCount > 0 ? model.dueCount : nil,
                    active: model.destination == .deck || model.destination == .review
                ) {
                    cursor = "deck"
                    listFocused = true
                    model.follow(.deck)
                }
                .dragsToWindow(.deck, title: "Flashcards", model: model)
                .id("deck")
            }
            .padding(.horizontal, 8)
        }

        // MARK: Keyboard

        /// A row the keyboard can land on: its own id (a starred item has two) and where it goes.
        private struct Entry {
            let id: String
            let destination: AppModel.Destination
        }

        /// Every row in the order shown: the pages, then Starred and Recent, or the matches.
        private var entries: [Entry] {
            guard isBrowsing else {
                return model.hits(for: model.searchQuery).map {
                    Entry(id: "hit-\($0.item.id)", destination: .item($0.item.id))
                }
            }
            var rows = [Entry(id: "items", destination: .items), Entry(id: "deck", destination: .deck)]
            if openTabsExpanded {
                rows += model.openTabItems.map { Entry(id: "tab-\($0.item.id)", destination: .item($0.item.id)) }
            }
            if starredExpanded {
                rows += shownStarred.map { Entry(id: "starred-\($0.id)", destination: .item($0.id)) }
            }
            for section in recentSectionsShown {
                rows += section.items.map { Entry(id: "recent-\($0.id)", destination: .item($0.id)) }
            }
            return rows
        }

        /// Keys typed in the search field reach here too: moves and Return go
        /// through the matches, / and Escape stay with the field.
        private func handle(_ key: ListKey) -> Bool {
            let rows = entries
            switch key {
            case .search:
                guard listFocused else { return false }
                isSearching = true
                model.focusSearch()
                return true
            case .back:
                return false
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

        // MARK: Search

        /// Shown by the search button or ⌘F; an empty field goes away when it loses focus.
        private var searchBar: some View {
            SearchField(
                text: $model.searchQuery, focusToken: model.searchFocusToken, focusesOnAppear: true,
                onFocusLost: { if model.searchQuery.isEmpty { isSearching = false } }
            )
            .onExitCommand {
                model.searchQuery = ""
                isSearching = false
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
        }

        private func paste(_ providers: [NSItemProvider]) {
            for provider in providers {
                _ = provider.loadObject(ofClass: NSString.self) { text, _ in
                    guard let text = text as? String else { return }
                    Task { @MainActor in _ = model.createFromPasteboard(text) }
                }
            }
        }
    }

    /// The sidebar's scrolling lists: a lazy stack, not a List, whose table
    /// draws a blue ring around any row a context menu opens on.
    private struct SidebarScroll<Content: View>: View {
        @ViewBuilder let content: Content

        var body: some View {
            FadingScroll(fade: 16) {
                LazyVStack(alignment: .leading, spacing: 0) { content }
                    .padding(.horizontal, 8)
            }
        }
    }
#endif
