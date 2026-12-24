import SwiftUI

/// The swipe actions on an item row (iPhone, and trackpad swipes on
/// the Mac): star in gold, lists, read, delete. Use as the label of a
/// `Button` in `.swipeActions`, tinted with `kind.tint`:
///
///     Button { } label: { SwipeLabel(.star(isStarred: false)) }.tint(SwipeKind.star(isStarred: false).tint)
public enum SwipeKind: Sendable {
    case star(isStarred: Bool)
    case read(isRead: Bool)
    case delete
    case lists

    public var title: String {
        switch self {
        case .star(let isStarred): isStarred ? "Unstar" : "Star"
        case .read(let isRead): isRead ? "Unread" : "Read"
        case .delete: "Delete"
        case .lists: "Lists"
        }
    }

    public var icon: TablerIcon {
        switch self {
        case .star(let isStarred): isStarred ? .starOff : .starFilled
        case .read(let isRead): isRead ? .circleMinus : .circleCheck
        case .delete: .trash
        case .lists: .listCheck
        }
    }

    public var tint: Color {
        switch self {
        case .star: Theme.starred
        case .read: Theme.link
        case .delete: Theme.destructive
        case .lists: Theme.primary
        }
    }
}

public struct SwipeLabel: View {
    let kind: SwipeKind
    @Environment(\.colorScheme) private var scheme

    public init(_ kind: SwipeKind) { self.kind = kind }

    public var body: some View {
        Label {
            Text(kind.title)
        } icon: {
            // Swipe actions paint a template image white on the tint.
            IconStore.menuImage(kind.icon, size: 20, scheme: scheme)
        }
    }
}
