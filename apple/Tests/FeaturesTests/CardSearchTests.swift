import Foundation
import Testing

@testable import Features
@testable import ReadingCore

@Suite("Card search")
struct CardSearchTests {
    @Test func everyWordMustMatchSomewhere() {
        let card = Card(
            id: "c1", itemId: nil, front: "What is a hinge loss?", back: "A one-sided penalty", due: Date(),
            createdAt: Date(), updatedAt: Date())
        #expect(CardSearch.matches(card, words: CardSearch.words("hinge  PENALTY"), itemTitle: nil))
        #expect(CardSearch.matches(card, words: ["vicreg"], itemTitle: "VICReg paper"))
        #expect(!CardSearch.matches(card, words: ["hinge", "cache"], itemTitle: nil))
    }
}
