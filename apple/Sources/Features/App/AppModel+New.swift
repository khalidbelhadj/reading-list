import DesignKit
import Foundation
import ReadingCore

/// Where the caret goes in an item that was just created.
public struct PendingFocus: Equatable, Sendable {
    public enum Field: Sendable { case title, notes }
    public let itemId: String
    public let field: Field
}

extension AppModel {
    /// "New note": an empty item at once, opened with the title focused. If it
    /// is left completely empty it is deleted again, so nothing litters the list.
    public func createNote() {
        guard let library else { return }
        let id = library.createItem(url: "")
        freshNoteId = id
        pendingFocus = PendingFocus(itemId: id, field: .title)
        Haptics.created()
        navigate(to: .item(id))
    }

    /// "Paste link": the item is saved at once with the link and opened with
    /// the caret in the notes. The title stays empty locally (shown as the
    /// host) so the server fetches the page's real title on sync, and a title
    /// typed meanwhile is a pending edit that goes out after the create.
    public func createFromLink(_ link: URL) {
        guard let library else { return }
        let id = library.createItem(url: link.absoluteString)
        pendingFocus = PendingFocus(itemId: id, field: .notes)
        Haptics.created()
        navigate(to: .item(id))
    }

    /// Called as the destination changes: a "New note" item or "New list" nobody wrote in is removed silently.
    func discardUntouchedNote(leaving previous: Destination) {
        guard case .item(let id) = previous, id == freshNoteId else { return }
        freshNoteId = nil
        #if os(macOS)
            // Open in another window as well: that one looks after it now.
            if let other = core.windows.models.first(where: { $0 !== self && $0.destination == previous }) {
                other.freshNoteId = id
                return
            }
        #endif
        guard let item = library?.item(id) else { return }
        let isEmpty =
            item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && item.url.isEmpty
            && (item.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && library?.listMembers[id] == nil
        guard isEmpty else { return }
        library?.delete(id)
        backStack.removeAll { $0 == previous }
        forwardStack.removeAll { $0 == previous }
    }
}
