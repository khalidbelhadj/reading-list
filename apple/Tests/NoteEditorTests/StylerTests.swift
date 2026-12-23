import Foundation
import Testing

@testable import NoteEditor

@Suite("Markdown styling")
struct StylerTests {
    private func styling(_ text: String, line: Int = 0) -> LineStyling {
        let source = text as NSString
        let document = MarkdownParser.parse(source)
        return MarkdownStyler.styling(forLine: line, in: document, text: source)
    }

    private func covered(_ text: String, _ range: NSRange) -> String { (text as NSString).substring(with: range) }

    private func runs(_ text: String, _ style: InlineStyle, line: Int = 0) -> [String] {
        styling(text, line: line).runs.filter { $0.style == style }.map { covered(text, $0.range) }
    }

    private func markers(_ text: String, line: Int = 0) -> [String] {
        styling(text, line: line).markers.map { covered(text, $0.range) }
    }

    @Test func bold() {
        let text = "a **bold** b"
        #expect(runs(text, .bold) == ["bold"])
        #expect(markers(text) == ["**", "**"])
    }

    @Test func italicWithBothDelimiters() {
        #expect(runs("an *emphasis* here", .italic) == ["emphasis"])
        #expect(runs("an _emphasis_ here", .italic) == ["emphasis"])
    }

    @Test func snakeCaseIsNotItalic() {
        #expect(runs("use snake_case_names now", .italic).isEmpty)
    }

    @Test func boldItalicNestsEmphasis() {
        let text = "**bold and *both* here**"
        #expect(runs(text, .bold) == ["bold and *both* here"])
        #expect(runs(text, .italic) == ["both"])
    }

    @Test func tripleStarIsBoldAndItalic() {
        let text = "***both***"
        #expect(runs(text, .bold) == ["both"])
        #expect(runs(text, .italic) == ["both"])
    }

    @Test func strikethrough() {
        #expect(runs("a ~~gone~~ b", .strike) == ["gone"])
    }

    @Test func spacesBlockEmphasis() {
        #expect(runs("2 * 3 * 4", .italic).isEmpty)
    }

    @Test func inlineCodeSuppressesEmphasis() {
        let text = "call `a*b*c` now"
        #expect(runs(text, .code) == ["a*b*c"])
        #expect(runs(text, .italic).isEmpty)
        #expect(markers(text) == ["`", "`"])
    }

    @Test func link() {
        let text = "see [the docs](https://x.dev/a) ok"
        #expect(runs(text, .link("https://x.dev/a")) == ["the docs"])
        #expect(markers(text) == ["[", "](https://x.dev/a)"])
    }

    @Test func linkTextCanBeBold() {
        let text = "[**hi**](u)"
        #expect(runs(text, .bold) == ["hi"])
        #expect(runs(text, .link("u")) == ["**hi**"])
    }

    @Test func bareURLIsALink() {
        let text = "go to https://example.com/path. Done"
        #expect(runs(text, .link("https://example.com/path")) == ["https://example.com/path"])
    }

    @Test func imageKeepsItsSource() {
        let text = "![alt](pic.png)"
        #expect(runs(text, .image) == ["![alt](pic.png)"])
        #expect(styling(text).markers.allSatisfy { $0.mode == .fadeAlways })
    }

    @Test func escapedMarkersAreLiteral() {
        #expect(runs("\\*not italic\\*", .italic).isEmpty)
    }

    @Test func escapingBackslashIsAHiddenMarker() {
        let text = "about \\~50PB, C:\\dir"
        #expect(markers(text) == ["\\"])
        #expect(styling(text).markers[0].mode == .hideOffLine)
    }

    @Test func headingMarker() {
        let text = "## Title"
        #expect(markers(text) == ["## "])
        #expect(styling(text).markers[0].mode == .hideOffLine)
    }

    @Test func headingInlineRunsUseAbsoluteOffsets() {
        let text = "intro\n# A **big** one"
        #expect(runs(text, .bold, line: 1) == ["big"])
    }

    @Test func taskMarkerIsAlwaysHiddenWithACheckbox() {
        let result = styling("- [x] done")
        #expect(result.markers.first?.mode == .hideAlways)
        #expect(result.decoration?.glyph == .task(checked: true))
    }

