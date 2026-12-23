import Foundation

/// One left-to-right pass over a block of code. At each position it tries,
/// in order: a line comment (or other rest-of-line rule), a block comment, a
/// string, a character literal, a number and a word; anything else is
/// punctuation and stays plain.
struct CodeScanner {
    let units: [UInt16]
    let language: CodeLanguage
    private(set) var tokens: [CodeToken] = []
    private var position = 0

    init(units: [UInt16], language: CodeLanguage) {
        self.units = units
        self.language = language
    }

    mutating func run() {
        while position < units.count {
            if scanCommand() || scanLineRule() || scanBlockComment() || scanString() || scanCharacter()
                || scanNumber() || scanWord()
            {
                continue
            }
            position += 1
        }
    }

    // MARK: Rules

    /// LaTeX: `\frac` or `\%` is a command, coloured as a keyword, and the
    /// environment in `\begin{align*}` is coloured as a type. Commands come
    /// first so `\%` isn't read as a comment.
    private mutating func scanCommand() -> Bool {
        guard language.backslashCommands, units[position] == Unit.backslash, position + 1 < units.count,
            units[position + 1] != Unit.newline
        else { return false }
        let start = position
        position += 1
        if Unit.isLetter(units[position]) {
            while position < units.count, Unit.isLetter(units[position]) { position += 1 }
        } else {
            position += 1
        }
        emit(.keyword, from: start)
        let name = String(decoding: units[(start + 1)..<position], as: UTF16.self)
        if name == "begin" || name == "end" { scanEnvironment() }
        return true
    }

    private mutating func scanEnvironment() {
        guard position < units.count, units[position] == Unit.openBrace else { return }
        var end = position + 1
        while end < units.count, units[end] != Unit.closeBrace, units[end] != Unit.newline { end += 1 }
        guard end < units.count, units[end] == Unit.closeBrace else { return }
        position += 1
        let start = position
        position = end
        emit(.type, from: start)
        position = end + 1
    }

    private mutating func scanLineRule() -> Bool {
        for rule in language.lineRules where matches(rule.prefix, at: position) {
            if rule.atLineStart, !onlySpaceBefore(position) { continue }
            if rule.afterSpace, position > 0, !Unit.isSpaceOrNewline(units[position - 1]) { continue }
            let start = position
            while position < units.count, units[position] != Unit.newline { position += 1 }
            emit(rule.kind, from: start)
            return true
        }
        return false
    }

    private mutating func scanBlockComment() -> Bool {
        for rule in language.blockComments where matches(rule.open, at: position) {
            let start = position
            position += rule.open.count
            var depth = 1
            while position < units.count, depth > 0 {
                if matches(rule.close, at: position) {
                    depth -= 1
                    position += rule.close.count
                } else if rule.nests, matches(rule.open, at: position) {
                    depth += 1
                    position += rule.open.count
                } else {
                    position += 1
                }
            }
            emit(.comment, from: start)
            return true
        }
        return false
    }

    /// A string runs to its closing delimiter; one that may not span lines
    /// stops at the end of its line when it is never closed, so a stray quote
    /// colours one line, not the rest of the block.
    private mutating func scanString() -> Bool {
        for rule in language.strings where matches(rule.open, at: position) {
            let start = position
            position += rule.open.count
            while position < units.count {
                if rule.escapes, units[position] == Unit.backslash {
                    position += 2
                } else if matches(rule.close, at: position) {
                    position += rule.close.count
                    break
                } else if !rule.multiline, units[position] == Unit.newline {
                    break
                } else {
                    position += 1
                }
            }
            position = min(position, units.count)
            emit(.string, from: start)
            return true
        }
        return false
    }

    /// `'a'`, `'\n'` or `'\u{1F600}'`: a quote only starts one when it closes
    /// right after, so Rust lifetimes and OCaml type variables stay plain.
    private mutating func scanCharacter() -> Bool {
        guard language.charLiterals, units[position] == Unit.quote else { return false }
        var end = position + 1
        guard end < units.count, units[end] != Unit.newline, units[end] != Unit.quote else { return false }
        if units[end] == Unit.backslash {
            end += 2
            while end < units.count, end - position < 12, units[end] != Unit.quote, units[end] != Unit.newline {
                end += 1
            }
        } else {
            end += UTF16.isLeadSurrogate(units[end]) ? 2 : 1
        }
        guard end < units.count, units[end] == Unit.quote else { return false }
        let start = position
        position = end + 1
        emit(.string, from: start)
        return true
    }

    /// `42`, `3.14`, `0xFF`, `1_000`, `12px`: a digit, then letters, digits
    /// and underscores, and a dot only when a digit follows it (`0..<10` is
    /// two numbers).
    private mutating func scanNumber() -> Bool {
        guard Unit.isDigit(units[position]) else { return false }
        let start = position
        while position < units.count {
            if Unit.isWord(units[position]) {
                position += 1
            } else if units[position] == Unit.dot, position + 1 < units.count, Unit.isDigit(units[position + 1]) {
                position += 1
            } else {
                break
            }
        }
        emit(.number, from: start)
        return true
    }

