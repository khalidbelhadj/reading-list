import Foundation
import OSLog
import ReadingAPI

public enum SyncState: Equatable, Sendable {
    case idle, syncing, offline
    case error(String)
}

/// Something to tell the person: a merge, a duplicate, a rejected change.
public struct Notice: Equatable, Sendable, Identifiable {
    public let id = UUID()
    public let message: String
    public let isError: Bool

    static func info(_ message: String) -> Notice { Notice(message: message, isError: false) }
    static func failure(_ message: String) -> Notice { Notice(message: message, isError: true) }
}

/// Where the engine reports to; `Library` turns these into observable state.
struct SyncReporter: Sendable {
    var state: @Sendable (SyncState) -> Void = { _ in }
    var notice: @Sendable (Notice) -> Void = { _ in }
}

/// Sends the outbox, pulls the server's copy, and listens for changes made
/// elsewhere (docs/sync.md). One cycle at a time: a nudge during a cycle just
/// asks for another when it ends.
public actor SyncEngine {
    static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "sync")
    static let textDebounce: Duration = .milliseconds(600)
    static let pullInterval: Duration = .seconds(300)
    static let maxBackoff: Duration = .seconds(300)

    let store: LocalStore
    let transport: SyncTransport
    let reporter: SyncReporter
    let now: @Sendable () -> Date
    private let remoteChanges: AsyncStream<Void>?

    private var currentCycle: Task<Void, Never>?
    private var runAgain = false
    private var started = false
    private var debounceTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var backgroundTasks: [Task<Void, Never>] = []
    private let firstBackoff: Duration
    private(set) var backoff: Duration

    init(
        store: LocalStore, transport: SyncTransport, remoteChanges: AsyncStream<Void>? = nil,
        reporter: SyncReporter = SyncReporter(), firstBackoff: Duration = .seconds(2),
        now: @escaping @Sendable () -> Date = { Timestamps.rounded(Date()) }
    ) {
        self.store = store
        self.transport = transport
        self.remoteChanges = remoteChanges
        self.reporter = reporter
        self.firstBackoff = firstBackoff
        backoff = firstBackoff
        self.now = now
    }

    /// Syncs once, then keeps syncing: on remote changes and every five minutes.
    public func start() {
        guard !started else { return }
        started = true
        if let remoteChanges {
            backgroundTasks.append(
                Task { [weak self] in
                    for await _ in remoteChanges { await self?.nudge() }
                })
        }
        backgroundTasks.append(
            Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: Self.pullInterval)
                    await self?.nudge()
                }
            })
        nudge()
    }

    public func stop() {
        started = false
        for task in backgroundTasks + [debounceTask, retryTask].compactMap({ $0 }) { task.cancel() }
        backgroundTasks = []
    }

    /// A local write happened. Text edits wait for typing to settle; anything
    /// else goes at once.
    public func nudge(debounced: Bool = false) {
        debounceTask?.cancel()
        if debounced {
            debounceTask = Task { [weak self] in
                try? await Task.sleep(for: Self.textDebounce)
                guard !Task.isCancelled else { return }
                await self?.syncNow()
            }
        } else {
            debounceTask = Task { [weak self] in await self?.syncNow() }
        }
    }

    /// One drain then one pull, waiting for them. When a cycle is already
    /// running, asks it to go round once more and waits for it to finish.
    public func syncNow() async {
        if let running = currentCycle {
            runAgain = true
            await running.value
            return
        }
        let cycle = Task { await self.runCycle() }
        currentCycle = cycle
        await cycle.value
        currentCycle = nil
    }

    private func runCycle() async {
        reporter.state(.syncing)
        var failure: (any Error)?
        repeat {
            runAgain = false
            do {
                try await drain()
                try await pull()
            } catch {
                failure = error
                break
            }
        } while runAgain
        finish(failure)
    }

    private func finish(_ failure: (any Error)?) {
        guard let failure else {
            backoff = firstBackoff
            reporter.state(.idle)
            return
        }
        Self.logger.error("sync failed: \(String(describing: failure), privacy: .public)")
        reporter.state(Self.isOffline(failure) ? .offline : .error(ErrorSummary(failure).message))
        let delay = backoff
        backoff = min(backoff * 2, Self.maxBackoff)
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    /// The server's copy replaces the local one, except where local changes
    /// are still waiting. A 401 refreshes the session and tries once more.
    func pull() async throws {
        let snapshot: ServerSnapshot
        do {
            snapshot = try await transport.fetchSnapshot()
        } catch let failure as APIFailure where failure.status == 401 {
            try await transport.refreshAuth()
            snapshot = try await transport.fetchSnapshot()
        }
        for message in try store.applyPull(snapshot, now: now()) { reporter.notice(.info(message)) }
    }

    static func isOffline(_ error: any Error) -> Bool {
        var current: Any = error
        for _ in 0..<4 {
            if (current as? NSError)?.domain == NSURLErrorDomain { return true }
            guard let next = Mirror(reflecting: current).children.first(where: { $0.label == "underlyingError" })
            else { return false }
            current = next.value
        }
        return false
    }
}
