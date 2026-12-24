import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// The paragraph style, font and colour of each kind of line.
@MainActor
enum LineAppearance {
    static func spec(for line: MarkdownLine) -> FontSpec {
        switch line.kind {
        case .heading(let level):
            return FontSpec(size: EditorScale.headingSize(level), weight: level <= 2 ? 680 : 620)
        case .codeBody, .codeFence, .cardOpen, .cardSeparator, .cardClose, .equationFence, .equationBody,
            .equationLine:
            return FontSpec(size: EditorScale.code, mono: true)
        default:
            return FontSpec(size: EditorScale.body)
        }
    }

    static func color(for line: MarkdownLine) -> PlatformColor {
        switch line.kind {
        case .quote: EditorColors.secondary
        case .codeFence, .cardOpen, .cardSeparator, .cardClose, .equationFence: EditorColors.marker
        default: EditorColors.text
        }
    }

    static func attributes(
        for line: MarkdownLine, index: Int, revealed: Bool, decoration: BlockDecoration?
    ) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: EditorFonts.font(spec(for: line)),
            .foregroundColor: color(for: line),
            .paragraphStyle: paragraphStyle(for: line, index: index, revealed: revealed),
        ]
        if var decoration {
            decoration.revealed = revealed
            attributes[.decoration] = decoration
            if decoration.isFaded { attributes[.foregroundColor] = EditorColors.secondary }
        }
        return attributes
    }

    // MARK: Paragraph style

    private static func fixed(_ height: CGFloat, into style: NSMutableParagraphStyle) {
        style.minimumLineHeight = height
        style.maximumLineHeight = height
    }

    static func paragraphStyle(for line: MarkdownLine, index: Int, revealed: Bool) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        let leading = MarkdownStyler.leadingInset(of: line)
        style.firstLineHeadIndent = leading
        style.headIndent = leading
        // As far from the card's right edge as from its left, so lines break where they do on the
        // review card. The slack is for TextKit, which sets bold text up to 2 points wider than SwiftUI.
        if line.inCard { style.tailIndent = 2 - Metrics.cardInset }
        style.minimumLineHeight = EditorScale.bodyLineHeight
        switch line.kind {
        case .blank:
            if line.inCard {
                fixed(EditorScale.bodyLineHeight, into: style)
            } else {
                fixed(EditorScale.bodyLineHeight * 0.55, into: style)
            }
        case .heading(let level):
            let size = EditorScale.headingSize(level)
            style.minimumLineHeight = (size * 1.25).rounded()
            style.paragraphSpacingBefore = index == 0 ? 0 : (level == 1 ? 14 : level == 2 ? 10 : 6)
        case .quote:
            style.firstLineHeadIndent = leading + Metrics.quoteInset
            style.headIndent = leading + Metrics.quoteInset
        case .bullet, .task, .ordered:
            listIndents(for: line, leading: leading, revealed: revealed, into: style)
        // Rows keep one height whether their syntax shows or not: moving the
        // caret into a block must not move the text around it.
        case .rule:
            fixed(26, into: style)
        // A one-line equation has no fence rows to pad it: its fragment does (`Metrics.linePadding`).
        case .codeBody, .equationBody, .equationLine:
            style.minimumLineHeight = EditorScale.codeLineHeight
            style.maximumLineHeight = EditorScale.codeLineHeight
        case .codeFence:
            fixed(line.inCard ? EditorScale.codeLineHeight : Metrics.fenceRowHeight, into: style)
            if !revealed { style.lineBreakMode = .byClipping }
        case .cardOpen:
            fixed(32, into: style)
        case .cardSeparator:
            fixed(30, into: style)
        case .cardClose:
            fixed(Metrics.fenceRowHeight, into: style)
        case .equationFence:
            fixed(line.inCard ? EditorScale.codeLineHeight : Metrics.fenceRowHeight, into: style)
        case .stickyOpen, .stickyClose:
            fixed(Metrics.stickyRowHeight, into: style)
            style.lineBreakMode = .byClipping
        case .stickyBody:
            style.tailIndent = -Metrics.stickyInset
        case .paragraph:
            break
        }
        return style
    }

    private static func listIndents(
        for line: MarkdownLine, leading: CGFloat, revealed: Bool, into style: NSMutableParagraphStyle
    ) {
        let base = leading + CGFloat(line.depth) * Metrics.listIndent
        switch line.kind {
        case .bullet:
            style.headIndent = base + Metrics.listHang
            // Shown, the "- " fills the hang itself (StyleApplier kerns it to fit).
            style.firstLineHeadIndent = revealed ? base : base + Metrics.listHang
        case .task:
            style.headIndent = base + Metrics.taskHang
            style.firstLineHeadIndent = base + Metrics.taskHang
        default:
            style.headIndent = base + Metrics.orderedHang
            style.firstLineHeadIndent = base
        }
    }
}
