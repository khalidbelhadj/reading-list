import DesignKit
import Foundation
import ReadingCore

/// Finds bold, italic, strikethrough, code, links and images inside one
/// line. Works on UTF-16 so every range is exact; `base` is the line's
/// offset in the whole text.
struct InlineParser {
    private let chars: [UInt16]
    private let base: Int
    private let openInline: NSRange?
    private(set) var runs: [StyledRun] = []
    private(set) var markers: [Marker] = []

    init(line: [UInt16], base: Int, openInline: NSRange? = nil) {
        chars = line
        self.base = base
        self.openInline = openInline
    }

    mutating func parse(from start: Int, to end: Int) {
        var index = start
        while index < end {
            let unit = chars[index]
            switch unit {
            case Ch.backslash:
                // A hard break (a backslash ending the line) or an escape (`\~` keeps the
                // tilde literal): either way the backslash is syntax, hidden off the line.
                if index == end - 1 || Ch.isPunctuation(chars[index + 1]) {
                    markers.append(Marker(range: range(index, index + 1), mode: .hideOffLine))
                }
                index += 2
            case Ch.backtick: index = codeSpan(at: index, end: end)
            case Ch.dollar: index = math(at: index, end: end)
            case Ch.bang where index + 1 < end && chars[index + 1] == Ch.openBracket:
                index = link(at: index, end: end, isImage: true)
            case Ch.openBracket: index = link(at: index, end: end, isImage: false)
            case Ch.star, Ch.underscore, Ch.tilde: index = emphasis(at: index, end: end)
            case 0x68 where startsWithScheme(at: index, end: end): index = bareLink(at: index, end: end)
            default: index += 1
            }
        }
    }

    // MARK: Pieces

    private func range(_ start: Int, _ end: Int) -> NSRange {
        NSRange(location: base + start, length: end - start)
    }

    private func runLength(at index: Int, of unit: UInt16, end: Int) -> Int {
        var count = 0
        while index + count < end, chars[index + count] == unit { count += 1 }
        return count
    }

    private mutating func codeSpan(at index: Int, end: Int) -> Int {
        let ticks = runLength(at: index, of: Ch.backtick, end: end)
        var search = index + ticks
        while search < end {
            if chars[search] == Ch.backtick {
                let closing = runLength(at: search, of: Ch.backtick, end: end)
                if closing == ticks {
                    markers.append(Marker(range: range(index, index + ticks), mode: .hideOffLine))
                    markers.append(Marker(range: range(search, search + ticks), mode: .hideOffLine))
                    runs.append(StyledRun(range: range(index + ticks, search), style: .code))
                    return search + ticks
                }
                search += closing
            } else {
                search += 1
            }
        }
        return index + ticks
    }

    /// The formula that opens here. The one being edited is math as it stands, readable or not.
    private func formula(at index: Int, end: Int) -> MathScanner.Inline? {
        if let openInline, openInline.location == base + index, index + openInline.length <= end {
            let close = index + openInline.length
            let width = openInline.length >= 4 && chars[index + 1] == Ch.dollar ? 2 : 1
            return MathScanner.Inline(range: index..<close, content: (index + width)..<(close - width))
        }
        return MathScanner.inline(in: chars, at: index, end: end)
    }

    private mutating func math(at index: Int, end: Int) -> Int {
        guard let found = formula(at: index, end: end) else {
            return index + runLength(at: index, of: Ch.dollar, end: end)
        }
        markers.append(Marker(range: range(index, found.content.lowerBound), mode: .fadeAlways))
        markers.append(Marker(range: range(found.content.upperBound, found.range.upperBound), mode: .fadeAlways))
        let latex = String(decoding: chars[found.content], as: UTF16.self)
        runs.append(StyledRun(range: range(index, found.range.upperBound), style: .math(latex)))
        return found.range.upperBound
    }

    private mutating func emphasis(at index: Int, end: Int) -> Int {
        let unit = chars[index]
        let count = runLength(at: index, of: unit, end: end)
        if unit == Ch.tilde {
            guard count == 2, let close = closing(unit, count: 2, after: index + 2, end: end) else {
                return index + count
            }
            wrap(.strike, open: index, markerLength: 2, close: close, end: end)
            return close + 2
        }
        let width = min(count, 3)
        guard canOpen(at: index + width, unit: unit, before: index),
            let close = closing(unit, count: width, after: index + width, end: end)
        else { return index + count }
        switch width {
        case 1: wrap(.italic, open: index, markerLength: 1, close: close, end: end)
        case 2: wrap(.bold, open: index, markerLength: 2, close: close, end: end)
        default:
            runs.append(StyledRun(range: range(index + 3, close), style: .italic))
            wrap(.bold, open: index, markerLength: 3, close: close, end: end)
        }
        return close + width
    }

