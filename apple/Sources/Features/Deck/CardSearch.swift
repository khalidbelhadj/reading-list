import Foundation
import ReadingCore

/// Searching flashcards, the same on the Mac's deck and the iPhone's: every
/// word typed must be in the question, the answer or the item's title,
/// ignoring case and accents.
enum CardSearch {
    static func words(_ query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    static func matches(_ card: Card, words: [String], itemTitle: String?) -> Bool {
        let haystack = [card.front, card.back, itemTitle ?? ""].joined(separator: " ")
        return words.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }
}
