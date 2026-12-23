import DesignKit
import Foundation
import Testing

@Suite("Code highlighting")
struct CodeHighlighterTests {
    /// The text of every token of `kind`, in order.
    private func spans(_ source: String, _ language: String, _ kind: CodeTokenKind) -> [String] {
        CodeHighlighter.tokens(in: source, language: language).filter { $0.kind == kind }.map {
            (source as NSString).substring(with: $0.range)
        }
    }

    @Test func swiftKeywordsTypesStringsNumbersAndComments() {
        let source = "let count: Int = 42 // the answer\nprint(\"hi\")"
        #expect(spans(source, "swift", .keyword) == ["let"])
        #expect(spans(source, "swift", .type) == ["Int"])
        #expect(spans(source, "swift", .number) == ["42"])
        #expect(spans(source, "swift", .comment) == ["// the answer"])
        #expect(spans(source, "swift", .string) == ["\"hi\""])
    }

    @Test func aliasesAndCaseFindTheLanguage() {
        #expect(spans("const x = 1", "JS", .keyword) == ["const"])
        #expect(spans("fn main() {}", "rs", .keyword) == ["fn"])
        #expect(CodeHighlighter.supports("tsx"))
        #expect(!CodeHighlighter.supports("card"))
        #expect(!CodeHighlighter.supports(""))
    }

    @Test func unknownLanguagesStayPlain() {
        #expect(CodeHighlighter.tokens(in: "let x = 1", language: "brainfuck").isEmpty)
    }

    @Test func blockCommentsSpanLinesAndNestWhereTheLanguageDoes() {
        #expect(spans("a /* one\ntwo */ b", "c", .comment) == ["/* one\ntwo */"])
        #expect(spans("/* a /* b */ c */ d", "swift", .comment) == ["/* a /* b */ c */"])
        #expect(spans("/* a /* b */ c */ d", "c", .comment) == ["/* a /* b */"])
        #expect(spans("(* a (* b *) c *) let", "ocaml", .comment) == ["(* a (* b *) c *)"])
    }

    @Test func anUnclosedStringStopsAtTheEndOfItsLine() {
        #expect(spans("x = \"open\ny = 2", "python", .string) == ["\"open"])
        #expect(spans("x = \"open\ny = 2", "python", .number) == ["2"])
    }

    @Test func multilineStringsRunToTheirClose() {
        #expect(spans("s = \"\"\"a\nb\"\"\" + 1", "python", .string) == ["\"\"\"a\nb\"\"\""])
        #expect(spans("const s = `a\nb`", "ts", .string) == ["`a\nb`"])
    }

    @Test func escapedQuotesDontCloseAString() {
        #expect(spans(#"say("a \"b\" c")"#, "swift", .string) == [#""a \"b\" c""#])
    }

    @Test func characterLiteralsButNotLifetimes() {
        let source = "fn f<'a>(x: &'a str) -> char { 'x' }"
        #expect(spans(source, "rust", .string) == ["'x'"])
        #expect(spans(#"char c = '\n';"#, "c", .string) == [#"'\n'"#])
        #expect(spans("let f : 'a list -> 'a = List.hd", "ocaml", .string).isEmpty)
    }

    @Test func numbers() {
        #expect(spans("x = 0xFF + 3.14 + 1_000", "python", .number) == ["0xFF", "3.14", "1_000"])
        #expect(spans("for i in 0..<10 {}", "swift", .number) == ["0", "10"])
        #expect(spans("x1 = 2", "python", .number) == ["2"])
    }

    @Test func capitalisedWordsAreTypesButConstantsArent() {
        #expect(spans("let a: HTTPClient = MAX_SIZE", "swift", .type) == ["HTTPClient"])
        #expect(spans("x := Foo()", "go", .type).isEmpty)
    }

    @Test func directivesAndAttributes() {
        #expect(spans("#include <stdio.h>", "c", .keyword) == ["#include"])
        #expect(spans("@MainActor final class A {}", "swift", .keyword) == ["@MainActor", "final", "class"])
        #expect(spans("const std = @import(\"std\");", "zig", .keyword) == ["const", "@import"])
    }

    @Test func swiftOpenIsAName() {
        #expect(spans("func open(_ id: String)", "swift", .keyword) == ["func"])
    }

    @Test func shellHashIsACommentOnlyAfterASpace() {
        #expect(spans("echo $# # count", "bash", .comment) == ["# count"])
    }

    @Test func sqlKeywordsInAnyCase() {
        #expect(spans("SELECT id FROM items where x = 'a'", "sql", .keyword) == ["SELECT", "FROM", "where"])
        #expect(spans("SELECT id FROM items where x = 'a'", "sql", .string) == ["'a'"])
    }

    @Test func htmlTagsAndYamlAndCssKeys() {
        #expect(spans("<div class=\"a\">hi</div>", "html", .keyword) == ["div", "div"])
        #expect(spans("runs-on: ubuntu-latest # ci\nurl: https://x.dev", "yaml", .keyword) == ["runs-on", "url"])
        #expect(spans("runs-on: ubuntu-latest # ci", "yaml", .comment) == ["# ci"])
        #expect(spans("a { font-size: 12px; }", "css", .keyword) == ["font-size"])
        #expect(spans("a { font-size: 12px; }", "css", .number) == ["12px"])
    }

    @Test func markdownHeadingsAndQuotes() {
        #expect(spans("# Title\ntext # not\n> quote", "md", .keyword) == ["# Title"])
        #expect(spans("# Title\ntext # not\n> quote", "md", .comment) == ["> quote"])
    }

    @Test func latexCommandsEnvironmentsAndComments() {
        let source = #"\begin{align*} x &= \frac{a}{2} \% 50\\ % note"# + "\n" + #"\end{align*}"#
        #expect(spans(source, "latex", .keyword) == [#"\begin"#, #"\frac"#, #"\%"#, #"\\"#, #"\end"#])
        #expect(spans(source, "latex", .type) == ["align*", "align*"])
        #expect(spans(source, "latex", .comment) == ["% note"])
        #expect(spans(source, "tex", .number) == ["2", "50"])
    }

    @Test func zigMultilineStringLines() {
        #expect(spans("const s =\n    \\\\ hello\n;", "zig", .string) == ["\\\\ hello"])
    }

    @Test func tokensAreInOrderAndUseUTF16Offsets() {
        let source = "let é = \"😀\" // ok"
        let tokens = CodeHighlighter.tokens(in: source, language: "swift")
        #expect(tokens.map(\.range.location) == tokens.map(\.range.location).sorted())
        #expect(spans(source, "swift", .string) == ["\"😀\""])
        #expect(spans(source, "swift", .comment) == ["// ok"])
    }
}
