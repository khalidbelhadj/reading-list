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
        // Drawing always happens on the main thread.
        MainActor.assumeIsolated {
            FragmentPainter(context: box.context, bounds: bounds, decoration: decoration, baseline: baseline)
                .paintSurface()
        }
        super.draw(at: point, in: context)
        MainActor.assumeIsolated {
            FragmentPainter(context: box.context, bounds: bounds, decoration: decoration, baseline: baseline)
                .paintGlyphs()
        }
    }

    /// The y of the first line's baseline, from the top of the fragment.
    private var firstBaseline: CGFloat {
        guard let line = textLineFragments.first else { return 0 }
        return line.typographicBounds.minY + line.glyphOrigin.y
    }
}

/// Supplies `BlockLayoutFragment`s to the layout manager.
final class EditorLayoutDelegate: NSObject, NSTextLayoutManagerDelegate {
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
