import SwiftUI

/// Open link, Star and Mark read, shown at the end of a list row while the
/// pointer is on it, so the most common actions need no menu. Open link is
/// left out for an item with no link. The star keeps its gold when the item
/// is starred; read offers the opposite of the item's state, as the item menu does.
public struct RowQuickActions: View {
    let starred: Bool
    let read: Bool
    let onOpen: (() -> Void)?
    let onStar: () -> Void
    let onRead: () -> Void

    public init(
        starred: Bool, read: Bool, onOpen: (() -> Void)? = nil, onStar: @escaping () -> Void,
        onRead: @escaping () -> Void
    ) {
        self.starred = starred
        self.read = read
        self.onOpen = onOpen
        self.onStar = onStar
        self.onRead = onRead
    }

    private static let buttonSize: CGFloat = 20

    /// How much of a row's end the actions cover.
    public static func width(hasLink: Bool) -> CGFloat { buttonSize * (hasLink ? 3 : 2) }

    public var body: some View {
        HStack(spacing: 0) {
            if let onOpen {
                RoundIconButton(icon: .externalLink, label: "Open link", size: Self.buttonSize, action: onOpen)
            }
            RoundIconButton(
                icon: starred ? .starFilled : .star, label: starred ? "Unstar" : "Star", size: Self.buttonSize,
                tint: starred ? Theme.starred : nil, action: onStar)
            RoundIconButton(
                icon: read ? .circleMinus : .circleCheck, label: read ? "Mark as unread" : "Mark as read",
                size: Self.buttonSize,
                action: onRead)
        }
    }
}
