#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The iPhone's side panel: the title, Flashcards with its due count,
    /// Starred (collapsible) and Recent as plain one-line rows, and the
    /// bottom bar with settings, search and New. Typing in the search field
    /// swaps the lists for matches.
    public struct PanelView: View {
        @Bindable private var model: AppModel
        @State private var starredExpanded = true
        @State private var showsAllRecent = false
        @State private var showsAllStarred = false

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 25

        public var body: some View {
            Group {
                if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                    browse
                } else {
                    results
                }
            }
            .background(Theme.background)
            .safeAreaInset(edge: .bottom) {
                bottomBar.background {
                    LinearGradient(
                        stops: [
                            .init(color: Theme.background.opacity(0), location: 0),
                            .init(color: Theme.background, location: 0.55),
                            .init(color: Theme.background, location: 1),
                        ], startPoint: .top, endPoint: .bottom
                    )
                    .padding(.top, -48)
                    .ignoresSafeArea()
                }
            }
        }

        // MARK: Browsing

        private var browse: some View {
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = showsAllRecent ? recent : Array(recent.prefix(Self.recentLimit))
            return List {
                LargeTitle("Reading List")
                    .padding(.top, 8)
                    .plainRow(height: 64)
                SidebarRow(
                    icon: .cards, label: "Flashcards", count: model.dueCount > 0 ? model.dueCount : nil,
                    active: model.destination == .deck || model.destination == .review
                ) { model.showDeck() }
                .plainRow(height: 52)
                if !starred.isEmpty {
                    CollapsibleSectionHeader("Starred", count: starred.count, expanded: $starredExpanded)
                        .padding(.horizontal, 12)
                        .plainRow(height: 44)
                    if starredExpanded {
                        ForEach(showsAllStarred ? starred : Array(starred.prefix(6))) { itemRow($0) }
                        if !showsAllStarred, starred.count > 6 {
                            Button("Show all \(starred.count)") {
                                withAnimation(Theme.layoutMotion) { showsAllStarred = true }
                            }
                            .buttonStyle(.kit(.ghost, .md))
                            .plainRow(height: 48)
                        }
                    }
                }
                Text("Recent")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.horizontal, 12)
                    .plainRow(height: 44)
                ForEach(shown) { itemRow($0) }
                if !showsAllRecent, recent.count > shown.count {
                    Button("Show all \(recent.count)") { withAnimation(Theme.layoutMotion) { showsAllRecent = true } }
                        .buttonStyle(.kit(.ghost, .md))
                        .plainRow(height: 52)
                }
            }
            .panelListStyle()
        }

        private var results: some View {
            let hits = model.hits(for: model.searchQuery)
            return List {
                if hits.isEmpty {
                    EmptyState(title: "No matches", description: "Nothing in your titles, links, notes or cards.")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                        .plainRow(height: 160)
                }
                ForEach(hits) { hit in itemRow(hit.item, snippet: hit.snippet) }
            }
            .panelListStyle()
            .scrollDismissesKeyboard(.immediately)
        }

        private func itemRow(_ item: Item, snippet: String? = nil) -> some View {
            Button {
                model.openItem(item.id)
            } label: {
                ItemListRow(item: item, selected: model.destination == .item(item.id), snippet: snippet)
            }
            .buttonStyle(.plain)
            .plainRow(height: 52)
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button {
                    model.toggleStar(item.id)
                } label: {
                    SwipeLabel(.star(isStarred: item.starred))
                }
                .tint(SwipeKind.star(isStarred: item.starred).tint)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    model.delete(item.id)
                } label: {
                    SwipeLabel(.delete)
                }
                .tint(SwipeKind.delete.tint)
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
            BottomBar {
                GlassIconButton(.settings, label: "Settings") { model.isShowingSettings = true }
            } center: {
                SearchField(text: $model.searchQuery, focusToken: model.searchFocusToken)
            } trailing: {
                GlassIconButton(.plus, label: "New item", prominent: true) { model.isCapturing = true }
            }
        }
    }

    extension View {
        /// A row of the panel's list with no chrome of its own.
        fileprivate func plainRow(height: CGFloat) -> some View {
            frame(minHeight: height)
                .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }

        fileprivate func panelListStyle() -> some View {
            listStyle(.plain).scrollContentBackground(.hidden)
        }
    }
#endif
