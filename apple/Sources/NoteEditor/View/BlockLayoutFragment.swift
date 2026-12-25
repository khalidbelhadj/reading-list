import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// A paragraph that draws what its text cannot: the surface behind a card,
/// sticky or code block, a card's labels and divider, a checkbox, a bullet, a quote bar
/// or a horizontal rule. The text of those lines is hidden or faded by the
/// styler; this is what the reader sees instead.
struct SendableContext: @unchecked Sendable {
    let context: CGContext
}

/// The fragment itself, carried into the main-thread drawing closure.
private struct SendableFragment: @unchecked Sendable {
    let fragment: BlockLayoutFragment
}

final class BlockLayoutFragment: NSTextLayoutFragment {
    var decoration: BlockDecoration?

    private var columnWidth: CGFloat { textLayoutManager?.textContainer?.size.width ?? layoutFragmentFrame.width }

    /// The spacing after a paragraph is where an equation's live result goes, but the text's
    /// last paragraph gets none: there the fragment keeps the room itself.
    private var previewRoom: CGFloat {
        guard let preview = decoration?.preview,
            let text = (textElement as? NSTextParagraph)?.attributedString.string, !text.hasSuffix("\n")
        else { return 0 }
        return preview.height
    }

    override var topMargin: CGFloat {
        let isPadded = (decoration?.preview?.sourcePadding ?? 0) > 0
        return super.topMargin + (isPadded ? Metrics.linePaddingTop : 0)
    }

    override var bottomMargin: CGFloat { super.bottomMargin + previewRoom }

    /// Surfaces span the whole column, wider than the text the fragment
    /// holds, so the drawing area must too.
    override var renderingSurfaceBounds: CGRect {
        guard decoration != nil else { return super.renderingSurfaceBounds }
        let reach = decoration?.container == .sticky ? Metrics.stickyPaddingBottom + 2 : 2
        let column = CGRect(
            x: -layoutFragmentFrame.minX - 2, y: -reach, width: columnWidth + 4,
            height: layoutFragmentFrame.height + reach * 2)
        return super.renderingSurfaceBounds.union(column)
    }

    override func draw(at point: CGPoint, in context: CGContext) {
        defer {
            drawFormulas(at: point, in: context)
            drawPills(at: point, in: context)
        }
        guard let decoration else {
            super.draw(at: point, in: context)
            return
        }
        let bounds = CGRect(
            x: point.x - layoutFragmentFrame.minX, y: point.y, width: columnWidth,
            height: layoutFragmentFrame.height)
        let baseline = firstBaseline
        // Text that wraps fills the column, wherever its longest line happens to break.
        let textEnd =
            textLineFragments.count > 1
            ? columnWidth : layoutFragmentFrame.minX + (textLineFragments.first?.typographicBounds.maxX ?? 0)
        let box = SendableContext(context: context)
        let me = SendableFragment(fragment: self)
        let origin = CGPoint(x: point.x - layoutFragmentFrame.minX, y: point.y - layoutFragmentFrame.minY)
        // Drawing always happens on the main thread.
        MainActor.assumeIsolated {
            FragmentPainter(
                context: box.context, bounds: bounds, decoration: decoration, baseline: baseline, textEnd: textEnd
            )
            .paintSurface()
            if decoration.container != nil {
                me.fragment.paintSelection(
                    in: box.context, origin: origin,
                    column: FragmentPainter.surface(of: decoration, in: bounds, textEnd: textEnd))
            }
        }
        super.draw(at: point, in: context)
        MainActor.assumeIsolated {
            FragmentPainter(context: box.context, bounds: bounds, decoration: decoration, baseline: baseline)
                .paintGlyphs()
        }
    }

    /// The typeset formulas in the paragraph: where each one's source starts in the
    /// paragraph, and its box in the fragment's coordinates.
    var formulas: [(offset: Int, frame: CGRect, formula: MathFormula)] {
        attachments(MathAttachment.self).map { offset, frame, attachment in
            var frame = frame
            if attachment.formula.isEquation, let metrics = attachment.formula.metrics {
                frame = frame.insetBy(dx: 0, dy: MathAttachment.equationPadding)
                let width = min(frame.width, metrics.width)
                frame = CGRect(x: frame.midX - width / 2, y: frame.minY, width: width, height: frame.height)
            }
            return (offset, frame, attachment.formula)
        }
    }

