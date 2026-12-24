import Foundation
import GRDB
import OSLog

/// Which items a list widget shows.
public enum ItemSource: String, Sendable, CaseIterable {
    case recent, starred, unread
}

/// The review numbers a widget draws: how many cards are due, how many were
/// rated today, the card that would come up next.
public struct ReviewSummary: Equatable, Sendable {
    public var dueCount: Int
    public var reviewedToday: Int
    public var nextCard: Card?
    /// The title of the next card's item, for the line beneath its front.
    public var nextCardItemTitle: String?
    /// When the soonest card that is not due yet becomes due.
    public var nextDueAt: Date?

    public init(
        dueCount: Int = 0, reviewedToday: Int = 0, nextCard: Card? = nil, nextCardItemTitle: String? = nil,
        nextDueAt: Date? = nil
    ) {
        self.dueCount = dueCount
        self.reviewedToday = reviewedToday
        self.nextCard = nextCard
        self.nextCardItemTitle = nextCardItemTitle
        self.nextDueAt = nextDueAt
    }

    /// Rated today as a share of today's whole run (rated plus still due).
    public var progress: Double {
        let total = reviewedToday + dueCount
        return total == 0 ? 0 : Double(reviewedToday) / Double(total)
    }
}

/// Read-only access to the signed-in user's local database, for widgets and
/// intents running outside the app. It never writes, so it cannot disturb
/// the app (writes go through `Library.openLocal`).
public struct LibraryReader: Sendable {
    let store: LocalStore
    private static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "reader")

    init(store: LocalStore) {
        self.store = store
    }

    /// The current user's database, or nil when nobody has signed in on
    /// this device or the file is not there yet.
    public static func open(state: SharedState = .app) -> LibraryReader? {
        guard let userId = state.currentUserId, let store = LocalStore(readingUserId: userId) else { return nil }
        return LibraryReader(store: store)
    }

    public static func open(path: String) -> LibraryReader? {
        LocalStore(readingPath: path).map(LibraryReader.init)
    }

    public func reviewSummary(now: Date = Date(), calendar: Calendar = .current) -> ReviewSummary {
        guard let items = read({ try store.items() }), let cards = read({ try store.cards() }) else {
            return ReviewSummary()
        }
        let queue = ReviewQueue(scope: .due, cards: cards, items: items, now: now)
        let startOfDay = calendar.startOfDay(for: now)
        let hidden = Set(items.filter(\.hiddenFromReview).map(\.id))
        let titles = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.displayTitle) })
        let upcoming = cards.filter {
            $0.state != .new && $0.due > now && !($0.itemId.map(hidden.contains) ?? false)
        }
        return ReviewSummary(
            dueCount: queue.cards.count,
            reviewedToday: cards.filter { ($0.lastReviewedAt ?? .distantPast) >= startOfDay }.count,
            nextCard: queue.cards.first,
            nextCardItemTitle: queue.cards.first?.itemId.flatMap { titles[$0] },
            nextDueAt: upcoming.map(\.due).min())
    }

    public func items(_ source: ItemSource, limit: Int) -> [Item] {
        guard let all = read({ try store.items() })?.filter({ !$0.isList }) else { return [] }
        let matching =
            switch source {
            case .recent: all
            case .starred: all.filter(\.starred)
            case .unread: all.filter { !$0.read }
            }
        return Array(matching.prefix(limit))
    }

    public func item(_ id: String) -> Item? {
        read { try store.item(id) } ?? nil
    }

    public func items(ids: [String]) -> [Item] {
        ids.compactMap(item)
    }

    /// Items matching a typed query (titles, links, notes and card text), in
    /// the order the app's search would give them, each item once.
    public func searchItems(_ query: String, limit: Int = 20) -> [Item] {
        guard let results = read({ try store.search(query, limit: limit * 3) }) else { return [] }
        var seen = Set<String>()
        let ids = results.compactMap(\.itemId).filter { seen.insert($0).inserted }
        return Array(items(ids: ids).filter { !$0.isList }.prefix(limit))
    }

    private func read<T>(_ body: () throws -> T) -> T? {
        do { return try body() } catch {
            Self.logger.error("read failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
