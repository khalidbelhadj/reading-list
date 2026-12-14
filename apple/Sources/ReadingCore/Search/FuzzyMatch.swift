import Foundation

/// How well a query matches a text, and which characters matched.
public struct FuzzyMatch: Equatable, Sendable {
    public let score: Int
    /// Character offsets into the text, merged into runs, for highlighting.
    public let ranges: [Range<Int>]
}

/// Subsequence matching in the style of an editor's quick open: every query
/// character must appear in order, case and accents ignored, and the best
/// alignment wins. Matches at the start of the text or of a word, and runs
/// of consecutive characters, score higher; gaps cost a little.
public enum Fuzzy {
    private static let consecutiveBonus = 6
    private static let gapOpen = 3
    private static let gapExtend = 1

    /// The best match of `query` in `text`, or nil when some character is
    /// missing. An empty query matches everything with no ranges.
    public static func match(_ query: String, in text: String) -> FuzzyMatch? {
        let needle = query.filter { !$0.isWhitespace }.map(fold)
        if needle.isEmpty { return FuzzyMatch(score: 0, ranges: []) }
        let original = Array(text)
        let hay = original.map(fold)
        guard needle.count <= hay.count, isSubsequence(needle, of: hay) else { return nil }

        let rows = needle.count
        let columns = hay.count
        let unreachable = Int.min / 2
        var scores = [[Int]](repeating: [Int](repeating: unreachable, count: columns), count: rows)
        var from = [[Int]](repeating: [Int](repeating: -1, count: columns), count: rows)

        for row in 0..<rows {
            // The best earlier cell of the previous row to jump from over a gap.
            var run = unreachable
            var runIndex = -1
            for column in 0..<columns {
                if row > 0, column >= 2 {
                    let candidate = scores[row - 1][column - 2] - gapOpen
                    if run - gapExtend >= candidate {
                        run -= gapExtend
                    } else {
                        run = candidate
                        runIndex = column - 2
                    }
                    if run - gapExtend < unreachable / 2 { run = unreachable }
                }
                guard hay[column] == needle[row] else { continue }
                let base = 1 + bonus(original, column)
                if row == 0 {
                    scores[row][column] = base - min(column, 3)
                    continue
                }
                var best = unreachable
                var source = -1
                if column > 0, scores[row - 1][column - 1] > unreachable / 2 {
                    best = scores[row - 1][column - 1] + consecutiveBonus
                    source = column - 1
                }
                if run > unreachable / 2, run > best {
                    best = run
                    source = runIndex
                }
                if source >= 0 {
                    scores[row][column] = base + best
                    from[row][column] = source
                }
            }
        }

        guard let last = scores[rows - 1].indices.max(by: { scores[rows - 1][$0] < scores[rows - 1][$1] }),
            scores[rows - 1][last] > unreachable / 2
        else { return nil }
        var matched: [Int] = []
        var column = last
        for row in stride(from: rows - 1, through: 0, by: -1) {
            matched.append(column)
            column = from[row][column]
        }
        return FuzzyMatch(score: scores[rows - 1][last], ranges: runs(of: matched.reversed()))
    }

    /// The items that match, best first; ties keep their original order.
    public static func rank<Element>(
        _ elements: [Element], query: String, text: (Element) -> String
    ) -> [(element: Element, match: FuzzyMatch)] {
        elements.enumerated().compactMap { offset, element -> (Int, Element, FuzzyMatch)? in
            match(query, in: text(element)).map { (offset, element, $0) }
        }
        .sorted { $0.2.score != $1.2.score ? $0.2.score > $1.2.score : $0.0 < $1.0 }
        .map { ($0.1, $0.2) }
    }

    /// Where the words of `query` start words in `text`, as character
    /// offsets, merged: the highlight for a full-text match, which matches
    /// words as prefixes.
    public static func wordRanges(_ query: String, in text: String) -> [Range<Int>] {
        let words = query.split { !$0.isLetter && !$0.isNumber }.map { $0.map(fold) }
        let hay = Array(text)
        let folded = hay.map(fold)
        var found: [Range<Int>] = []
        for word in words where !word.isEmpty && word.count <= folded.count {
            for start in 0...(folded.count - word.count) {
                if start > 0, hay[start - 1].isLetter || hay[start - 1].isNumber { continue }
                if Array(folded[start..<(start + word.count)]) == word { found.append(start..<(start + word.count)) }
            }
        }
        var merged: [Range<Int>] = []
        for range in found.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = merged.last, range.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
            } else {
                merged.append(range)
            }
        }
        return merged
    }

    private static func fold(_ character: Character) -> Character {
        let folded = String(character).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return folded.count == 1 ? folded.first ?? character : character
    }

    private static func isSubsequence(_ needle: [Character], of hay: [Character]) -> Bool {
        var next = needle.startIndex
        for character in hay where next < needle.endIndex && character == needle[next] { next += 1 }
        return next == needle.endIndex
    }

    /// Extra credit for a match that starts the text, a word, or a camelCase hump.
    private static func bonus(_ text: [Character], _ index: Int) -> Int {
        guard index > 0 else { return 8 }
        let previous = text[index - 1]
        if !(previous.isLetter || previous.isNumber) { return 6 }
        if previous.isLowercase, text[index].isUppercase { return 4 }
        return 0
    }

    private static func runs(of indices: [Int]) -> [Range<Int>] {
        var result: [Range<Int>] = []
        for index in indices {
            if let last = result.last, last.upperBound == index {
                result[result.count - 1] = last.lowerBound..<(index + 1)
            } else {
                result.append(index..<(index + 1))
            }
        }
        return result
    }
}
