import Foundation
import Testing

@testable import NoteEditor

@Suite("Revealing a search match")
struct RevealTests {
    private let notes =
        "Intro\n\nA vtable pointer, the C++ way.\n\n```card\nWhat is a vtable?\n---\nA table of functions.\n```\n"

    @Test func findsThePhrase() throws {
        let range = try #require(NoteReveal.range(of: "vtable pointer", in: notes))
        #expect((notes as NSString).substring(with: range) == "vtable pointer")
    }

    @Test func ignoresCaseAndAccents() throws {
        let range = try #require(NoteReveal.range(of: "VTABLE", in: notes))
        #expect(range.location == 9)
        let accented = try #require(NoteReveal.range(of: "cafe", in: "Un café noir"))
        #expect(accented.location == 3)
    }

    @Test func fallsBackToTheLongestWord() throws {
        let range = try #require(NoteReveal.range(of: "pointer functions", in: notes))
        #expect((notes as NSString).substring(with: range) == "functions")
    }

    @Test func noMatchIsNil() {
        #expect(NoteReveal.range(of: "zebra", in: notes) == nil)
        #expect(NoteReveal.range(of: "   ", in: notes) == nil)
    }
}
