import Foundation
import GRDB
import OSLog
import Security

/// The device's copy of the library: items, cards, settings, the outbox and
/// a full-text index, in one SQLite file. Screens never touch it directly;
/// `Library` and `SyncEngine` do.
public final class LocalStore: Sendable {
    static let appGroup = "group.com.khalidbelhadj.readinglist"
    let writer: any DatabaseWriter
    let holds = RatingHolds()

    /// The file for one user, in the App Group container so widgets and the
    /// share extension read the same data; Application Support when there is
    /// no container (tests, unsigned builds). One file per user id.
    public convenience init(userId: String) throws {
        let base = Self.directory()
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try self.init(path: Self.fileURL(userId: userId).path)
    }

    /// Opens a user's existing file for reading only (widgets, intents that
    /// only look): never creates, migrates or writes, and returns nil when
    /// the app has not made the file yet or it cannot be read.
    public convenience init?(readingUserId userId: String) {
        self.init(readingPath: Self.fileURL(userId: userId).path)
    }

    public convenience init?(readingPath path: String) {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        var configuration = Configuration()
        configuration.readonly = true
        configuration.busyMode = .timeout(2)
        guard let pool = try? DatabasePool(path: path, configuration: configuration) else { return nil }
        self.init(readOnlyWriter: pool)
    }

    static func directory() -> URL {
        let fileManager = FileManager.default
        if hasAppGroup, let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: appGroup),
            (try? fileManager.createDirectory(at: container, withIntermediateDirectories: true)) != nil
        {
            return container
        }
        return fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: Bundle.main.bundleIdentifier ?? "ReadingList")
    }

    /// Whether this build is signed with the App Group. An ad hoc Mac build is
    /// still handed the container's url, and once anything has created that
    /// folder macOS refuses to open files in it (SQLite error 14, a blank
    /// window), so the url alone is no proof.
    private static var hasAppGroup: Bool {
        #if os(macOS)
            guard let task = SecTaskCreateFromSelf(nil),
                let groups = SecTaskCopyValueForEntitlement(
                    task, "com.apple.security.application-groups" as CFString, nil) as? [String]
            else { return false }
            return groups.contains(appGroup)
        #else
            return true
        #endif
    }

    static func fileURL(userId: String) -> URL {
        directory().appending(path: "library-\(userId).sqlite")
    }

    public convenience init(path: String) throws {
        var configuration = Configuration()
        configuration.busyMode = .timeout(5)
        try self.init(writer: try DatabasePool(path: path, configuration: configuration))
    }

    /// A database that lives only as long as the object, for tests.
    public static func inMemory() throws -> LocalStore {
        try LocalStore(writer: try DatabaseQueue())
    }

    private init(writer: any DatabaseWriter) throws {
        self.writer = writer
        try Schema.migrator().migrate(writer)
    }

    private init(readOnlyWriter: any DatabaseWriter) {
        writer = readOnlyWriter
    }

    /// One write transaction. Synchronous so the sync engine can call it from
    /// an async context without GRDB's async overload.
    func transaction<T>(_ body: (Database) throws -> T) throws -> T {
        try writer.write(body)
    }

    // MARK: Reading

    func items() throws -> [Item] {
        try writer.read { try Self.fetchItems($0) }
    }

    func item(_ id: String) throws -> Item? {
        try writer.read { try Item.fetchOne($0, key: id) }
    }

    func cards() throws -> [Card] {
        try writer.read { try Card.fetchAll($0) }
    }

    func settings() throws -> Settings {
        try writer.read { try Self.fetchSettings($0) }
    }

    func outbox() throws -> [OutboxEntry] {
        try writer.read { try OutboxEntry.order(Column("seq")).fetchAll($0) }
    }

    /// The outbox without ratings Undo may still take back.
    func sendableOutbox() throws -> [OutboxEntry] { holds.filter(try outbox()) }

    func meta(_ key: String) throws -> String? {
        try writer.read { try String.fetchOne($0, sql: "SELECT value FROM meta WHERE key = ?", arguments: [key]) }
    }

    func setMeta(_ key: String, _ value: String) throws {
        try writer.write {
            try $0.execute(
                sql: "INSERT INTO meta(key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                arguments: [key, value])
        }
    }

    /// Newest first, with the server's tie-breaks.
    static func fetchItems(_ db: Database) throws -> [Item] {
        try Item.fetchAll(db).sorted { ItemSort.compare($0, $1) }
    }

    static func fetchSettings(_ db: Database) throws -> Settings {
        guard let text = try String.fetchOne(db, sql: "SELECT json FROM settings WHERE id = 1"),
            let blob = try? JSONDecoder().decode([String: JSONValue].self, from: Data(text.utf8))
        else { return Settings() }
        return Settings(json: blob)
    }

    static func saveSettings(_ db: Database, _ settings: Settings) throws {
        let data = try JSONEncoder().encode(settings.json)
        try db.execute(
            sql: "INSERT INTO settings(id, json) VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET json = excluded.json",
            arguments: [String(decoding: data, as: UTF8.self)])
    }

    // MARK: Outbox

    static func append(
        _ db: Database, _ kind: OutboxKind, _ entityId: String, _ payload: some Encodable, now: Date
    ) throws {
        var entry = try OutboxEntry(kind: kind, entityId: entityId, payload: payload, now: now)
        try entry.insert(db)
    }

    func remove(_ entries: [OutboxEntry]) throws {
        let sequences = entries.compactMap(\.seq)
        try writer.write { db in
            _ = try OutboxEntry.filter(keys: sequences).deleteAll(db)
        }
    }

    func recordFailure(_ entry: OutboxEntry, message: String) throws {
        try writer.write { db in
            try db.execute(
                sql: "UPDATE outbox SET attempts = attempts + 1, lastError = ? WHERE seq = ?",
                arguments: [message, entry.seq])
        }
    }
}
