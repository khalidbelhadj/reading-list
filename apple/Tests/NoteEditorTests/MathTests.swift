import DesignKit
import Foundation
import Testing

@testable import NoteEditor

#if os(macOS)
    import AppKit
#endif

@Suite("Finding math")
struct MathScannerTests {
    private func formulas(_ text: String) -> [String] {
        let source = text as NSString
        let document = NoteEditor.MarkdownParser.parse(source)
        return document.lines.indices.flatMap { index in
            MarkdownStyler.styling(forLine: index, in: document, text: source).runs.compactMap { run in
                if case .math(let latex) = run.style { latex } else { nil }
            }
        }
    }

    private func equations(_ text: String) -> [String] {
        NoteEditor.MarkdownParser.parse(text as NSString).equations.map {
            (text as NSString).substring(with: $0.content)
        }
    }

    @Test func inlineFormulas() {
        #expect(formulas("a $x^2$ b") == ["x^2"])
        #expect(formulas("a $$x$$ b") == ["x"])
        #expect(formulas("the $n$th, $m$.") == ["n", "m"])
    }

    @Test func pricesAreNotMath() {
        #expect(formulas("from $5 to $10").isEmpty)
        #expect(formulas("US$5 and US$6").isEmpty)
        #expect(formulas(#"\$x$ stays"#).isEmpty)
        #expect(formulas("`$x$`").isEmpty)
    }

    @Test func mathKeepsItsUnderscoresAndStars() {
        let text = "*a $x_1 * y_2$ b*"
        let source = text as NSString
        let runs = MarkdownStyler.styling(
            forLine: 0, in: NoteEditor.MarkdownParser.parse(source), text: source
        ).runs
        #expect(runs.filter { $0.style == .italic }.map { source.substring(with: $0.range) } == ["a $x_1 * y_2$ b"])
        #expect(runs.count == 2)
    }

    @Test func equationBlocks() {
        #expect(equations("a\n$$\nx\ny\n$$\nb") == ["x\ny"])
        #expect(equations("$$x = 1$$") == ["x = 1"])
        #expect(equations("$$\n$$") == [""])
        #expect(equations("```\n$$\nx\n$$\n```").isEmpty)
    }

    @Test func anUnpairedFenceLeavesLaterEquationsAlone() {
        #expect(equations("$$\n\ntext\n\n$$\nx\n$$") == ["x"])
    }

    @Test func equationsInCards() {
        let text = "```card id=1\nfront\n---\n$$\nx\n$$\n```"
        #expect(equations(text) == ["x"])
        let split = "```card id=1\n$$\n---\n$$\n```"
        #expect(equations(split).isEmpty)
        #expect(NoteEditor.MarkdownParser.parse(split as NSString).lines[2].kind == .cardSeparator)
    }
}

