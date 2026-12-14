import Foundation
import OSLog
import Supabase

/// Pings from the server's `items-sync:<userId>` channel: something changed
/// somewhere other than this device. The server stamps each broadcast with
/// the writer's sync origin; our own echo is dropped.
enum RealtimeFeed {
    private static let logger = Logger(subsystem: "com.khalidbelhadj.readinglist", category: "realtime")

    static func changes(client: SupabaseClient, userId: String, ownOrigin: String) -> AsyncStream<Void> {
        AsyncStream { continuation in
            let channel = client.channel("items-sync:\(userId)") { $0.isPrivate = true }
            let task = Task {
                let messages = channel.broadcastStream(event: "data-changed")
                do { try await channel.subscribeWithError() } catch {
                    logger.error("subscribe failed: \(String(describing: error), privacy: .public)")
                }
                for await message in messages {
                    let payload = message["payload"]?.objectValue ?? message
                    if payload["origin"]?.stringValue != ownOrigin { continuation.yield() }
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
                Task { await channel.unsubscribe() }
            }
        }
    }
}
