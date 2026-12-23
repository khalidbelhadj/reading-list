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

/// Holds a formula's room in its line. The layout fragment draws it, so its
/// colour follows the appearance and it stays sharp at any scale.
final class MathAttachment: NSTextAttachment {
    let formula: MathFormula

    /// Room over and under an equation, inside its highlight when it is selected.
    static let equationPadding: CGFloat = 8

    init(_ formula: MathFormula) {
        self.formula = formula
        super.init(data: nil, ofType: nil)
        // Without an image the text system draws a document icon.
        #if os(macOS)
            image = NSImage(size: NSSize(width: 1, height: 1))
        #else
            image = UIImage()
        #endif
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// A formula wider than its line shrinks to fit. An equation takes the whole line, and is
    /// drawn in the middle of it, so that selected it highlights as one even block.
    override func attachmentBounds(
        for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation, textContainer: NSTextContainer?,
        proposedLineFragment: CGRect, position: CGPoint
    ) -> CGRect {
        guard let metrics = formula.metrics else { return .zero }
        let style = attributes[.paragraphStyle] as? NSParagraphStyle
        let indents = (style?.headIndent ?? 0) + max(0, -(style?.tailIndent ?? 0))
        let room = max(40, (textContainer?.size.width ?? proposedLineFragment.width) - indents - 1)
        let scale = min(1, room / metrics.width)
        let padding = formula.isEquation ? Self.equationPadding : 0
        return CGRect(
            x: 0, y: -metrics.descent * scale - padding, width: formula.isEquation ? room : metrics.width * scale,
            height: metrics.height * scale + padding * 2)
    }
}

enum MathSubstitution {
    /// The paragraph as it is laid out: each closed formula's source stands as one attachment
    /// and joiners that take no room, as many characters as before, so every offset still
    /// matches the stored text. Nil when the paragraph has no closed formula.
    static func paragraph(_ range: NSRange, of storage: NSTextStorage) -> NSTextParagraph? {
        var boxes: [(NSRange, MathBox)] = []
        storage.enumerateAttribute(.math, in: range) { value, found, _ in
            if let box = value as? MathBox { boxes.append((found, box)) }
        }
        guard !boxes.isEmpty else { return nil }
        let text = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: range))
        for (found, box) in boxes {
            let local = NSRange(location: found.location - range.location, length: found.length)
            // Joiners: they take no room, and a comma after them stays with the formula. Not every
            // invisible character will do: after a word joiner UIKit gives the line the height of
            // its text only, and a tall formula runs over the lines around it.
            let joiners = String(repeating: "\u{200C}", count: local.length - 1)
            var attributes = text.attributes(at: local.location, effectiveRange: nil)
            attributes[.attachment] = MathAttachment(box.formula)
            let stand = NSMutableAttributedString(string: "\u{FFFC}" + joiners, attributes: attributes)
            let rest = NSRange(location: 1, length: local.length - 1)
            stand.removeAttribute(.attachment, range: rest)
            stand.addAttribute(.font, value: PlatformFont.systemFont(ofSize: 0.01), range: rest)
            text.replaceCharacters(in: local, with: stand)
        }
        return NSTextParagraph(attributedString: text)
    }
}
