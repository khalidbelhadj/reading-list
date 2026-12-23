import CoreGraphics
import DesignKit
import Foundation

/// What a line of markdown is, block-wise. Inline styling (bold, links)
/// lives in `StyledRun`s on top of this.
enum LineKind: Equatable {
    case blank
    case paragraph
    case heading(level: Int)
    case quote
    case bullet
    case ordered(number: Int)
    case task(checked: Bool)
    case rule
    case codeFence(opening: Bool, language: String)
    case codeBody
    case cardOpen
    case cardSeparator
    case cardClose
}

enum CardSide: Equatable {
    case front, back
}

enum BlockKind: Equatable {
    case code, card
}

/// A fenced block: a code block or a card, from its opening line to its
/// closing line (or the end of the text for an unclosed code block).
struct Block: Equatable {
    var kind: BlockKind
    var lines: Range<Int>
    /// Characters, including every line's terminator.
    var range: NSRange
}

struct MarkdownLine {
    /// The line without its terminator, in UTF-16 offsets of the whole text.
    var range: NSRange
    /// The line with its "\n", which is what a paragraph style applies to.
    var fullRange: NSRange
    var kind: LineKind = .paragraph
    /// List nesting, from the leading spaces.
    var depth = 0
    /// Where the line's content begins, after its markers.
    var contentStart: Int
    var block: Int?
    var inCard = false
    var cardSide: CardSide?
}

enum InlineStyle: Equatable {
    case bold, italic, strike, code, image
    case link(String)
    /// A token in a code block: sets only the colour.
    case syntax(CodeTokenKind)
}

struct StyledRun: Equatable {
    var range: NSRange
    var style: InlineStyle
}

/// Syntax characters: faded while the caret is on the line, hidden otherwise.
struct Marker: Equatable {
    enum Mode: Equatable {
        /// Faded on the caret's line, hidden elsewhere (Obsidian live preview).
        case hideOffLine
        /// Always shown, faded (the numbers of an ordered list).
        case fadeAlways
        /// Always hidden, because the layout fragment draws something instead
        /// (a task's checkbox).
        case hideAlways
        /// Hidden unless the caret or selection touches `span` (a link's
        /// brackets and url): a long url shown for the whole line would
        /// reflow the paragraph whenever the caret enters it.
        case hideOutsideSpan(NSRange)
    }

    var range: NSRange
    var mode: Mode
}

/// What a layout fragment draws behind or beside a paragraph's text.
struct BlockDecoration: Hashable {
    enum Container: Hashable { case card, code }
    /// `single`: a block of one line (an unclosed fence just typed), rounded all round.
    enum Part: Hashable { case top, middle, divider, bottom, single }
    enum Glyph: Hashable {
        case bullet
        case task(checked: Bool)
        case quote
        case rule
    }

    var container: Container?
    var part: Part = .middle
    var glyph: Glyph?
    /// Where the glyph sits, from the text column's left edge.
    var glyphX: CGFloat = 0
    /// The caret is on this line, so its markers show as faded text.
    var revealed = false
    /// The language of a code block, drawn on its top bar.
    var label: String?
}

struct LineStyling: Equatable {
    var runs: [StyledRun] = []
    var markers: [Marker] = []
    var decoration: BlockDecoration?
    /// An ordered item's "1." and the space after it: the view pads the
    /// space so the text starts at the same x whatever the number is.
    var numberGutter: NSRange?
}

/// Sizes in points that the styler (for indents) and the view layer share.
enum Metrics {
    static let cardInset: CGFloat = 14
    static let codeInset: CGFloat = 14
    /// A fence row outside a card (a code block's first and last row, and a
    /// card's closing row): its padding when hidden, room for the faded fence when shown.
    static let fenceRowHeight: CGFloat = 20
    static let listIndent: CGFloat = 20
    /// Bullets, tasks and numbers share one text column.
    static let listHang: CGFloat = 24
    static let taskHang: CGFloat = 24
    static let quoteInset: CGFloat = 16
    static let orderedHang: CGFloat = 24
}
