import DesignKit
import ReadingCore
import SwiftUI

/// Every card in two quiet sections, Due now and Later, each row the front
/// with its item's title beneath and when it is next due on the right. A
/// compact header carries the Review button. Swiping a card left removes its
/// block from the notes, with Undo.
struct DeckView: View {
    let model: AppModel
    /// Set while the list is scrolled under the toolbar (the Mac draws a hairline then).
    @Binding var isScrolled: Bool

    private var sections: [(title: String, cards: [Card])] {
        guard let cards = model.library?.cards, !cards.isEmpty else { return [] }
        let now = Date()
        let sorted = cards.sorted { $0.due < $1.due }
        // The same cards the Review button and the sidebar count.
        let dueIds = Set(
            ReviewQueue(scope: .due, cards: cards, items: model.library?.items ?? [], now: now).cards.map(\.id))
        let due = sorted.filter { dueIds.contains($0.id) }
        let later = sorted.filter { !dueIds.contains($0.id) }
        return [("Due now", due), ("Later", later)].filter { !$0.1.isEmpty }.map { (title: $0.0, cards: $0.1) }
    }

    var body: some View {
        let due = model.dueCount
        let total = model.library?.cards.count ?? 0
        List {
            header(due: due, total: total)
                .plainDeckRow()
            if total == 0 {
                EmptyState(
                    title: "No flashcards yet",
                    description: "Select text in your notes and choose Make flashcard.", alignment: .start
                )
                .plainDeckRow()
            }
            ForEach(sections, id: \.title) { section in
                HStack(spacing: 6) {
                    Text(section.title)
                    Text(String(section.cards.count)).monospacedDigit().opacity(0.7)
                }
                .textStyle(.small, .medium)
                .foregroundStyle(Theme.mutedForeground)
                .padding(.horizontal, 8)
                .padding(.top, 20)
                .padding(.bottom, 4)
                .plainDeckRow()
                ForEach(section.cards) { card in cardRow(card, showsDue: section.title != "Due now") }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, Theme.isPhone ? 52 : 32, for: .scrollContent)
        .onScrollGeometryChange(for: Bool.self) {
            $0.contentOffset.y + $0.contentInsets.top > 8
        } action: { _, scrolled in
            isScrolled = scrolled
        }
        .contentMargins(.horizontal, Theme.pageMargin - 8, for: .scrollContent)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
        .accessibilityIdentifier("deck")
    }

    private func header(due: Int, total: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            LargeTitle(
                "Flashcards",
                subtitle: total == 0 ? nil : due == 0 ? "Nothing due, \(total) in all" : "\(due) due, \(total) in all")
            if due > 0 {
                Button {
                    model.startReview(scope: .due)
                } label: {
                    Text("Review")
                    #if os(macOS)
                        Kbd("⌘R", variant: .onPrimary)
                    #endif
                }
                .buttonStyle(.kit(.primary, Theme.isPhone ? .lg : .md))
                .fixedSize()
                .accessibilityIdentifier("deck-review")
            }
        }
        .padding(.horizontal, 8)
    }

    private func cardRow(_ card: Card, showsDue: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                MarkdownInline(text: card.front)
                    .textStyle(.body)
                    .foregroundStyle(Theme.foreground)
                    .lineLimit(Theme.isPhone ? 2 : 1)
                Text(itemTitle(card))
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsDue || card.state == .new {
                Text(dueText(card))
                    .textStyle(.small)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
            }
        }
        .padding(.horizontal, 8)
        // Question and source read as a pair: 2pt between them, 12pt between pairs.
        .padding(.vertical, Theme.isPhone ? 0 : 6)
        .frame(minHeight: Theme.isPhone ? 56 : 0)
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
            if let id = card.itemId {
                Button {
                    model.startReview(scope: .item(id), cram: true)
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

    private func itemTitle(_ card: Card) -> String {
        card.itemId.flatMap { id in model.library?.items.first { $0.id == id }?.displayTitle } ?? ""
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
