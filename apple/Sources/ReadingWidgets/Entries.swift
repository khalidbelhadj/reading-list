import Foundation
import ReadingCore
import WidgetKit

/// What the review widget draws at one moment. A nil summary means nobody is
/// signed in on this device.
public struct ReviewEntry: TimelineEntry {
    public let date: Date
    public let summary: ReviewSummary?
    /// The card's answer is showing (the person tapped Show answer).
    public let revealed: Bool

    public init(date: Date, summary: ReviewSummary?, revealed: Bool = false) {
        self.date = date
        self.summary = summary
        self.revealed = revealed
    }
}

/// One line of the reading list widget.
public struct ListRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let domain: String
    public let starred: Bool
    /// The favicon's bytes, fetched ahead (a widget cannot load images).
    public let favicon: Data?

    public init(id: String, title: String, domain: String, starred: Bool, favicon: Data? = nil) {
        self.id = id
        self.title = title
        self.domain = domain
        self.starred = starred
        self.favicon = favicon
    }
}

public struct ListEntry: TimelineEntry {
    public let date: Date
    /// Nil when nobody is signed in.
    public let rows: [ListRow]?
    public let source: ItemSource

    public init(date: Date, rows: [ListRow]?, source: ItemSource) {
        self.date = date
        self.rows = rows
        self.source = source
    }
}

public struct CaptureEntry: TimelineEntry {
    public let date: Date

    public init(date: Date = Date()) {
        self.date = date
    }
}

/// Words the views share.
enum Wording {
    static func cardsDue(_ count: Int) -> String { count == 1 ? "card due" : "cards due" }

    /// "in 3 hours", "tomorrow": when the next card is due, from `date`.
    static func relative(_ due: Date, from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: due, relativeTo: date)
    }

    static func nextCardLine(_ summary: ReviewSummary, from date: Date) -> String {
        guard let due = summary.nextDueAt else { return "Nothing scheduled" }
        return "Next card \(relative(due, from: date))"
    }
}
