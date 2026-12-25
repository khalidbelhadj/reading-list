import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// The drawing behind `BlockLayoutFragment`, in the text view's coordinates
/// (y grows downward) with `bounds` the paragraph's full-width box.
@MainActor
struct FragmentPainter {
    let context: CGContext
    let bounds: CGRect
    let decoration: BlockDecoration
    let baseline: CGFloat
    /// Where the paragraph's text ends, from the column's left edge: a sticky hugs it.
    var textEnd: CGFloat = 0

    /// Where the block's surface goes: all of the row, but for the live result under an equation
    /// being written, which sits on the page like the rest of the document.
    static func surface(of decoration: BlockDecoration, in bounds: CGRect, textEnd: CGFloat) -> CGRect {
        if decoration.container == .sticky { return stickySurface(of: decoration, in: bounds, textEnd: textEnd) }
        guard decoration.container == .code, let preview = decoration.preview else { return bounds }
        var surface = bounds
        surface.size.height -= preview.resultHeight
        return surface
    }

    /// A sticky's first and last lines reach into the rows of its hidden fences for its padding.
    private static func stickySurface(of decoration: BlockDecoration, in bounds: CGRect, textEnd: CGFloat) -> CGRect {
        var surface = bounds
        if decoration.part == .single || decoration.part == .top {
            surface.origin.y -= Metrics.stickyPaddingTop
            surface.size.height += Metrics.stickyPaddingTop
        }
        if decoration.part == .single || decoration.part == .bottom {
            surface.size.height += Metrics.stickyPaddingBottom
        }
        if decoration.part == .single {
            let placeholder = decoration.placeholder.map { Metrics.stickyInset + stickyPlaceholder($0).size().width }
            surface.size.width = min(bounds.width, (placeholder ?? textEnd) + Metrics.stickyInset)
        }
        return surface
    }

