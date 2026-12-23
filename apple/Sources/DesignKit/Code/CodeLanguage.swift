import Foundation

/// How one language looks to `CodeScanner`: its words and its comment and
/// string syntax. Adding a language is adding a table in CodeLanguages.swift.
struct CodeLanguage: Sendable {
    /// A rule that colours the rest of the line: `// comment`, a markdown heading.
    struct LineRule: Sendable {
        var prefix: [UInt16]
        var kind: CodeTokenKind = .comment
        /// Only where nothing but spaces comes before it on the line.
        var atLineStart = false
        /// Only after a space or at the start of a line (shell's `#`, so `$#` isn't one).
        var afterSpace = false

        init(_ prefix: String, kind: CodeTokenKind = .comment, atLineStart: Bool = false, afterSpace: Bool = false) {
            self.prefix = Array(prefix.utf16)
            self.kind = kind
            self.atLineStart = atLineStart
            self.afterSpace = afterSpace
        }
    }

    struct BlockComment: Sendable {
        var open: [UInt16]
        var close: [UInt16]
        /// Swift, Rust, Odin and OCaml comments nest.
        var nests: Bool

        init(_ open: String, _ close: String, nests: Bool = false) {
            self.open = Array(open.utf16)
            self.close = Array(close.utf16)
            self.nests = nests
        }
    }

    struct StringRule: Sendable {
        var open: [UInt16]
        var close: [UInt16]
        var multiline: Bool
        var escapes: Bool

        init(_ open: String, _ close: String? = nil, multiline: Bool = false, escapes: Bool = true) {
            self.open = Array(open.utf16)
            self.close = Array((close ?? open).utf16)
            self.multiline = multiline
            self.escapes = escapes
        }
    }

    var keywords: Set<String> = []
    /// Built-in type names that aren't capitalised (`int`, `u8`, `str`).
    var types: Set<String> = []
    var lineRules: [LineRule] = []
    var blockComments: [BlockComment] = []
    /// Longest opening first: `"""` before `"`.
    var strings: [StringRule] = []
    /// `'a'` is a character, not the start of a string.
    var charLiterals = false
    /// Characters that make the word after them a directive or attribute: `#`, `@`.
    var directivePrefixes: Set<UInt16> = []
    /// A word starting with a capital and holding a lowercase letter is a type.
    var capitalizedTypes = true
    var caseInsensitive = false
    /// `font-size`, `runs-on`: a hyphen between letters stays in the word.
    var hyphenatedWords = false
    /// `key:` is a key (YAML, CSS).
    var keysBeforeColon = false
    /// The word after `<` or `</` is a tag (HTML).
    var tagNames = false
    /// `\command` is a keyword (LaTeX).
    var backslashCommands = false

    /// The table for a fence's language word, by name or alias, any case.
    static func named(_ name: String) -> CodeLanguage? {
        byName[name.lowercased()]
    }

    private static let byName: [String: CodeLanguage] = {
        var table: [String: CodeLanguage] = [:]
        for (names, language) in all {
            for name in names { table[name] = language }
        }
        return table
    }()

    /// Space- or newline-separated words.
    static func words(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: \.isWhitespace).map(String.init))
    }

    static let slashComments = [LineRule("//")]
    static let cComment = BlockComment("/*", "*/")
    static let nestedCComment = BlockComment("/*", "*/", nests: true)
    static let doubleQuoted = StringRule("\"")
    static let at = Set("@".utf16)
    static let hash = Set("#".utf16)
}
