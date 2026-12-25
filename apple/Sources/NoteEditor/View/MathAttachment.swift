import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

extension NSAttributedString.Key {
    /// A `MathBox` over the source of a formula that shows typeset.
    static let math = NSAttributedString.Key("rl.math")
}

/// The formula a stretch of source shows as. A class, so two equal formulas
/// side by side stay two attributes instead of merging into one.
final class MathBox: NSObject {
    let formula: MathFormula
    init(_ formula: MathFormula) { self.formula = formula }
}

/// Holds a formula's room in its line.
final class MathAttachment: BlankAttachment {
    let formula: MathFormula

    /// Room over and under an equation, inside its highlight when it is selected.
    static let equationPadding: CGFloat = 8

    init(_ formula: MathFormula) {
        self.formula = formula
        super.init()
    }

    /// A formula wider than its line shrinks to fit. An equation takes the whole line, and is
    /// drawn in the middle of it, so that selected it highlights as one even block.
    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation, textContainer: NSTextContainer?,
        proposedLineFragment: CGRect, position: CGPoint
    ) -> CGRect {
        guard let metrics = formula.metrics else { return .zero }
        let room = Self.room(for: attributes, in: textContainer, line: proposedLineFragment)
        let scale = min(1, room / metrics.width)
        let padding = formula.isEquation ? Self.equationPadding : 0
        return CGRect(
            x: 0, y: -metrics.descent * scale - padding, width: formula.isEquation ? room : metrics.width * scale,
            height: metrics.height * scale + padding * 2)
    }
}