    @Test func orderedMarkerStaysVisible() {
        #expect(styling("3. three").markers.first?.mode == .fadeAlways)
    }

    @Test func nestedBulletHidesItsIndentSpacesAndIndentsByStyle() {
        let text = "- a\n  - b"
        #expect(markers(text, line: 1) == ["  ", "- "])
        #expect(styling(text, line: 1).decoration?.glyphX == Metrics.listIndent)
    }

    @Test func cardLinesGetCardDecorations() {
        let text = "```card id=aaaaaaaa\nq\n---\na\n```"
        let parts = (0..<5).map { styling(text, line: $0).decoration }
        #expect(parts.map { $0?.part } == [.top, .middle, .divider, .middle, .bottom])
        #expect(parts.allSatisfy { $0?.container == .card })
    }

    @Test func codeBlockLinesGetCodeDecorations() {
        let text = "```swift\nx\n```"
        let parts = (0..<3).map { styling(text, line: $0).decoration }
        #expect(parts.map { $0?.part } == [.top, .middle, .bottom])
        #expect(parts[0]?.label == "swift")
        #expect(parts.allSatisfy { $0?.container == .code })
    }

    @Test func codeLinesGetSyntaxRuns() {
        let text = "```swift\nlet x = 1 // one\n```"
        #expect(runs(text, .syntax(.keyword), line: 1) == ["let"])
        #expect(runs(text, .syntax(.number), line: 1) == ["1"])
        #expect(runs(text, .syntax(.comment), line: 1) == ["// one"])
    }

    @Test func aCommentOpenedOnOneLineColoursTheNext() {
        let text = "```c\nint a; /* start\nstill comment */ int b;\n```"
        #expect(runs(text, .syntax(.comment), line: 2) == ["still comment */"])
        #expect(runs(text, .syntax(.type), line: 2) == ["int"])
    }

    @Test func codeWithoutAKnownLanguageIsPlain() {
        #expect(styling("```\nlet x = 1\n```", line: 1).runs.isEmpty)
        #expect(styling("```klingon\nlet x = 1\n```", line: 1).runs.isEmpty)
    }

    @Test func codeInsideACardIsHighlighted() {
        let text = "```card id=aaaaaaaa\nq\n````python\ndef f(): pass\n````\n---\na\n```"
        #expect(runs(text, .syntax(.keyword), line: 3) == ["def", "pass"])
    }

    @Test func anUnclosedCodeBlockIsHighlightedToTheEnd() {
        let text = "```go\nfunc main() {}"
        #expect(runs(text, .syntax(.keyword), line: 1) == ["func"])
    }

    @Test func ruleIsHiddenOffLine() {
        let result = styling("---")
        #expect(result.decoration?.glyph == .rule)
        #expect(result.markers.first?.mode == .hideOffLine)
    }

    @Test func trailingBackslashIsAHiddenHardBreak() {
        let text = "first line\\\nsecond"
        #expect(markers(text) == ["\\"])
        #expect(styling(text).markers.first?.mode == .hideOffLine)
    }

    @Test func orderedItemsReportTheirNumberGutter() {
        let text = "1. one\n12. twelve"
        #expect(styling(text, line: 0).numberGutter.map { covered(text, $0) } == "1. ")
        #expect(styling(text, line: 1).numberGutter.map { covered(text, $0) } == "12. ")
        #expect(styling("- bullet").numberGutter == nil)
    }

    @Test func unclosedCodeBlockClosesItsSurface() {
        func parts(_ text: String) -> [BlockDecoration.Part?] {
            let document = MarkdownParser.parse(text as NSString)
            return document.lines.indices.map {
                MarkdownStyler.styling(forLine: $0, in: document, text: text as NSString).decoration?.part
            }
        }
        #expect(parts("```java") == [.single])
        #expect(parts("```\nlet a = 1") == [.top, .bottom])
        #expect(parts("```\nlet a = 1\n```") == [.top, .middle, .bottom])
    }

    @Test func linkSyntaxShowsOnlyAtTheLink() {
        let text = "see [docs](https://example.com/a/long/path) and more"
        let markers = styling(text).markers
        let span = (text as NSString).range(of: "[docs](https://example.com/a/long/path)")
        #expect(markers.count == 2)
        #expect(markers.allSatisfy { $0.mode == .hideOutsideSpan(span) })
    }
}
