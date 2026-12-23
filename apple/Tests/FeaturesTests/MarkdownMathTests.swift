import Testing

@testable import DesignKit

@Suite("Read-only math")
struct MarkdownMathTests {
    private func math(_ text: String) -> [String] {
        MarkdownParser.parse(text).compactMap { if case .math(let latex) = $0 { latex } else { nil } }
    }

    @Test func equations() {
        #expect(math("a\n$$\nx\ny\n$$\nb") == ["x\ny"])
        #expect(math("$$x = 1$$") == ["x = 1"])
        #expect(math("$$\n\ntext\n\n$$\nx\n$$") == ["x"])
    }

    @Test func formulasAreTakenOutBeforeMarkdownIsRead() {
        let (text, formulas) = MarkdownInline.extractMath("**a $x_1 * y_2$** `$z$` $5 and $10")
        #expect(Array(formulas.values) == ["x_1 * y_2"])
        #expect(text == "**a \u{E000}** `$z$` $5 and $10")
    }

    @Test func addressesAndCodeAreNotMath() {
        for text in ["https://x.com/$a/$b", "[p](http://x.com/$a$)", "$$x$", "$$x$ and"] {
            #expect(MarkdownInline.extractMath(text).0 == text)
        }
        #expect(math("$$\nx\n$$\n```sh\necho $$\n$$\n```\n$$\ny\n$$") == ["x", "y"])
    }

    @Test func longFormulasBreakAfterOperators() {
        #expect(MathBreaks.pieces(of: "a = b + \\frac{c + d}{e}") == ["a ={}", " b +{}", " \\frac{c + d}{e}"])
        #expect(MathBreaks.pieces(of: "-x^+ \\left( a = b \\right)").count == 1)
    }

    @Test func unreadableLatexSaysWhy() {
        let formula = MathFormula(latex: "\\frac{a", isEquation: false, textSize: 15)
        #expect(formula.metrics == nil)
        #expect(formula.problem != nil)
        #expect(MathFormula(latex: "\\ce{H2O}", isEquation: false, textSize: 15).metrics != nil)
    }
}
