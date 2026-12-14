import DesignKit
import ReadingCore
import SwiftUI

/// Every card, grouped by the item whose notes hold it and drawn as the
/// notes draw it. Items with cards due come first, soonest due first; each
/// group's header opens the item and reviews just its cards. The title, the
/// counts and Review sit in the window's title bar, as on All items.
/// Swiping a card left removes its block from the notes, with Undo.
struct DeckView: View {
    let model: AppModel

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
            ReviewQueue(scope: .due, cards: library.cards, items: library.items, now: Date()).cards.map(\.id))
        let items = Dictionary(library.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(grouping: library.cards) { $0.itemId ?? "" }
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
        List {
            if total == 0 {
                EmptyState(
                    title: "No flashcards yet", description: "Select text in your notes and choose Make flashcard."
                )
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                .plainDeckRow()
            }
            ForEach(groups) { group in
                groupHeader(group).plainDeckRow()
                ForEach(group.cards) { card in cardRow(card) }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, Theme.pageMargin - 8, for: .scrollContent)
        .contentMargins(.bottom, 24, for: .scrollContent)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
        .accessibilityIdentifier("deck")
        .navigationTitle("Flashcards")
        #if os(macOS)
            .navigationSubtitle(
                total == 0 ? "" : due == 0 ? "Nothing due, \(total) in all" : "\(due) due, \(total) in all"
            )
            .toolbar {
                if due > 0 {
                    ToolbarItem(placement: .primaryAction) { reviewButton.padding(.trailing, 8) }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
        #endif
    }

    private var reviewButton: some View {
        Button {
            model.startReview(scope: .due)
        } label: {
            Text("Review")
            #if os(macOS)
                Kbd("⌘R", variant: .onPrimary)
            #endif
        }
        .buttonStyle(.kit(.primary, .sm))
        .fixedSize()
        .accessibilityIdentifier("deck-review")
    }

    /// The item's favicon and title, opening it; its due count; Review for just its cards.
    private func groupHeader(_ group: ItemCards) -> some View {
        HStack(spacing: 8) {
            Button {
                if let item = group.item { model.openItem(item.id) }
            } label: {
                HStack(spacing: 8) {
                    if let item = group.item { Favicon(url: item.url, storedFaviconURL: item.faviconUrl, size: 16) }
                    Text(group.item?.displayTitle ?? "Cards without an item")
                        .textStyle(.body, .medium)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text(group.due > 0 ? "\(group.due) due" : String(group.cards.count))
                .textStyle(.small)
                .monospacedDigit()
                .foregroundStyle(Theme.mutedForeground)
            Spacer(minLength: 8)
            if let item = group.item {
                Button("Review") { model.startReview(scope: .item(item.id), cram: group.due == 0) }
                    .buttonStyle(.kit(.ghost, .sm))
                    .help(group.due > 0 ? "Review this item's due cards" : "Practise this item's cards")
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 28)
        .padding(.bottom, 6)
    }

    private func cardRow(_ card: Card) -> some View {
        CardBlock(front: card.front, back: card.back, caption: dueText(card), captionIsDue: card.due <= Date())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapGesture { if let id = card.itemId { model.openItem(id) } }
            .plainDeckRow()
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    model.deleteCard(card)
                } label: {
                    SwipeLabel(.delete)
                }
                .tint(SwipeKind.delete.tint)
            }
            .contextMenu {
                Button(role: .destructive) {
                    model.deleteCard(card)
                } label: {
                    MenuLabel("Delete card", .trash, destructive: true)
                }
            }
    }

    /// Relative to now: "3d ago" for what is overdue, "in 4d" for what is
    /// coming, "New" for a card never reviewed.
    private func dueText(_ card: Card) -> String {
        if card.state == .new { return "New" }
        let seconds = card.due.timeIntervalSinceNow
        if seconds <= 0 { return seconds > -3600 ? "Now" : ReviewModel.label(-seconds) + " ago" }
        return "in " + ReviewModel.label(seconds)
    }
}

extension View {
    fileprivate func plainDeckRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

extension AppModel {
    /// Removes a card's block from its item's notes, with Undo.
    func deleteCard(_ card: Card) {
        guard let library, let itemId = card.itemId, let item = library.items.first(where: { $0.id == itemId }),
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
