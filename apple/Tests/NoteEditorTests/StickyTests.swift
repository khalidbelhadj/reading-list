import Foundation
import Testing

@testable import NoteEditor

@Suite("Stickies")
struct StickyTests {
    private func parse(_ text: String) -> MarkdownDocument { MarkdownParser.parse(text as NSString) }

    @Test func aStickyIsABlockOfItsOwn() {
        let document = parse("a\n```sticky\n# plain\n```\nb")
        #expect(document.lines.map(\.kind) == [.paragraph, .stickyOpen, .stickyBody, .stickyClose, .paragraph])
        #expect(document.blocks.map(\.kind) == [.sticky])
    }

    @Test func untilItIsClosedItIsCode() {
        #expect(parse("```sticky\ntext").blocks.map(\.kind) == [.code])
        #expect(parse("```sticky\n```").blocks.map(\.kind) == [.code])
    }

    @Test func onlyTheLastIsCurrent() {
        let one = "```sticky\na\n```"
        #expect(parse("\(one)\n\n\(one)\n\n```\nx\n```").blocks.map(\.isCurrent) == [false, true, true])
    }

    @Test func aNewStickyRestylesTheOneBeforeIt() {
        let old = "```sticky\na\n```\n\n"
        let added = "```sticky\nb\n```"
        let dirty = DirtyRegions.changedBlocks(
            old: parse(old).regions, new: parse(old + added).regions,
            editRange: NSRange(location: (old as NSString).length, length: 0),
            replacementLength: (added as NSString).length)
        #expect(dirty.contains { $0.location == 0 })
    }

    @Test func slashMakesOneAfterTheParagraph() {
        let context = EditorContext(text: "Some text\n\nnext", selection: NSRange(location: 4, length: 0))
        let edit = StickyCommands.make(in: context)
        #expect(
            edit.map { context.text.replacingCharacters(in: $0.range, with: $0.replacement) }
                == "Some text\n\n```sticky\n\n```\n\nnext")
        #expect(edit?.selection.location == 21)
    }

    @Test func notInsideAnotherBlock() {
        for text in ["```sticky\na\n```", "```\na\n```", "```card id=a\nq\n---\na\n```"] {
            let location = (text as NSString).range(of: "\n").location + 1
            #expect(
                StickyCommands.make(in: EditorContext(text: text, selection: NSRange(location: location, length: 0)))
                    == nil)
        }
    }
}

#if os(macOS)
    import AppKit

    /// The keys around a sticky in the Mac's own text view.
    @MainActor
    @Suite("Stickies in the Mac text view")
    struct MacStickyTests {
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

        private func press(_ selector: Selector) { view.doCommand(by: selector) }

        private func type(_ text: String) {
            for character in text {
                view.insertText(String(character), replacementRange: NSRange(location: NSNotFound, length: 0))
            }
        }

        private var shown: String {
            (view.string as NSString).replacingCharacters(in: view.selectedRange(), with: "|")
        }

        @Test func slashThenTypeThenReturn() {
            open("a\n\n|")
            type("/sticky")
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "a\n\n```sticky\n|\n```")
            type("hi")
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "a\n\n```sticky\nhi\n```\n|")
        }

        @Test func typedByHandItClosesItself() {
            open("|")
            type("```sticky")
            press(#selector(NSResponder.insertNewline(_:)))
            type("hi")
            #expect(shown == "```sticky\nhi|\n```")
            #expect(view.engine.document.blocks.map(\.kind) == [.sticky])
        }

        @Test func arrowsPassTheHiddenFences() {
            open("a|\n```sticky\nhi\n```\nb")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a\n```sticky\n|hi\n```\nb")
            press(#selector(NSResponder.moveLeft(_:)))
            #expect(shown == "a|\n```sticky\nhi\n```\nb")
            press(#selector(NSResponder.moveDown(_:)))
            #expect(shown.contains("```sticky\n|hi") || shown.contains("h|i") || shown.contains("hi|"))
            press(#selector(NSResponder.moveDown(_:)))
            #expect(shown.hasSuffix("```\n|b"))
            press(#selector(NSResponder.moveLeft(_:)))
            #expect(shown == "a\n```sticky\nhi|\n```\nb")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a\n```sticky\nhi\n```\n|b")
        }

        @Test func backspaceAtTheStart() {
            open("a\n```sticky\n|hi\n```\nb")
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(shown == "a\n|hi\nb")
            open("a\n```sticky\n|\n```\nb")
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(shown == "a\n|b")
        }

        @Test func deletingNeverBreaksTheFences() {
            open("```sticky\nhi\n```\n|b")
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(shown == "```sticky\nhi|\n```\nb")
            press(#selector(NSResponder.deleteForward(_:)))
            #expect(shown == "```sticky\nhi|\n```\nb")
            press(#selector(NSResponder.deleteToBeginningOfLine(_:)))
            #expect(shown == "```sticky\n|\n```\nb")
            open("```sticky\nhi\n```\n|")
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(shown == "```sticky\nhi|\n```")
            open("a|\n```sticky\nhi\n```")
            press(#selector(NSResponder.deleteForward(_:)))
            #expect(shown == "a|\n```sticky\nhi\n```")
        }

        @Test func leftAtTheTopMakesRoomAbove() {
            open("```sticky\n|hi\n```")
            press(#selector(NSResponder.moveLeft(_:)))
            #expect(shown == "|\n```sticky\nhi\n```")
        }

        @Test func undoBringsAnUnwrappedStickyBack() {
            open("a\n```sticky\n|hi\n```\nb")
            press(#selector(NSResponder.deleteBackward(_:)))
            view.undo(nil)
            #expect(view.string == "a\n```sticky\nhi\n```\nb")
            #expect(view.engine.document.blocks.map(\.kind) == [.sticky])
        }
    }
#endif
