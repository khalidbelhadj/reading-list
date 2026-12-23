import SwiftUI

extension MathFormula {
    /// The formula as an image SwiftUI can put in a line of text. Tinted by the
    /// surrounding foreground style, unless the formula sets its own colours.
    @MainActor
    func image(scale: CGFloat = 1) -> Image? {
        guard let metrics else { return nil }
        // Whole points, or the image is resampled and blurs.
        let size = CGSize(
            width: (metrics.width * scale).rounded(.up), height: (metrics.height * scale).rounded(.up))
        #if os(macOS)
            let hasColors = hasColors
            let image = NSImage(size: size, flipped: true) { _ in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                draw(
                    in: context, at: .zero, scale: scale,
                    color: hasColors ? NSColor(Theme.foreground).cgColor : .black)
                return true
            }
            image.isTemplate = !hasColors
            return Image(nsImage: image)
        #else
            let image = UIGraphicsImageRenderer(size: size).image { renderer in
                draw(
                    in: renderer.cgContext, at: .zero, scale: scale,
                    color: hasColors ? UIColor(Theme.foreground).cgColor : UIColor.black.cgColor)
            }
            return Image(uiImage: image.withRenderingMode(hasColors ? .alwaysOriginal : .alwaysTemplate))
        #endif
    }

    /// The formula in a line of text, on the text's baseline. A long one becomes several
    /// images, so the line can wrap between them.
    @MainActor
    func text() -> Text? {
        guard let metrics else { return nil }
        if metrics.width > textSize * 12 {
            let pieces = MathBreaks.pieces(of: latex).map {
                MathFormula(latex: $0, isEquation: isEquation, textSize: textSize).unbrokenText()
            }
            // A piece that can't stand alone (a macro defined in another) means none are used.
            if pieces.count > 1, !pieces.contains(where: { $0 == nil }) {
                return pieces.compactMap(\.self).reduce(Text(verbatim: "")) { Text("\($0)\($1)") }
            }
        }
        return unbrokenText()
    }

    @MainActor
    private func unbrokenText() -> Text? {
        guard let metrics, let image = image() else { return nil }
        return Text(image).baselineOffset(-metrics.descent).accessibilityLabel(Text(latex))
    }
}

/// An equation on its own line, centred. One wider than its column shrinks a
/// little, and past that scrolls sideways.
public struct EquationView: View {
    let formula: MathFormula

    public init(_ formula: MathFormula) { self.formula = formula }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            picture(1)
            picture(0.85)
            picture(0.72)
            ScrollView(.horizontal) { picture(0.85) }.scrollIndicators(.never)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityElement()
        .accessibilityLabel(Text(formula.latex))
    }

    private func picture(_ scale: CGFloat) -> some View { formula.image(scale: scale) }
}

/// The live result under the math being written: the formula as it will look,
/// or the last one that could be read (stale, dimmed), and what is wrong.
public struct MathPreview: View {
    let formula: MathFormula?
    let isStale: Bool
    let problem: String?
    let maxWidth: CGFloat

    public init(formula: MathFormula?, isStale: Bool = false, problem: String?, maxWidth: CGFloat) {
        self.formula = formula
        self.isStale = isStale
        self.problem = problem
        self.maxWidth = maxWidth
    }

    /// Room between the panel's edge and the formula.
    public static let padding: CGFloat = 10

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let formula, let metrics = formula.metrics {
                formula.image(scale: min(1, (maxWidth - 2 * Self.padding) / metrics.width))
                    .opacity(isStale ? 0.4 : 1)
            } else if problem == nil {
                Text("Type LaTeX to see it here").textStyle(.small).foregroundStyle(Theme.mutedForeground)
            }
            if let problem {
                Text(problem).textStyle(.micro).foregroundStyle(Theme.mutedForeground).lineLimit(2)
            }
        }
        .padding(Self.padding)
        .frame(maxWidth: maxWidth, alignment: .leading)
        .fixedSize()
        .background(Theme.surface.opacity(0.88), in: Theme.controlShape)
        .frost(radius: Theme.radiusControl)
        .foregroundStyle(Theme.foreground)
    }
}
