import SwiftUI

/// The line that ties a list's rows to its header: down from the header's
/// dot, curving into the middle of each row, and ending at the last one.
private struct IndentGuideShape: Shape {
    let isLast: Bool
    /// The space under the row, which the line runs on through.
    let gap: CGFloat
    /// The height of the row's first line, when more can hang under it.
    let lineHeight: CGFloat?
    private static let radius: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        let middle = (lineHeight ?? (rect.height - gap)) / 2
        let radius = min(Self.radius, middle, rect.width)
        var path = Path()
        if !isLast {
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: 0, y: rect.height))
            path.move(to: CGPoint(x: 0, y: middle - radius))
        } else {
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: 0, y: middle - radius))
        }
        path.addQuadCurve(to: CGPoint(x: radius, y: middle), control: CGPoint(x: 0, y: middle))
        path.addLine(to: CGPoint(x: rect.width, y: middle))
        return path
    }
}

extension View {
    /// Indents a row under a `ListHeaderRow` and draws its piece of the guide.
    /// `gap` is the space the list leaves between rows.
    /// `lineHeight` keeps the curve on the title of a row with a sticky under it.
    public func indentGuide(isLast: Bool, gap: CGFloat = 0, lineHeight: CGFloat? = nil) -> some View {
        // Down the middle of the header's dot.
        let line: CGFloat = Theme.isPhone ? 24 : 16
        let indent: CGFloat = Theme.isPhone ? 32 : 24
        return padding(.leading, indent)
            .background(alignment: .leading) {
                IndentGuideShape(isLast: isLast, gap: gap, lineHeight: lineHeight)
                    .stroke(Theme.fg(0.22), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                    .frame(width: indent - line + (Theme.isPhone ? 6 : 3))
                    .padding(.leading, line)
                    .padding(.bottom, -gap)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}
