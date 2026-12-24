#if os(macOS)
    import DesignKit
    import NoteEditor
    import ReadingCore
    import SwiftUI

    /// The Mac sidebar: Flashcards with its due count, Open tabs (items
    /// open in a browser tab, when Connections allows reading them), Starred and Recent
    /// (or the date groups or lists the settings ask for) as one-line rows that swipe
    /// to star or mark read. Search and New are buttons in the window's title
    /// bar; searching shows a field at the top. Paste a link with ⌘V to save it.
    /// The keyboard moves through it too (`ListKey`): a move opens the row,
    /// Return goes into the page or the notes, / searches.
    public struct SidebarView: View {
        @Bindable private var model: AppModel
        /// The groups whose "Show all" was pressed.
        @State private var unabridged: Set<String> = []
        @State private var isSearching = false
        /// The keyboard is on the list itself, not its search field.
        @FocusState private var listFocused: Bool
        /// The row the keyboard last moved to: a starred item is listed twice, so its
        /// destination alone does not say which copy.
        @State private var cursor: String?
        /// The one selection highlight, sliding from row to row as the selection moves.
        @Namespace private var selectionSpace

        public init(model: AppModel) { self.model = model }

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
            .animation(Theme.layoutMotion, value: model.library?.lists.map(\.id))
            .animation(Theme.layoutMotion, value: model.library?.listMembers)
            .onChange(of: model.searchFocusToken) { isSearching = true }
            .onPasteCommand(of: [.plainText]) { providers in paste(providers) }
        }

        // MARK: Browsing

        private var isBrowsing: Bool { model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty }

        private var content: SidebarContent { SidebarContent(model: model, unabridged: unabridged) }

        private var browse: some View {
            let content = content
            return SidebarScroll {
                if !content.openTabs.isEmpty { openTabsSection(content.openTabs) }
                if !content.starred.isEmpty { starredSection(content) }
                ForEach(content.groups) { section in
                    if let list = section.group.list {
                        listSection(section, list: list, first: section.id == content.groups.first?.id)
                    } else {
                        plainSection(section)
                    }
                }
                if model.library?.settings.groupBy == .list, model.library?.lists.isEmpty == true {
                    Button("New list") { model.newList() }
                        .buttonStyle(.kit(.ghost, .sm))
                        .padding(.top, 8)
                }
                if let total = content.recentTotal { showAll("recent", "Show all \(total)") }
            }
        }

        private func showAll(_ group: String, _ title: String = "Show all") -> some View {
            Button(title) { unabridged.insert(group) }
                .buttonStyle(.kit(.ghost, .sm))
        }

        /// The items open in a browser tab, in the browsers' order. Each is in
        /// its date group too, so only that copy slides, as with Starred.
        private func openTabsSection(_ open: [Item]) -> some View {
            let expanded = model.expanded("open-tabs", in: .sidebar)
            return VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader("Open tabs", icon: .appWindow, count: open.count, expanded: expanded)
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                if expanded.wrappedValue {
                    ForEach(open) { itemRow($0, entry: "tab-\($0.id)") }
                        .environment(\.selectionNamespace, nil)
                }
            }
        }

        /// Each group is one child of the lazy stack. A starred item is also
        /// in its date group, and the same item twice among the stack's own
        /// children left blanks where headers should be.
        private func starredSection(_ content: SidebarContent) -> some View {
            let expanded = model.expanded("starred", in: .sidebar)
            return VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader(
                    "Starred", icon: .starFilled, iconTint: Theme.starred, count: content.starred.count,
                    expanded: expanded
                )
                .padding(.horizontal, 8)
                // Under another section, the room the date groups have.
                .padding(.top, content.openTabs.isEmpty ? 4 : 18)
                if expanded.wrappedValue {
                    // A starred item is in its date group too; only that copy slides,
                    // as one highlight cannot be in two places.
                    ForEach(content.shownStarred) { itemRow($0, entry: "starred-\($0.id)", showsStar: false) }
                        .environment(\.selectionNamespace, nil)
                    // The header already shows the count.
                    if content.shownStarred.count < content.starred.count { showAll("starred") }
                }
            }
        }

        /// Recent, a date, or the items in no list.
        private func plainSection(_ section: SidebarContent.Group) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                CollapsibleSectionHeader(section.group.title, expanded: model.expanded(section.id, in: .sidebar))
                    .padding(.horizontal, 8)
                    // Room above each heading, so the groups read as groups.
                    .padding(.top, 18)
                if section.isExpanded {
                    ForEach(section.shown) { itemRow($0, entry: section.group.rowId($0)) }
                    if section.hasMore { showAll(section.id, "Show all \(section.group.items.count)") }
                }
            }
        }

        /// A list: its header, and its items hanging off a guide from the header's dot.
        private func listSection(_ section: SidebarContent.Group, list: Item, first: Bool) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                ListGroupHeader(
                    model: model, list: list, count: section.group.items.count,
                    expanded: model.expanded(section.id, in: .sidebar), selected: model.destination == .item(list.id)
                ) {
                    cursor = section.id
                    listFocused = true
                    model.follow(.item(list.id))
                }
                .id(section.id)
                if section.isExpanded {
                    ForEach(section.shown) { item in
                        itemRow(item, entry: section.group.rowId(item), list: list)
                            .indentGuide(
                                isLast: !section.hasMore && item.id == section.shown.last?.id,
                                lineHeight: Theme.listRowHeight
                            )
                            // An item in two lists is shown twice; one highlight cannot be in two places.
                            .environment(
                                \.selectionNamespace,
                                model.isFirstCopy(item, in: section.group) ? selectionSpace : nil)
                    }
                    if section.hasMore { showAll(section.id).indentGuide(isLast: true) }
                }
            }
            .padding(.top, first ? 18 : 4)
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

        private func itemRow(
            _ item: Item, entry: String, snippet: String? = nil, showsStar: Bool = true, list: Item? = nil
        ) -> some View {
            SidebarItemRow(model: model, item: item, snippet: snippet, showsStar: showsStar, list: list) {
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

        private typealias Entry = SidebarContent.Entry

        /// The rows being browsed, or the matches.
        private var entries: [Entry] {
            guard isBrowsing else {
                return model.hits(for: model.searchQuery).map {
                    Entry(id: "hit-\($0.item.id)", destination: .item($0.item.id))
                }
            }
            return content.entries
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
            case .fold, .unfold:
                // In the search field, the arrows move the caret.
                guard listFocused, let row = currentRow(in: rows) else { return false }
                return fold(key == .fold, at: row)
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

        /// Left folds the list, from its header or any row in it, and lands on
        /// the header; Right unfolds it.
        private func fold(_ isFolded: Bool, at row: Entry) -> Bool {
            guard let group = row.list, let list = group.list else { return false }
            guard isFolded || row.id == group.id else { return true }
            withAnimation(Theme.layoutMotion) {
                model.expanded(group.id, in: .sidebar).wrappedValue = !isFolded
            }
            if row.id != group.id {
                cursor = group.id
                model.openItem(list.id)
            }
            return true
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
