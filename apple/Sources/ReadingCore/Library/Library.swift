import Foundation
import GRDB
import OSLog
import Observation

/// What screens read and call. Items, cards and settings are kept live from
/// the local database; every write changes the database and queues an
/// outbox operation in one transaction, then nudges sync. Nothing here
/// waits on the network.
@MainActor
@Observable
public final class Library {
    /// The items, without the lists: what every screen means by "items".
    public private(set) var items: [Item] = []
    /// The lists, in their order. A list is an item too, so `item(_:)` finds it.
    public private(set) var lists: [Item] = []
    /// The ids of the items in each list, by the list's id.
    public private(set) var listMembers: [String: Set<String>] = [:]
    public private(set) var cards: [Card] = []
    public private(set) var settings = Settings()
    public private(set) var syncState: SyncState = .idle
    /// False until the first pull after sign-in has landed: the one moment
    /// there is nothing local to show.
    public private(set) var hasCompletedFirstSync = false

    /// Things to tell the person: merges, duplicates, rejected changes. One
    /// consumer should iterate this.
    @ObservationIgnored public let notices: AsyncStream<Notice>
    @ObservationIgnored private let noticeContinuation: AsyncStream<Notice>.Continuation
    @ObservationIgnored let store: LocalStore
    /// Set for the app's own library: changes ask the system to rebuild the
    /// widgets (debounced). Off for previews, tests and intents.
    @ObservationIgnored var reloadsWidgets = false
    @ObservationIgnored var engine: SyncEngine?
    @ObservationIgnored let now: @Sendable () -> Date
    @ObservationIgnored private var cardCounts: [String: Int] = [:]
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "library")

    /// A library over a store, with no sync (previews, tests). The current
    /// contents are read at once, so there is never an empty first frame.
    public init(store: LocalStore, now: (@Sendable () -> Date)? = nil) {
        self.store = store
        self.now = now ?? { Timestamps.rounded(Date()) }
        (notices, noticeContinuation) = AsyncStream.makeStream()
        reload()
        hasCompletedFirstSync = (try? store.meta("lastPullAt")) != nil
        observe()
    }

    func attach(_ engine: SyncEngine) {
        self.engine = engine
    }

    /// Stops following the database and the server.
    public func stop() {
        observers.forEach { $0.cancel() }
        observers = []
        noticeContinuation.finish()
        if let engine { Task { await engine.stop() } }
    }

    /// An item or a list by its id.
    public func item(_ id: String) -> Item? {
        items.first { $0.id == id } ?? lists.first { $0.id == id }
    }

    /// Items and lists together: everything with notes and cards.
    public var itemsAndLists: [Item] { items + lists }

    /// The lists an item is in, in their order.
    public func lists(of itemId: String) -> [Item] {
        lists.filter { listMembers[$0.id]?.contains(itemId) == true }
    }

    public func cardCount(for itemId: String) -> Int { cardCounts[itemId] ?? 0 }

    public func search(_ query: String) -> [SearchResult] {
        do { return try store.search(query) } catch {
            Self.logger.error("search failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// Pull and push now (the app came to the foreground, pull to refresh).
    public func syncNow() async {
        // Widgets and intents write to the same file from other processes,
        // which the observation cannot see.
        reload()
        await engine?.syncNow()
    }

    // MARK: Following the database and sync

    func receive(state: SyncState) {
        syncState = state
        if state == .idle, !hasCompletedFirstSync {
            hasCompletedFirstSync = (try? store.meta("lastPullAt")) != nil
        }
    }

    func receive(notice: Notice) {
        noticeContinuation.yield(notice)
    }

    func reload() {
        assign(entries: (try? store.items()) ?? [])
        assign(memberships: (try? store.memberships()) ?? [])
        assign(cards: (try? store.cards()) ?? [])
        assign(settings: (try? store.settings()) ?? Settings())
    }

    /// True when something changed.
    @discardableResult
    private func assign(entries: [Item]) -> Bool {
        let newItems = entries.filter { !$0.isList }
        let newLists = entries.filter(\.isList).sorted(by: ListOrder.precedes)
        let changed = newItems != items || newLists != lists
        if newItems != items { items = newItems }
        if newLists != lists { lists = newLists }
        return changed
    }

    private func assign(memberships: [ListMembership]) {
        let members = Dictionary(grouping: memberships, by: \.listId).mapValues { Set($0.map(\.itemId)) }
        if members != listMembers { listMembers = members }
    }

    private func assign(cards newCards: [Card]) {
        guard newCards != cards else { return }
        cards = newCards
        cardCounts = Dictionary(grouping: newCards.compactMap(\.itemId), by: { $0 }).mapValues(\.count)
    }

    private func assign(settings newSettings: Settings) {
        if newSettings != settings { settings = newSettings }
    }

    private func observe() {
        let writer = store.writer
        observers.append(
            Task { [weak self] in
                let values = ValueObservation.tracking { try LocalStore.fetchItems($0) }.values(in: writer)
                do {
                    for try await value in values {
                        guard let self else { return }
                        if assign(entries: value), reloadsWidgets { WidgetReload.request() }
                    }
                } catch { Self.logger.error("items observation ended: \(String(describing: error), privacy: .public)") }
            })
        observers.append(
            Task { [weak self] in
                let values = ValueObservation.tracking { try ListMembership.fetchAll($0) }.values(in: writer)
                do {
                    for try await value in values {
                        guard let self else { return }
                        assign(memberships: value)
                    }
                } catch { Self.logger.error("lists observation ended: \(String(describing: error), privacy: .public)") }
            })
        observers.append(
            Task { [weak self] in
                let values = ValueObservation.tracking { try Card.fetchAll($0) }.values(in: writer)
                do {
                    for try await value in values {
                        guard let self else { return }
                        assign(cards: value)
                        if reloadsWidgets { WidgetReload.request() }
                    }
                } catch { Self.logger.error("cards observation ended: \(String(describing: error), privacy: .public)") }
            })
        observers.append(
            Task { [weak self] in
                let values = ValueObservation.tracking { try LocalStore.fetchSettings($0) }.values(in: writer)
                do {
                    for try await value in values {
                        guard let self else { return }
                        assign(settings: value)
                    }
                } catch {
                    Self.logger.error("settings observation ended: \(String(describing: error), privacy: .public)")
                }
            })
    }

    // MARK: Writing

    /// One transaction for the change and its outbox entry, then the screens
    /// update and sync is nudged (after a pause for text, at once otherwise).
    func commit(debounced: Bool = false, _ body: (Database, Date) throws -> Void) {
        let timestamp = now()
        do {
            try store.transaction { try body($0, timestamp) }
        } catch {
            Self.logger.error("write failed: \(String(describing: error), privacy: .public)")
            receive(notice: .failure("Could not save that change."))
            return
        }
        reload()
        if let engine { Task { await engine.nudge(debounced: debounced) } }
    }
}
