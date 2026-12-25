import Foundation
import ReadingCore

/// Searching flashcards, the same on the Mac's deck and the iPhone's: every
/// word typed must be in the question, the answer or the item's title,
/// ignoring case and accents. When no card has them, typos are forgiven.
enum CardSearch {
    static func words(_ query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    static func results(_ cards: [Card], words: [String], itemTitle: (Card) -> String?) -> [Card] {
        let exact = cards.filter { matches($0, words: words, itemTitle: itemTitle($0)) }
        guard exact.isEmpty else { return exact }
        let corrected = TypoCorrection.filter(cards, query: words.joined(separator: " ")) {
            "\($0.front) \($0.back) \(itemTitle($0) ?? "")"
        }
        return corrected?.elements ?? []
    }

    private static func matches(_ card: Card, words: [String], itemTitle: String?) -> Bool {
        let haystack = [card.front, card.back, itemTitle ?? ""].joined(separator: " ")
        return words.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }
}
