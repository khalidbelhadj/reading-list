import Foundation
import Supabase
import Testing

@testable import ReadingCore

/// Against the real local stack (Supabase in Docker plus the web server on
/// :3000): `RL_INTEGRATION=1 swift test --filter Integration`. It signs in as
/// the dev user, so it never touches production.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["RL_INTEGRATION"] == "1"))
struct IntegrationTests {
    struct Device {
        let library: Library
        let engine: SyncEngine
        let recorder: Recorder
    }

    private static func anonKey(_ environment: [String: String]) throws -> String {
        if let key = environment["RL_SUPABASE_ANON_KEY"] { return key }
        // Four levels up from this file is the repo root; the local profile is server/.env.local-stack.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: root.appending(path: "server/.env.local-stack"), encoding: .utf8)
        let line = try #require(text.split(separator: "\n").first { $0.hasPrefix("NEXT_PUBLIC_SUPABASE_ANON_KEY=") })
        return String(line.dropFirst("NEXT_PUBLIC_SUPABASE_ANON_KEY=".count))
    }

    private func signedInClient() async throws -> (SupabaseClient, URL) {
        let environment = ProcessInfo.processInfo.environment
        let supabase = URL(string: environment["RL_SUPABASE_URL"] ?? "http://localhost:54321")!
        let api = URL(string: environment["RL_API_BASE"] ?? "http://localhost:3000")!
        #expect(
            ["localhost", "127.0.0.1"].contains(supabase.host ?? ""),
            "integration tests only run against the local stack")
        let client = SupabaseClient(
            supabaseURL: supabase, supabaseKey: try Self.anonKey(environment),
            options: SupabaseClientOptions(auth: .init(emitLocalSessionAsInitialSession: true)))
        try await client.auth.signIn(email: "dev@reading.local", password: "devpassword123")
        return (client, api)
    }

    private func device(_ client: SupabaseClient, _ api: URL, origin: String) throws -> Device {
        let store = try LocalStore(
            path: FileManager.default.temporaryDirectory.appending(path: "rl-\(UUID()).sqlite").path)
        let library = Library(store: store)
        let transport = SyncTransport.live(
            base: api, accessToken: { try await client.auth.session.accessToken },
            refreshAuth: { _ = try await client.auth.refreshSession() }, syncOrigin: origin)
        let recorder = Recorder()
        let engine = SyncEngine(store: store, transport: transport, reporter: recorder.reporter)
        library.attach(engine)
        return Device(library: library, engine: engine, recorder: recorder)
    }

    private func settle(_ device: Device) async throws {
        for _ in 0..<5 {
            await device.engine.syncNow()
            if try device.library.store.outbox().isEmpty { break }
        }
        device.library.reload()
        let left = try device.library.store.outbox()
        #expect(
            left.isEmpty,
            "stuck: \(left.map { "\($0.kind) \($0.lastError ?? "")" }) \(device.recorder.states.suffix(3)) \(device.recorder.notices.map(\.message))"
        )
    }

    @Test func fullRoundTripAgainstTheLocalStack() async throws {
        let (client, api) = try await signedInClient()
        let first = try device(client, api, origin: "integration-a")
        try await settle(first)
        #expect(first.library.items.count > 300)
        #expect(first.library.cards.count > 150)

        // Create, push, and see it from a fresh install.
        let url = "https://integration.example/\(UUID().uuidString.lowercased())"
        let id = first.library.createItem(url: url, title: "Integration check", notes: "alpha\nbeta\ngamma")
        try await settle(first)
        let second = try device(client, api, origin: "integration-b")
        try await settle(second)
        #expect(second.library.items.contains { $0.id == id })

        // A notes edit with a card block becomes a card row on the server.
        let cardId = "feed\(String(UUID().uuidString.prefix(4)).lowercased())"
        first.library.setNotes(
            id, "alpha\nbeta\ngamma\n\n```card id=\(cardId)\nIntegration front\n---\nIntegration back\n```")
        try await settle(first)
        let third = try device(client, api, origin: "integration-c")
        try await settle(third)
        #expect(third.library.cards.contains { $0.id == cardId && $0.front == "Integration front" })

        // A stale edit from another device merges instead of overwriting.
        second.library.setNotes(
            id, "ALPHA\nbeta\ngamma\n\n```card id=\(cardId)\nIntegration front\n---\nIntegration back\n```")
        try await settle(second)
        first.library.setNotes(
            id, "alpha\nbeta\nGAMMA\n\n```card id=\(cardId)\nIntegration front\n---\nIntegration back\n```")
        try await settle(first)
        let merged = try #require(first.library.items.first { $0.id == id }?.notes)
        #expect(merged.hasPrefix("ALPHA\nbeta\nGAMMA"))
        let fourth = try device(client, api, origin: "integration-d")
        try await settle(fourth)
        #expect(fourth.library.items.first { $0.id == id }?.notes == merged)

        // Delete and confirm it is gone.
        first.library.delete(id)
        try await settle(first)
        let fifth = try device(client, api, origin: "integration-e")
        try await settle(fifth)
        #expect(!fifth.library.items.contains { $0.id == id })
        #expect(!fifth.library.cards.contains { $0.id == cardId })
    }
}
