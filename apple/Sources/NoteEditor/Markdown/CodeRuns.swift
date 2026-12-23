import DesignKit
import Foundation

/// The tokens of the code blocks styled in one restyle pass, by the index of
/// each block's first body line. A block is tokenized whole, since a comment
/// or string can span lines, and then each of its lines takes its share.
final class CodeTokenCache {
    var tokens: [Int: [CodeToken]] = [:]
}

/// The syntax runs of one line of a code block.
enum CodeRuns {
    static func runs(
        forLine index: Int, in document: MarkdownDocument, text: NSString, cache: CodeTokenCache
    ) -> [StyledRun] {
        guard let body = body(around: index, in: document), CodeHighlighter.supports(body.language) else {
            return []
        }
        let tokens = cache.tokens[body.first] ?? tokenize(body, in: document, text: text)
        cache.tokens[body.first] = tokens
        let line = document.lines[index].range
        var runs: [StyledRun] = []
        var position = firstToken(endingAfter: line.location, in: tokens)
        while position < tokens.count, tokens[position].range.location < NSMaxRange(line) {
            let clipped = NSIntersectionRange(tokens[position].range, line)
            if clipped.length > 0 { runs.append(StyledRun(range: clipped, style: .syntax(tokens[position].kind))) }
            position += 1
        }
        return runs
    }

    private struct Body {
        var first: Int
        var last: Int
        var language: String
    }

    /// The body lines of the code block holding `index`, and its language.
    private static func body(around index: Int, in document: MarkdownDocument) -> Body? {
        let lines = document.lines
        var first = index
        while first > 0, lines[first - 1].kind == .codeBody { first -= 1 }
        guard first > 0, case .codeFence(opening: true, let language) = lines[first - 1].kind else { return nil }
        var last = index
        while last + 1 < lines.count, lines[last + 1].kind == .codeBody { last += 1 }
        return Body(first: first, last: last, language: language)
    }

    private static func tokenize(_ body: Body, in document: MarkdownDocument, text: NSString) -> [CodeToken] {
        let start = document.lines[body.first].range.location
        let range = NSRange(location: start, length: NSMaxRange(document.lines[body.last].range) - start)
        return CodeHighlighter.tokens(in: text.substring(with: range), language: body.language).map {
            CodeToken(range: NSRange(location: $0.range.location + start, length: $0.range.length), kind: $0.kind)
        }
    }

    /// The first token that ends after `location` (tokens are in order).
    private static func firstToken(endingAfter location: Int, in tokens: [CodeToken]) -> Int {
        var low = 0
        var high = tokens.count
        while low < high {
            let middle = (low + high) / 2
            if NSMaxRange(tokens[middle].range) <= location {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
