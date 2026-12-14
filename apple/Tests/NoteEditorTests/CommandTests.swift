import Foundation
import Testing

@testable import NoteEditor

/// Applies an edit and returns the new text and selection, to assert on.
private func run(_ text: String, _ selection: NSRange, _ command: (EditorContext) -> EditorEdit?) -> (String, NSRange)?
{
    let context = EditorContext(text: text, selection: selection)
    guard let edit = command(context) else { return nil }
    let result = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
    return (result, edit.selection)
}

/// Marks the selection in a fixture with `|` (caret) or `«` `»` (range).
private func fixture(_ marked: String) -> (String, NSRange) {
    var text = marked
    if let open = text.firstIndex(of: "«"), let close = text.firstIndex(of: "»") {
        let start = text.distance(from: text.startIndex, to: open)
        let end = text.distance(from: text.startIndex, to: close) - 1
        text.remove(at: close)
        text.remove(at: open)
        return (text, NSRange(location: start, length: end - start))
    }
    let caret = marked.firstIndex(of: "|").map { marked.distance(from: marked.startIndex, to: $0) } ?? 0
    text.removeAll { $0 == "|" }
    return (text, NSRange(location: caret, length: 0))
}

private func show(_ result: (String, NSRange)?) -> String {
    guard let (text, selection) = result else { return "nil" }
    var marked = text
    let source = text as NSString
    if selection.length == 0 {
        marked = source.replacingCharacters(in: selection, with: "|")
    } else {
        marked = source.replacingCharacters(in: NSRange(location: NSMaxRange(selection), length: 0), with: "»")
        marked = (marked as NSString).replacingCharacters(
            in: NSRange(location: selection.location, length: 0), with: "«")
    }
    return marked
}

@Suite("Inline commands")
struct InlineCommandTests {
    private func toggle(_ marker: String, _ marked: String) -> String {
        let (text, selection) = fixture(marked)
        return show(run(text, selection) { InlineCommands.toggle(marker, in: $0) })
    }