    /// Opening needs a non-space after it; `_` also refuses to open inside a
    /// word, so snake_case stays plain.
    private func canOpen(at next: Int, unit: UInt16, before index: Int) -> Bool {
        guard next < chars.count, !Ch.isSpace(chars[next]) else { return false }
        if unit == Ch.underscore, index > 0, Ch.isAlphanumeric(chars[index - 1]) { return false }
        return true
    }

    private mutating func wrap(_ style: InlineStyle, open: Int, markerLength: Int, close: Int, end: Int) {
        markers.append(Marker(range: range(open, open + markerLength), mode: .hideOffLine))
        markers.append(Marker(range: range(close, close + markerLength), mode: .hideOffLine))
        runs.append(StyledRun(range: range(open + markerLength, close), style: style))
        parse(from: open + markerLength, to: close)
    }

    /// The start of the closing run of exactly `count` (or more, for the
    /// last pass) that has a non-space before it.
    private func closing(_ unit: UInt16, count: Int, after start: Int, end: Int) -> Int? {
        var index = start
        while index < end {
            let current = chars[index]
            if current == Ch.backslash {
                index += 2
            } else if current == Ch.backtick {
                index += runLength(at: index, of: Ch.backtick, end: end)
            } else if current == Ch.dollar, let found = formula(at: index, end: end) {
                index = found.range.upperBound
            } else if current == unit {
                let length = runLength(at: index, of: unit, end: end)
                if length >= count, index > start, !Ch.isSpace(chars[index - 1]),
                    !(unit == Ch.underscore && index + count < chars.count && Ch.isAlphanumeric(chars[index + count]))
                {
                    if length == count { return index }
                    if count > 1 { return index + length - count }
                }
                index += length
            } else {
                index += 1
            }
        }
        return nil
    }

    // MARK: Links

    private mutating func link(at index: Int, end: Int, isImage: Bool) -> Int {
        let open = isImage ? index + 1 : index
        guard let close = matching(Ch.openBracket, Ch.closeBracket, from: open, end: end),
            close + 1 < end, chars[close + 1] == Ch.openParen,
            let paren = matching(Ch.openParen, Ch.closeParen, from: close + 1, end: end)
        else { return index + (isImage ? 2 : 1) }
        let url = urlString(from: close + 2, to: paren)
        if isImage {
            runs.append(StyledRun(range: range(index, paren + 1), style: .image))
            markers.append(Marker(range: range(index, open + 1), mode: .fadeAlways))
            markers.append(Marker(range: range(close, paren + 1), mode: .fadeAlways))
            return paren + 1
        }
        let span = range(open, paren + 1)
        if let id = URL(string: url).flatMap(ItemLink.appItemID(from:)) {
            let words = String(decoding: chars[(open + 1)..<close], as: UTF16.self)
            runs.append(StyledRun(range: span, style: .itemLink(id: id, words: words)))
            return paren + 1
        }
        markers.append(Marker(range: range(open, open + 1), mode: .hideOutsideSpan(span)))
        markers.append(Marker(range: range(close, paren + 1), mode: .hideOutsideSpan(span)))
        runs.append(StyledRun(range: range(open + 1, close), style: .link(url)))
        parse(from: open + 1, to: close)
        return paren + 1
    }

    private func urlString(from start: Int, to end: Int) -> String {
        let raw = String(decoding: chars[start..<end], as: UTF16.self)
        let first = raw.split(separator: " ").first.map(String.init) ?? ""
        return first.trimmingCharacters(in: CharacterSet(charactersIn: "<>"))
    }

    private func matching(_ open: UInt16, _ close: UInt16, from start: Int, end: Int) -> Int? {
        var depth = 0
        var index = start
        while index < end {
            let unit = chars[index]
            if unit == Ch.backslash {
                index += 2
                continue
            }
            if unit == open {
                depth += 1
            } else if unit == close {
                depth -= 1
                if depth == 0 { return index }
            }
            index += 1
        }
        return nil
    }

    private func startsWithScheme(at index: Int, end: Int) -> Bool {
        if index > 0, Ch.isAlphanumeric(chars[index - 1]) { return false }
        for scheme in ["http://", "https://"] {
            let units = Array(scheme.utf16)
            if index + units.count < end, Array(chars[index..<(index + units.count)]) == units { return true }
        }
        return false
    }

    private mutating func bareLink(at index: Int, end: Int) -> Int {
        var stop = index
        while stop < end, !Ch.isSpace(chars[stop]), chars[stop] != Ch.closeAngle { stop += 1 }
        let trailing: Set<UInt16> = [0x2E, 0x2C, 0x3B, 0x3A, 0x21, 0x3F, Ch.closeParen, Ch.closeBracket]
        while stop > index + 8, trailing.contains(chars[stop - 1]) { stop -= 1 }
        let url = String(decoding: chars[index..<stop], as: UTF16.self)
        runs.append(StyledRun(range: range(index, stop), style: .link(url)))
        return stop
    }
}
