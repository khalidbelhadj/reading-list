import Foundation

/// The page a window opens on. The id makes every request its own window:
/// a window moves on to other pages, so one that opened on an item cannot
/// stand for that item later.
public struct WindowPage: Codable, Hashable, Sendable {
    public enum Content: Codable, Hashable, Sendable {
        case item(String)
        case items
        case deck
        case dueReview
        case itemReview(String, cram: Bool)
    }

    public let id: UUID
    public let content: Content

    init(_ content: Content) {
        id = UUID()
        self.content = content
    }
}

extension AppModel {
    func show(_ page: WindowPage.Content) {
        switch page {
        case .item(let id): openItem(id)
        case .items: showAllItems()
        case .deck: showDeck()
        case .dueReview: startReview(scope: .due)
        case .itemReview(let id, let cram): startReview(scope: .item(id), cram: cram)
        }
    }

    /// Goes to a page a click asked for: in this window, or with ⌘ held in a new one. In the sidebar and
    /// All items a ⌘-click on an item chooses it instead (`chooses`).
    func follow(_ page: WindowPage.Content) {
        #if os(macOS)
            if Platform.isCommandClick {
                core.windows.open(page)
                return
            }
        #endif
        show(page)
    }

    #if os(macOS)
        /// "Open in new window": the page this window is on.
        func openCurrentPageInNewWindow() {
            if let id = currentItem?.id { return core.windows.open(.item(id)) }
            core.windows.open(destination == .items ? .items : .deck)
        }

        /// Opening a window is an action only a view has: the shell hands it over.
        public func attach(to openWindow: @escaping (WindowPage) -> Void) { core.windows.openWindow = openWindow }
    #endif
}
