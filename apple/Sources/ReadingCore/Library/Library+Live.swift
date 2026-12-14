import Foundation

private final class WeakLibrary: Sendable {
    weak let library: Library?
    init(_ library: Library) { self.library = library }
}

extension Library {
    /// The library for a signed-in account: its own database file, the HTTP
    /// API, Realtime, and a sync engine already running.
    public static func open(account: Account, config: AppConfig) throws -> Library {
        let library = Library(store: try LocalStore(userId: account.userId))
        let weakLibrary = WeakLibrary(library)
        let client = account.client
        let transport = SyncTransport.live(
            base: config.apiBase,
            accessToken: { try await client.auth.session.accessToken },
            refreshAuth: { _ = try await client.auth.refreshSession() },
            syncOrigin: account.syncOrigin)
        let reporter = SyncReporter(
            state: { state in Task { @MainActor in weakLibrary.library?.receive(state: state) } },
            notice: { notice in Task { @MainActor in weakLibrary.library?.receive(notice: notice) } })
        let engine = SyncEngine(
            store: library.store, transport: transport,
            remoteChanges: RealtimeFeed.changes(client: client, userId: account.userId, ownOrigin: account.syncOrigin),
            reporter: reporter)
        library.attach(engine)
        library.reloadsWidgets = true
        SharedState.app.currentUserId = account.userId
        WidgetReload.request()
        Task { await engine.start() }
        return library
    }

    /// The signed-in user's library with no sync, for intents that run
    /// outside the app (widget buttons, Shortcuts). Writes land in the
    /// database and the outbox; the app sends them the next time it syncs.
    /// Nil when nobody has signed in on this device.
    public static func openLocal(state: SharedState = .app) -> Library? {
        guard let userId = state.currentUserId, let store = try? LocalStore(userId: userId) else { return nil }
        return Library(store: store)
    }
}
