import Foundation
import GRDB

enum OutboxKind: String, Codable, Sendable {
    case createItem, updateItem, deleteItem, rateCard, updateSettings, addToList, removeFromList
}

/// What `createItem` carries.
struct CreateItemPayload: Codable, Equatable, Sendable {
    var id: String
    var url: String
    var title: String
    var notes: String?
    var kind: Item.Kind?
    var color: String?
    var position: Double?

    init(id: String, url: String, title: String, notes: String? = nil) {
        self.id = id
        self.url = url
        self.title = title
        self.notes = notes
    }

    /// The whole of an item, to make it again.
    init(_ item: Item) {
        self.init(id: item.id, url: item.url, title: item.title, notes: item.notes)
        guard item.isList else { return }
        kind = item.kind
        color = item.color
        position = item.position
    }
}

struct RateCardPayload: Codable, Equatable, Sendable {
    var rating: Rating
    var affectsSchedule: Bool
}

/// A local write waiting to be sent (docs/sync.md).
struct OutboxEntry: Codable, Equatable, Sendable, FetchableRecord, MutablePersistableRecord {
    var seq: Int64?
    var kind: OutboxKind
    var entityId: String
    var payload: String
    var createdAt: Date
    var attempts: Int = 0
    var lastError: String?

    static let databaseTableName = "outbox"
    static let databaseDateEncodingStrategy = DatabaseDateEncodingStrategy.custom { Timestamps.format($0) }
    static let databaseDateDecodingStrategy = DatabaseDateDecodingStrategy.custom { value in
        String.fromDatabaseValue(value).flatMap(Timestamps.parse)
    }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        seq = inserted.rowID
    }

    init<Payload: Encodable>(kind: OutboxKind, entityId: String, payload: Payload, now: Date) throws {
        self.kind = kind
        self.entityId = entityId
        self.payload = Self.encode(payload)
        self.createdAt = now
    }

    func decoded<Payload: Decodable>(_ type: Payload.Type) throws -> Payload {
        try JSONDecoder().decode(Payload.self, from: Data(payload.utf8))
    }

    mutating func replacePayload<Payload: Encodable>(_ value: Payload) {
        payload = Self.encode(value)
    }

    private static func encode<Payload: Encodable>(_ value: Payload) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

extension OutboxEntry {
    /// The run of consecutive `updateItem` entries for one item at the head
    /// of `entries`, folded into one patch, so typing produces one request
    /// per pause. Returns the entries that fed it and the merged patch.
    static func mergedRun(_ entries: [OutboxEntry]) throws -> (run: [OutboxEntry], patch: ItemPatch)? {
        guard let first = entries.first, first.kind == .updateItem else { return nil }
        var run: [OutboxEntry] = []
        var patch = ItemPatch()
        for entry in entries {
            guard entry.kind == .updateItem, entry.entityId == first.entityId else { break }
            patch = patch.merged(with: try entry.decoded(ItemPatch.self))
            run.append(entry)
        }
        return (run, patch)
    }
}
