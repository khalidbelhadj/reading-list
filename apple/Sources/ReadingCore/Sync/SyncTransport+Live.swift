import Foundation
import ReadingAPI

extension SyncTransport {
    /// The web app's HTTP API through the generated client.
    static func live(
        base: URL, accessToken: @escaping @Sendable () async throws -> String,
        refreshAuth: @escaping @Sendable () async throws -> Void, syncOrigin: String
    ) -> SyncTransport {
        let client = Client.readingList(base: base, accessToken: accessToken, syncOrigin: syncOrigin)
        return SyncTransport(
            fetchSnapshot: { try await fetchSnapshot(client) },
            fetchItem: { id in try await fetchItems(client).first { $0.id == id } },
            createItem: { try await create(client, $0) },
            updateItem: { try await update(client, id: $0, patch: $1) },
            deleteItem: { try await delete(client, id: $0) },
            rateCard: { try await rate(client, id: $0, $1) },
            updateSettings: { try await updateSettings(client, $0) },
            setMembership: { try await setMembership(client, $0, $1) },
            refreshAuth: refreshAuth
        )
    }

    private static func fetchItems(_ client: Client) async throws -> [Item] {
        switch try await client.listItems() {
        case .ok(let ok):
            let now = Date()
            return try ok.body.json.map { Item(wire: $0, fallback: now) }
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func fetchSnapshot(_ client: Client) async throws -> ServerSnapshot {
        async let items = fetchItems(client)
        async let cards = fetchCards(client)
        async let settings = fetchSettings(client)
        async let memberships = fetchMemberships(client)
        return try await ServerSnapshot(items: items, cards: cards, settings: settings, memberships: memberships)
    }

    private static func fetchMemberships(_ client: Client) async throws -> [ListMembership] {
        switch try await client.listListItems() {
        case .ok(let ok):
            return try ok.body.json.map { ListMembership(listId: $0.listId, itemId: $0.itemId) }
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func setMembership(_ client: Client, _ membership: ListMembership, _ isMember: Bool) async throws {
        if isMember {
            let path = Operations.AddToList.Input.Path(listId: membership.listId, itemId: membership.itemId)
            if case .default(let status, let failure) = try await client.addToList(path: path) {
                throw APIFailure(status: status) { try failure.body.json }
            }
        } else {
            let path = Operations.RemoveFromList.Input.Path(listId: membership.listId, itemId: membership.itemId)
            if case .default(let status, let failure) = try await client.removeFromList(path: path) {
                throw APIFailure(status: status) { try failure.body.json }
            }
        }
    }

    private static func fetchCards(_ client: Client) async throws -> [Card] {
        switch try await client.listFlashcards() {
        case .ok(let ok):
            return try ok.body.json.compactMap(Card.init(wire:))
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func fetchSettings(_ client: Client) async throws -> Settings {
        switch try await client.getSettings() {
        case .ok(let ok):
            let data = try JSONEncoder().encode(try ok.body.json)
            return Settings(json: try JSONDecoder().decode([String: JSONValue].self, from: data))
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func create(_ client: Client, _ payload: CreateItemPayload) async throws -> CreateOutcome {
        let body = Components.Schemas.CreateItemInput(
            id: payload.id, title: payload.title.isEmpty ? nil : payload.title,
            url: payload.url.isEmpty ? nil : payload.url, notes: payload.notes,
            kind: payload.kind.flatMap { .init(rawValue: $0.rawValue) },
            color: payload.color.flatMap { .init(rawValue: $0) }, position: payload.position)
        switch try await client.createItem(body: .json(body)) {
        case .ok(let ok):
            switch try ok.body.json {
            case .CreatedItem: return .created
            case .DuplicateItem(let duplicate):
                return .duplicate(id: duplicate.duplicate.id, title: duplicate.duplicate.title)
            }
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func update(_ client: Client, id: String, patch: ItemPatch) async throws -> UpdateOutcome {
        let fields = Components.Schemas.UpdateItemFields(
            title: patch.title, url: patch.url, starred: patch.starred, notes: patch.notes, read: patch.read,
            hiddenFromReview: patch.hiddenFromReview, color: patch.color.flatMap { .init(rawValue: $0) },
            position: patch.position, refreshTitle: patch.refreshTitle,
            baseUpdatedAt: patch.baseUpdatedAt)
        switch try await client.updateItem(path: .init(id: id), body: .json(fields)) {
        case .ok(let ok):
            // No version means no such item: it was deleted elsewhere.
            guard let updatedAt = try ok.body.json.updatedAt else {
                throw APIFailure(message: "Not found", status: 404)
            }
            return .saved(updatedAt: updatedAt)
        case .conflict(let conflict):
            return .conflict(try Item(wire: conflict.body.json.item))
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func delete(_ client: Client, id: String) async throws {
        switch try await client.deleteItem(path: .init(id: id)) {
        case .ok: return
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func rate(_ client: Client, id: String, _ payload: RateCardPayload) async throws {
        guard let rating = Components.Schemas.RateCardInput.RatingPayload(rawValue: payload.rating.rawValue) else {
            return
        }
        let body = Components.Schemas.RateCardInput(rating: rating, affectsSchedule: payload.affectsSchedule)
        switch try await client.rateCard(path: .init(id: id), body: .json(body)) {
        case .ok: return
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }

    private static func updateSettings(_ client: Client, _ patch: [String: JSONValue]) async throws {
        let body = try JSONDecoder().decode(
            Components.Schemas.SettingsPatch.self, from: try JSONEncoder().encode(patch))
        switch try await client.updateSettings(body: .json(body)) {
        case .ok: return
        case .default(let status, let failure):
            throw APIFailure(status: status) { try failure.body.json }
        }
    }
}

extension Item {
    /// From the wire. Timestamps arrive as strings; an unreadable one falls
    /// back to `fallback` rather than dropping the item.
    init(wire: Components.Schemas.Item, fallback: Date = Date()) {
        self.init(
            id: wire.id, title: wire.title, url: wire.url, faviconUrl: wire.faviconUrl, notes: wire.notes,
            starred: wire.starred, read: wire.read, readAt: wire.readAt.flatMap(Timestamps.parse),
            hiddenFromReview: wire.hiddenFromReview,
            createdAt: Timestamps.parse(wire.createdAt) ?? fallback,
            updatedAt: Timestamps.parse(wire.updatedAt) ?? fallback, baseUpdatedAt: wire.updatedAt,
            kind: wire.kind == .list ? .list : .item, color: wire.color, position: wire.position)
    }
}

extension Card {
    init?(wire: Components.Schemas.Flashcard) {
        guard let state = CardState(rawValue: wire.state), let due = Timestamps.parse(wire.due),
            let createdAt = Timestamps.parse(wire.createdAt), let updatedAt = Timestamps.parse(wire.updatedAt)
        else { return nil }
        self.init(
            id: wire.id, itemId: wire.itemId, front: wire.front, back: wire.back, state: state, due: due,
            interval: wire.interval, easeFactor: wire.easeFactor, reps: wire.reps, lapses: wire.lapses,
            createdAt: createdAt, updatedAt: updatedAt)
    }
}
