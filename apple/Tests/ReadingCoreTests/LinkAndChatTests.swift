import Foundation
import GRDB
import Testing

@testable import ReadingCore

struct ChatWithClaudeTests {
    private func item(title: String = "A title", url: String = "https://example.com/a", notes: String? = "Some notes")
        -> Item
    {
        Item(id: "id-1", title: title, url: url, notes: notes, createdAt: .now, updatedAt: .now)
    }

    private func decoded(_ url: URL) throws -> String {
        let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery)
        return try #require(String(query.dropFirst(2)).removingPercentEncoding)
    }

    @Test func fullItem() throws {
        let url = ChatWithClaude.url(for: item())
        #expect(url.absoluteString.hasPrefix("claude://claude.ai/new?q="))
        #expect(
            try decoded(url)
                == "From my reading list:\n\n- Title: A title\n- Link: https://example.com/a\n- Item id: id-1\n\nNotes:\n\nSome notes"
        )
        #expect(ChatWithClaude.webURL(for: item()).absoluteString.hasPrefix("https://claude.ai/new?q="))
    }

    @Test func linesWithoutAValueAreLeftOut() throws {
        let text = try decoded(ChatWithClaude.url(for: item(title: "", url: "", notes: nil)))
        #expect(text == "From my reading list:\n\n- Item id: id-1")
        let noLink = try decoded(ChatWithClaude.url(for: item(url: "")))
        #expect(!noLink.contains("Link:"))
        #expect(noLink.contains("Notes:"))
    }

    @Test func longNotesAreCutAtAParagraphBreak() throws {
        let paragraph = String(repeating: "word ", count: 600).trimmingCharacters(in: .whitespaces)  // 2,999 characters
        let notes = [paragraph, paragraph, paragraph].joined(separator: "\n\n")
        let text = try decoded(ChatWithClaude.url(for: item(notes: notes)))
        let tail = "\(paragraph)\n\n\(paragraph)\n\n\(ChatWithClaude.shortenedLine)"
        #expect(text.hasSuffix(tail))
        #expect(!text.contains("\(paragraph)\n\n\(paragraph)\n\n\(paragraph)"))
    }

    @Test func shortNotesAreLeftWhole() {
        let notes = String(repeating: "a", count: 6_000)
        #expect(ChatWithClaude.shortened(notes) == notes)
    }

    @Test func aHugeFirstParagraphIsCutHard() {
        let result = ChatWithClaude.shortened(String(repeating: "a", count: 9_000))
        #expect(result == String(repeating: "a", count: 6_000) + "\n\n" + ChatWithClaude.shortenedLine)
    }

    @Test func everythingOutsideUnreservedCharactersIsEncoded() throws {
        let url = ChatWithClaude.url(for: item(title: "A&B=C#D+E é\nF", url: ""))
        let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery)
        for character in ["&", "=", "#", "+", " ", "\n", "é", ":"] {
            #expect(!query.dropFirst(2).contains(character), "\(character)")
        }
        #expect(query.contains("A%26B%3DC%23D%2BE%20%C3%A9%0AF"))
        #expect(try decoded(url).contains("- Title: A&B=C#D+E é\nF"))
    }
}

struct ItemLinkTests {
    @Test func readsDeepLinksAndWebLinks() throws {
        func id(_ text: String) -> String? { URL(string: text).flatMap(ItemLink.itemID(from:)) }
        #expect(id("readinglist://item/abc-123") == "abc-123")
        #expect(id("readinglist-app://item/abc") == "abc")
        #expect(id("readinglist-app-dev://item/abc") == "abc")
        #expect(id("https://reading.example.com/?item=xyz") == "xyz")
        #expect(id("readinglist://auth/callback") == nil)
        #expect(id("readinglist://item/") == nil)
        #expect(id("https://example.com/?other=1") == nil)
        #expect(id("other://item/abc") == nil)
    }

    @Test func onlyTheAppsOwnSchemesAreLinksInNotes() throws {
        func id(_ text: String) -> String? { URL(string: text).flatMap(ItemLink.appItemID(from:)) }
        #expect(id("readinglist://item/abc") == "abc")
        #expect(id("https://shop.example/?item=3") == nil)
    }

    @Test func aTitleBecomesOneWholeLink() {
        #expect(ItemLink.markdown(title: "Plain", id: "a") == "[Plain](readinglist://item/a)")
        #expect(ItemLink.markdown(title: "a [b]\nc_d", id: "a") == #"[a \[b\] c\_d](readinglist://item/a)"#)
    }

