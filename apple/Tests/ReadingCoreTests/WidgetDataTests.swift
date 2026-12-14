import Foundation
import Testing

@testable import ReadingCore

struct DeepLinkTests {
    @Test func buildsAndParsesEveryRoute() throws {
        for link in [DeepLink.review, .capture, .item("abc-123")] {
            for scheme in ["readinglist-app", "readinglist-app-dev"] {
                #expect(DeepLink(url: link.url(scheme: scheme)) == link)
            }
        }
        #expect(DeepLink.review.url(scheme: "readinglist-app-dev").absoluteString == "readinglist-app-dev://review")
        #expect(DeepLink.item("x").url(scheme: "readinglist-app").absoluteString == "readinglist-app://item/x")
    }

    @Test func ignoresOtherUrls() throws {
        #expect(DeepLink(url: try #require(URL(string: "https://example.com/review"))) == nil)
        #expect(DeepLink(url: try #require(URL(string: "readinglist-app://auth/callback"))) == nil)
        #expect(DeepLink(url: try #require(URL(string: "readinglist-app://item"))) == nil)
    }
}

struct SharedStateTests {
    @Test func storesTheUserAndTheRevealedCard() throws {
        let suite = "test.\(UUID().uuidString)"
        let state = SharedState(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(state.currentUserId == nil)
        state.currentUserId = "user-1"
        state.revealedCardId = "card-1"
        #expect(state.currentUserId == "user-1")
        #expect(state.revealedCardId == "card-1")
        state.currentUserId = nil
        #expect(state.currentUserId == nil)
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }

    @Test func urlSchemeFallsBackToTheBuildDefault() {
        #expect(AppConfig.urlScheme(environment: ["RL_URL_SCHEME": "custom"], info: [:]) == "custom")
        #expect(AppConfig.urlScheme(environment: [:], info: ["RLURLScheme": "from-plist"]) == "from-plist")
        #expect(AppConfig.urlScheme(environment: [:], info: [:]).hasPrefix("readinglist-app"))
    }
}

/// What a widget reads from the file the app wrote, through a second,
/// read-only connection.
@MainActor
struct LibraryReaderTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeFile() throws -> (path: String, library: Library) {
        let path = FileManager.default.temporaryDirectory.appending(path: "reader-\(UUID().uuidString).sqlite").path
        let library = Library(store: try LocalStore(path: path), now: { now })
        return (path, library)
    }

    private func card(_ id: String, item: String?, state: CardState, due: Date, reviewed: Date? = nil) -> Card {
        Card(
            id: id, itemId: item, front: "front \(id)", back: "back \(id)", state: state, due: due, interval: 1,
            reps: 1, lastReviewedAt: reviewed, createdAt: now, updatedAt: now)
    }

    @Test func summarisesTheReviewQueue() throws {
        let (path, library) = try makeFile()
        let item = library.createItem(url: "https://example.com/a", title: "Alpha")
        let hidden = library.createItem(url: "https://example.com/h", title: "Hidden")
        library.setHiddenFromReview(hidden, true)
        try library.store.transaction { db in
            try card("due1", item: item, state: .review, due: now.addingTimeInterval(-3600)).insert(db)
            try card("due2", item: item, state: .review, due: now.addingTimeInterval(-60)).insert(db)
            try card("later", item: item, state: .review, due: now.addingTimeInterval(7200)).insert(db)
            try card("fresh", item: item, state: .new, due: now.addingTimeInterval(-60)).insert(db)
            try card("hid", item: hidden, state: .review, due: now.addingTimeInterval(-60)).insert(db)
            try card(
                "done", item: item, state: .review, due: now.addingTimeInterval(86_400),
                reviewed: now.addingTimeInterval(-600)
            ).insert(db)
        }
        let reader = try #require(LibraryReader.open(path: path))
        let summary = reader.reviewSummary(now: now)
        #expect(summary.dueCount == 2)
        #expect(summary.nextCard?.id == "due1")
        #expect(summary.nextCardItemTitle == "Alpha")
        #expect(summary.reviewedToday == 1)
        #expect(summary.nextDueAt == now.addingTimeInterval(7200))
        #expect(summary.progress == 1.0 / 3.0)
    }

    @Test func listsItemsBySource() throws {
        let (path, library) = try makeFile()
        let first = library.createItem(url: "https://example.com/1", title: "One")
        let second = library.createItem(url: "https://example.com/2", title: "Two")
        library.toggleStar(first)
        library.setRead(second, true)
        let reader = try #require(LibraryReader.open(path: path))
        #expect(reader.items(.recent, limit: 10).count == 2)
        #expect(reader.items(.starred, limit: 10).map(\.id) == [first])
        #expect(reader.items(.unread, limit: 10).map(\.id) == [first])
        #expect(reader.items(.recent, limit: 1).count == 1)
        #expect(reader.item(second)?.title == "Two")
        #expect(reader.item("missing") == nil)
    }

    @Test func searchesWithoutDuplicatingItems() throws {
        let (path, library) = try makeFile()
        let id = library.createItem(url: "https://example.com/swift", title: "Swift concurrency")
        library.makeCard(in: id, front: "What is an actor", back: "Isolation")
        _ = library.createItem(url: "https://example.com/other", title: "Gardening")
        let reader = try #require(LibraryReader.open(path: path))
        #expect(reader.searchItems("swift").map(\.id) == [id])
        #expect(reader.searchItems("actor").map(\.id) == [id])
        #expect(reader.searchItems("").isEmpty)
    }

    @Test func missingFileOrUserIsNil() throws {
        #expect(LibraryReader.open(path: "/nonexistent/path.sqlite") == nil)
        let state = SharedState(defaults: try #require(UserDefaults(suiteName: "test.\(UUID().uuidString)")))
        #expect(LibraryReader.open(state: state) == nil)
        #expect(Library.openLocal(state: state) == nil)
    }
}

struct PlainTextTests {
    @Test func stripsMarkdownButKeepsTheWords() {
        #expect(PlainText.of("**Bold** and `code` and $x^2$") == "Bold and code and x^2")
        #expect(PlainText.of("See [the paper](https://example.com/p) now") == "See the paper now")
        #expect(PlainText.of("# Heading\n- one\n- two") == "Heading one two")
        #expect(PlainText.of("  spaced \n\n out  ") == "spaced out")
    }
}
