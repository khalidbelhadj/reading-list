#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The Mac sidebar: Flashcards with its due count, Starred and Recent
    /// (grouped by date when the settings say so) as rows that swipe to star
    /// or mark read, search and New at the bottom. Paste a link with ⌘V to
    /// save it.
    public struct SidebarView: View {
        @Bindable private var model: AppModel
        @State private var starredExpanded = true
        @State private var showsAllRecent = false
        @State private var showsAllStarred = false

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 60

        private var density: ItemRowDensity {
            model.library?.settings.density == .cozy ? .comfortable : .compact
        }

        public var body: some View {
            VStack(spacing: 0) {
                Group {
                    if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty { browse } else { results }
                }
                // The list fades out above the search bar instead of being cut by it.
                .mask(
                    VStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 20)
                    }
                )
                bottomBar
            }
            .onPasteCommand(of: [.plainText]) { providers in paste(providers) }
        }

        // MARK: Browsing

        private var browse: some View {
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = showsAllRecent ? recent : Array(recent.prefix(Self.recentLimit))
            return List {
                SidebarRow(
                    icon: .cards, label: "Flashcards", count: model.dueCount > 0 ? model.dueCount : nil,
                    active: model.destination == .deck || model.destination == .review
                ) { model.showDeck() }
                .plainRow()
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
                .padding(.top, 6)
                .plainRow()
            if starredExpanded {
                ForEach(showsAllStarred ? starred : Array(starred.prefix(8))) { itemRow($0, showsStar: false) }
                if !showsAllStarred, starred.count > 8 {
                    Button("Show all \(starred.count)") { showsAllStarred = true }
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
                .padding(.top, 6)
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
                    cardCount: model.cardCount(for: item.id), density: density)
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

        // MARK: Bottom bar

        private var bottomBar: some View {
            HStack(spacing: 8) {
                SearchField(text: $model.searchQuery, focusToken: model.searchFocusToken)
                Button {
                    model.isCapturing = true
                } label: {
                    Icon(.plus)
                }
                .buttonStyle(.kit(.primary, .iconMd))
                .accessibilityLabel("New item")
                .tooltip("New item")
            }
            .padding(8)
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
