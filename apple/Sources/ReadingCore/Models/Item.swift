import Foundation
import GRDB

/// A saved link with its notes. `baseNotes` and `baseUpdatedAt` are the
/// sync base: the notes and `updatedAt` as the server last confirmed them,
/// the common ancestor when a stale local edit has to be merged.
public struct Item: Identifiable, Hashable, Codable, Sendable, FetchableRecord, PersistableRecord {
    public let id: String
    public var title: String
    public var url: String
    public var faviconUrl: String?
    public var notes: String?
    public var starred: Bool
    public var read: Bool
    public var readAt: Date?
    public var hiddenFromReview: Bool
    public var createdAt: Date
    public var updatedAt: Date
    public var baseNotes: String?
    /// The server's `updatedAt` exactly as it sent it (microseconds and all,
    /// since the server compares it for equality). Nil until the server has
    /// the item.
    public var baseUpdatedAt: String?

    public static let databaseTableName = "item"
    public static let databaseDateEncodingStrategy = DatabaseDateEncodingStrategy.custom { date in
        Timestamps.format(date)
    }
    public static let databaseDateDecodingStrategy = DatabaseDateDecodingStrategy.custom { value in
        String.fromDatabaseValue(value).flatMap(Timestamps.parse)
    }

    public init(
        id: String, title: String = "", url: String = "", faviconUrl: String? = nil, notes: String? = nil,
        starred: Bool = false, read: Bool = false, readAt: Date? = nil, hiddenFromReview: Bool = false,
        createdAt: Date, updatedAt: Date, baseNotes: String? = nil, baseUpdatedAt: String? = nil
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.faviconUrl = faviconUrl
        self.notes = notes
        self.starred = starred
        self.read = read
        self.readAt = readAt
        self.hiddenFromReview = hiddenFromReview
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.baseNotes = baseNotes
        self.baseUpdatedAt = baseUpdatedAt
    }

    /// The title, else the link's host (a saved link whose page title has not
    /// arrived yet), else "Untitled".
    public var displayTitle: String { title.isEmpty ? (domain ?? "Untitled") : title }

    /// A title nobody wrote: empty, the placeholder, or the link's host.
    public var hasPlaceholderTitle: Bool {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed.lowercased() == "untitled" || trimmed == url || trimmed == domain
    }

    /// The link's host without "www.", or nil when there is no link.
    public var domain: String? {
        guard let host = URL(string: url)?.host, !host.isEmpty else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// The item as the server just confirmed it: its notes become the sync
    /// base (`baseUpdatedAt` came with it from the wire).
    func confirmed() -> Item {
        var copy = self
        copy.baseNotes = notes
        return copy
    }
}

/// The editable fields of an item; nil leaves a field alone. Only changed
/// fields are sent, so two devices changing different fields merge.
public struct ItemPatch: Codable, Sendable, Equatable {
    public var title: String?
    public var url: String?
    public var notes: String?
    public var starred: Bool?
    public var read: Bool?
    public var hiddenFromReview: Bool?
    /// Ask the server for the new url's page title (while the item's own
    /// title is still a placeholder). Not applied locally.
    public var refreshTitle: Bool?
    /// The server's `updatedAt` the notes edit was made against; sent with
    /// notes so the server can tell a stale edit. Set by the outbox, not by
    /// callers.
    public var baseUpdatedAt: String?

    public init(
        title: String? = nil, url: String? = nil, notes: String? = nil, starred: Bool? = nil, read: Bool? = nil,
        hiddenFromReview: Bool? = nil, refreshTitle: Bool? = nil, baseUpdatedAt: String? = nil
    ) {
        self.title = title
        self.url = url
        self.notes = notes
        self.starred = starred
        self.read = read
        self.hiddenFromReview = hiddenFromReview
        self.refreshTitle = refreshTitle
        self.baseUpdatedAt = baseUpdatedAt
    }

    public var isEmpty: Bool {
        title == nil && url == nil && notes == nil && starred == nil && read == nil && hiddenFromReview == nil
    }

    /// Text fields ride a debounce; flags go out at once.
    public var isTextOnly: Bool { starred == nil && read == nil && hiddenFromReview == nil }

    /// Two patches in order: the later value wins for every field it sets.
    /// The base stays the earlier one, since it is what the first edit
    /// started from.
    func merged(with next: ItemPatch) -> ItemPatch {
        ItemPatch(
            title: next.title ?? title, url: next.url ?? url, notes: next.notes ?? notes,
            starred: next.starred ?? starred, read: next.read ?? read,
            hiddenFromReview: next.hiddenFromReview ?? hiddenFromReview,
            refreshTitle: next.refreshTitle ?? refreshTitle,
            baseUpdatedAt: baseUpdatedAt ?? next.baseUpdatedAt
        )
    }

    func apply(to item: inout Item, now: Date) {
        if let title { item.title = title }
        if let url, url != item.url {
            // The stored favicon was the old site's; the new one comes from its host.
            item.url = url
            item.faviconUrl = nil
        }
        if let notes { item.notes = notes }
        if let starred { item.starred = starred }
        if let read {
            item.read = read
            item.readAt = read ? now : nil
        }
        if let hiddenFromReview { item.hiddenFromReview = hiddenFromReview }
        item.updatedAt = now
    }
}
