import SwiftUI

/// What the item menu needs to know about its item.
public struct ItemMenuState: Sendable {
    public var read = false
    public var starred = false
    public var hiddenFromReview = false
    public var url = ""
    /// The browser that has the link open, when one does: opening the link goes to that tab.
    public var openTabIn: String?

    public init(
        read: Bool = false, starred: Bool = false, hiddenFromReview: Bool = false, url: String = "",
        openTabIn: String? = nil
    ) {
        self.read = read
        self.starred = starred
        self.hiddenFromReview = hiddenFromReview
        self.url = url
        self.openTabIn = openTabIn
    }
}

/// The menu's items, shared by the context menu on rows (right-click or long
/// press) and the dropdown in the item view: one vocabulary of actions
/// everywhere. Use inside `.contextMenu { }` or `Menu { }`. Presentation
/// only; callers own the mutations.
public struct ItemMenuItems: View {
    let item: ItemMenuState
    var onToggleRead: () -> Void
    var onToggleStar: () -> Void
    var onToggleHidden: () -> Void
    var onDelete: () -> Void
    var onOpenLink: () -> Void
    var onCopyLink: () -> Void
    var onEditLink: () -> Void

    public init(
        item: ItemMenuState, onToggleRead: @escaping () -> Void = {}, onToggleStar: @escaping () -> Void = {},
        onToggleHidden: @escaping () -> Void = {}, onDelete: @escaping () -> Void = {},
        onOpenLink: @escaping () -> Void = {}, onCopyLink: @escaping () -> Void = {},
        onEditLink: @escaping () -> Void = {}
    ) {
        self.item = item
        self.onToggleRead = onToggleRead
        self.onToggleStar = onToggleStar
        self.onToggleHidden = onToggleHidden
        self.onDelete = onDelete
        self.onOpenLink = onOpenLink
        self.onCopyLink = onCopyLink
        self.onEditLink = onEditLink
    }

    public var body: some View {
        Button(action: onOpenLink) {
            if let browser = item.openTabIn {
                MenuLabel("Go to \(browser) tab", .appWindow)
            } else {
                MenuLabel("Open link", .externalLink)
            }
        }
        .disabled(item.url.isEmpty)
        Button(action: onCopyLink) { MenuLabel("Copy link", .copy) }
            .disabled(item.url.isEmpty)
        Button(action: onEditLink) { MenuLabel(item.url.isEmpty ? "Add link" : "Edit link", .link) }
        Divider()
        Button(action: onToggleStar) {
            MenuLabel(item.starred ? "Unstar" : "Star", item.starred ? .starOff : .star, iconTint: Theme.starred)
        }
        Button(action: onToggleRead) {
            MenuLabel(item.read ? "Mark as unread" : "Mark as read", item.read ? .circleMinus : .circleCheck)
        }
        Button(action: onToggleHidden) {
            MenuLabel(
                item.hiddenFromReview ? "Show in review" : "Hide from review",
                item.hiddenFromReview ? .cardsFilled : .cards)
        }
        Divider()
        Button(role: .destructive, action: onDelete) { MenuLabel("Delete", .trash, destructive: true) }
    }
}
