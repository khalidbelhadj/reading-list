import Foundation

/// Finds what a mistyped search meant, for a search that found nothing: the
/// words nearest to the typed ones among the words there are to find. One
/// mistake is a wrong, missing or extra letter, or two letters swapped.
public enum TypoCorrection {
    /// For each word of `query`, the words to look for instead: itself when
    /// some word of `vocabulary` starts with it, else the nearest ones. Nil
    /// when a word is near nothing, or when none of them needs correcting.
    /// The vocabulary is words as `words(in:)` gives them.
    static func alternatives(for query: String, among vocabulary: some Sequence<String>) -> [[String]]? {
        let typed = words(in: query)
        let scalars = typed.map { Array($0.unicodeScalars) }
        let allowances = typed.map(allowance)
        guard allowances.contains(where: { $0 > 0 }) else { return nil }
        var nearest = [Nearest?](repeating: nil, count: typed.count)
        for term in vocabulary {
            let letters = Array(term.unicodeScalars)
            for index in typed.indices {
                // Nothing beats a word that starts with exactly what was typed.
                if nearest[index]?.rank.mistakes == 0 { continue }
                guard let found = compare(scalars[index], with: letters, allowance: allowances[index]) else { continue }
                if let current = nearest[index], current.rank < found.rank { continue }
                if nearest[index]?.rank != found.rank { nearest[index] = Nearest(rank: found.rank, words: []) }
                nearest[index]?.words.insert(found.word)
            }
        }
        let found = nearest.compactMap { $0 }
        guard found.count == typed.count, found.contains(where: { $0.rank.mistakes > 0 }) else { return nil }
        return zip(typed, found).map { $1.rank.mistakes == 0 ? [$0] : $1.words.sorted() }
    }

    /// The elements whose text has every word of a mistyped query, in their
    /// order, and the words that found them, to highlight. Nil when none do.
    public static func filter<Element>(
        _ elements: [Element], query: String, text: (Element) -> String
    ) -> (elements: [Element], matchedQuery: String)? {
        let wordsOfEach = elements.map { words(in: text($0)) }
        guard let alternatives = alternatives(for: query, among: Set(wordsOfEach.joined())) else { return nil }
        let matching = zip(elements, wordsOfEach).filter { _, words in
            alternatives.allSatisfy { choices in
                words.contains { word in choices.contains { word.hasPrefix($0) } }
            }
        }
        guard !matching.isEmpty else { return nil }
        return (matching.map(\.0), matchedQuery(alternatives))
    }

    /// The corrected words as one query, to highlight and scroll to.
    static func matchedQuery(_ alternatives: [[String]]) -> String {
        alternatives.joined().joined(separator: " ")
    }

    /// The letter and digit runs of a text, without case or accents, as the
    /// search index keeps them.
    static func words(in text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// How many mistakes a word may have. Short words are near too many
    /// others, and a number with another digit is another number.
    private static func allowance(_ word: String) -> Int {
        if word.contains(where: \.isNumber) { return 0 }
        switch word.count {
        case ..<4: return 0
        case ..<8: return 1
        default: return 2
        }
    }

    // MARK: Comparing two words

    /// The best rank so far for one typed word, and every word that has it.
    private struct Nearest {
        let rank: Rank
        var words: Set<String>
    }

    /// Fewer mistakes first, then the same first letter, which is seldom
    /// mistyped, then a whole word before the start of a longer one.
    private struct Rank: Comparable {
        let mistakes: Int
        let firstLetterDiffers: Bool
        let isPartial: Bool

        static func < (left: Rank, right: Rank) -> Bool {
            if left.mistakes != right.mistakes { return left.mistakes < right.mistakes }
            if left.firstLetterDiffers != right.firstLetterDiffers { return right.firstLetterDiffers }
            return !left.isPartial && right.isPartial
        }
    }

    /// The edit distance (with swaps) from what was typed to `term`, or to
    /// the start of it, as the word may be half typed. `word` is the part of
    /// the term that was meant. Nil past the allowance.
    private static func compare(
        _ typed: [Unicode.Scalar], with term: [Unicode.Scalar], allowance: Int
    ) -> (rank: Rank, word: String)? {
        guard term.count >= typed.count - allowance else { return nil }
        // A longer start of the term could only be further away.
        let columns = min(term.count, typed.count + allowance)
        var beforePrevious = [Int](repeating: 0, count: columns + 1)
        var previous = Array(0...columns)
        var current = previous
        for row in 1...typed.count {
            current[0] = row
            var best = row
            for column in stride(from: 1, through: columns, by: 1) {
                let isSame = typed[row - 1] == term[column - 1]
                var cost = min(previous[column - 1] + (isSame ? 0 : 1), previous[column] + 1, current[column - 1] + 1)
                if row > 1, column > 1, typed[row - 1] == term[column - 2], typed[row - 2] == term[column - 1] {
                    cost = min(cost, beforePrevious[column - 2] + 1)
                }
                current[column] = cost
                best = min(best, cost)
            }
            if best > allowance { return nil }
            (beforePrevious, previous, current) = (previous, current, beforePrevious)
        }
        guard let mistakes = previous.min(), mistakes <= allowance,
            // The longest of equally near starts says the most about the word.
            let length = previous.lastIndex(of: mistakes), length > 0
        else { return nil }
        var word = String.UnicodeScalarView()
        word.append(contentsOf: term[..<length])
        return (
            Rank(mistakes: mistakes, firstLetterDiffers: typed[0] != term[0], isPartial: length < term.count),
            String(word)
        )
    }
}
