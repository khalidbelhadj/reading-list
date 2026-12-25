import SwiftUI

/// What is under a point of the text container.
@MainActor
struct TextHit {
    let fragment: BlockLayoutFragment
    /// The point in the fragment's own coordinates.
    let local: CGPoint
    /// Offset of the character nearest the point in the whole text.
    let offset: Int
    /// The point is inside the used width of its line, not in the margin.
    let onText: Bool

    /// A task's checkbox spans its glyph and a little around it.
    var isOnCheckbox: Bool {
        guard case .task = fragment.decoration?.glyph, let glyphX = fragment.decoration?.glyphX else { return false }
        return local.x >= glyphX - 6 && local.x <= glyphX + 26
            && local.y <= (fragment.textLineFragments.first?.typographicBounds.maxY ?? 0)
    }

    /// `point` is in text container coordinates.
    static func at(_ point: CGPoint, in manager: NSTextLayoutManager) -> TextHit? {
        guard let fragment = manager.textLayoutFragment(for: point) as? BlockLayoutFragment,
            let content = manager.textContentManager
        else { return nil }
        let frame = fragment.layoutFragmentFrame
        let local = CGPoint(x: point.x - frame.minX, y: point.y - frame.minY)
        let start = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
        let lines = fragment.textLineFragments
        guard
            let line = lines.first(where: { local.y < $0.typographicBounds.maxY }) ?? lines.last
        else { return TextHit(fragment: fragment, local: local, offset: start, onText: false) }
        let inLine = CGPoint(x: local.x - line.typographicBounds.minX, y: local.y - line.typographicBounds.minY)
        let index = line.characterIndex(for: inLine)
        let onText = local.x >= line.typographicBounds.minX && local.x <= line.typographicBounds.maxX
        return TextHit(fragment: fragment, local: local, offset: start + max(0, index), onText: onText)
    }

    /// Where the source of the typeset formula under the point starts.
    func formulaStart(in manager: NSTextLayoutManager) -> Int? {
        guard let content = manager.textContentManager,
            let found = fragment.formulas.first(where: { $0.frame.insetBy(dx: -2, dy: -4).contains(local) })
        else { return nil }
        return content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
            + found.offset
    }

    /// The item whose link is under the point.
    var linkedItem: String? {
        fragment.pills.first { $0.frame.insetBy(dx: 0, dy: -3).contains(local) }?.pill.id
    }

    func linkURL(in storage: NSTextStorage) -> URL? {
        guard onText, offset < storage.length,
            let string = storage.attribute(.linkURL, at: offset, effectiveRange: nil) as? String
        else { return nil }
        return URL(string: string)
    }
}
