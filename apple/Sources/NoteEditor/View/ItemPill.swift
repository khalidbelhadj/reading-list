import DesignKit
import ReadingCore
import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

extension NSAttributedString.Key {
    /// An `ItemPill` over the source of a link to an item.
    static let itemPill = NSAttributedString.Key("rl.itemPill")
}

/// A link to an item as it shows: a pill with the item's icon and the link's words. A class, so two
/// equal links side by side stay two attributes instead of merging into one.
final class ItemPill: NSObject, Sendable {
    let id: String
    let words: String
    /// Nil when there is no such item: deleted, or not here yet.
    let target: ItemLinkTarget?
    let font: FontSpec
    let height: CGFloat
    /// From the bottom of the pill up to the baseline of the text around it, which its words share.
    let descent: CGFloat

    /// Clear of the text on either side.
    private static let margin: CGFloat = 1
    private let widest: CGFloat
    private let leading: CGFloat
    private let trailing: CGFloat
    private let gap: CGFloat
    private let iconSide: CGFloat

    /// `words` is the markdown between the link's brackets, `text` the font of the text around it.
    @MainActor
    init(id: String, words: String, target: ItemLinkTarget?, text: FontSpec) {
        self.id = id
        self.target = target
        let plain = Self.plain(words)
        self.words = plain.isEmpty ? target?.title ?? "Untitled" : plain
        let size = text.size
        font = FontSpec(size: size * 0.94, weight: max(500, text.weight), italic: text.italic)
        height = (size * 1.4).rounded()
        // Around the middle of the capitals, where the words look centred.
        descent = height / 2 - size * 0.35
        iconSide = (size * 0.93).rounded()
        leading = (size * 0.4).rounded()
        trailing = (size * 0.45).rounded()
        gap = (size * 0.3).rounded()
        // A long title is cut short rather than filling the lines around it.
        widest = size * 22
    }

    /// As wide as its words, or as what is left of them where they are cut to fit `room`.
    @MainActor
    func width(in room: CGFloat) -> CGFloat {
        let title = NSAttributedString(string: words, attributes: [.font: EditorFonts.font(font)])
        let around = leading + iconSide + gap + trailing + Self.margin * 2
        let space = min(room, widest) - around
        var wordsWidth = title.size().width.rounded(.up) + 1
        if wordsWidth > space {
            let ellipsis = NSAttributedString(string: "\u{2026}", attributes: [.font: EditorFonts.font(font)])
            let cut = CTLineCreateTruncatedLine(
                CTLineCreateWithAttributedString(title), space, .end, CTLineCreateWithAttributedString(ellipsis))
            let cutWidth = cut.map { CTLineGetTypographicBounds($0, nil, nil, nil).rounded(.up) + 1 } ?? space
            wordsWidth = max(0, min(space, cutWidth))
        }
        return around + wordsWidth
    }

    private static func plain(_ markdown: String) -> String {
        if let title = ItemLink.title(from: markdown) { return title }
        let parsed = try? AttributedString(
            markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        return parsed.map { String($0.characters) } ?? markdown
    }

    /// `frame` is the attachment's, in `context`'s coordinates (y grows downward).
    @MainActor
    func draw(in context: CGContext, frame: CGRect) {
        let pill = frame.insetBy(dx: Self.margin, dy: 0)
        context.saveGState()
        context.addPath(
            CGPath(
                roundedRect: pill, cornerWidth: min(pill.width, pill.height) / 2, cornerHeight: pill.height / 2,
                transform: nil))
        // See-through, so a selection shows under it.
        context.setFillColor(EditorColors.cgColor(EditorColors.pill))
        context.fillPath()
        context.restoreGState()
        let icon = CGRect(
            x: pill.minX + leading, y: pill.midY - iconSide / 2, width: iconSide, height: iconSide)
        drawIcon(in: context, rect: icon)
        let platformFont = EditorFonts.font(font)
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        style.allowsDefaultTighteningForTruncation = false
        let title = NSAttributedString(
            string: words,
            attributes: [
                .font: platformFont, .paragraphStyle: style,
                .foregroundColor: target == nil ? EditorColors.secondary : EditorColors.text,
            ])
        let x = icon.maxX + gap
        let top = pill.maxY - descent - platformFont.ascender
        FragmentPainter.draw(
            title, in: CGRect(x: x, y: top, width: max(0, pill.maxX - trailing - x), height: title.size().height),
            context: context)
    }

    @MainActor
    private func drawIcon(in context: CGContext, rect: CGRect) {
        let quiet = EditorColors.cgColor(EditorColors.secondary)
        guard let target else { return InlineIcon.draw(.linkOff, in: context, rect: rect, color: quiet) }
        if let dot = target.dot {
            context.setFillColor(EditorColors.cgColor(PlatformColor(dot)))
            // As `ListDot`.
            context.fillEllipse(in: rect.insetBy(dx: rect.width * 0.22, dy: rect.height * 0.22))
        } else if !InlineIcon.drawFavicon(target.faviconURLs, in: context, rect: rect) {
            InlineIcon.draw(.fileFilled, in: context, rect: rect, color: quiet)
        }
    }
}

/// Holds a pill's room in its line; the layout fragment draws it.
final class ItemPillAttachment: BlankAttachment {
    let pill: ItemPill

    init(_ pill: ItemPill) {
        self.pill = pill
        super.init()
    }

    /// No wider than its line, so it never breaks across two.
    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation, textContainer: NSTextContainer?,
        proposedLineFragment: CGRect, position: CGPoint
    ) -> CGRect {
        let room = Self.room(for: attributes, in: textContainer, line: proposedLineFragment)
        let pill = pill
        // Text is laid out on the main thread.
        let width = MainActor.assumeIsolated { pill.width(in: room) }
        return CGRect(x: 0, y: -pill.descent, width: width, height: pill.height)
    }
}

extension BlockLayoutFragment {
    /// The links to items in the paragraph, each with its box in the fragment's coordinates.
    var pills: [(frame: CGRect, pill: ItemPill)] {
        attachments(ItemPillAttachment.self).map { ($0.frame, $0.attachment.pill) }
    }

    func drawPills(at point: CGPoint, in context: CGContext) {
        let pills = pills
        guard !pills.isEmpty else { return }
        let box = SendableContext(context: context)
        MainActor.assumeIsolated {
            for (frame, pill) in pills {
                pill.draw(in: box.context, frame: frame.offsetBy(dx: point.x, dy: point.y))
            }
        }
    }
}