    private static func stickyPlaceholder(_ text: String) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: [
                .font: EditorFonts.font(FontSpec(size: EditorScale.body)), .foregroundColor: EditorColors.marker,
            ])
    }

    private let radius: CGFloat = 10
    /// A capsule around one line, the same corners around more.
    private let stickyRadius =
        (EditorScale.bodyLineHeight + Metrics.stickyPaddingTop + Metrics.stickyPaddingBottom) / 2
    private let labelInset: CGFloat = 14

    // MARK: Surfaces

    func paintSurface() {
        switch decoration.container {
        case .card:
            fillSurface(EditorColors.cardSurface, edge: EditorColors.cardEdge)
            switch decoration.part {
            case .top where !decoration.revealed: paintCardTop()
            case .divider where !decoration.revealed: paintCardDivider()
            default: break
            }
        case .code:
            fillSurface(EditorColors.codeSurface, edge: nil)
            if decoration.part == .top || decoration.part == .single, !decoration.revealed,
                let label = decoration.label
            {
                drawLabel(label, rightAligned: true)
            }
        case .sticky:
            fillSurface(EditorColors.stickySurface, edge: nil)
            if let placeholder = decoration.placeholder {
                let ascent = EditorFonts.font(FontSpec(size: EditorScale.body)).ascender
                draw(
                    Self.stickyPlaceholder(placeholder),
                    at: CGPoint(x: bounds.minX + Metrics.stickyInset, y: bounds.minY + baseline - ascent))
            }
        case nil:
            break
        }
        if let preview = decoration.preview { paint(preview) }
    }

    /// The live result of an equation, in the room kept under its source.
    private func paint(_ preview: EquationPreview) {
        let area = CGRect(
            x: bounds.minX + labelInset, y: bounds.maxY - preview.resultHeight,
            width: bounds.width - labelInset * 2, height: preview.resultHeight)
        if let formula = preview.formula, let metrics = formula.metrics {
            let scale = min(1, area.width / metrics.width)
            let origin = CGPoint(
                x: area.midX - metrics.width * scale / 2,
                y: area.minY + Metrics.previewTop + metrics.height * (1 - scale) / 2)
            context.saveGState()
            context.setAlpha(preview.isStale ? 0.4 : 1)
            formula.draw(in: context, at: origin, scale: scale, color: EditorColors.cgColor(EditorColors.text))
            context.restoreGState()
        }
        guard let message = preview.message else { return }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        let string = NSAttributedString(
            string: message,
            attributes: [
                .font: EditorFonts.font(FontSpec(size: EditorScale.micro)),
                .foregroundColor: EditorColors.secondary, .paragraphStyle: style,
            ])
        let height = string.size().height
        // Alone it sits in the middle; under a formula, at the foot of the area.
        let y = preview.formula == nil ? area.midY - height / 2 : area.maxY - height - 6
        draw(string, in: CGRect(x: area.minX, y: y, width: area.width, height: height))
    }

    private func fillSurface(_ fill: PlatformColor, edge: PlatformColor?) {
        context.saveGState()
        // Each row of a block reaches a point down under the next one: drawn
        // edge to edge, fractional row heights left hairline seams. Only down,
        // since the next row draws above it; reaching up would cover the
        // selection the row above painted.
        let surface = Self.surface(of: decoration, in: bounds, textEnd: textEnd)
        let radius = decoration.container == .sticky ? stickyRadius : radius
        var clip = surface
        if decoration.part != .bottom, decoration.part != .single { clip.size.height += 1 }
        context.clip(to: clip)
        // A rounded rectangle taller than the fragment, clipped, rounds only
        // the outer corners of the block's first and last paragraphs.
        var shape = surface
        switch decoration.part {
        case .single: break
        case .top: shape.size.height += radius * 2
        case .bottom:
            shape.origin.y -= radius * 2
            shape.size.height += radius * 2
        default:
            shape.origin.y -= radius * 2
            shape.size.height += radius * 4
        }
        // A one-row block (a fence just typed) keeps the block's look; only a sticky is a capsule.
        let roundest = shape.height * (decoration.container == .sticky ? 0.5 : 0.3)
        let corner = decoration.part == .single ? min(radius, roundest) : radius
        let path = CGPath(roundedRect: shape, cornerWidth: corner, cornerHeight: corner, transform: nil)
        context.addPath(path)
        context.setFillColor(EditorColors.cgColor(fill))
        context.fillPath()
        if let edge {
            var inner = shape.insetBy(dx: 0.5, dy: 0.5)
            inner.size.height = shape.height - 1
            context.addPath(
                CGPath(roundedRect: inner, cornerWidth: corner - 0.5, cornerHeight: corner - 0.5, transform: nil))
            context.setStrokeColor(EditorColors.cgColor(edge))
            context.setLineWidth(1)
            context.strokePath()
        }
        context.restoreGState()
    }

    private func paintCardTop() {
        drawLabel("Front", rightAligned: false)
        drawLabel("Card", rightAligned: true)
    }

    private func paintCardDivider() {
        let labelWidth = drawLabel("Back", rightAligned: false)
        let y = bounds.midY.rounded() + 0.5
        context.setStrokeColor(EditorColors.cgColor(EditorColors.cardEdge))
        context.setLineWidth(1)
        context.move(to: CGPoint(x: bounds.minX + labelInset + labelWidth + 8, y: y))
        context.addLine(to: CGPoint(x: bounds.maxX - labelInset, y: y))
        context.strokePath()
    }

    /// Draws a small label centred in the paragraph; returns its width.
    @discardableResult
    private func drawLabel(_ text: String, rightAligned: Bool) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: EditorFonts.font(FontSpec(size: EditorScale.micro, weight: 560)),
            .foregroundColor: EditorColors.secondary,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let size = string.size()
        let x = rightAligned ? bounds.maxX - labelInset - size.width : bounds.minX + labelInset
        draw(string, at: CGPoint(x: x, y: bounds.midY - size.height / 2))
        return size.width
    }

    private func draw(_ string: NSAttributedString, at point: CGPoint) {
        draw(string, in: CGRect(origin: point, size: string.size()))
    }

    private func draw(_ string: NSAttributedString, in rect: CGRect) {
        Self.draw(string, in: rect, context: context)
    }

    static func draw(_ string: NSAttributedString, in rect: CGRect, context: CGContext) {
        #if os(macOS)
            let previous = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            string.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            NSGraphicsContext.current = previous
        #else
            UIGraphicsPushContext(context)
            string.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
            UIGraphicsPopContext()
        #endif
    }

    // MARK: Glyphs

    func paintGlyphs() {
        guard let glyph = decoration.glyph else { return }
        let centerY = bounds.minY + baseline - EditorScale.body * 0.36
        switch glyph {
        case .rule:
            guard !decoration.revealed else { return }
            context.setStrokeColor(EditorColors.cgColor(EditorColors.cardEdge))
            context.setLineWidth(1.5)
            context.move(to: CGPoint(x: bounds.minX, y: bounds.midY))
            context.addLine(to: CGPoint(x: bounds.maxX, y: bounds.midY))
            context.strokePath()
        case .quote:
            let bar = CGRect(x: bounds.minX + decoration.glyphX, y: bounds.minY, width: 3, height: bounds.height)
            context.addPath(CGPath(roundedRect: bar, cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
            context.setFillColor(EditorColors.cgColor(EditorColors.cardEdge))
            context.fillPath()
        case .bullet:
            guard !decoration.revealed else { return }
            let size: CGFloat = 5.5
            let dot = CGRect(
                x: bounds.minX + decoration.glyphX + 5, y: centerY - size / 2, width: size, height: size)
            context.setFillColor(EditorColors.cgColor(EditorColors.secondary))
            context.fillEllipse(in: dot)
        case .task(let checked):
            paintCheckbox(checked: checked, centerY: centerY)
        }
    }

    private func paintCheckbox(checked: Bool, centerY: CGFloat) {
        let side: CGFloat = 16
        let box = CGRect(x: bounds.minX + decoration.glyphX + 1, y: centerY - side / 2, width: side, height: side)
        let path = CGPath(
            roundedRect: box.insetBy(dx: 0.75, dy: 0.75), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)
        context.addPath(path)
        if checked {
            context.setFillColor(EditorColors.cgColor(EditorColors.accent))
            context.fillPath()
            context.setStrokeColor(EditorColors.cgColor(EditorColors.accentForeground))
            context.setLineWidth(1.8)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.move(to: CGPoint(x: box.minX + 4.2, y: box.midY + 0.3))
            context.addLine(to: CGPoint(x: box.minX + 7, y: box.midY + 3.2))
            context.addLine(to: CGPoint(x: box.maxX - 3.8, y: box.midY - 3))
            context.strokePath()
        } else {
            context.setStrokeColor(EditorColors.cgColor(EditorColors.secondary.withAlphaComponent(0.7)))
            context.setLineWidth(1.5)
            context.strokePath()
        }
    }
}
