import DesignKit
import ReadingCore
import SwiftUI

/// The item menu, shared by the toolbar button, the iPhone's round button
/// and the context menu on rows: one vocabulary of actions everywhere.
struct ItemMenuContent: View {
    let model: AppModel
    let item: Item
    /// On iPhone the item view asks before deleting; rows, and everything on
    /// the Mac (where ⌘Z undoes), delete at once.
    var confirmsDelete = Theme.isPhone
    /// The list whose rows this one is among, to take it out of.
    var inList: Item?

    var body: some View {
        if item.isList {
            ListMenuContent(model: model, list: item, confirmsDelete: confirmsDelete || Theme.isPhone)
        } else {
            itemContent
        }
    }

    @ViewBuilder
    private var itemContent: some View {
        Button {
            model.chatWithClaude(item)
        } label: {
            MenuLabel("Chat with Claude", .claude, iconTint: Theme.claude)
        }
        // Not in a review's notes: a review of just these would end that one.
        if model.cardCount(for: item.id) > 0, !model.isInReviewNotes {
            Button {
                model.startReview(scope: .item(item.id), cram: true)
            } label: {
                MenuLabel("Review this item's cards", .cards)
            }
        }
        #if os(macOS)
            Button {
                model.core.windows.open(.item(item.id))
            } label: {
                MenuLabel("Open in new window", .appWindow)
            }
        #endif
        Divider()
        Button {
            model.chooseLists(for: item.id)
        } label: {
            MenuLabel("Lists", .listCheck)
        }
        if let inList {
            Button {
                model.toggle(item.id, inList: inList.id)
            } label: {
                MenuLabel("Remove from \(inList.displayTitle)", .circleMinus)
            }
        }
        Divider()
        ItemMenuItems(
            item: ItemMenuState(
                read: item.read, starred: item.starred, hiddenFromReview: item.hiddenFromReview, url: item.url,
                openTabIn: openTabIn),
            onToggleRead: { model.toggleRead(item.id) }, onToggleStar: { model.toggleStar(item.id) },
            onToggleHidden: { model.toggleHidden(item.id) },
            onDelete: { if confirmsDelete { model.deleteRequest = item.id } else { model.delete(item.id) } },
            onOpenLink: { model.openLink(item) }, onCopyLink: { model.copyLink(item) },
            onEditLink: { model.editLink(item.id) })
    }

    private var openTabIn: String? {
        #if os(macOS)
            model.openTab(for: item)?.browser.name
        #else
            nil
        #endif
    }
}

/// What a long press on a row previews: title, domain, the first lines of
/// the notes and the card count.
struct ItemPreview: View {
    let item: Item
    let cardCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.displayTitle)
                .textStyle(.title, .semibold)
                .foregroundStyle(Theme.foreground)
                .lineLimit(3)
            if let domain = item.domain {
                HStack(spacing: 6) {
                    Favicon(url: item.url, storedFaviconURL: item.faviconUrl, size: 16)
                    Text(domain).textStyle(.small).foregroundStyle(Theme.mutedForeground)
                }
            }
            if let lines = notesExcerpt {
                Text(lines)
                    .textStyle(.body)
                    .foregroundStyle(Theme.foreground.opacity(0.8))
                    .lineLimit(6)
            }
            if cardCount > 0 {
                Text(cardCount == 1 ? "1 flashcard" : "\(cardCount) flashcards")
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
            }
        }
        .padding(20)
        .frame(width: 300, alignment: .leading)
        .background(Theme.background)
    }

    /// The notes without card blocks and markdown markers, a few lines.
    private var notesExcerpt: String? {
        guard let notes = item.notes else { return nil }
        var lines: [String] = []
        var inFence = false
        for line in notes.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("```") {
                inFence.toggle()
                continue
            }
            guard !inFence else { continue }
            lines.append(String(line).trimmingCharacters(in: CharacterSet(charactersIn: "#>-*[] ")))
            if lines.count == 6 { break }
        }
        let text = lines.filter { !$0.isEmpty }.joined(separator: "\n")
        return text.isEmpty ? nil : text
    }
}
