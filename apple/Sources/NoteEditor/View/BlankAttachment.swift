import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// Room in a line for something the layout fragment draws itself: typeset math or a link's pill.
/// Drawn there, its colours follow the appearance and it stays sharp at any scale.
class BlankAttachment: NSTextAttachment {
    init() {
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

    /// The width between the paragraph's indents.
    static func room(
        for attributes: [NSAttributedString.Key: Any], in container: NSTextContainer?, line: CGRect
    ) -> CGFloat {
        let style = attributes[.paragraphStyle] as? NSParagraphStyle
        let indents = (style?.headIndent ?? 0) + max(0, -(style?.tailIndent ?? 0))
        return max(40, (container?.size.width ?? line.width) - indents - 1)
    }
}

enum AtomSubstitution {
    /// The paragraph as it is laid out: the source of each closed formula and each link to an item
    /// stands as one attachment and joiners that take no room, as many characters as before, so
    /// every offset still matches the stored text. Nil when the paragraph has neither.
    static func paragraph(_ range: NSRange, of storage: NSTextStorage) -> NSTextParagraph? {
        var atoms: [(NSRange, BlankAttachment)] = []
        storage.enumerateAttribute(.math, in: range) { value, found, _ in
            if let box = value as? MathBox { atoms.append((found, MathAttachment(box.formula))) }
        }
        storage.enumerateAttribute(.itemPill, in: range) { value, found, _ in
            if let pill = value as? ItemPill { atoms.append((found, ItemPillAttachment(pill))) }
        }
        guard !atoms.isEmpty else { return nil }
        let text = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: range))
        for (found, attachment) in atoms {
            let local = NSRange(location: found.location - range.location, length: found.length)
            // Joiners: they take no room, and a comma after them stays with the atom. Not every
            // invisible character will do: after a word joiner UIKit gives the line the height of
            // its text only, and a tall formula runs over the lines around it.
            let joiners = String(repeating: "\u{200C}", count: local.length - 1)
            var attributes = text.attributes(at: local.location, effectiveRange: nil)
            attributes[.attachment] = attachment
            let stand = NSMutableAttributedString(string: "\u{FFFC}" + joiners, attributes: attributes)
            let rest = NSRange(location: 1, length: local.length - 1)
            stand.removeAttribute(.attachment, range: rest)
            stand.addAttribute(.font, value: PlatformFont.systemFont(ofSize: 0.01), range: rest)
            text.replaceCharacters(in: local, with: stand)
        }
        return NSTextParagraph(attributedString: text)
    }
}