    @Test func wrapsSelection() { #expect(toggle("**", "a «word» b") == "a **«word»** b") }

    @Test func unwrapsWhenMarkersSurroundSelection() { #expect(toggle("**", "a **«word»** b") == "a «word» b") }

    @Test func unwrapsWhenSelectionIncludesMarkers() { #expect(toggle("**", "a «**word**» b") == "a «word» b") }

    @Test func caretInWordWrapsTheWord() { #expect(toggle("*", "a wo|rd b") == "a *«word»* b") }

    @Test func caretOnNothingInsertsAPair() { #expect(toggle("`", "a |") == "a `|`") }

    @Test func caretInsideEmptyPairRemovesIt() { #expect(toggle("**", "a **|** b") == "a |" + " b") }

    @Test func italicDoesNotEatHalfOfBold() { #expect(toggle("*", "**«word»**") == "***«word»***") }

    @Test func selectionWhitespaceStaysOutside() { #expect(toggle("**", "« word »") == " **«word»** ") }

    @Test func linkOnSelection() {
        let (text, selection) = fixture("see «this» now")
        let result = run(text, selection) { InlineCommands.link(in: $0) }
        #expect(result?.0 == "see [this]() now")
        #expect(result?.1 == NSRange(location: 11, length: 0))
    }

    @Test func linkOnURLSelectionPutsCaretInText() {
        let (text, selection) = fixture("«https://a.dev»")
        let result = run(text, selection) { InlineCommands.link(in: $0) }
        #expect(result?.0 == "[](https://a.dev)")
        #expect(result?.1 == NSRange(location: 1, length: 0))
    }

    @Test func pasteURLOverSelection() {
        let (text, selection) = fixture("see «this» now")
        let result = run(text, selection) { InlineCommands.linkSelection(to: "https://a.dev", in: $0) }
        #expect(result?.0 == "see [this](https://a.dev) now")
        let none = run("see this", NSRange(location: 4, length: 0)) {
            InlineCommands.linkSelection(to: "https://a.dev", in: $0)
        }
        #expect(none == nil)
    }
}

@Suite("List commands")
struct ListCommandTests {
    private func command(_ marked: String, _ body: (EditorContext) -> EditorEdit?) -> String {
        let (text, selection) = fixture(marked)
        return show(run(text, selection, body))
    }

    @Test func returnClosesAJustTypedFence() {
        let close: (EditorContext) -> EditorEdit? = { FenceCommands.closeOnReturn(in: $0) }
        #expect(command("text\n```java|", close) == "text\n```java\n|\n```")
        #expect(command("~~~~|\nafter", close) == "~~~~\n|\n~~~~\nafter")
        // Already closed, not at the line's end, or a card: Return is left to the rest.
        #expect(command("```|\ncode\n```", close) == "nil")
        #expect(command("``|`java", close) == "nil")
        #expect(command("```card|", close) == "nil")
    }

    @Test func returnContinuesBullets() {
        #expect(command("- one|") { ListCommands.returnKey(in: $0) } == "- one\n- |")
    }

    @Test func returnContinuesOrderedWithNextNumber() {
        #expect(command("9. nine|") { ListCommands.returnKey(in: $0) } == "9. nine\n10. |")
    }

    @Test func returnContinuesTasksUnchecked() {
        #expect(command("- [x] done|") { ListCommands.returnKey(in: $0) } == "- [x] done\n- [ ] |")
    }

    @Test func returnContinuesQuotes() {
        #expect(command("> said|") { ListCommands.returnKey(in: $0) } == "> said\n> |")
    }

    @Test func returnInTheMiddleSplitsTheItem() {
        #expect(command("- ab|cd") { ListCommands.returnKey(in: $0) } == "- ab\n- |cd")
    }

    @Test func emptyItemEndsTheList() {
        #expect(command("- one\n- |") { ListCommands.returnKey(in: $0) } == "- one\n|")
        #expect(command("- [ ] |") { ListCommands.returnKey(in: $0) } == "|")
    }

    @Test func emptyNestedItemOutdents() {
        #expect(command("- a\n  - |") { ListCommands.returnKey(in: $0) } == "- a\n- |")
    }

    @Test func returnOnPlainTextIsDefault() {
        #expect(command("plain|") { ListCommands.returnKey(in: $0) } == "nil")
    }

    @Test func tabIndentsAndOutdents() {
        #expect(command("- a\n- b|") { ListCommands.tab(backward: false, in: $0) } == "- a\n  - b|")
        #expect(command("- a\n  - b|") { ListCommands.tab(backward: true, in: $0) } == "- a\n- b|")
        #expect(command("- a|") { ListCommands.tab(backward: true, in: $0) } == "nil")
        #expect(command("text|") { ListCommands.tab(backward: false, in: $0) } == "nil")
    }

    @Test func tabIndentsEverySelectedItem() {
        #expect(command("«- a\n- b»") { ListCommands.tab(backward: false, in: $0) } == "  «- a\n  - b»")
    }

    @Test func backspaceAtItemStartRemovesTheMarker() {
        #expect(command("- [ ] |todo") { ListCommands.backspace(in: $0) } == "|todo")
        #expect(command("- a|") { ListCommands.backspace(in: $0) } == "nil")
    }

    @Test func togglesTasks() {
        let (text, selection) = fixture("- [ ] a|")
        let checked = run(text, selection) { ListCommands.toggleTask(atLine: 0, in: $0) }
        #expect(checked?.0 == "- [x] a")
        let back = run("- [x] a", selection) { ListCommands.toggleTask(atLine: 0, in: $0) }
        #expect(back?.0 == "- [ ] a")
    }

    @Test func makesAndUnmakesBullets() {
        #expect(command("one|") { ListCommands.toggleList(.bullet, in: $0) } == "- one|")
        #expect(command("- one|") { ListCommands.toggleList(.bullet, in: $0) } == "one|")
        #expect(command("- one|") { ListCommands.toggleList(.task, in: $0) } == "- [ ] one|")
        #expect(command("«a\nb»") { ListCommands.toggleList(.bullet, in: $0) } == "- «a\n- b»")
    }
}

@Suite("Card commands")
struct CardCommandTests {
    private func make(_ marked: String) -> (text: String, selection: NSRange)? {
        let (text, selection) = fixture(marked)
        return run(text, selection) { CardCommands.make(in: $0) { "0a1b2c3d" } }.map { ($0.0, $0.1) }
    }

    @Test func selectionBecomesTheFrontAndCaretLandsInTheBack() {
        let made = make("Intro\n\n«What is a monad?»\n\nOutro")
        #expect(made?.text == "Intro\n\n```card id=0a1b2c3d\nWhat is a monad?\n---\n\n```\n\nOutro")
        let caret = made?.selection.location ?? -1
        let prefix = ((made?.text ?? "") as NSString).substring(to: caret)
        #expect(prefix == "Intro\n\n```card id=0a1b2c3d\nWhat is a monad?\n---\n")
        #expect(made?.selection.length == 0)
    }

    @Test func selectionInsideAParagraphLeavesItAndInsertsTheCardAfterIt() {
        let made = make("Some «key term» here\nsecond line\n\nNext paragraph")
        #expect(
            made?.text
                == "Some key term here\nsecond line\n\n```card id=0a1b2c3d\nkey term\n---\n\n```\n\nNext paragraph")
        let prefix = ((made?.text ?? "") as NSString).substring(to: made?.selection.location ?? 0)
        #expect(prefix.hasSuffix("key term\n---\n"))
    }

    @Test func paragraphAtTheEndOfTheNoteGetsTheCardAfterIt() {
        let made = make("Some «key term» here")
        #expect(made?.text == "Some key term here\n\n```card id=0a1b2c3d\nkey term\n---\n\n```")
    }

    @Test func wholeLineSelectionWithSurroundingSpacesConvertsInPlace() {
        let made = make("a\n\n« whole line »\n\nb")
        #expect(made?.text == "a\n\n```card id=0a1b2c3d\nwhole line\n---\n\n```\n\nb")
    }

    @Test func caretMidParagraphInsertsAnEmptyCardAfterIt() {
        let made = make("one two|\nthree\n\nend")
        #expect(made?.text == "one two\nthree\n\n```card id=0a1b2c3d\n\n---\n\n```\n\nend")
    }

    @Test func noSelectionInsertsAnEmptyCardWithCaretInFront() {
        let made = make("|")
        #expect(made?.text == "```card id=0a1b2c3d\n\n---\n\n```")
        #expect(made?.selection == NSRange(location: 20, length: 0))
    }

    @Test func idsMatchTheFormat() {
        let (text, selection) = fixture("«x»")
        let edit = CardCommands.make(in: EditorContext(text: text, selection: selection))
        let id = edit?.replacement.components(separatedBy: " id=").last?.prefix(8) ?? ""
        #expect(id.range(of: "^[0-9a-f]{8}$", options: .regularExpression) != nil)
    }

    @Test func refusesInsideACard() {
        #expect(make("```card id=aaaaaaaa\n«front»\n---\nback\n```") == nil)
    }

    @Test func frontWithSeparatorLineIsEscapedByTheFormat() {
        let made = make("«a\n---\nb»")
        #expect(made?.text.contains("a\n\\---\nb\n---\n") == true)
    }

    @Test func deleteRemovesTheWholeCard() {
        let (text, selection) = fixture("a\n\n```card id=aaaaaaaa\nq|\n---\nb\n```\n\nz")
        let result = run(text, selection) { CardCommands.delete(in: $0) }
        #expect(result?.0 == "a\n\n\nz")
        let none = run("plain", NSRange(location: 1, length: 0)) { CardCommands.delete(in: $0) }
        #expect(none == nil)
    }

    @Test func unwrapKeepsFrontAndBack() {
        let (text, selection) = fixture("```card id=aaaaaaaa\nq|\n---\nb\n```\nz")
        let result = run(text, selection) { CardCommands.unwrap(in: $0) }
        #expect(result?.0 == "q\n\nb\nz")
    }

    @Test func unwrapDropsAnEmptyBack() {
        let (text, selection) = fixture("```card id=aaaaaaaa\nq|\n---\n\n```")
        #expect(run(text, selection) { CardCommands.unwrap(in: $0) }?.0 == "q")
    }
}
