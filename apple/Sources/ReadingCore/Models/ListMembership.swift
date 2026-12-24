import GRDB

/// One item being in one list.
public struct ListMembership: Hashable, Codable, Sendable, FetchableRecord, PersistableRecord {
    public let listId: String
    public let itemId: String

    public static let databaseTableName = "listItem"

    public init(listId: String, itemId: String) {
        self.listId = listId
        self.itemId = itemId
    }

    /// What the outbox files the change under.
    var outboxId: String { "\(listId)/\(itemId)" }

    func involves(_ id: String) -> Bool { listId == id || itemId == id }
}
