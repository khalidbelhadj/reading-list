import DesignKit
import SwiftUI

/// Every command of the app. Add an action here and the menu bar, the
/// command palette and the shortcuts page pick it up.
@MainActor
public enum AppCommands {
    static let hasItem: @MainActor (AppModel) -> Bool = { $0.currentItem != nil }
    /// An item that is not a list: it has a link, a star and a read state.
    static let hasPlainItem: @MainActor (AppModel) -> Bool = { $0.currentItem?.isList == false }
    /// The chosen rows, or the open item.
    static let hasPlainItems: @MainActor (AppModel) -> Bool = {
        !$0.commandItems.isEmpty && $0.commandItems.allSatisfy { !$0.isList }
    }
    static let hasItems: @MainActor (AppModel) -> Bool = { !$0.commandItems.isEmpty }
    static let hasList: @MainActor (AppModel) -> Bool = { $0.currentItem?.isList == true }
    static let inReview: @MainActor (AppModel) -> Bool = { $0.review != nil && $0.destination == .review }
    static let ready: @MainActor (AppModel) -> Bool = { $0.phase == .ready }

    public static let all: [Command] = items + lists + navigation + review + view + app + updates + notes

    public static func commands(in group: CommandCategory) -> [Command] { all.filter { $0.group == group } }

    private static let items: [Command] = [
        Command(
            id: "new-item", title: "New item", shortcut: .init("n"), group: .item, icon: .circlePlus,
            isAvailable: ready, run: { $0.createNote() }),
        Command(
            id: "toggle-star", title: "Star or unstar", shortcut: .init("s", [.command, .shift]),
            group: .item, icon: .star, isAvailable: hasPlainItems,
            run: { model in model.toggle(.starred, of: model.commandItems.map(\.id)) }),
        Command(
            id: "toggle-read", title: "Mark as read or unread",
            shortcut: .init("m", [.command, .shift]),
            group: .item, icon: .circleCheck, isAvailable: hasPlainItems,
            run: { model in model.toggle(.read, of: model.commandItems.map(\.id)) }),
        Command(
            id: "toggle-hidden", title: "Hide from or show in review", group: .item, icon: .eyeOff,
            isAvailable: hasItems,
            run: { model in model.toggle(.hiddenFromReview, of: model.commandItems.map(\.id)) }),
        Command(
            id: "open-link", title: "Open link in browser", shortcut: .init("o", [.command, .shift]),
            group: .item, icon: .externalLink, isAvailable: hasPlainItem,
            run: { model in model.currentItem.map { model.openLink($0) } }),
        Command(
            id: "copy-link", title: "Copy link", shortcut: .init("c", [.command, .shift]), group: .item,
            icon: .copy, isAvailable: hasPlainItem, run: { model in model.currentItem.map { model.copyLink($0) } }),
        Command(
            id: "edit-link", title: "Add or edit link", shortcut: .init("l"), group: .item, icon: .link,
            isAvailable: hasPlainItem, run: { model in model.currentItem.map { model.editLink($0.id) } }),
        Command(
            id: "chat-with-claude", title: "Chat with Claude",
            shortcut: .init("l", [.command, .shift]),
            group: .item, icon: .claude, isAvailable: hasItem,
            run: { model in model.currentItem.map { model.chatWithClaude($0) } }),
        Command(
            id: "delete-item", title: "Delete item", shortcut: .init(.delete, .command), group: .item,
            icon: .trash, isAvailable: hasItems,
            run: { model in
                #if os(macOS)
                    if Platform.handOverDeleteToText() { return }
                #endif
                if model.selection.isEmpty {
                    model.deleteRequest = model.currentItem?.id
                } else {
                    model.selectionDeleteRow = model.selection.focus?.id
                }
            }),
    ]

    private static let lists: [Command] = [
        Command(
            id: "add-to-list", title: "Add to list", shortcut: .init("a", [.command, .shift]), group: .item,
            icon: .listCheck, isAvailable: hasPlainItems,
            run: { model in model.chooseLists(for: model.commandItems.map(\.id)) }),
        Command(
            id: "new-list", title: "New list", group: .item, icon: .plus, isAvailable: ready,
            run: { $0.newList() }),
        Command(
            id: "move-list-up", title: "Move list up", group: .item, icon: .chevronUp, isAvailable: hasList,
            run: { model in model.currentItem.map { model.moveList($0.id, by: -1) } }),
        Command(
            id: "move-list-down", title: "Move list down", group: .item, icon: .chevronDown, isAvailable: hasList,
            run: { model in model.currentItem.map { model.moveList($0.id, by: 1) } }),
    ]

