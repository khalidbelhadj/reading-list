import Foundation

/// What a span of code is, which decides its colour.
public enum CodeTokenKind: Sendable, Hashable {
    case keyword, type, string, number, comment
}

/// A span of code and what it is. `range` is in UTF-16 units of the source.
public struct CodeToken: Sendable, Hashable {
    public var range: NSRange
    public var kind: CodeTokenKind

    public init(range: NSRange, kind: CodeTokenKind) {
        self.range = range
        self.kind = kind
    }
}

/// Finds the keywords, types, strings, numbers and comments in code, from a
/// small table per language (`CodeLanguage`). It reads words, not grammar:
/// a function name is not told apart from a variable, which is fine for the
/// short snippets notes hold, and it runs on every keystroke in the editor.
public enum CodeHighlighter {
    /// Whether code in `language` (the word after a fence's backticks) gets colours.
    public static func supports(_ language: String) -> Bool {
        CodeLanguage.named(language) != nil
    }

    /// The tokens of `source`, in order; none for a language it doesn't know.
    public static func tokens(in source: String, language: String) -> [CodeToken] {
        guard let table = CodeLanguage.named(language) else { return [] }
        var scanner = CodeScanner(units: Array(source.utf16), language: table)
        scanner.run()
        return scanner.tokens
    }
}

extension AttributedString {
    /// `source` with its syntax coloured, for read-only code blocks.
    public static func highlightingCode(_ source: String, language: String?) -> AttributedString {
        var attributed = AttributedString(source)
        guard let language else { return attributed }
        for token in CodeHighlighter.tokens(in: source, language: language) {
            guard let range = Range(token.range, in: source), let target = Range(range, in: attributed) else {
                continue
            }
            attributed[target].foregroundColor = Theme.syntax(token.kind)
        }
        return attributed
    }
}
