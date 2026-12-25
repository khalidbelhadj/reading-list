import Foundation
import GRDB

/// One hit: an item, or a card on an item.
public struct SearchResult: Identifiable, Equatable, Sendable {
    public let itemId: String?
    /// Set when the match was a card's front or back.
    public let cardId: String?
    public let itemTitle: String
    public let snippet: String
    /// The words that found it, to highlight and scroll to: the query as it
    /// was typed, or corrected when that found nothing.
    public let matchedQuery: String

    public var id: String { cardId.map { "card:\($0)" } ?? "item:\(itemId ?? "")" }
}

extension LocalStore {
    /// Items by title, url and notes, and cards by front and back. Every
    /// typed word matches as a prefix, all must match, best matches first.
    /// A query that finds nothing is tried again with its typos corrected.
    /// A read of one indexed table, cheap enough for every keystroke.
    public func search(_ query: String, limit: Int = 50) throws -> [SearchResult] {
        // Words are the letter and digit runs of the query, so FTS syntax
        // typed by the user is harmless.
        let words = query.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard !words.isEmpty else { return [] }
        return try writer.read { db in
            let results = try Self.results(db, matching: words.map { [$0] }, matchedQuery: query, limit: limit)
            guard results.isEmpty else { return results }
            let vocabulary = try String.fetchAll(db, sql: "SELECT term FROM searchTerm")
            guard let corrected = TypoCorrection.alternatives(for: query, among: vocabulary) else { return [] }
            return try Self.results(
                db, matching: corrected, matchedQuery: TypoCorrection.matchedQuery(corrected), limit: limit)
        }
    }

    /// What has, for every word, a word starting with one of its alternatives.
    private static func results(
        _ db: Database, matching words: [[String]], matchedQuery: String, limit: Int
    ) throws -> [SearchResult] {
        let match = words.map { alternatives in
            "(" + alternatives.map { "\"\($0)\"*" }.joined(separator: " OR ") + ")"
        }.joined(separator: " AND ")
        let rows = try Row.fetchAll(
            db,
            sql: """
                SELECT searchIndex.kind AS kind, searchIndex.entityId AS entityId,
                       searchIndex.itemId AS itemId, item.title AS itemTitle,
                       snippet(searchIndex, -1, '', '', '…', 12) AS snippet
                FROM searchIndex LEFT JOIN item ON item.id = searchIndex.itemId
                WHERE searchIndex MATCH ?
                ORDER BY bm25(searchIndex, 0, 0, 0, 10.0, 1.0)
                LIMIT ?
                """,
            arguments: [match, limit])
        return rows.map { row in
            let isCard = (row["kind"] as String) == "card"
            let snippet: String = row["snippet"]
            return SearchResult(
                itemId: row["itemId"], cardId: isCard ? row["entityId"] : nil,
                itemTitle: row["itemTitle"] ?? "",
                snippet: snippet.replacingOccurrences(of: "\n", with: " "), matchedQuery: matchedQuery)
        }
    }
}