    private static let navigation: [Command] = [
        Command(
            id: "go-to-item", title: "Go to item", shortcut: .init("k"), group: .navigate,
            icon: .search, isAvailable: ready, run: { $0.palette = PaletteRequest(mode: .items) }),
        Command(
            id: "command-palette", title: "Show all commands",
            shortcut: .init("p", [.command, .shift]),
            group: .navigate, icon: .code, isAvailable: ready, run: { $0.palette = PaletteRequest(mode: .commands) }),
        Command(
            id: "search-notes", title: "Search notes and cards",
            shortcut: .init("f", [.command, .shift]), group: .navigate, icon: .zoomIn,
            isAvailable: ready, run: { $0.palette = PaletteRequest(mode: .search) }),
        Command(
            id: "search", title: "Filter the sidebar", shortcut: .init("f"), group: .navigate,
            icon: .list, isAvailable: ready, run: { $0.focusSearch() }),
        Command(
            id: "back", title: "Back", shortcut: .init("["), group: .navigate, icon: .arrowBackUp,
            isAvailable: { $0.canGoBack }, run: { $0.goBack() }),
        Command(
            id: "forward", title: "Forward", shortcut: .init("]"), group: .navigate,
            icon: .arrowForwardUp, isAvailable: { $0.canGoForward }, run: { $0.goForward() }),
        Command(
            id: "all-items", title: "All items", group: .navigate, icon: .list, isAvailable: ready,
            run: { $0.showAllItems() }),
        Command(
            id: "flashcards", title: "Flashcards", shortcut: .init("d", [.command, .shift]),
            group: .navigate, icon: .cards, isAvailable: ready, run: { $0.showDeck() }),
    ]

    private static let review: [Command] = [
        Command(
            id: "review", title: "Start review", shortcut: .init("r"), group: .review, icon: .cards,
            isAvailable: ready, run: { $0.startReview(scope: .due) }),
        Command(
            id: "review-item", title: "Review this item's or list's cards",
            shortcut: .init("r", [.command, .shift]), group: .review, icon: .cards,
            isAvailable: { model in
                !model.isInReviewNotes && (model.currentItem.map { model.cardCount(shownFor: $0) > 0 } ?? false)
            },
            run: { model in model.currentItem.map { model.reviewCards(of: $0) } }),
        Command(
            id: "review-notes", title: "Show the card in its notes, or go back", shortcut: .init("o"),
            group: .review, icon: .fileText, isAvailable: { inReview($0) && !Theme.isPhone },
            run: { $0.review?.toggleNotes() }),
        Command(
            id: "review-undo", title: "Undo last rating", shortcut: .init("z"), group: .review,
            icon: .arrowBackUp,
            // In the notes, ⌘Z is the editor's.
            isAvailable: { inReview($0) && $0.review?.canUndo == true && !$0.isInReviewNotes },
            run: { $0.review?.undo() }),
        Command(
            id: "review-end", title: "Leave review", group: .review, isAvailable: inReview, run: { $0.askToEndReview() }
        ),
    ]

    private static let view: [Command] =
        [
            Command(
                id: "toggle-sidebar", title: "Toggle sidebar", shortcut: .init("s", [.command, .option]),
                group: .view, icon: .layoutSidebar, isAvailable: ready, run: { $0.isSidebarVisible.toggle() })
        ] + windows

    #if os(macOS)
        private static let windows: [Command] = [
            Command(
                id: "new-window", title: "Open in new window", shortcut: .init("n", [.command, .option]),
                group: .view, icon: .appWindow, isAvailable: ready, run: { $0.openCurrentPageInNewWindow() })
        ]
    #else
        private static let windows: [Command] = []
    #endif

    private static let app: [Command] = [
        Command(
            id: "sync-now", title: "Sync now", group: .app, icon: .loader2, isAvailable: ready,
            run: { model in Task { await model.library?.syncNow() } }),
        Command(
            id: "settings", title: "Settings", shortcut: .init(","), group: .app, icon: .settings,
            isAvailable: ready, run: { $0.openSettings() }),
        Command(
            id: "connections", title: "Connect Claude and Chrome", group: .app, icon: .link, isAvailable: ready,
            run: { $0.openSettings(.connections) }),
        Command(
            id: "shortcuts", title: "Keyboard shortcuts", group: .app, icon: .code, isAvailable: ready,
            run: { $0.openSettings(.shortcuts) }),
        Command(
            id: "sign-out", title: "Sign out", group: .app, icon: .logout, isAvailable: ready,
            run: { $0.openSettings(.account) }),
    ]

    #if os(macOS)
        private static let updates: [Command] = [
            Command(
                id: "check-for-updates", title: "Check for updates", group: .app, icon: .download,
                isAvailable: { $0.phase == .ready && $0.updater.isEnabled },
                run: { model in
                    model.openSettings(.general)
                    Task { await model.updater.check() }
                })
        ]
    #else
        private static let updates: [Command] = []
    #endif
}