    /// The attachments of one kind in the paragraph: where each one's source starts in it, and
    /// its box in the fragment's coordinates.
    func attachments<Kind: BlankAttachment>(_ kind: Kind.Type) -> [(offset: Int, frame: CGRect, attachment: Kind)] {
        guard let text = (textElement as? NSTextParagraph)?.attributedString,
            let content = textLayoutManager?.textContentManager
        else { return [] }
        var found: [(offset: Int, frame: CGRect, attachment: Kind)] = []
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let attachment = value as? Kind,
                let location = content.location(rangeInElement.location, offsetBy: range.location)
            else { return }
            found.append((range.location, frameForTextAttachment(at: location), attachment))
        }
        return found
    }

    private func drawFormulas(at point: CGPoint, in context: CGContext) {
        let formulas = formulas
        guard !formulas.isEmpty else { return }
        let box = SendableContext(context: context)
        MainActor.assumeIsolated {
            for (_, frame, formula) in formulas {
                guard let metrics = formula.metrics else { continue }
                formula.draw(
                    in: box.context, at: CGPoint(x: point.x + frame.minX, y: point.y + frame.minY),
                    scale: frame.width / metrics.width, color: EditorColors.cgColor(EditorColors.text))
            }
        }
    }

    /// The text view draws its selection behind the layout fragments (on
    /// both platforms), so a card's or code block's surface would cover it:
    /// the fragment paints the selected part of its own text over its
    /// surface instead, under the text. `origin` maps text container
    /// coordinates into the context.
    @MainActor
    private func paintSelection(in context: CGContext, origin: CGPoint, column: CGRect) {
        guard let manager = textLayoutManager else { return }
        #if os(macOS)
            let selected = manager.textSelections.flatMap(\.textRanges)
        #else
            // UITextView keeps its selection to itself; the text view hands it over.
            let selected = [(manager.delegate as? EditorLayoutDelegate)?.selection].compactMap { $0 }
        #endif
        let ranges = selected.compactMap { $0.intersection(rangeInElement) }
        guard ranges.contains(where: { !$0.isEmpty }) else { return }
        #if os(macOS)
            guard let textView = manager.textContainer?.textView else { return }
            let active = textView.window?.isKeyWindow == true && textView.window?.firstResponder === textView
            let color = active ? EditorColors.selection : NSColor.unemphasizedSelectedTextBackgroundColor
        #else
            // UIKit tints a selection with the text view's tint, the accent; the editor
            // collapses its selection when it loses focus, so it is always the active one.
            let color = EditorColors.accent.withAlphaComponent(Self.phoneSelectionAlpha)
        #endif
        let (surface, inset) =
            switch decoration?.container {
            case .code: (EditorColors.codeSurface, Metrics.codeInset)
            case .sticky: (EditorColors.stickySurface, Metrics.stickyInset)
            case .card, nil: (EditorColors.cardSurface, Metrics.cardInset)
            }
        context.saveGState()
        context.setFillColor(Self.blend(color, over: surface))
        // Inside the block's padding, clear of its border. The clip comes
        // first: clipping discards the path being built.
        context.clip(to: column.insetBy(dx: inset, dy: -2))
        // Opaque and a point taller each way than its row, so neighbouring
        // rows' selections meet without a seam.
        for range in ranges where !range.isEmpty {
            manager.enumerateTextSegments(in: range, type: .selection, options: .rangeNotRequired) {
                _, frame, _, _ in
                context.addRect(frame.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: 0, dy: -1))
                return true
            }
        }
        context.fillPath()
        context.restoreGState()
    }

    /// How strongly UIKit tints a selection.
    private static let phoneSelectionAlpha: CGFloat = 0.2

    /// A translucent colour composited over an opaque one, in the current appearance.
    @MainActor
    private static func blend(_ top: PlatformColor, over bottom: PlatformColor) -> CGColor {
        let front = EditorColors.cgColor(top)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let topParts = front.converted(to: space, intent: .defaultIntent, options: nil)?.components,
            let bottomParts = EditorColors.cgColor(bottom).converted(to: space, intent: .defaultIntent, options: nil)?
                .components,
            topParts.count == 4, bottomParts.count == 4
        else { return front }
        let alpha = topParts[3]
        func mix(_ index: Int) -> CGFloat { topParts[index] * alpha + bottomParts[index] * (1 - alpha) }
        return CGColor(srgbRed: mix(0), green: mix(1), blue: mix(2), alpha: 1)
    }

    /// The y of the first line's baseline, from the top of the fragment.
    private var firstBaseline: CGFloat {
        guard let line = textLineFragments.first else { return 0 }
        return line.typographicBounds.minY + line.glyphOrigin.y
    }
}

/// Supplies `BlockLayoutFragment`s to the layout manager, and to the content
/// storage the paragraphs with formulas or links to items in them.
final class EditorLayoutDelegate: NSObject, NSTextLayoutManagerDelegate, NSTextContentStorageDelegate {
    func textContentStorage(
        _ textContentStorage: NSTextContentStorage, textParagraphWith range: NSRange
    ) -> NSTextParagraph? {
        textContentStorage.textStorage.flatMap { AtomSubstitution.paragraph(range, of: $0) }
    }

    /// iPhone: the text view's selection, for card and code rows to paint.
    var selection: NSTextRange?

    func textLayoutManager(
        _ textLayoutManager: NSTextLayoutManager, textLayoutFragmentFor location: any NSTextLocation,
        in textElement: NSTextElement
    ) -> NSTextLayoutFragment {
        let fragment = BlockLayoutFragment(textElement: textElement, range: textElement.elementRange)
        if let paragraph = textElement as? NSTextParagraph, paragraph.attributedString.length > 0 {
            fragment.decoration =
                paragraph.attributedString.attribute(.decoration, at: 0, effectiveRange: nil) as? BlockDecoration
        }
        return fragment
    }
}
