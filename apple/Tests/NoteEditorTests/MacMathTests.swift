#if os(macOS)
    import AppKit
    import Testing

    @testable import NoteEditor

    /// Math in the Mac's own text view: its key commands, clicks, layout and undo.
    @MainActor
    @Suite("Math in the Mac text view")
    struct MacMathTests {
        private let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 500), styleMask: [.titled], backing: .buffered,
            defer: false)
        private let view = NoteTextView.make()

        private func open(_ marked: String) {
            let caret = (marked as NSString).range(of: "|")
            view.frame = NSRect(x: 0, y: 0, width: 700, height: 500)
            window.contentView = view
            window.makeFirstResponder(view)
            view.engine.load((marked as NSString).replacingCharacters(in: caret, with: ""))
            view.setSelectedRange(NSRange(location: caret.location, length: 0))
        }

        private func press(_ selector: Selector, times: Int = 1) {
            for _ in 0..<times { view.doCommand(by: selector) }
        }

        private func type(_ text: String) {
            for character in text {
                view.insertText(String(character), replacementRange: NSRange(location: NSNotFound, length: 0))
            }
        }

        private var shown: String {
            let text = NSMutableString(string: view.string)
            let selection = view.selectedRange()
            if selection.length == 0 {
                text.insert("|", at: selection.location)
            } else {
                text.insert("»", at: NSMaxRange(selection))
                text.insert("«", at: selection.location)
            }
            return text as String
        }

        /// The first formula drawn in the paragraph at `offset`, in the view's coordinates.
        private func formulaFrame(inParagraphAt offset: Int) throws -> CGRect {
            let manager = try #require(view.textLayoutManager)
            let content = try #require(manager.textContentManager)
            manager.ensureLayout(for: manager.documentRange)
            let location = try #require(content.location(content.documentRange.location, offsetBy: offset))
            let fragment = try #require(manager.textLayoutFragment(for: location) as? BlockLayoutFragment)
            let formula = try #require(fragment.formulas.first)
            return formula.frame.offsetBy(
                dx: fragment.layoutFragmentFrame.minX + view.textContainerOrigin.x,
                dy: fragment.layoutFragmentFrame.minY + view.textContainerOrigin.y)
        }

        private func click(_ point: CGPoint) throws {
            let event = try #require(
                NSEvent.mouseEvent(
                    with: .leftMouseDown, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            view.mouseDown(with: event)
        }

        @Test func arrowsSelectAFormulaOnTheWayPast() {
            open("a |$x^2$ b")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a «$x^2$» b")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a $x^2$| b")
            press(#selector(NSResponder.moveLeft(_:)), times: 2)
            #expect(shown == "a |$x^2$ b")
            #expect(view.engine.math.open == nil)
        }

        @Test func returnOpensAFormulaTheArrowsSelected() {
            open("a |$x^2$ b")
            press(#selector(NSResponder.moveRight(_:)))
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "a $x^2|$ b")
            press(#selector(NSResponder.moveLeft(_:)))
            #expect(shown == "a $x^|2$ b")
        }

        @Test func typingOnASelectedFormulaKeepsIt() {
            open("a |$x^2$ b")
            press(#selector(NSResponder.moveRight(_:)))
            type("n")
            #expect(shown == "a $x^2$n| b")
        }

        @Test func aClickOpensEveryFormulaOfANote() throws {
            let sample = NoteEditorPlayground.mathSample
            open("|" + sample)
            for source in ["$e^{i", "$\\sigma", "$\\sqrt{2}", "$\\sqrt{d_k}", "$\\nabla"] {
                view.engine.load(sample)
                let manager = try #require(view.textLayoutManager)
                let content = try #require(manager.textContentManager)
                manager.ensureLayout(for: manager.documentRange)
                let start = (sample as NSString).range(of: source).location
                let location = try #require(content.location(content.documentRange.location, offsetBy: start))
                let fragment = try #require(manager.textLayoutFragment(for: location) as? BlockLayoutFragment)
                let base = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
                let frame = try #require(fragment.formulas.first { base + $0.offset == start }).frame
                for x in [frame.minX + 1, frame.midX, frame.maxX - 1] {
                    try click(
                        CGPoint(
                            x: x + fragment.layoutFragmentFrame.minX + view.textContainerOrigin.x,
                            y: frame.midY + fragment.layoutFragmentFrame.minY + view.textContainerOrigin.y))
                    #expect(view.engine.math.open?.range.location == start, "\(source) at \(x)")
                    view.engine.closeFormula()
                    manager.ensureLayout(for: manager.documentRange)
                }
            }
        }

        @Test func wordAndSelectionMovesKeepFormulasWhole() {
            open("a |$x^2$ b")
            press(#selector(NSResponder.moveRightAndModifySelection(_:)))
            #expect(shown == "a «$x^2$» b")
            press(#selector(NSResponder.moveLeftAndModifySelection(_:)))
            #expect(shown == "a |$x^2$ b")
            press(#selector(NSResponder.moveWordRight(_:)))
            #expect(shown == "a $x^2$ b|")
            #expect(view.engine.math.open == nil)
        }

        @Test func arrowsPassAnEquation() {
            open("a|\n$$\nx\n$$\nb")
            press(#selector(NSResponder.moveDown(_:)))
            #expect(shown == "a\n«$$\nx\n$$»\nb")
            press(#selector(NSResponder.moveDown(_:)))
            #expect(shown.hasPrefix("a\n$$\nx\n$$\n"))
            #expect(view.selectedRange().length == 0)
            press(#selector(NSResponder.moveUp(_:)))
            #expect(shown == "a\n«$$\nx\n$$»\nb")
            press(#selector(NSResponder.moveUp(_:)))
            #expect(view.selectedRange().location <= 1)
            #expect(view.engine.math.open == nil)
        }

        @Test func aClickOpensTheFormulaAndEscapeCloses() throws {
            open("|a $x^2$ b")
            let frame = try formulaFrame(inParagraphAt: 0)
            #expect(frame.width > 8)
            try click(CGPoint(x: frame.midX, y: frame.midY))
            #expect(shown == "a $x^2|$ b")
            #expect(view.engine.math.open != nil)
            press(#selector(NSResponder.cancelOperation(_:)))
            #expect(shown == "a $x^2$| b")
        }

        @Test func openLatexIsHighlighted() throws {
            func color(of text: String) -> NSColor? {
                let at = (view.string as NSString).range(of: text).location
                return view.textStorage?.attribute(.foregroundColor, at: at, effectiveRange: nil) as? NSColor
            }
            open("|a $\\pi r$ b\n$$\n\\alpha x\n$$")
            view.engine.openFormula(startingAt: 2)
            #expect(color(of: "\\pi") == EditorColors.syntax(.keyword))
            #expect(color(of: "r$") != EditorColors.syntax(.keyword))
            #expect(color(of: "$") == EditorColors.marker)
            view.engine.openFormula(startingAt: (view.string as NSString).range(of: "$$").location)
            #expect(color(of: "\\alpha") == EditorColors.syntax(.keyword))
            #expect(color(of: "$$") == EditorColors.marker)
        }

        @Test func aClickOpensAnEquation() throws {
            open("|a\n$$\nx^2 + y\n$$\nb")
            let frame = try formulaFrame(inParagraphAt: 2)
            #expect(abs(frame.midX - view.textContainerOrigin.x - (view.textContainer?.size.width ?? 0) / 2) < 2)
            try click(CGPoint(x: frame.midX, y: frame.midY))
            #expect(shown == "a\n$$\nx^2 + y|\n$$\nb")
            press(#selector(NSResponder.insertNewline(_:)))
            type("z")
            #expect(shown == "a\n$$\nx^2 + y\nz|\n$$\nb")
            #expect(view.engine.math.open != nil)
        }

        @Test func aTallFormulaMakesItsLineTaller() throws {
            open("|a\n$x$\n$\\frac{\\frac{a}{b}}{\\frac{c}{d}}$")
            let short = try formulaFrame(inParagraphAt: 2)
            let tall = try formulaFrame(inParagraphAt: 6)
            #expect(tall.height > short.height * 1.8)
            let manager = try #require(view.textLayoutManager)
            #expect(tall.maxY <= manager.usageBoundsForTextContainer.maxY + view.textContainerOrigin.y + 1)
        }

        @Test func theResultFollowsTheTypingAndUndoReturnsTheText() throws {
            open("|a $x$ b")
            view.engine.openFormula(startingAt: 2)
            type("+\\frac{1}{2}")
            #expect(view.engine.mathPreview?.latex == "x+\\frac{1}{2}")
            #expect(view.subviews.contains { $0.className.contains("Hosting") })
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "a $x+\\frac{1}{2}$| b")
            #expect(!view.subviews.contains { $0.className.contains("Hosting") })
            view.undoManager?.undo()
            #expect(view.string == "a $x$ b")
        }

        @Test func undoWhileAnEquationIsOpenKeepsUp() {
            open("a|")
            view.engine.insertEquation()
            #expect(shown == "a\n\n$$\n|\n$$")
            view.undo(nil)
            #expect(view.string == "a")
            #expect(view.engine.document.length == 1)
            press(#selector(NSResponder.cancelOperation(_:)))
            view.redo(nil)
            #expect(view.engine.document.length == (view.string as NSString).length)
        }

        @Test(arguments: [
            ("a $x + y$ |b", "a $x + y$|b"), ("a $x + y$|", "a «$x + y$»"),
            ("$$\nx\n$$\n\n|", "$$\nx\n$$\n|"), ("one two|", "one |"),
        ])
        func deletingAWordBackStopsAtMath(before: String, after: String) {
            open(before)
            press(#selector(NSResponder.deleteWordBackward(_:)))
            #expect(shown == after)
        }

        @Test func deletingAWordForwardStopsAtMath() {
            open("a| $x + y$ b")
            press(#selector(NSResponder.deleteWordForward(_:)))
            #expect(shown == "a|$x + y$ b")
        }

        @Test func returnClosesAOneLineEquation() {
            open("|a\n$$x^2$$\nb")
            view.engine.openFormula(startingAt: 2)
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "a\n$$x^2$$\n|b")
        }

        @Test func composingAndPastingGoUnderASelectedEquation() {
            open("a|\n$$\nx\n$$\nb")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a\n«$$\nx\n$$»\nb")
            view.setMarkedText(
                "n", selectedRange: NSRange(location: 1, length: 0),
                replacementRange: NSRange(location: NSNotFound, length: 0))
            view.unmarkText()
            #expect(view.string == "a\n$$\nx\n$$\nn\nb")
            open("$$\nx\n$$\n|b")
            press(#selector(NSResponder.moveLeft(_:)))
            view.engine.toggleInline("**")
            #expect(shown == "«$$\nx\n$$»\nb")
            press(#selector(NSResponder.moveUp(_:)))
            #expect(shown == "|\n$$\nx\n$$\nb")
        }

        @Test func openingAnotherFormulaRemovesAnEmptyOne() async throws {
            open("|\na $x$ b")
            view.engine.toggleFormula()
            #expect(shown == "$|$\na $x$ b")
            view.engine.openFormula(startingAt: 5)
            for _ in 0..<20 where view.string.hasPrefix("$") { try await Task.sleep(for: .milliseconds(10)) }
            #expect(shown == "\na $x|$ b")
            #expect(view.engine.math.open?.range == NSRange(location: 3, length: 3))
        }

        @Test func tabGoesFromAFractionsTopToItsBottom() {
            open("|a")
            view.engine.toggleFormula()
            view.engine.typeMath("\\frac{}{}", caretBack: 3)
            press(#selector(NSResponder.insertTab(_:)))
            #expect(shown == "$\\frac{}{|}$a")
            press(#selector(NSResponder.insertTab(_:)), times: 2)
            #expect(shown == "$\\frac{}{}$|a")
        }

        @Test func formulaKeepsSpacesAndRefusesDollars() {
            open("|a b c")
            view.setSelectedRange(NSRange(location: 1, length: 3))
            view.engine.toggleFormula()
            #expect(shown == "a $b|$ c")
            open("|x $5")
            view.selectAll(nil)
            view.engine.toggleFormula()
            #expect(view.string == "x $5")
        }

        @Test func returnInCodeAddsNoFence() {
            open("```sh\n$$|\n```")
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(view.string == "```sh\n$$\n\n```")
        }

        /// Where the text view shows spelling marks.
        private var marked: [String] {
            guard let manager = view.textLayoutManager, let content = manager.textContentManager else { return [] }
            var found: [String] = []
            manager.enumerateRenderingAttributes(from: manager.documentRange.location, reverse: false) {
                _, attributes, range in
                if let state = attributes[.spellingState] as? Int, state != 0 {
                    let start = content.offset(from: manager.documentRange.location, to: range.location)
                    let length = content.offset(from: range.location, to: range.endLocation)
                    found.append((view.string as NSString).substring(with: NSRange(location: start, length: length)))
                }
                return true
            }
            return found
        }

        @Test func latexHasNoSpellingMarks() async throws {
            open("|wrod\n$$\n\\infty + x\n$$\nb")
            view.engine.openFormula(startingAt: 5)
            type(" \\infty")
            let source = (view.string as NSString).range(of: "infty")
            view.checkText(
                in: NSRange(location: 0, length: (view.string as NSString).length),
                types: NSTextCheckingResult.CheckingType.spelling.rawValue, options: [:])
            for _ in 0..<100 where !marked.contains("wrod") { try await Task.sleep(for: .milliseconds(20)) }
            // As AppKit does for a word the caret leaves.
            view.setSpellingState(1, range: source)
            #expect(marked == ["wrod"])
        }

        @Test func marksGoOnceTextTurnsOutToBeMath() {
            open("a $\\sqr|")
            view.setSpellingState(1, range: NSRange(location: 4, length: 3))
            type("t{x}")
            #expect(marked.isEmpty)
        }

        @Test func selectingAllAndDeletingWorks() {
            open("a $x$ b|\n$$\nx\n$$")
            view.selectAll(nil)
            #expect(view.selectedRange().length == (view.string as NSString).length)
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(view.string.isEmpty)
        }

        @Test func copyingAFormulaCopiesItsLatex() {
            open("a |$x^2$ b")
            press(#selector(NSResponder.moveRightAndModifySelection(_:)))
            let board = NSPasteboard(name: NSPasteboard.Name("math-test"))
            #expect(view.writeSelection(to: board, types: view.writablePasteboardTypes))
            #expect(board.string(forType: .string) == "$x^2$")
        }

        @Test func forwardDeleteTakesAWholeFormula() {
            open("a |$x^2$ b")
            press(#selector(NSResponder.deleteForward(_:)))
            #expect(shown == "a «$x^2$» b")
            press(#selector(NSResponder.deleteForward(_:)))
            #expect(shown == "a | b")
        }
    }
#endif
