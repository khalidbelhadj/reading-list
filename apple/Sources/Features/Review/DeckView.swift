import DesignKit
import ReadingCore
import SwiftUI

/// The cards due (or all of them), grouped by the item whose notes hold
/// them. Items with cards due come first, soonest due first; each group's
/// header opens the item and reviews just its cards. A card shows its
/// question and answer. The title, the counts, search, the Due / All switch
/// and Review sit in the window's title bar, as on All items. A search looks
/// through every card, due or not.
struct DeckView: View {
    let model: AppModel
    @State private var filter: DeckFilter
    /// Its search, cursor and scroll, which outlive the page.
    @Bindable private var place: PagePlace
    /// Mac: asks for the search field's focus.
    @State private var searchFocus = 0

    init(model: AppModel) {
        self.model = model
        place = model.deckPlace
        // With nothing due, a filter left on Due would open on an empty page.
        _filter = State(initialValue: model.dueCount > 0 ? model.deckPlace.deckFilter ?? .due : .all)
    }

    private struct ItemCards: Identifiable {
        let id: String
        let item: Item?
        let cards: [Card]
        let due: Int
    }

    private var groups: [ItemCards] {
        guard let library = model.library, !library.cards.isEmpty else { return [] }
        // The same cards the Review button and the sidebar count.
        let dueIds = Set(
            ReviewQueue(scope: .due, cards: library.cards, items: library.itemsAndLists, now: Date()).cards.map(\.id))
        let items = Dictionary(library.itemsAndLists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let words = CardSearch.words(place.searchQuery)
        let shown =
            !words.isEmpty
            ? library.cards.filter {
                CardSearch.matches($0, words: words, itemTitle: items[$0.itemId ?? ""]?.displayTitle)
            }
            : filter == .all ? library.cards : library.cards.filter { dueIds.contains($0.id) }
        return Dictionary(grouping: shown) { $0.itemId ?? "" }
            .map { id, cards in
                ItemCards(
                    id: id, item: items[id], cards: cards.sorted { $0.due < $1.due },
                    due: cards.filter { dueIds.contains($0.id) }.count)
            }
            .sorted { left, right in
                if (left.due > 0) != (right.due > 0) { return left.due > 0 }
                return (left.cards.first?.due ?? .distantFuture) < (right.cards.first?.due ?? .distantFuture)
            }
    }

    var body: some View {
        let due = model.dueCount
        let total = model.library?.cards.count ?? 0
        // A full-width scroll with a centred column, as All items: the scroll bar
        // sits at the window's edge, not beside a narrow list.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if total == 0 {
                    EmptyState(
                        title: "No flashcards yet", description: "Select text in your notes and choose Make flashcard."
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else if !place.searchQuery.trimmingCharacters(in: .whitespaces).isEmpty, groups.isEmpty {
                    EmptyState(title: "No cards match", description: "Questions, answers and item titles are searched.")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else if filter == .due, due == 0, place.searchQuery.isEmpty {
                    EmptyState(title: "Nothing due", description: "Switch to All to browse every card.")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
                ForEach(groups) { group in
                    groupHeader(group)
                    ForEach(group.cards) { card in cardRow(card) }
                }
            }
            .frame(maxWidth: Self.columnWidth)
            // Cards close up over a deleted one.
            .animation(Theme.layoutMotion, value: model.library?.cards.map(\.id))
            // The questions' text lines up with the title in the bar; their fill hangs outside it.
            .padding(.horizontal, 6)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        // A page that fits stays put.
        .scrollBounceBehavior(.basedOnSize)
        .restoresPlace(place)
        .onChange(of: filter) { place.deckFilter = filter }
        #if os(macOS)
            .pageListKeys(keys)
        #endif
        .pageBackground()
        .accessibilityIdentifier("deck")
        .navigationTitle("Flashcards")
        #if os(macOS)
            .navigationSubtitle(
                total == 0 ? "" : due == 0 ? "Nothing due, \(total) in all" : "\(due) due, \(total) in all"
            )
            .toolbar {
                if total > 0 {
                    ToolbarItem(placement: .primaryAction) {
                        SearchField(text: $place.searchQuery, placeholder: "Search cards", focusToken: searchFocus)
                        .listKeys { keys.handle($0, fromSearch: true) }
                        .frame(width: 200)
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .primaryAction) {
                        SegmentedControl(
                            selection: $filter.animation(Theme.layoutMotion),
                            options: [
                                SegmentedOption(value: .due, label: "Due"), SegmentedOption(value: .all, label: "All"),
                            ]
                        )
                        .fixedSize()
                        // Toolbar items sit flush; a gap either side keeps search, switch and Review apart.
                        .padding(.horizontal, 8)
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
                if due > 0 {
                    ToolbarItem(placement: .primaryAction) { reviewButton.padding(.trailing, 8) }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
        #endif
    }

    private static let columnWidth: CGFloat = 760

    #if os(macOS)
        /// The cards in the order shown; Return opens the item whose notes hold the card.
        private var keys: PageKeys {
            let cards = groups.flatMap(\.cards)
            return PageKeys(
                model: model, ids: cards.map(\.id), cursor: $place.cursor, query: $place.searchQuery,
                focusSearch: { searchFocus += 1 },
                open: { id in
                    if let itemId = cards.first(where: { $0.id == id })?.itemId { model.openItem(itemId) }
                })
        }
    #endif

    private var reviewButton: some View {
        Button {
            model.follow(.dueReview)
        } label: {
            Text("Review")
        }
        .buttonStyle(.kit(.primary, .sm))
        .fixedSize()
        .dragsToWindow(.dueReview, title: "Review due cards", model: model)
        .help("Review due cards (⌘R)")
        .accessibilityIdentifier("deck-review")
    }

    /// The item's favicon and title, opening it; its due count; Review for just its cards.
    private func groupHeader(_ group: ItemCards) -> some View {
        HStack(spacing: 8) {
            Button {
                if let item = group.item { model.follow(.item(item.id)) }
            } label: {
                HStack(spacing: 8) {
                    if let item = group.item { ItemIcon(item: item, size: 16) }
                    Text(group.item?.displayTitle ?? "Cards without an item")
                        .textStyle(.body, .medium)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(GroupDrag(model: model, item: group.item, due: group.due))
            Text(group.due > 0 ? "\(group.due) due" : String(group.cards.count))
                .textStyle(.small)
                .monospacedDigit()
                .foregroundStyle(Theme.mutedForeground)
            Spacer(minLength: 8)
            if let item = group.item {
                let review = WindowPage.Content.itemReview(item.id, cram: group.due == 0)
                Button("Review") { model.follow(review) }
                    .buttonStyle(.kit(.secondary, .sm))
                    .dragsToWindow(review, title: "Review \(item.displayTitle)", model: model)
                    .help(group.due > 0 ? "Review this item's due cards" : "Practise this item's cards")
            }
        }
        // In line with the questions' text, the button with their right edge.
        .padding(.leading, 14)
        .padding(.top, 20)
        .padding(.bottom, 6)
    }

    /// The question, and beneath a hairline the answer, on a quiet fill.
    private func cardRow(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                MarkdownInline(text: card.front)
                    .textStyle(.body, .medium)
                    .foregroundStyle(Theme.foreground)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(dueText(card))
                    .textStyle(.small)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
            }
            if !card.back.isEmpty {
                Rectangle().fill(Theme.hairline).frame(height: 1)
                MarkdownView(text: card.back, showsCards: false)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        // A stronger fill marks the card the keyboard is on.
        .background(Theme.fg(place.cursor == card.id ? 0.09 : 0.04), in: Theme.controlShape)
        .contentShape(Theme.controlShape)
        .padding(.vertical, 3)
        .placeRow(card.id, in: place)
        .contextMenu {
            if let id = card.itemId {
                Button {
                    model.openItem(id)
                } label: {
                    MenuLabel("Open item", .arrowRight)
                }
            }
            Button(role: .destructive) {
                model.deleteCard(card)
            } label: {
                MenuLabel("Delete card", .trash, destructive: true)
            }
        }
    }

    /// Relative to now: "Due 3d ago" for what is overdue, "Due in 4d" for what is
    /// coming, "New" for a card never reviewed.
    private func dueText(_ card: Card) -> String {
        if card.state == .new { return "New" }
        let seconds = card.due.timeIntervalSinceNow
        if seconds <= 0 { return seconds > -3600 ? "Due now" : "Due " + ReviewModel.label(-seconds) + " ago" }
        return "Due in " + ReviewModel.label(seconds)
    }

}

/// A group's title, dragged out, starts a review of its cards in a window of its own.
private struct GroupDrag: ViewModifier {
    let model: AppModel
    let item: Item?
    let due: Int

    func body(content: Content) -> some View {
        if let item {
            content.dragsToWindow(
                .itemReview(item.id, cram: due == 0), title: "Review \(item.displayTitle)", model: model)
        } else {
            content
        }
    }
}

extension AppModel {
    /// Removes a card's block from its item's notes, with Undo.
    func deleteCard(_ card: Card) {
        guard let library, let itemId = card.itemId, let item = library.item(itemId),
            let notes = item.notes, let updated = CardFormat.removeCard(id: card.id, from: notes)
        else { return }
        library.setNotes(itemId, updated)
        Haptics.destructive()
        #if os(macOS)
            registerNotesUndo(itemId: itemId, restoring: notes, current: updated)
        #else
            Notifier.shared.notify(
                NotifyOptions(
                    title: "Card deleted",
                    actions: [NotifyAction(label: "Undo", primary: true) { library.setNotes(itemId, notes) }],
                    duration: 6))
        #endif
    }

    #if os(macOS)
        /// ⌘Z puts the notes back as they were; ⌘⇧Z takes the card out again.
        private func registerNotesUndo(itemId: String, restoring previous: String, current: String) {
            Platform.undoManager?.registerUndo(withTarget: self) { model in
                model.library?.setNotes(itemId, previous)
                model.registerNotesUndo(itemId: itemId, restoring: current, current: previous)
            }
            Platform.undoManager?.setActionName("Delete Card")
        }
    #endif
}
