import SwiftUI
import Testing

@testable import DesignKit

@Suite("List keys")
struct ListKeysTests {
    private func key(_ key: KeyEquivalent, _ characters: String = "", _ modifiers: EventModifiers = []) -> ListKey? {
        ListKey(key: key, characters: characters, modifiers: modifiers)
    }

    @Test func arrowsAndEmacsKeysMove() {
        #expect(key(.downArrow, "", [.function, .numericPad]) == .next)
        #expect(key(.upArrow) == .previous)
        #expect(key("n", "\u{0E}", .control) == .next)
        #expect(key("p", "\u{10}", .control) == .previous)
        #expect(key(.upArrow, "", .command) == .first)
        #expect(key(.end) == .last)
    }

    @Test func returnSlashAndEscape() {
        #expect(key(.return) == .open)
        #expect(key("/", "/") == .search)
        #expect(key(.escape) == .back)
    }

    @Test func otherKeysAreLeftAlone() {
        #expect(key("n", "n") == nil)
        #expect(key("n", "n", .command) == nil)
        #expect(key(.downArrow, "", .shift) == nil)
    }

    @Test func stepsStopAtTheEnds() {
        let ids = ["a", "b", "c"]
        #expect(ListKey.step(.next, in: ids, from: nil) == "a")
        #expect(ListKey.step(.previous, in: ids, from: nil) == "c")
        #expect(ListKey.step(.next, in: ids, from: "c") == "c")
        #expect(ListKey.step(.previous, in: ids, from: "a") == "a")
        #expect(ListKey.step(.next, in: ids, from: "gone") == "a")
        #expect(ListKey.step(.last, in: ids, from: "a") == "c")
        #expect(ListKey.step(.open, in: ids, from: "a") == nil)
        #expect(ListKey.step(.next, in: [String](), from: nil) == nil)
    }
}
