import DesignKit
import Foundation

extension MathPreview {
    init(_ preview: InlineMathPreview, maxWidth: CGFloat) {
        let formula = MathFormula(latex: preview.latex, isEquation: false, textSize: EditorScale.body)
        self.init(
            formula: formula.latex.isEmpty ? nil : formula, isStale: preview.isStale, problem: preview.problem,
            maxWidth: maxWidth)
    }
}