    private mutating func scanWord() -> Bool {
        let start = position
        let unit = units[position]
        if language.directivePrefixes.contains(unit), position + 1 < units.count, Unit.isWord(units[position + 1]) {
            // `#include`, `@objc`, `@import`: a directive or attribute, coloured as a keyword.
            position += 1
            consumeWord()
            emit(.keyword, from: start)
            return true
        }
        guard Unit.isWordStart(unit) else { return false }
        consumeWord()
        if let kind = classify(from: start, to: position) { emit(kind, from: start) }
        return true
    }

    private mutating func consumeWord() {
        while position < units.count {
            let unit = units[position]
            let joinsWord =
                language.hyphenatedWords && unit == Unit.dash && position + 1 < units.count
                && Unit.isWord(units[position + 1])
            guard Unit.isWord(unit) || joinsWord else { break }
            position += 1
        }
    }

    private func classify(from start: Int, to end: Int) -> CodeTokenKind? {
        let word = String(decoding: units[start..<end], as: UTF16.self)
        let key = language.caseInsensitive ? word.lowercased() : word
        if language.keywords.contains(key) { return .keyword }
        if language.types.contains(key) { return .type }
        // `String` and `HTTPClient` are types; `MAX_SIZE` is a constant.
        if language.capitalizedTypes, Unit.isUpper(units[start]), units[start..<end].contains(where: Unit.isLower) {
            return .type
        }
        if language.tagNames, isTagName(at: start) { return .keyword }
        if language.keysBeforeColon, isKey(endingAt: end) { return .keyword }
        return nil
    }

    // MARK: Helpers

    private mutating func emit(_ kind: CodeTokenKind, from start: Int) {
        guard position > start else { return }
        tokens.append(CodeToken(range: NSRange(location: start, length: position - start), kind: kind))
    }

    private func matches(_ text: [UInt16], at index: Int) -> Bool {
        guard !text.isEmpty, index + text.count <= units.count else { return false }
        for offset in text.indices where units[index + offset] != text[offset] { return false }
        return true
    }

    private func onlySpaceBefore(_ index: Int) -> Bool {
        var previous = index - 1
        while previous >= 0, Unit.isSpace(units[previous]) { previous -= 1 }
        return previous < 0 || units[previous] == Unit.newline
    }

    /// `<div` or `</div`.
    private func isTagName(at start: Int) -> Bool {
        guard start > 0 else { return false }
        if units[start - 1] == Unit.less { return true }
        return start > 1 && units[start - 1] == Unit.slash && units[start - 2] == Unit.less
    }

    /// `key:` followed by a space or the end of the line (so a url's `https:` isn't one).
    private func isKey(endingAt end: Int) -> Bool {
        var index = end
        while index < units.count, Unit.isSpace(units[index]) { index += 1 }
        guard index < units.count, units[index] == Unit.colon else { return false }
        return index + 1 == units.count || Unit.isSpaceOrNewline(units[index + 1])
    }
}

/// The UTF-16 code units the scanner compares against.
enum Unit {
    static let newline: UInt16 = 0x0A
    static let carriageReturn: UInt16 = 0x0D
    static let space: UInt16 = 0x20
    static let tab: UInt16 = 0x09
    static let backslash: UInt16 = 0x5C
    static let quote: UInt16 = 0x27
    static let dot: UInt16 = 0x2E
    static let colon: UInt16 = 0x3A
    static let less: UInt16 = 0x3C
    static let slash: UInt16 = 0x2F
    static let dash: UInt16 = 0x2D
    static let underscore: UInt16 = 0x5F
    static let dollar: UInt16 = 0x24
    static let openBrace: UInt16 = 0x7B
    static let closeBrace: UInt16 = 0x7D

    static func isDigit(_ unit: UInt16) -> Bool { unit >= 0x30 && unit <= 0x39 }
    static func isUpper(_ unit: UInt16) -> Bool { unit >= 0x41 && unit <= 0x5A }
    static func isLower(_ unit: UInt16) -> Bool { unit >= 0x61 && unit <= 0x7A }
    static func isLetter(_ unit: UInt16) -> Bool { isUpper(unit) || isLower(unit) }
    static func isSpace(_ unit: UInt16) -> Bool { unit == space || unit == tab }
    static func isSpaceOrNewline(_ unit: UInt16) -> Bool {
        isSpace(unit) || unit == newline || unit == carriageReturn
    }
    /// Letters, `_`, `$` and anything outside ASCII.
    static func isWordStart(_ unit: UInt16) -> Bool {
        isUpper(unit) || isLower(unit) || unit == underscore || unit == dollar || unit > 0x7F
    }
    static func isWord(_ unit: UInt16) -> Bool { isWordStart(unit) || isDigit(unit) }
}
