import SwiftUI

private struct MathDemo: View {
    private let notes = #"""
        Euler's identity $e^{i\pi} + 1 = 0$ sits on the line, **bold with $\sqrt{2}$ inside**, and prices like $5 and $10 stay prices.

        $$
        \int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}
        $$

        - The softmax $\sigma(z)_i = \frac{e^{z_i}}{\sum_j e^{z_j}}$ in a list
        - Broken LaTeX shows as code: $\frac{a$

        $$f(x) = \begin{cases} 1 & x > 0 \\ 0 & \text{otherwise} \end{cases}$$
        """#

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            MarkdownView(text: notes).textStyle(.body)
            MathPreview(
                formula: MathFormula(latex: #"\frac{a}{b}"#, isEquation: false, textSize: TextStyle.title.size),
                problem: nil, maxWidth: 300)
            MathPreview(
                formula: MathFormula(latex: #"\frac{a}{b}"#, isEquation: false, textSize: TextStyle.title.size),
                isStale: true, problem: #"Undefined control sequence: \fra"#, maxWidth: 300)
            MathPreview(formula: nil, problem: nil, maxWidth: 300)
        }
        .frame(maxWidth: 420, alignment: .leading)
    }
}

extension Demo {
    static let math: [Demo] = [
        Demo(
            "Math", section: .app,
            description:
                "LaTeX in read-only markdown, inline and as equations, and the live preview the editor shows under a formula: good, broken (the last good one, dimmed) and empty."
        ) { MathDemo() }
    ]
}
