import Foundation
import Testing

@testable import ReadingCore

/// The card format against the cases scripts/gen-fixtures.ts ran through the
/// TypeScript parser, plus the spec's rich cases written out by hand.
struct CardFormatFixtureTests {
    struct Attribute: Decodable, Equatable {
        let key: String
        let value: String
    }
    struct Card: Decodable, Equatable {
        let id: String?
        let front: String
        let back: String
    }
    struct Block: Decodable {
        let format: String
        let start: Int
        let end: Int
        let attributes: [Attribute]
        let id: String?
        let front: String
        let back: String
    }
    struct ParseCase: Decodable {
        let name: String
        let notes: String
        let blocks: [Block]
        let cards: [Card]
    }
    struct AttributeCase: Decodable {
        let text: String
        let attributes: [Attribute]
        let serialized: String
    }
    struct SerializeCard: Decodable {
        let id: String
        let attributes: [Attribute]
        let front: String
        let back: String
    }
    struct SerializeCase: Decodable {
        let name: String
        let card: SerializeCard
        let text: String
        let reparsed: [Card]
    }
    struct NormalizeCase: Decodable {
        let name: String
        let notes: String
        let ids: [String]
        let result: String
    }
    struct ReplaceCase: Decodable {
        let notes: String
        let id: String
        let front: String
        let back: String
        let result: String?
    }
    struct Fixture: Decodable {
        let parse: [ParseCase]
        let attributes: [AttributeCase]
        let serialize: [SerializeCase]
        let normalize: [NormalizeCase]
        let replace: [ReplaceCase]
    }

    private func fixture() throws -> Fixture { try Fixtures.load("card-format") }

    @Test func parsesLikeTheTypeScriptParser() throws {
        for item in try fixture().parse {
            let blocks = CardScanner.scan(CardScanner.lines(of: item.notes))
            #expect(blocks.map(\.lines.lowerBound) == item.blocks.map(\.start), "\(item.name) start")
            #expect(blocks.map(\.lines.upperBound) == item.blocks.map(\.end), "\(item.name) end")
            #expect(blocks.map(\.isLegacy) == item.blocks.map { $0.format == "legacy" }, "\(item.name) format")
            for (block, expected) in zip(blocks, item.blocks) {
                #expect(
                    block.attributes.map { Attribute(key: $0.key, value: $0.value) } == expected.attributes,
                    "\(item.name)")
            }
            let cards = CardFormat.parse(item.notes).map { Card(id: $0.id, front: $0.front, back: $0.back) }
            #expect(cards == item.cards, "\(item.name)")
        }
    }

    @Test func readsAndWritesAttributesLikeTheTypeScriptParser() throws {
        for item in try fixture().attributes {
            let parsed = CardScanner.parseAttributes(item.text)
            #expect(parsed.map { Attribute(key: $0.key, value: $0.value) } == item.attributes, "\(item.text)")
            #expect(CardFormat.serializeAttributes(parsed) == item.serialized, "\(item.text)")
        }
    }

    @Test func writesCardsLikeTheTypeScriptWriter() throws {
        for item in try fixture().serialize {
            let attributes = item.card.attributes.map { CardAttribute(key: $0.key, value: $0.value) }
            let text = CardFormat.write(
                id: item.card.id, front: item.card.front, back: item.card.back, attributes: attributes)
            #expect(text == item.text, "\(item.name)")
            let reparsed = CardFormat.parse(text).map { Card(id: $0.id, front: $0.front, back: $0.back) }
            #expect(reparsed == item.reparsed, "\(item.name) reparsed")
        }
    }

    @Test func normalisesIdsLikeTheTypeScriptParser() throws {
        for item in try fixture().normalize {
            var fresh = item.ids.makeIterator()
            let result = CardFormat.normalizeIds(item.notes) { fresh.next() ?? "exhausted" }
            #expect(result == item.result, "\(item.name)")
        }
    }

    @Test func replacesCardsLikeTheTypeScriptWriter() throws {
        for item in try fixture().replace {
            let result = CardFormat.replaceCard(id: item.id, front: item.front, back: item.back, in: item.notes)
            #expect(result == item.result, "\(item.id)")
        }
    }
}

struct CardFormatTests {
    @Test func makeCardWritesTheNewFormOnly() {
        let (id, block) = CardFormat.makeCard(front: "Q", back: "A")
        #expect(id.count == 8)
        #expect(id.allSatisfy { $0.isHexDigit && !$0.isUppercase })
        #expect(block == "```card id=\(id)\nQ\n---\nA\n```")
    }

    @Test func aCodeBlockInsideNeedsALongerCardFence() {
        let block = CardFormat.write(id: "x", front: "```swift\nlet a = 1\n```", back: "")
        #expect(block.hasPrefix("````card id=x"))
        #expect(CardFormat.parse(block).first?.front == "```swift\nlet a = 1\n```")
    }

    @Test func unknownAttributesSurviveARewrite() {
        let notes = "```card id=a1 deck=\"two words\"\nold\n---\nold\n```"
        let rewritten = CardFormat.replaceCard(id: "a1", front: "new", back: "new", in: notes)
        #expect(rewritten == "```card id=a1 deck=\"two words\"\nnew\n---\nnew\n```")
    }

    @Test func parsedCardsExposeOtherAttributes() {
        let cards = CardFormat.parse("```card id=a1 deck=x\nq\n---\na\n```")
        #expect(cards.first?.attributes == [CardAttribute(key: "deck", value: "x")])
    }

    @Test func cardsShownInsideACodeBlockAreNotCards() {
        let notes = "````markdown\n```card id=example\nq\n---\na\n```\n````"
        #expect(CardFormat.parse(notes).isEmpty)
    }

    @Test func aCardWithoutAClosingLineIsPlainText() {
        #expect(CardFormat.parse("```card id=x\nq\n---\na").isEmpty)
    }

    @Test func normalisingLeavesTidyNotesUntouched() {
        let notes = "# Title\n\n```card id=a1\nq\n---\na\n```\n\nText"
        #expect(CardFormat.normalizeIds(notes) == notes)
    }

    @Test func removingACardKeepsTheRestOfTheNotes() {
        let notes = "Intro\n\n```card id=aaaa1111\nQ\n---\nA\n```\n\nOutro"
        #expect(CardFormat.removeCard(id: "aaaa1111", from: notes) == "Intro\n\nOutro")
        #expect(CardFormat.removeCard(id: "missing", from: notes) == nil)
    }
}
