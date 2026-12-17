import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// A paragraph that draws what its text cannot: the surface behind a card or
/// code block, a card's labels and divider, a checkbox, a bullet, a quote bar
/// or a horizontal rule. The text of those lines is hidden or faded by the
/// styler; this is what the reader sees instead.
private struct SendableContext: @unchecked Sendable {
    let context: CGContext
}

/// The fragment itself, carried into the main-thread drawing closure.
private struct SendableFragment: @unchecked Sendable {
    let fragment: BlockLayoutFragment
}

final class BlockLayoutFragment: NSTextLayoutFragment {
    var decoration: BlockDecoration?

    private var columnWidth: CGFloat { textLayoutManager?.textContainer?.size.width ?? layoutFragmentFrame.width }

    /// Surfaces span the whole column, wider than the text the fragment
    /// holds, so the drawing area must too.
    override var renderingSurfaceBounds: CGRect {
        guard decoration != nil else { return super.renderingSurfaceBounds }
        let column = CGRect(
            x: -layoutFragmentFrame.minX - 2, y: -2, width: columnWidth + 4, height: layoutFragmentFrame.height + 4)
        return super.renderingSurfaceBounds.union(column)
    }

    override func draw(at point: CGPoint, in context: CGContext) {
        guard let decoration else {
            super.draw(at: point, in: context)
            return
        }
        let bounds = CGRect(
            x: point.x - layoutFragmentFrame.minX, y: point.y, width: columnWidth, height: layoutFragmentFrame.height)
        let baseline = firstBaseline
        let box = SendableContext(context: context)
        let me = SendableFragment(fragment: self)
        let origin = CGPoint(x: point.x - layoutFragmentFrame.minX, y: point.y - layoutFragmentFrame.minY)
        // Drawing always happens on the main thread.
        MainActor.assumeIsolated {
            FragmentPainter(context: box.context, bounds: bounds, decoration: decoration, baseline: baseline)
                .paintSurface()
            if decoration.container != nil {
                me.fragment.paintSelection(in: box.context, origin: origin, column: bounds)
            }
        }
        super.draw(at: point, in: context)
        MainActor.assumeIsolated {
            FragmentPainter(context: box.context, bounds: bounds, decoration: decoration, baseline: baseline)
                .paintGlyphs()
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
        let surface = decoration?.container == .code ? EditorColors.codeSurface : EditorColors.cardSurface
        context.saveGState()
        context.setFillColor(Self.blend(color, over: surface))
        // Inside the block's padding, clear of its border. The clip comes
        // first: clipping discards the path being built.
        let inset = decoration?.container == .code ? Metrics.codeInset : Metrics.cardInset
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

/// Supplies `BlockLayoutFragment`s to the layout manager.
final class EditorLayoutDelegate: NSObject, NSTextLayoutManagerDelegate {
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
