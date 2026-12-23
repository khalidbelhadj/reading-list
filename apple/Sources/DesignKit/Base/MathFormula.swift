import CoreGraphics
import Foundation
import SwaTex
import SwaTexRender

/// One LaTeX formula at the size of the text around it: how much room it
/// takes, how it is drawn, or why it can't be read. The only file that knows
/// the math library. Laying out is cached by the library, so asking again for
/// the same formula costs a dictionary lookup.
public struct MathFormula: Hashable, Sendable {
    public let latex: String
    /// An equation on its own line (big sums, limits above and below) or math inside a sentence.
    public let isEquation: Bool
    /// The size of the text beside it, in points.
    public let textSize: CGFloat

    /// KaTeX's letters are drawn small for their point size; this brings their
    /// x-height up to DM Sans's.
    private static let opticalScale: CGFloat = 1.13

    public init(latex: String, isEquation: Bool, textSize: CGFloat) {
        self.latex = latex.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isEquation = isEquation
        self.textSize = textSize
    }

    public struct Metrics: Equatable, Sendable {
        public var width: CGFloat
        public var ascent: CGFloat
        public var descent: CGFloat
        public var height: CGFloat { ascent + descent }
    }

    private var options: RenderOptions { RenderOptions(fontSize: textSize * Self.opticalScale, padding: 0) }

    private func layout(color: Color = .black) -> Result<DisplayList, ParseError> {
        Result { () throws(ParseError) -> DisplayList in
            try SwaTexEngine.displayList(
                for: latex, style: isEquation ? .display : .text, color: color, cache: .shared)
        }
    }

    /// Nil when there is nothing to draw: no LaTeX, or LaTeX that can't be read.
    public var metrics: Metrics? {
        guard !latex.isEmpty, case .success(let list) = layout() else { return nil }
        let size = DisplayListRenderer.metrics(for: list, options: options)
        return Metrics(width: size.width, ascent: size.baseline, descent: max(0, size.height - size.baseline))
    }

    /// What is wrong with the LaTeX, in the parser's words but for TeX's own jargon.
    public var problem: String? {
        guard !latex.isEmpty, case .failure(let error) = layout() else { return nil }
        return error.message.replacingOccurrences(of: "Undefined control sequence:", with: "Unknown command")
    }

    /// Whether it picks its own colours, so it can't be tinted as one shape.
    var hasColors: Bool { latex.contains("color") }

    /// Draws with the top left corner at `origin`, in a context whose y grows downward.
    public func draw(in context: CGContext, at origin: CGPoint, scale: CGFloat = 1, color: CGColor) {
        guard let metrics, case .success(let list) = layout(color: Self.color(color)) else { return }
        context.saveGState()
        context.translateBy(x: origin.x, y: origin.y + metrics.height * scale)
        context.scaleBy(x: scale, y: -scale)
        DisplayListRenderer.draw(list, in: context, options: options)
        context.restoreGState()
    }

    private static func color(_ color: CGColor) -> Color {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let parts = color.converted(to: space, intent: .defaultIntent, options: nil)?.components, parts.count == 4
        else { return .black }
        return Color(r: Float(parts[0]), g: Float(parts[1]), b: Float(parts[2]), a: Float(parts[3]))
    }
}
