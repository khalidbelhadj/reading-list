import SwiftUI

/// Star and Mark read, shown at the end of a list row while the pointer is
/// on it, so the two most common changes need no menu. The star keeps its
/// gold when the item is starred; read offers the opposite of the item's state, as the item menu does.
public struct RowQuickActions: View {
    let starred: Bool
    let read: Bool
    let onStar: () -> Void
    let onRead: () -> Void

    public init(starred: Bool, read: Bool, onStar: @escaping () -> Void, onRead: @escaping () -> Void) {
        self.starred = starred
        self.read = read
        self.onStar = onStar
        self.onRead = onRead
    }

    private static let buttonSize: CGFloat = 20
    /// How much of a row's end the actions cover.
    public static let width: CGFloat = buttonSize * 2

    public var body: some View {
        HStack(spacing: 0) {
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
