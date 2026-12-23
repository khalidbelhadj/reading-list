import Foundation

/// The one formula being edited: its source shows, with a live result under
/// it. All others stay typeset, and the caret steps over them as over one
/// character until one is opened.
struct OpenMath: Equatable {
    /// With its dollars.
    var range: NSRange
    /// How many dollars are on each side.
    var delimiter: Int
    var isEquation: Bool

    var inlineRange: NSRange? { isEquation ? nil : range }

    /// Where its LaTeX is. For an equation, with the line breaks next to the dollars.
    var content: NSRange {
        NSRange(location: range.location + delimiter, length: max(0, range.length - 2 * delimiter))
    }

    func holds(_ selection: NSRange) -> Bool {
        selection.location >= range.location && NSMaxRange(selection) <= NSMaxRange(range)
    }

    /// Where it is after an edit; nil when the edit broke its dollars.
    func after(edit: NSRange, replacementLength: Int) -> OpenMath? {
        let delta = replacementLength - edit.length
        var moved = self
        if edit.location >= NSMaxRange(range) { return self }
        if NSMaxRange(edit) <= range.location {
            moved.range.location += delta
            return moved
        }
        guard edit.location >= content.location, NSMaxRange(edit) <= NSMaxRange(content) else { return nil }
        moved.range.length += delta
        return moved
    }
}

/// What the styling of math depends on besides the text.
struct MathState: Equatable {
    var open: OpenMath?
    /// The last LaTeX in `open` that could be read, shown while what is typed cannot.
    var lastGood: String?
    /// The caret is at the end of a `\command`: too early to call it unknown.
    var isMidCommand = false
}

/// The live result under an inline formula while it is written.
struct InlineMathPreview: Equatable {
    /// The source it belongs to; the view puts the result under it.
    var range: NSRange
    var latex: String
    /// `latex` is the last version that could be read, not what is written.
    var isStale = false
    var problem: String?
}
