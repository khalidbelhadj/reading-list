import SwiftUI

/// Every command of the app. Add an action here and the menu bar, and later
/// the palette and the shortcuts page, pick it up.
@MainActor
public enum AppCommands {
    private static let hasItem: @MainActor (AppModel) -> Bool = { $0.currentItem != nil }
    private static let inReview: @MainActor (AppModel) -> Bool = { $0.review != nil && $0.destination == .review }
    private static let ready: @MainActor (AppModel) -> Bool = { $0.phase == .ready }

    public static let all: [Command] = [
        Command(
            id: "new-item", title: "New item", shortcut: .init("n", display: "⌘N"), group: .item, isAvailable: ready,
            run: { $0.isCapturing = true }),
        Command(
            id: "toggle-star", title: "Star or unstar", shortcut: .init("s", [.command, .shift], display: "⌘⇧S"),
            group: .item, isAvailable: hasItem, run: { model in model.currentItem.map { model.toggleStar($0.id) } }),
        Command(
            id: "toggle-read", title: "Mark as read or unread",
            shortcut: .init("m", [.command, .shift], display: "⌘⇧M"),
            group: .item, isAvailable: hasItem, run: { model in model.currentItem.map { model.toggleRead($0.id) } }),
        Command(
            id: "toggle-hidden", title: "Hide from or show in review", group: .item, isAvailable: hasItem,
            run: { model in model.currentItem.map { model.toggleHidden($0.id) } }),
        Command(
            id: "open-link", title: "Open link", shortcut: .init("o", [.command, .shift], display: "⌘⇧O"), group: .item,
            isAvailable: hasItem, run: { model in model.currentItem.map { model.openLink($0) } }),
        Command(
            id: "copy-link", title: "Copy link", shortcut: .init("c", [.command, .shift], display: "⌘⇧C"), group: .item,
            isAvailable: hasItem, run: { model in model.currentItem.map { model.copyLink($0) } }),
        Command(
            id: "chat-with-claude", title: "Chat with Claude",
            shortcut: .init("l", [.command, .shift], display: "⌘⇧L"),
            group: .item, isAvailable: hasItem, run: { model in model.currentItem.map { model.chatWithClaude($0) } }),
        Command(
            id: "delete-item", title: "Delete item", shortcut: .init(.delete, .command, display: "⌘⌫"), group: .item,
            isAvailable: hasItem, run: { model in model.deleteRequest = model.currentItem?.id }),
        Command(
            id: "search", title: "Search", shortcut: .init("f", display: "⌘F"), group: .navigate, isAvailable: ready,
            run: { $0.focusSearch() }),
        Command(
            id: "back", title: "Back", shortcut: .init("[", display: "⌘["), group: .navigate,
            isAvailable: { $0.canGoBack }, run: { $0.goBack() }),
        Command(
            id: "forward", title: "Forward", shortcut: .init("]", display: "⌘]"), group: .navigate,
            isAvailable: { $0.canGoForward }, run: { $0.goForward() }),
        Command(
            id: "flashcards", title: "Flashcards", shortcut: .init("d", [.command, .shift], display: "⌘⇧D"),
            group: .navigate, isAvailable: ready, run: { $0.showDeck() }),
        Command(
            id: "review", title: "Start review", shortcut: .init("r", display: "⌘R"), group: .review,
            isAvailable: ready,
            run: { $0.startReview(scope: .due) }),
        Command(
            id: "review-item", title: "Review this item's cards",
            shortcut: .init("r", [.command, .shift], display: "⌘⇧R"),
            group: .review,
            isAvailable: { model in model.currentItem.map { model.cardCount(for: $0.id) > 0 } ?? false },
            run: { model in model.currentItem.map { model.startReview(scope: .item($0.id), cram: true) } }),
        Command(
            id: "review-notes", title: "Show notes beside the card", shortcut: .init("o", display: "⌘O"),
            group: .review,
            isAvailable: inReview, run: { $0.review?.showsNotes.toggle() }),
        Command(
            id: "review-undo", title: "Undo last rating", shortcut: .init("z", display: "⌘Z"), group: .review,
            isAvailable: { model in
                inReview(model) && model.review?.canUndo == true && model.review?.showsNotes == false
            },
            run: { $0.review?.undo() }),
        Command(
            id: "review-end", title: "Leave review", group: .review, isAvailable: inReview, run: { $0.endReview() }),
        Command(
            id: "settings", title: "Settings", shortcut: .init(",", display: "⌘,"), group: .app, isAvailable: ready,
            run: { $0.isShowingSettings = true }),
    ]

    public static func commands(in group: CommandCategory) -> [Command] { all.filter { $0.group == group } }
}
