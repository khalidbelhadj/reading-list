import DesignKit
import SwiftUI

/// What the notes need to know about other items to link to them. The editor has no library of its
/// own: the screen that shows it answers.
@MainActor
public struct NoteItemLinks {
    /// The items to offer for what has been typed, best first; the recent ones for nothing.
    let find: (String) -> [PaletteRow]
    /// Makes an item with this title and returns its id.
    let create: (String) -> String?
    /// What a link's item is now; nil when there is no such item.
    let target: (String) -> ItemLinkTarget?
    let open: (String) -> Void

    public init(
        find: @escaping (String) -> [PaletteRow], create: @escaping (String) -> String?,
        target: @escaping (String) -> ItemLinkTarget?, open: @escaping (String) -> Void
    ) {
        self.find = find
        self.create = create
        self.target = target
        self.open = open
    }
}

/// The item behind a link, as much of it as the link shows.
public struct ItemLinkTarget: Equatable, Sendable {
    /// Stands in for the link's words when it has none.
    let title: String
    let faviconURLs: [URL]
    /// A list's colour, shown as its dot instead of an icon.
    let dot: Color?

    public init(title: String, faviconURLs: [URL] = [], dot: Color? = nil) {
        self.title = title
        self.faviconURLs = faviconURLs
        self.dot = dot
    }
}
