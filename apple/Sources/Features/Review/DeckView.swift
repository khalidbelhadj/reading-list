import DesignKit
import ReadingCore
import SwiftUI

/// Every card grouped by item, with when each is next due. Review starts
/// from here; swiping a card away (or its context menu) removes its block
/// from the notes, with Undo.
struct DeckView: View {
    let model: AppModel

    private struct Group: Identifiable {
        let item: Item
        let cards: [Card]
        var id: String { item.id }
    }

    private var groups: [Group] {
        guard let library = model.library else { return [] }
        let byItem = Dictionary(grouping: library.cards.compactMap { card in card.itemId.map { ($0, card) } }, by: \.0)
        return library.items.compactMap { item in
            byItem[item.id].map { Group(item: item, cards: $0.map(\.1).sorted { $0.due < $1.due }) }
        }
        .sorted { $0.item.updatedAt > $1.item.updatedAt }
    }

    var body: some View {
        let due = model.dueCount
        let total = model.library?.cards.count ?? 0
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 4) {
                LargeTitle("Flashcards", subtitle: total == 0 ? nil : "\(due) due, \(total) in all")
                    .padding(.bottom, 12)
                if total == 0 {
                    EmptyState(
                        title: "No flashcards yet",
                        description: "Select text in your notes and choose Make flashcard.", alignment: .start
                    )
                    .padding(.top, 8)
                } else {
                    actions(due: due)
                    ForEach(groups) { group in groupView(group) }
                }
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, Theme.isPhone ? 72 : 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
    }

    private func actions(due: Int) -> some View {
        HStack(spacing: 8) {
            Button {
                model.startReview(scope: .due)
            } label: {
                Text(due > 0 ? "Review \(due) due" : "Nothing due")
                #if os(macOS)
                    Kbd("⌘R", variant: due > 0 ? .onPrimary : .neutral)
                #endif
            }
            .buttonStyle(.kit(due > 0 ? .primary : .secondary, Theme.isPhone ? .lg : .md))
            .disabled(due == 0)
        }
        .padding(.bottom, 16)
    }

    private func groupView(_ group: Group) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                model.openItem(group.item.id)
            } label: {
                Text(group.item.displayTitle)
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ForEach(group.cards) { card in
                cardRow(card, item: group.item)
            }
        }
        .padding(.top, 8)
    }

    private func cardRow(_ card: Card, item: Item) -> some View {
        HStack(spacing: 12) {
            MarkdownInline(text: card.front)
                .textStyle(.body)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(dueText(card))
                .textStyle(.small)
                .monospacedDigit()
                .foregroundStyle(isDue(card) ? Theme.primary : Theme.mutedForeground)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: Theme.isPhone ? 48 : 30)
        .background(Theme.fg(0.04), in: Theme.controlShape)
        .contentShape(Theme.controlShape)
        .onTapGesture { model.openItem(item.id) }
        .contextMenu {
            Button {
                model.startReview(scope: .item(item.id), cram: true)
            } label: {
                MenuLabel("Review this item's cards", .cards)
            }
            Button(role: .destructive) {
                model.deleteCard(card)
            } label: {
                MenuLabel("Delete card", .trash, destructive: true)
            }
        }
        .padding(.bottom, 2)
    }

    private func isDue(_ card: Card) -> Bool { ReviewQueue.isDue(card, now: Date()) }

    private func dueText(_ card: Card) -> String {
        if card.state == .new { return "New" }
        let seconds = card.due.timeIntervalSinceNow
        return seconds <= 0 ? "Due" : "in " + ReviewModel.label(seconds)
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
        Notifier.shared.notify(
            NotifyOptions(
                title: "Card deleted",
                actions: [NotifyAction(label: "Undo", primary: true) { library.setNotes(itemId, notes) }], duration: 6))
    }
}
