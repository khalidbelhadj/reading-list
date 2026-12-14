#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The Mac sidebar: Flashcards with its due count, Starred and Recent
    /// as dense rows, search and New at the bottom. Paste a link with ⌘V to
    /// save it.
    public struct SidebarView: View {
        @Bindable private var model: AppModel
        @State private var starredExpanded = true
        @State private var showsAllRecent = false
        @State private var showsAllStarred = false

        public init(model: AppModel) { self.model = model }

        private static let recentLimit = 60

        public var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    if model.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty { browse } else { results }
                }
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)
            .onPasteCommand(of: [.plainText]) { providers in paste(providers) }
            .safeAreaInset(edge: .bottom) { bottomBar }
        }

        @ViewBuilder
        private var browse: some View {
            let starred = model.starredItems
            let recent = model.recentItems
            let shown = showsAllRecent ? recent : Array(recent.prefix(Self.recentLimit))
            SidebarRow(
                icon: .cards, label: "Flashcards", count: model.dueCount > 0 ? model.dueCount : nil,
                active: model.destination == .deck || model.destination == .review
            ) { model.showDeck() }
            .padding(.bottom, 6)
            if !starred.isEmpty {
                CollapsibleSectionHeader("Starred", count: starred.count, expanded: $starredExpanded)
                    .padding(.horizontal, 8)
                if starredExpanded {
                    ForEach(showsAllStarred ? starred : Array(starred.prefix(8))) { itemRow($0) }
                    if !showsAllStarred, starred.count > 8 {
                        Button("Show all \(starred.count)") { showsAllStarred = true }.buttonStyle(.kit(.ghost, .sm))
                    }
                }
            }
            Text("Recent")
                .textStyle(.small, .medium)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .padding(.top, starred.isEmpty ? 0 : 6)
            ForEach(shown) { itemRow($0) }
            if !showsAllRecent, recent.count > shown.count {
                Button("Show all \(recent.count)") { showsAllRecent = true }
                    .buttonStyle(.kit(.ghost, .sm))
            }
        }

        @ViewBuilder
        private var results: some View {
            let hits = model.hits(for: model.searchQuery)
            if hits.isEmpty {
                Text("No matches")
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(8)
            }
            ForEach(hits) { hit in itemRow(hit.item, snippet: hit.snippet) }
        }

        private func itemRow(_ item: Item, snippet: String? = nil) -> some View {
            ItemListRow(
                item: item, selected: model.destination == .item(item.id), snippet: snippet,
                cardCount: model.cardCount(for: item.id)
            )
            .onTapGesture { model.openItem(item.id) }
            .itemContextMenu(model: model, item: item)
        }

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
            .background(.ultraThinMaterial)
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
#endif