#if os(macOS)
    /// A text view's text, selection and change callbacks, without the view.
    @MainActor
    private final class FakeHost: EditorHost {
        let storage = NSTextStorage()
        var engine: EditorEngine!
        var hasFocus = true
        let isComposing = false
        func endComposing() {}
        private var current = NSRange(location: 0, length: 0)
        var selection: NSRange {
            get { current }
            set {
                current = engine.snapped(newValue)
                engine.selectionDidChange()
            }
        }

        init(_ marked: String) {
            engine = EditorEngine(host: self)
            let caret = (marked as NSString).range(of: "|")
            engine.load((marked as NSString).replacingCharacters(in: caret, with: ""))
            selection = NSRange(location: caret.location, length: 0)
        }

        func replaceText(_ range: NSRange, with text: String) {
            engine.willChange(range: range, replacement: text)
            storage.replaceCharacters(in: range, with: text)
            current = NSRange(location: range.location + (text as NSString).length, length: 0)
            engine.didChange()
        }

        func resetText(_ text: String) {
            storage.setAttributedString(NSAttributedString(string: text))
            current = NSRange(location: 0, length: 0)
        }

        func invalidateLayout(_ range: NSRange) {}
        func setTypingAttributes(_ attributes: [NSAttributedString.Key: Any]) {}

        // MARK: Keys

        func type(_ text: String) {
            for character in text where !engine.handleMathTyping(String(character)) {
                replaceText(selection, with: String(character))
            }
        }

        func move(_ step: Int) {
            let from =
                selection.length == 0 ? selection.location : step > 0 ? NSMaxRange(selection) : selection.location
            let step = selection.length == 0 ? step : 0
            selection = NSRange(location: from + step, length: 0)
        }

        func backspace() {
            if engine.handleBackspace() { return }
            let range =
                selection.length > 0 ? selection : NSRange(location: selection.location - 1, length: 1)
            replaceText(range, with: "")
        }

        func pressReturn() { if !engine.handleReturn() { replaceText(selection, with: "\n") } }

        /// The text with the caret as `|` or the selection in `«»`.
        var shown: String {
            let text = NSMutableString(string: storage.string)
            if selection.length == 0 {
                text.insert("|", at: selection.location)
            } else {
                text.insert("»", at: NSMaxRange(selection))
                text.insert("«", at: selection.location)
            }
            return text as String
        }

        var isOpen: Bool { engine.math.open != nil }
        func settle() async { await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } } }
    }

    @MainActor
    @Suite("Editing math")
    struct MathEditingTests {
        @Test func theCaretStepsOverAFormula() {
            let host = FakeHost("a |$x^2$ b")
            host.move(1)
            #expect(host.shown == "a $x^2$| b")
            #expect(!host.isOpen)
            host.move(-1)
            #expect(host.shown == "a |$x^2$ b")
        }

        @Test func anEquationIsSelectedThenLeft() {
            let host = FakeHost("a|\n$$\nx\n$$\nb")
            host.move(1)
            #expect(host.shown == "a\n«$$\nx\n$$»\nb")
            #expect(!host.isOpen)
            host.move(1)
            #expect(host.shown == "a\n$$\nx\n$$\n|b")
            host.move(-1)
            host.move(-1)
            #expect(host.shown == "a|\n$$\nx\n$$\nb")
        }

        @Test func returnOpensASelectedEquationAndEscapeLeavesIt() {
            let host = FakeHost("a|\n$$\nx\n$$\nb")
            host.move(1)
            host.pressReturn()
            #expect(host.isOpen)
            #expect(host.shown == "a\n$$\nx|\n$$\nb")
            host.type("+1")
            #expect(host.isOpen)
            #expect(host.engine.handleMathEscape())
            #expect(host.shown == "a\n$$\nx+1\n$$\n|b")
            #expect(!host.isOpen)
        }

        @Test func openingEditingAndClosingAFormula() {
            let host = FakeHost("|a $x$ b")
            host.engine.openFormula(startingAt: 2)
            #expect(host.shown == "a $x|$ b")
            host.type("^2")
            #expect(host.engine.mathPreview?.latex == "x^2")
            host.type("$")
            #expect(host.shown == "a $x^2$| b")
            #expect(!host.isOpen)
            #expect(host.engine.mathPreview == nil)
        }

        @Test func aHalfTypedCommandKeepsTheLastGoodResult() {
            let host = FakeHost("|a $x$ b")
            host.engine.openFormula(startingAt: 2)
            host.type("+\\fra")
            #expect(host.isOpen)
            #expect(host.engine.mathPreview?.latex == "x+")
            #expect(host.engine.mathPreview?.isStale == true)
            // It may still become a command, so nothing is wrong until the caret is past it.
            #expect(host.engine.mathPreview?.problem == nil)
            host.type(" ")
            #expect(host.engine.mathPreview?.problem == "Unknown command \\fra")
        }

        @Test func openBracesAreClosedForTheResult() {
            #expect(MathDraft.readable("\\sqrt{x", isEquation: false) == "\\sqrt{x}")
            #expect(MathDraft.readable("\\frac{a", isEquation: false) == "\\frac{a}{}")
            #expect(MathDraft.readable("\\fra", isEquation: false) == nil)
        }

        @Test func leavingClosesTheFormula() {
            let host = FakeHost("|a $x$ b")
            host.engine.openFormula(startingAt: 2)
            host.selection = NSRange(location: 0, length: 0)
            #expect(!host.isOpen)
        }

        @Test func theFormulaCommandWritesOneAndAnEmptyOneGoes() async {
            let host = FakeHost("a | b")
            host.engine.toggleFormula()
            #expect(host.shown == "a $|$ b")
            #expect(host.isOpen)
            host.selection = NSRange(location: 0, length: 0)
            await host.settle()
            #expect(host.shown == "|a  b")
        }

        @Test func anEmptyFormulaAboveAnEquationIsNotAFence() {
            let host = FakeHost("|\n$$\nx\n$$")
            host.engine.toggleFormula()
            #expect(host.shown == "$|$\n$$\nx\n$$")
            #expect(host.isOpen)
            host.type("y")
            #expect(host.engine.document.equations.count == 1)
        }

        @Test func backspaceSelectsAFormulaBeforeDeletingIt() {
            let host = FakeHost("a $x$| b")
            host.backspace()
            #expect(host.shown == "a «$x$» b")
            host.backspace()
            #expect(host.shown == "a | b")
        }

        @Test func backspaceUnderAnEquationSelectsIt() {
            let host = FakeHost("$$\nx\n$$\n|b")
            host.backspace()
            #expect(host.shown == "«$$\nx\n$$»\nb")
        }

        @Test func typingOnASelectedEquationWritesUnderIt() {
            let host = FakeHost("$$\nx\n$$\n|b")
            host.backspace()
            host.type("hi")
            #expect(host.shown == "$$\nx\n$$\nhi|\nb")
        }

        @Test func returnAfterTwoDollarsMakesAnEquation() {
            let host = FakeHost("a\n|")
            host.type("$$")
            host.pressReturn()
            #expect(host.shown == "a\n$$\n|\n$$")
            #expect(host.isOpen)
            host.type("x")
            #expect(host.engine.handleMathEscape())
            #expect(host.shown == "a\n$$\nx\n$$\n|")
        }

        @Test func typingAFormulaByHandShowsItsResult() {
            let host = FakeHost("so |")
            host.type("$x^2")
            #expect(host.engine.mathPreview?.latex == "x^2")
            #expect(!host.isOpen)
            host.type("$")
            #expect(host.engine.mathPreview == nil)
            #expect(host.shown == "so $x^2$|")
        }

        @Test func pricesShowNoResult() {
            let host = FakeHost("|")
            host.type("$5+")
            #expect(host.engine.mathPreview == nil)
        }

        @Test func unreadableMathOpensUnderTheCaret() {
            let host = FakeHost("|a $\\frac{a$ b")
            host.selection = NSRange(location: 5, length: 0)
            #expect(host.isOpen)
        }

        @Test func aSelectionTakesWholeFormulasAndLetsGoOfThem() {
            let host = FakeHost("a |$x^2$ b")
            host.selection = NSRange(location: 2, length: 1)
            #expect(host.shown == "a «$x^2$» b")
            host.selection = NSRange(location: 2, length: 4)
            #expect(host.shown == "a |$x^2$ b")
        }

        @Test func theLaidOutParagraphKeepsItsLength() throws {
            let host = FakeHost("|a $x^2$, b")
            let range = NSRange(location: 0, length: host.storage.length)
            let paragraph = try #require(AtomSubstitution.paragraph(range, of: host.storage))
            #expect(paragraph.attributedString.length == range.length)
            #expect(paragraph.attributedString.string.hasSuffix(", b"))
        }
    }
#endif
