import Foundation

enum CreateOutcome: Equatable, Sendable {
    case created
    /// The url is already saved, under this id.
    case duplicate(id: String, title: String)
}

enum UpdateOutcome: Equatable, Sendable {
    /// `updatedAt` is the server's new version when the response says.
    case saved(updatedAt: String?)
    /// The item moved on since the edit's base (HTTP 409): the server's current item.
    case conflict(Item)
}

/// The server calls the sync engine makes, as closures: the live set talks
/// to the HTTP API, tests pass fakes.
struct SyncTransport: Sendable {
    var fetchSnapshot: @Sendable () async throws -> ServerSnapshot
    var fetchItem: @Sendable (String) async throws -> Item?
    var createItem: @Sendable (CreateItemPayload) async throws -> CreateOutcome
    var updateItem: @Sendable (String, ItemPatch) async throws -> UpdateOutcome
    var deleteItem: @Sendable (String) async throws -> Void
    var rateCard: @Sendable (String, RateCardPayload) async throws -> Void
    var updateSettings: @Sendable ([String: JSONValue]) async throws -> Void
    /// Puts an item in a list (true) or takes it out. 404 when adding and either is gone.
    var setMembership: @Sendable (ListMembership, Bool) async throws -> Void
    /// Gets a fresh access token after a 401.
    var refreshAuth: @Sendable () async throws -> Void

    /// Every call fails: a base for tests to override the calls they use.
    static let unavailable = SyncTransport(
        fetchSnapshot: { throw TransportUnavailable() },
        fetchItem: { _ in throw TransportUnavailable() },
        createItem: { _ in throw TransportUnavailable() },
        updateItem: { _, _ in throw TransportUnavailable() },
        deleteItem: { _ in throw TransportUnavailable() },
        rateCard: { _, _ in throw TransportUnavailable() },
        updateSettings: { _ in throw TransportUnavailable() },
        setMembership: { _, _ in throw TransportUnavailable() },
        refreshAuth: {}
    )
}

struct TransportUnavailable: Error {}
