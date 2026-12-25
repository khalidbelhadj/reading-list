#if os(macOS)
    import AppKit
    import DesignKit
    import Observation
    import Testing

    @testable import NoteEditor

    /// Links to items in the Mac's own text view: the picker, the pills, clicks and undo.
    @MainActor
    @Suite("Links to items in the Mac text view")
    struct MacItemLinkTests {
        @Observable
        final class Items {
            var titles = ["bayes": "Bayes theorem", "bandits": "Multi-armed bandits"]
            @ObservationIgnored var opened: [String] = []
        }

        private let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 500), styleMask: [.titled], backing: .buffered,
            defer: false)
        private let view = NoteTextView.make()
        private let items = Items()
        private let bayes = "[Bayes theorem](readinglist://item/bayes)"

        private func open(_ marked: String) {
            let items = items
            view.engine.itemLinks = NoteItemLinks(
                find: { query in
                    items.titles.sorted { $0.key < $1.key }
                        .filter { query.isEmpty || $0.value.lowercased().contains(query.lowercased()) }
                        .map { PaletteRow(id: $0.key, title: $0.value) }
                },
                create: { title in
                    items.titles["new"] = title
                    return "new"
                },
                target: { id in items.titles[id].map { ItemLinkTarget(title: $0) } },
                open: { items.opened.append($0) })
            view.frame = NSRect(x: 0, y: 0, width: 700, height: 500)
            window.contentView = view
            window.makeFirstResponder(view)
            let caret = (marked as NSString).range(of: "|")
            view.engine.load((marked as NSString).replacingCharacters(in: caret, with: ""))
            view.setSelectedRange(NSRange(location: caret.location, length: 0))
        }

        private func type(_ text: String) {
            for character in text {
                view.insertText(String(character), replacementRange: NSRange(location: NSNotFound, length: 0))
            }
        }

        private func press(_ selector: Selector) { view.doCommand(by: selector) }

        private var shown: String {
            let text = NSMutableString(string: view.string)
            let selection = view.selectedRange()
            if selection.length > 0 { text.insert("»", at: NSMaxRange(selection)) }
            text.insert(selection.length > 0 ? "«" : "|", at: selection.location)
            return text as String
        }

        private var rows: [String] { view.engine.caretMenu?.rows.map(\.title) ?? [] }

        private func pillFrame() throws -> CGRect {
            let manager = try #require(view.textLayoutManager)
            manager.ensureLayout(for: manager.documentRange)
            let fragment = try #require(
                manager.textLayoutFragment(for: manager.documentRange.location) as? BlockLayoutFragment)
            let pill = try #require(fragment.pills.first)
            return pill.frame.offsetBy(
                dx: fragment.layoutFragmentFrame.minX + view.textContainerOrigin.x,
                dy: fragment.layoutFragmentFrame.minY + view.textContainerOrigin.y)
        }

        private func mouse(_ type: NSEvent.EventType, at point: CGPoint) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }

        @Test func twoBracketsSearchAndReturnLinks() async throws {
            open("see |")
            type("[[")
            #expect(rows == ["Multi-armed bandits", "Bayes theorem"])
            type("bayes th")
            #expect(rows == ["Bayes theorem", "New note “bayes th”"])
            // Undo groups by turn of the run loop.
            try await Task.sleep(for: .milliseconds(50))
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "see \(bayes)|")
            #expect(view.engine.caretMenu == nil)
            view.undo(nil)
            #expect(view.string == "see [[bayes th")
        }

        @Test func aNewNoteIsMadeAndLinked() {
            open("|")
            type("[[Error analysis")
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "[Error analysis](readinglist://item/new)|")
            #expect(items.titles["new"] == "Error analysis")
        }

        @Test func theSlashMenuOpensTheSamePicker() {
            open("see |")
            type("/link")
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(view.string == "see [[")
            #expect(rows == ["Multi-armed bandits", "Bayes theorem"])
            press(#selector(NSResponder.cancelOperation(_:)))
            #expect(shown == "see |")
        }

        @Test func escapeLeavesTypedBrackets() {
            open("|")
            type("[[x")
            press(#selector(NSResponder.cancelOperation(_:)))
            #expect(shown == "[[x|")
            #expect(view.engine.caretMenu == nil)
            type("y")
            #expect(view.engine.caretMenu == nil)
        }

        @Test func selectedWordsStayAsTheLinksWords() {
            open("|about that theorem now")
            view.setSelectedRange(NSRange(location: 6, length: 12))
            view.engine.linkToItem()
            #expect(rows == ["New note “that theorem”"])
            press(#selector(NSResponder.cancelOperation(_:)))
            #expect(shown == "about that theorem| now")
            view.setSelectedRange(NSRange(location: 11, length: 7))
            view.engine.linkToItem()
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "about that [theorem](readinglist://item/bayes)| now")
        }

        @Test func movingAwayTakesBackTheCommandsBrackets() async throws {
            open("one |two")
            view.engine.linkToItem()
            #expect(view.string == "one [[two")
            view.setSelectedRange(NSRange(location: 0, length: 0))
            try await Task.sleep(for: .milliseconds(50))
            #expect(shown == "|one two")
        }

        @Test func theCaretStepsOverALinkAndBackspaceTakesItWhole() {
            open("a |\(bayes) b")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a «\(bayes)» b")
            press(#selector(NSResponder.moveRight(_:)))
            #expect(shown == "a \(bayes)| b")
            view.setSelectedRange(NSRange(location: 10, length: 0))
            #expect(shown == "a |\(bayes) b")
            view.setSelectedRange(NSRange(location: 2 + (bayes as NSString).length, length: 0))
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(shown == "a «\(bayes)» b")
            press(#selector(NSResponder.deleteBackward(_:)))
            #expect(shown == "a | b")
        }

        @Test func theCaretMayMoveInsideTheSearch() {
            for (key, expected) in [
                (#selector(NSResponder.cancelOperation(_:)), "about that theor|em now"),
                (#selector(NSResponder.insertNewline(_:)), "about [that theorem](readinglist://item/new)| now"),
            ] {
                open("|about that theorem now")
                view.setSelectedRange(NSRange(location: 6, length: 12))
                view.engine.linkToItem()
                press(#selector(NSResponder.moveLeft(_:)))
                press(#selector(NSResponder.moveLeft(_:)))
                press(key)
                #expect(shown == expected)
            }
        }

        @Test func bracketsACommandWroteAreNeverSaved() {
            open("hello |world")
            var saved: [String] = []
            view.engine.onTextChange = { saved.append($0) }
            view.setSelectedRange(NSRange(location: 6, length: 5))
            view.engine.linkToItem()
            #expect(view.string == "hello [[world")
            #expect(saved == ["hello world"])
            #expect(view.engine.savedText == "hello world")
            type("x")
            #expect(saved.last == "hello world")
            press(#selector(NSResponder.cancelOperation(_:)))
            #expect(view.string == "hello world")
            type("[[")
            #expect(saved.last == view.string)
        }

        @Test func anInputMethodIsLeftToFinish() {
            open("see |")
            view.engine.linkToItem()
            let none = NSRange(location: NSNotFound, length: 0)
            view.setMarkedText("ni hon", selectedRange: NSRange(location: 0, length: 2), replacementRange: none)
            #expect(view.string == "see [[ni hon")
            #expect(view.engine.itemOpening != nil)
            view.insertText("bayes", replacementRange: none)
            #expect(rows == ["Bayes theorem", "New note “bayes”"])
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(shown == "see \(bayes)|")
        }

        @Test func anAddressPastedOnALinkGoesAfterIt() {
            open("\(bayes)|")
            view.setSelectedRange(NSRange(location: 0, length: (bayes as NSString).length))
            #expect(!view.engine.pasteURL("https://x.com"))
            #expect(view.string == bayes)
        }

        @Test func aClickOpensTheItemAndSoDoesReturn() throws {
            open("\(bayes) b|")
            let frame = try pillFrame()
            #expect(frame.width > 60 && frame.width < 200)
            let point = CGPoint(x: frame.midX, y: frame.midY)
            view.mouseDown(with: try mouse(.leftMouseDown, at: point))
            #expect(items.opened.isEmpty)
            view.mouseUp(with: try mouse(.leftMouseUp, at: point))
            #expect(items.opened == ["bayes"])
            view.setSelectedRange(NSRange(location: 0, length: (bayes as NSString).length))
            press(#selector(NSResponder.insertNewline(_:)))
            #expect(items.opened == ["bayes", "bayes"])
            #expect(view.string == "\(bayes) b")
        }

        @Test func aDeletedItemsLinkChangesAtOnce() async throws {
            open("\(bayes)|")
            func target() -> ItemLinkTarget? {
                (view.storage.attribute(.itemPill, at: 0, effectiveRange: nil) as? ItemPill)?.target
            }
            #expect(target()?.title == "Bayes theorem")
            items.titles["bayes"] = "Bayes, again"
            try await Task.sleep(for: .milliseconds(50))
            #expect(target()?.title == "Bayes, again")
            items.titles["bayes"] = nil
            try await Task.sleep(for: .milliseconds(50))
            #expect(target() == nil)
        }

        @Test func aLongTitleStaysInsideItsLine() throws {
            open("[\(String(repeating: "long ", count: 60))](readinglist://item/bayes)|")
            view.frame = NSRect(x: 0, y: 0, width: 300, height: 500)
            let frame = try pillFrame()
            #expect(frame.maxX <= 300 - view.textContainerOrigin.x + 1)
        }
    }
#endif
