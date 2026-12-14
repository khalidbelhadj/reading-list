import Foundation
import Testing

@testable import NoteEditor

@Suite("Markdown structure")
struct ParserTests {
    private func parse(_ text: String) -> MarkdownDocument { MarkdownParser.parse(text as NSString) }

    private func kinds(_ text: String) -> [LineKind] { parse(text).lines.map(\.kind) }

    @Test func classifiesBlockLines() {
        let text = "# Title\n\nplain\n> quote\n- item\n  - nested\n1. one\n- [ ] todo\n- [x] done\n---"
        #expect(
            kinds(text) == [
                .heading(level: 1), .blank, .paragraph, .quote, .bullet, .bullet, .ordered(number: 1),
                .task(checked: false), .task(checked: true), .rule,
            ])
        #expect(parse(text).lines[5].depth == 1)
    }

    @Test func contentStartsAfterMarkers() {
        let document = parse("## Hi\n- [ ] go\n12. x")
        #expect(document.lines[0].contentStart == 3)
        #expect(document.lines[1].contentStart - document.lines[1].range.location == 6)
        #expect(document.lines[2].contentStart - document.lines[2].range.location == 4)
    }

    @Test func hashWithoutSpaceIsNotAHeading() {
        #expect(kinds("#tag") == [.paragraph])
        #expect(kinds("####### seven") == [.paragraph])
    }

    @Test func emphasisIsNotABullet() {
        #expect(kinds("**bold** text") == [.paragraph])
        #expect(kinds("* star item") == [.bullet])
    }

    @Test func textEndingInNewlineHasATrailingEmptyLine() {
        let document = parse("a\n")
        #expect(document.lines.count == 2)
        #expect(document.lineIndex(at: 2) == 1)
        #expect(parse("").lines.count == 1)
    }

    @Test func codeBlockLines() {
        let document = parse("```swift\nlet x = 1\n```\nafter")
        #expect(document.blocks.count == 1)
        #expect(document.blocks[0].kind == .code)
        #expect(document.lines[0].kind == .codeFence(opening: true, language: "swift"))
        #expect(document.lines[1].kind == .codeBody)
        #expect(document.lines[2].kind == .codeFence(opening: false, language: ""))
        #expect(document.lines[3].kind == .paragraph)
    }

    @Test func unclosedCodeBlockRunsToTheEnd() {
        let document = parse("```\nfoo\n# not a heading")
        #expect(document.lines.map(\.kind) == [.codeFence(opening: true, language: ""), .codeBody, .codeBody])
    }

    @Test func cardBlockDetection() {
        let text = "intro\n```card id=3f9a2c1e\nWhat is **x**?\n---\nAn answer\n```\nafter"
        let document = parse(text)
        #expect(document.blocks.count == 1)
        #expect(document.blocks[0].kind == .card)
        #expect(
            document.lines.map(\.kind) == [
                .paragraph, .cardOpen, .paragraph, .cardSeparator, .paragraph, .cardClose, .paragraph,
            ])
        #expect(document.lines[2].cardSide == .front)
        #expect(document.lines[4].cardSide == .back)
        #expect(document.lines[2].inCard && !document.lines[0].inCard)
    }

    @Test func unclosedCardIsPlainText() {
        let document = parse("```card id=aaaaaaaa\nfront\n---\nback")
        #expect(document.blocks.isEmpty)
        #expect(document.lines[0].kind == .paragraph)
        #expect(document.lines[2].kind == .rule)
    }

    @Test func innerCodeBlockInACardKeepsItsSeparator() {
        let text = "````card id=aaaaaaaa\nfront\n```\n---\n```\n---\nback\n````"
        let document = parse(text)
        #expect(document.blocks.count == 1)
        #expect(document.lines[4].kind == .codeFence(opening: false, language: ""))
        #expect(document.lines[3].kind == .codeBody)
        #expect(document.lines[5].kind == .cardSeparator)
    }

    @Test func cardWithinCodeBlockIsContent() {
        let text = "````markdown\n```card id=aaaaaaaa\nq\n---\na\n```\n````"
        let document = parse(text)
        #expect(document.blocks.count == 1)
        #expect(document.blocks[0].kind == .code)
    }

    @Test func blockRangesCoverTheirLines() {
        let text = "a\n```card id=aaaaaaaa\nq\n---\nb\n```\nz"
        let document = parse(text)
        let range = document.blocks[0].range
        #expect((text as NSString).substring(with: range) == "```card id=aaaaaaaa\nq\n---\nb\n```\n")
    }
}

@Suite("Finding a card")
struct CardLookupTests {
    private let text = "Intro\n\n```card id=aaaa1111\nQ\n---\nA\n```\n\n```card id=bbbb2222\nQ2\n---\nA2\n```\n"

    @Test func findsTheBlockWithThatId() {
        let source = text as NSString
        let document = MarkdownParser.parse(source)
        let block = document.cardBlock(id: "bbbb2222", in: source)
        let found = source.substring(with: block?.range ?? NSRange())
        #expect(found.contains("Q2"))
        #expect(document.cardBlock(id: "aaaa1111", in: source)?.range.location == 7)
    }

    @Test func aPrefixOfAnIdDoesNotMatch() {
        let source = text as NSString
        #expect(MarkdownParser.parse(source).cardBlock(id: "aaaa", in: source) == nil)
        #expect(MarkdownParser.parse(source).cardBlock(id: "cccc3333", in: source) == nil)
    }
}