    @Test func searchDoesNotFindALinksAddress() throws {
        let store = try LocalStore.inMemory()
        try store.writer.write { db in
            try Item(id: "a", notes: "See [Bayes](readinglist://item/b).", createdAt: .now, updatedAt: .now).insert(db)
            try Item(id: "b", title: "An item of news", createdAt: .now, updatedAt: .now).insert(db)
        }
        #expect(try store.search("item").map(\.itemId) == ["b"])
        #expect(try store.search("readinglist").isEmpty)
        #expect(try store.search("bayes").map(\.itemId) == ["a"])
    }

    @Test func upgradingLeavesTheAddressesOfOldLinksOutOfSearch() throws {
        let database = try DatabaseQueue()
        try Schema.migrator().migrate(database, upTo: "v2-lists")
        try database.write { db in
            try db.execute(
                sql: """
                    INSERT INTO item(id, title, notes, createdAt, updatedAt)
                    VALUES ('a', 'One', 'See [Bayes](readinglist://item/b)', '2026-01-01', '2026-01-01');
                    INSERT INTO card(id, itemId, front, back, due, createdAt, updatedAt)
                    VALUES ('c', 'a', 'Who?', '[Thomas](readinglist://item/b)', '2026-01-01', '2026-01-01', '2026-01-01');
                    """)
        }
        func count(_ word: String) throws -> Int? {
            try database.read {
                try Int.fetchOne(
                    $0, sql: "SELECT count(*) FROM searchIndex WHERE searchIndex MATCH ?", arguments: [word])
            }
        }
        #expect(try count("item") == 2)
        try Schema.migrator().migrate(database)
        #expect(try count("item") == 0)
        #expect(try count("bayes") == 1)
        #expect(try count("thomas") == 1)
        try database.write { try $0.execute(sql: "UPDATE card SET front = '[Who](readinglist://item/b)?'") }
        #expect(try count("item") == 0)
        #expect(try count("who") == 1)
    }

    @MainActor @Test func backlinksFindItemsLinkingHere() throws {
        let store = try LocalStore.inMemory()
        try store.writer.write { db in
            try Item(id: "target", title: "T", createdAt: .now, updatedAt: .now).insert(db)
            try Item(id: "a", notes: "See [T](readinglist://item/target).", createdAt: .now, updatedAt: .now).insert(db)
            try Item(id: "b", notes: "[Other](readinglist://item/target-2)", createdAt: .now, updatedAt: .now).insert(
                db)
            try Item(id: "c", notes: "[Self](readinglist://item/target) end", createdAt: .now, updatedAt: .now).insert(
                db)
        }
        let library = Library(store: store)
        #expect(Set(library.backlinks(to: "target").map(\.id)) == ["a", "c"])
        #expect(library.backlinks(to: "target-2").map(\.id) == ["b"])
        #expect(library.backlinks(to: "none").isEmpty)
    }
}

struct AppConfigTests {
    @Test func environmentOverridesInfoPlist() throws {
        let info: [String: Any] = [
            "RLSupabaseURL": "https://hosted.example", "RLSupabaseAnonKey": "plist", "RLAPIBase": "https://app.example",
            "RLURLScheme": "readinglist-app",
        ]
        let config = try #require(
            AppConfig.load(
                environment: ["RL_SUPABASE_URL": "http://localhost:54321", "RL_API_BASE": "http://localhost:3000"],
                info: info))
        #expect(config.supabaseURL.absoluteString == "http://localhost:54321")
        #expect(config.supabaseAnonKey == "plist")
        #expect(config.isLocal)
        #expect(config.authCallbackURL.absoluteString == "readinglist-app://auth/callback")
        #expect(AppConfig.load(environment: [:], info: [:]) == nil)
    }

    @Test func localNetworkAddressesCountAsLocal() throws {
        func isLocal(_ supabaseURL: String) throws -> Bool {
            let info: [String: Any] = [
                "RLSupabaseURL": supabaseURL, "RLSupabaseAnonKey": "key", "RLAPIBase": "http://localhost:3000",
                "RLURLScheme": "readinglist-app",
            ]
            return try #require(AppConfig.load(environment: [:], info: info)).isLocal
        }
        #expect(try isLocal("http://Some-Mac.local:54321"))
        #expect(try isLocal("http://192.168.1.219:54321"))
        #expect(try isLocal("http://10.0.0.4:54321"))
        #expect(try isLocal("http://172.20.1.1:54321"))
        #expect(try !isLocal("http://172.40.1.1:54321"))
        #expect(try !isLocal("https://abc.supabase.co"))
    }
}
