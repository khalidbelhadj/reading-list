import Foundation

/// A three-way merge of notes, line based (diff3). `base` is the notes as the
/// server last confirmed them, `mine` the local edit, `theirs` what the
/// server holds now. Changes that touch different lines merge cleanly; when
/// both sides changed the same lines, both versions are kept, mine first,
/// with a blank line between. A card or sticky block counts as one line, so a
/// block is never split between the two sides.
enum NotesMerge {
    /// A changed region: replaces `base[range]` with `lines`.
    struct Hunk: Equatable {
        var range: Range<Int>
        var lines: [String]
    }

    static func merge(base: String, mine: String, theirs: String) -> String {
        if mine == theirs || theirs == base { return mine }
        if mine == base { return theirs }
        let baseUnits = units(base)
        let mineHunks = hunks(from: baseUnits, to: units(mine))
        let theirHunks = hunks(from: baseUnits, to: units(theirs))
        return combine(base: baseUnits, mine: mineHunks, theirs: theirHunks).joined(separator: "\n")
    }

    /// Lines, with each card and sticky block joined into one unit.
    static func units(_ notes: String) -> [String] {
        let lines = CardScanner.lines(of: notes)
        var result: [String] = []
        var index = 0
        let blocks = CardScanner.scan(lines).map(\.lines) + StickyFormat.blocks(in: lines)
        for block in blocks.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            result.append(contentsOf: lines[index..<block.lowerBound])
            result.append(lines[block].joined(separator: "\n"))
            index = block.upperBound + 1
        }
        result.append(contentsOf: lines[index...])
        return result
    }

    // MARK: Diff

    /// The regions where `side` differs from `base`.
    static func hunks(from base: [String], to side: [String]) -> [Hunk] {
        var start = 0
        while start < base.count, start < side.count, base[start] == side[start] { start += 1 }
        var baseEnd = base.count
        var sideEnd = side.count
        while baseEnd > start, sideEnd > start, base[baseEnd - 1] == side[sideEnd - 1] {
            baseEnd -= 1
            sideEnd -= 1
        }
        let matches = longestCommonSubsequence(Array(base[start..<baseEnd]), Array(side[start..<sideEnd]))
        var result: [Hunk] = []
        var basePosition = start
        var sidePosition = start
        for (baseIndex, sideIndex) in matches.map({ ($0.0 + start, $0.1 + start) }) + [(baseEnd, sideEnd)] {
            if basePosition < baseIndex || sidePosition < sideIndex {
                result.append(Hunk(range: basePosition..<baseIndex, lines: Array(side[sidePosition..<sideIndex])))
            }
            basePosition = baseIndex + 1
            sidePosition = sideIndex + 1
        }
        return result
    }

    /// Index pairs of one longest common subsequence.
    private static func longestCommonSubsequence(_ left: [String], _ right: [String]) -> [(Int, Int)] {
        guard !left.isEmpty, !right.isEmpty else { return [] }
        let width = right.count + 1
        var table = [Int32](repeating: 0, count: (left.count + 1) * width)
        for row in stride(from: left.count - 1, through: 0, by: -1) {
            for column in stride(from: right.count - 1, through: 0, by: -1) {
                table[row * width + column] =
                    left[row] == right[column]
                    ? table[(row + 1) * width + column + 1] + 1
                    : max(table[(row + 1) * width + column], table[row * width + column + 1])
            }
        }
        var pairs: [(Int, Int)] = []
        var row = 0
        var column = 0
        while row < left.count, column < right.count {
            if left[row] == right[column] {
                pairs.append((row, column))
                row += 1
                column += 1
            } else if table[(row + 1) * width + column] >= table[row * width + column + 1] {
                row += 1
            } else {
                column += 1
            }
        }
        return pairs
    }

    // MARK: Combine

    private struct Tagged {
        let hunk: Hunk
        let isMine: Bool
    }

    private static func overlap(_ left: Hunk, _ right: Hunk) -> Bool {
        if left.range.isEmpty, right.range.isEmpty { return left.range.lowerBound == right.range.lowerBound }
        return left.range.lowerBound < right.range.upperBound && right.range.lowerBound < left.range.upperBound
    }

    private static func combine(base: [String], mine: [Hunk], theirs: [Hunk]) -> [String] {
        let all = (mine.map { Tagged(hunk: $0, isMine: true) } + theirs.map { Tagged(hunk: $0, isMine: false) })
            .sorted {
                ($0.hunk.range.lowerBound, $0.hunk.range.upperBound) < (
                    $1.hunk.range.lowerBound, $1.hunk.range.upperBound
                )
            }
        var output: [String] = []
        var position = 0
        var index = 0
        while index < all.count {
            var cluster = [all[index]]
            var upper = all[index].hunk.range.upperBound
            index += 1
            while index < all.count,
                cluster.contains(where: { overlap($0.hunk, all[index].hunk) })
                    || all[index].hunk.range.lowerBound < upper
            {
                cluster.append(all[index])
                upper = max(upper, all[index].hunk.range.upperBound)
                index += 1
            }
            let lower = cluster.map(\.hunk.range.lowerBound).min() ?? position
            output.append(contentsOf: base[position..<lower])
            output.append(contentsOf: resolve(cluster, lower: lower, upper: upper, base: base))
            position = upper
        }
        output.append(contentsOf: base[position...])
        return output
    }

    /// The text replacing `base[lower..<upper]` for one cluster of hunks.
    private static func resolve(_ cluster: [Tagged], lower: Int, upper: Int, base: [String]) -> [String] {
        let mineHunks = cluster.filter(\.isMine).map(\.hunk)
        let theirHunks = cluster.filter { !$0.isMine }.map(\.hunk)
        let mine = apply(mineHunks, to: base, lower: lower, upper: upper)
        let theirs = apply(theirHunks, to: base, lower: lower, upper: upper)
        let original = Array(base[lower..<upper])
        if mine == theirs || theirs == original { return mine }
        if mine == original { return theirs }
        return mine + [""] + theirs
    }

    private static func apply(_ hunks: [Hunk], to base: [String], lower: Int, upper: Int) -> [String] {
        var result: [String] = []
        var position = lower
        for hunk in hunks.sorted(by: { $0.range.lowerBound < $1.range.lowerBound }) {
            result.append(contentsOf: base[position..<hunk.range.lowerBound])
            result.append(contentsOf: hunk.lines)
            position = hunk.range.upperBound
        }
        result.append(contentsOf: base[position..<upper])
        return result
    }
}
