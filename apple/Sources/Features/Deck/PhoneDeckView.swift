#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// The iPhone's Flashcards screen: a title, one wide Review button with
    /// the due count, a Due / All filter, then the cards grouped by the item
    /// they came from. A card row is its question, a quiet due label, and the
    /// answer beneath. Search sits in the bottom bar, in reach of a thumb, and
    /// looks through every card.
    struct PhoneDeckView: View {
        let model: AppModel
        @State private var filter: DeckFilter
        /// Its search, scroll and opened groups, which outlive the page.
        @Bindable private var place: PagePlace

        /// How many of a group's cards show before "Show more", so one big item does not bury the rest.
        private static let cardLimit = 3

        init(model: AppModel) {
            self.model = model
            place = model.deckPlace
            // With nothing due, a filter left on Due would open on an empty page.
            _filter = State(initialValue: model.dueCount > 0 ? model.deckPlace.deckFilter ?? .due : .all)
        }

        /// One item's cards, in the order they are shown.
        private struct Group: Identifiable {
            let id: String
            let item: Item?
            let cards: [Card]
        }

        private var groups: [Group] {
            guard let library = model.library else { return [] }
            let now = Date()
            let dueIds = Set(
                ReviewQueue(scope: .due, cards: library.cards, items: library.itemsAndLists, now: now).cards.map(\.id))
            let items = Dictionary(library.itemsAndLists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let words = CardSearch.words(place.searchQuery)
            let shown =
                !words.isEmpty
                ? library.cards.filter {
                    CardSearch.matches($0, words: words, itemTitle: items[$0.itemId ?? ""]?.displayTitle)
                }
                : library.cards.filter { filter == .all || dueIds.contains($0.id) }
            return Dictionary(grouping: shown, by: { $0.itemId ?? "" })
                .map { id, cards in
                    Group(id: id, item: items[id], cards: cards.sorted { $0.due < $1.due })
                }
                .sorted { ($0.cards.first?.due ?? .distantFuture) < ($1.cards.first?.due ?? .distantFuture) }
        }

        var body: some View {
            let due = model.dueCount
            let total = model.library?.cards.count ?? 0
            let visible = groups
            let shownCount = visible.reduce(0) { $0 + $1.cards.count }
            List {
                if total == 0 {
                    EmptyState(
                        title: "No flashcards yet",
                        description: "Select text in your notes and choose Make flashcard.", alignment: .start
                    )
                    .deckRow()
                } else if visible.isEmpty, !CardSearch.words(place.searchQuery).isEmpty {
                    EmptyState(
                        title: "No cards match", description: "Questions, answers and item titles are searched.",
                        alignment: .start
                    )
                    .padding(.top, 24)
                    .deckRow()
                } else if visible.isEmpty {
                    EmptyState(
                        title: "Nothing due", description: "Switch to All to browse every card.", alignment: .start
                    )
                    .padding(.top, 24)
                    .deckRow()
                }
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, group in
                    groupHeader(group).padding(.top, index == 0 ? 20 : 28).deckRow()
                    // A search shows every match; browsing keeps one big item from burying the rest.
                    let isOpen = place.openedGroupIds.contains(group.id) || !CardSearch.words(place.searchQuery).isEmpty
                    let shownCards = isOpen ? group.cards : Array(group.cards.prefix(Self.cardLimit))
                    let hiddenCount = group.cards.count - shownCards.count
                    ForEach(Array(shownCards.enumerated()), id: \.element.id) { position, card in
                        cardRow(card, in: group, isLast: position == shownCards.count - 1 && hiddenCount == 0)
                    }
                    if hiddenCount > 0 { showMoreRow(group, hiddenCount) }
                }
            }
            .listStyle(.plain)
            .restoresPlace(place)
            .onChange(of: filter) { place.deckFilter = filter }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 8, for: .scrollContent)
            .contentMargins(.bottom, 32, for: .scrollContent)
            .contentMargins(.horizontal, Theme.pageMargin, for: .scrollContent)
            .background(Theme.background)
            .accessibilityIdentifier("deck")
            .safeAreaBar(edge: .top, spacing: 0) {
                PageTopBar("Flashcards", subtitle: total == 0 ? nil : subtitle(shown: shownCount))
            }
            .safeAreaBar(edge: .bottom, spacing: 0) {
                if total > 0 {
                    BottomBar {
                        filterMenu
                    } center: {
                        SearchField(text: $place.searchQuery, placeholder: "Search cards")
                    } trailing: {
                        if due > 0 {
                            GlassIconButton(
                                .cards, label: due == 1 ? "Review 1 card" : "Review \(due) cards", prominent: true
                            ) {
                                model.startReview(scope: .due)
                            }
                            .overlay(alignment: .topTrailing) { CountBadge(count: due) }
                            .accessibilityIdentifier("deck-review")
                        }
                    }
                }
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
        }

        private func subtitle(shown: Int) -> String {
            if !CardSearch.words(place.searchQuery).isEmpty { return shown == 1 ? "1 match" : "\(shown) matches" }
            switch filter {
            case .due: return shown == 1 ? "1 due" : "\(shown) due"
            case .all: return shown == 1 ? "1 card" : "\(shown) cards"
            }
        }

        private var filterMenu: some View {
            Menu {
                Picker("Show", selection: $filter.animation(Theme.layoutMotion)) {
                    Text("Due").tag(DeckFilter.due)
                    Text("All cards").tag(DeckFilter.all)
                }
            } label: {
                RoundGlassLabel(.filter)
            }
            .accessibilityLabel("Filter cards")
        }

        // MARK: Groups and cards

        private func groupHeader(_ group: Group) -> some View {
            Button {
                if let item = group.item { model.openItem(item.id) }
            } label: {
                HStack(spacing: 12) {
                    // Drawn at 22 in a 28 box: big favicons read as logos, not marks.
                    SwiftUI.Group {
                        if let item = group.item { ItemIcon(item: item, size: 22) } else { Favicon(url: "", size: 22) }
                    }
                    .frame(width: 28, height: 28)
                    Text(group.item?.displayTitle ?? "Other cards")
                        .textStyle(.body, .semibold)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Icon(.chevronRight, size: 16).foregroundStyle(Theme.mutedForeground)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("deck-group")
        }

        private func showMoreRow(_ group: Group, _ hiddenCount: Int) -> some View {
            Button {
                withAnimation(Theme.layoutMotion) { _ = place.openedGroupIds.insert(group.id) }
            } label: {
                Text("Show \(hiddenCount) more")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.leading, 40)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .deckRow()
        }

        private func cardRow(_ card: Card, in group: Group, isLast: Bool) -> some View {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    MarkdownInline(text: card.front)
                        .textStyle(.body, .medium)
                        .foregroundStyle(Theme.foreground)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(dueLabel(card)).textStyle(.small).monospacedDigit().foregroundStyle(Theme.mutedForeground)
                }
                if !card.back.isEmpty {
                    MarkdownView(text: card.back, showsCards: false)
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                }
            }
            // A raised card on the page, so it reads as a card.
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.border, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityIdentifier("deck-card")
            .placeRow(card.id, in: place)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    model.deleteCard(card)
                } label: {
                    SwipeLabel(.delete)
                }
                .tint(SwipeKind.delete.tint)
            }
            .contextMenu {
                if let itemId = card.itemId {
                    Button {
                        model.openItem(itemId)
                    } label: {
                        MenuLabel("Open in notes", .fileText)
                    }
                    Button {
                        model.startReview(scope: .item(itemId), cram: true)
                    } label: {
                        MenuLabel("Review this item's cards", .cards)
                    }
                }
                Button(role: .destructive) {
                    model.deleteCard(card)
                } label: {
                    MenuLabel("Delete card", .trash, destructive: true)
                }
            }
        }

        /// "Due" once it is due, else how long to wait: 5h, 3d, 2w, 4mo.
        private func dueLabel(_ card: Card) -> String {
            if card.state == .new { return "New" }
            let seconds = card.due.timeIntervalSinceNow
            if seconds <= 0 { return "Due" }
            if seconds < 3600 { return "\(max(1, Int((seconds / 60).rounded())))m" }
            if seconds < 86400 { return "\(Int((seconds / 3600).rounded()))h" }
            let days = Int((seconds / 86400).rounded())
            if days < 14 { return "\(days)d" }
            if days < 60 { return "\(days / 7)w" }
            if days < 365 { return "\(days / 30)mo" }
            return "\(days / 365)y"
        }
    }

    extension View {
        fileprivate func deckRow() -> some View {
            listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
        }
    }

    /// The number on the Review button: how many cards a review will show.
    private struct CountBadge: View {
        let count: Int

        var body: some View {
            Text("\(count)")
                .textStyle(.micro, .semibold)
                .foregroundStyle(Theme.foreground)
                .padding(.horizontal, 5)
                .frame(minWidth: 18, minHeight: 18)
                .background(Theme.background, in: Capsule())
                .offset(x: 4, y: -4)
                .allowsHitTesting(false)
        }
    }
#endif
