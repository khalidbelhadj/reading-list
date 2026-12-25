import Foundation
import Testing

@testable import Features
@testable import ReadingCore

@Suite("Card search")
struct CardSearchTests {
    private let hinge = Card(
        id: "hinge", itemId: nil, front: "What is a hinge loss?", back: "A one-sided penalty", due: Date(),
        createdAt: Date(), updatedAt: Date())
    private let cache = Card(
        id: "cache", itemId: nil, front: "What is a cache line?", back: "64 bytes", due: Date(),
        createdAt: Date(), updatedAt: Date())

    private func ids(_ query: String, title: String? = nil) -> [String] {
        CardSearch.results([hinge, cache], words: CardSearch.words(query)) { $0.id == "hinge" ? title : nil }.map(\.id)
    }

    @Test func everyWordMustMatchSomewhere() {
        #expect(ids("hinge  PENALTY") == ["hinge"])
        #expect(ids("vicreg", title: "VICReg paper") == ["hinge"])
        #expect(ids("hinge cache").isEmpty)
    }

    @Test func typosAreForgivenOnlyWhenNothingMatches() {
        #expect(ids("hnige penalti") == ["hinge"])
        #expect(ids("vicerg", title: "VICReg paper") == ["hinge"])
        #expect(ids("what") == ["hinge", "cache"])
        #expect(ids("hnige cache").isEmpty)
        #expect(ids("65").isEmpty)
    }
}
