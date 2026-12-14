#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The Mac sidebar: Flashcards with its due count, Starred and Recent
    /// (grouped by date when the settings say so) as one-line rows that swipe
    /// to star or mark read. Search and New are buttons in the window's title
    /// bar; searching shows a field at the top. Paste a link with ⌘V to save it.
    public struct SidebarView: View {
        @Bindable private var model: AppModel
        @State private var starredExpanded = true
        @State private var showsAllRecent = false
        @State private var showsAllStarred = false
        @State private var isSearching = false

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 60

        public var body: some View {
            Group {
                if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty { browse } else { results }
            }
            // Pinned above the scrolling list: a solid bar, rows blurring out just under its edge.
            .scrollEdgeEffectStyle(.hard, for: .top)
            .safeAreaBar(edge: .top, spacing: 0) {
                VStack(spacing: 2) {
                    if isSearching || !model.searchQuery.isEmpty { searchBar }
                    pinned
                }
                .padding(.bottom, 6)
            }
            .onChange(of: model.searchFocusToken) { isSearching = true }
            .onPasteCommand(of: [.plainText]) { providers in paste(providers) }
        }

        // MARK: Browsing

        private var browse: some View {
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = showsAllRecent ? recent : Array(recent.prefix(Self.recentLimit))
            return List {
                if !starred.isEmpty { starredSection(starred) }
                recentSections(shown)
                if !showsAllRecent, recent.count > shown.count {
                    Button("Show all \(recent.count)") { showsAllRecent = true }
                        .buttonStyle(.kit(.ghost, .sm))
                        .plainRow()
                }
            }
            .sidebarListStyle()
        }

        @ViewBuilder
        private func starredSection(_ starred: [Item]) -> some View {
            CollapsibleSectionHeader("Starred", count: starred.count, expanded: $starredExpanded)
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .plainRow()
            if starredExpanded {
                ForEach(showsAllStarred ? starred : Array(starred.prefix(8))) { itemRow($0, showsStar: false) }
                if !showsAllStarred, starred.count > 8 {
                    // The header already shows the count.
                    Button("Show all") { showsAllStarred = true }
                        .buttonStyle(.kit(.ghost, .sm))
                        .plainRow()
                }
            }
        }

        /// Recent, as one list or as Today, Yesterday and so on.
        @ViewBuilder
        private func recentSections(_ items: [Item]) -> some View {
            if model.library?.settings.groupBy == .day, let sort = model.library?.settings.sortBy {
                ForEach(DateGroup.sections(of: items, key: sort.key, now: Date()), id: \.group.key) { section in
                    sectionTitle(section.group.label)
                    ForEach(section.items) { itemRow($0) }
                }
            } else {
                sectionTitle("Recent")
                ForEach(items) { itemRow($0) }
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
                .plainRow()
        }

        @ViewBuilder
        private var results: some View {
            let hits = model.hits(for: model.searchQuery)
            List {
                if hits.isEmpty {
                    Text("No matches")
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .padding(8)
                        .plainRow()
                }
                ForEach(hits) { hit in itemRow(hit.item, snippet: hit.snippet) }
            }
            .sidebarListStyle()
        }

        private func itemRow(_ item: Item, snippet: String? = nil, showsStar: Bool = true) -> some View {
            Button {
                model.openItem(item.id)
            } label: {
                ItemListRow(
                    item: item, selected: model.destination == .item(item.id), snippet: snippet, showsStar: showsStar,
                    cardCount: model.cardCount(for: item.id))
            }
            .buttonStyle(.plain)
            .plainRow()
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button {
                    model.toggleStar(item.id)
                } label: {
                    SwipeLabel(.star(isStarred: item.starred))
                }
                .tint(SwipeKind.star(isStarred: item.starred).tint)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button {
                    model.toggleRead(item.id)
                } label: {
                    SwipeLabel(.read(isRead: item.read))
                }
                .tint(SwipeKind.read(isRead: item.read).tint)
            }
            .itemContextMenu(model: model, item: item)
        }

        // MARK: Pinned

        /// The main pages and New, as on the web.
        private var pinned: some View {
            VStack(spacing: 2) {
                SidebarRow(icon: .circlePlus, label: "New item") { model.createNote() }
                SidebarRow(icon: .list, label: "All items", active: model.destination == .items) {
                    model.showAllItems()
                }
                SidebarRow(
                    icon: .cards, label: "Flashcards", count: model.dueCount > 0 ? model.dueCount : nil,
                    active: model.destination == .deck || model.destination == .review
                ) { model.showDeck() }
            }
            .padding(.horizontal, 8)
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

    extension View {
        /// A row of the sidebar's list with no chrome of its own.
        fileprivate func plainRow() -> some View {
            listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }

        fileprivate func sidebarListStyle() -> some View {
            listStyle(.plain).scrollContentBackground(.hidden)
        }
    }
#endif
