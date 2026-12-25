import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// Icons drawn straight into a graphics context, for text that is laid out by hand: the links to
/// items in the notes. `Icon` and `Favicon` are the same things as views.
@MainActor
public enum InlineIcon {
    public static func draw(_ icon: TablerIcon, in context: CGContext, rect: CGRect, color: CGColor) {
        let scale = min(rect.width, rect.height) / 24
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(color)
        context.setStrokeColor(color)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for layer in IconStore.artwork(icon).layers {
            if layer.fill {
                context.addPath(layer.path.cgPath)
                context.fillPath()
            }
            if layer.stroke {
                context.setLineWidth(layer.strokeWidth)
                context.addPath(layer.path.cgPath)
                context.strokePath()
            }
        }
        context.restoreGState()
    }

    /// Draws the best site icon at hand, fitted into `rect`. False when none is in memory yet:
    /// `loadFavicon` fetches it.
    public static func drawFavicon(_ sources: [URL], in context: CGContext, rect: CGRect) -> Bool {
        guard let image = sources.lazy.compactMap(ImageStore.inMemory).first, image.size.width > 0,
            image.size.height > 0
        else { return false }
        let scale = min(rect.width / image.size.width, rect.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let fitted = CGRect(
            x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height)
        context.saveGState()
        context.addPath(Theme.shape(3).path(in: fitted).cgPath)
        context.clip()
        context.interpolationQuality = .high
        #if os(macOS)
            let previous = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            image.draw(
                in: fitted, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            NSGraphicsContext.current = previous
        #else
            UIGraphicsPushContext(context)
            image.draw(in: fitted)
            UIGraphicsPopContext()
        #endif
        context.restoreGState()
        return true
    }

    /// Whether there is anything `loadFavicon` could still bring.
    public static func needsFavicon(_ sources: [URL]) -> Bool {
        !sources.isEmpty && !sources.contains { ImageStore.inMemory($0) != nil }
    }

    /// Brings a site icon into memory, from disk or else the network. True when there is one to draw.
    public static func loadFavicon(_ sources: [URL]) async -> Bool {
        if await ImageStore.stored(firstOf: sources) != nil { return true }
        return await ImageStore.refreshed(firstOf: sources) != nil
    }
}
