import CoreText
import DesignKit
import SwiftUI

#if os(macOS)
    import AppKit
    typealias PlatformFont = NSFont
    typealias PlatformColor = NSColor
    typealias PlatformView = NSView
#else
    import UIKit
    typealias PlatformFont = UIFont
    typealias PlatformColor = UIColor
    typealias PlatformView = UIView
#endif

extension NSAttributedString.Key {
    /// The `BlockDecoration` the paragraph's layout fragment draws.
    static let decoration = NSAttributedString.Key("rl.decoration")
    /// The url of a link, for ⌘-click and tap. Not `.link`, which the text
    /// views would restyle and open themselves.
    static let linkURL = NSAttributedString.Key("rl.linkURL")
}

/// Colours from DesignKit's tokens, as platform colours the text system
/// takes. They are dynamic, so dark mode follows the appearance.
@MainActor
enum EditorColors {
    static var text: PlatformColor { PlatformColor(Theme.foreground) }
    static var secondary: PlatformColor { PlatformColor(Theme.mutedForeground) }
    static var marker: PlatformColor { PlatformColor(Theme.mutedForeground).withAlphaComponent(0.55) }
    static var link: PlatformColor { PlatformColor(Theme.link) }
    static var accent: PlatformColor { PlatformColor(Theme.primary) }
    static var accentForeground: PlatformColor { PlatformColor(Theme.primaryForeground) }
    static var cardSurface: PlatformColor { PlatformColor(Theme.surface) }
    static var cardEdge: PlatformColor { PlatformColor(Theme.border) }
    static var codeSurface: PlatformColor { PlatformColor(Theme.muted) }
    static var stickySurface: PlatformColor { PlatformColor(Theme.secondary) }
    static var inlineCode: PlatformColor { PlatformColor(Theme.muted) }
    static var pill: PlatformColor { PlatformColor(Theme.fg(0.08)) }
    static var selection: PlatformColor { PlatformColor(Theme.selection) }
    static func syntax(_ kind: CodeTokenKind) -> PlatformColor { PlatformColor(Theme.syntax(kind)) }

    static func cgColor(_ color: PlatformColor) -> CGColor {
        #if os(macOS)
            color.cgColor
        #else
            color.resolvedColor(with: UITraitCollection.current).cgColor
        #endif
    }
}

/// What a font looks like, so the fonts can be cached and rebuilt per style.
struct FontSpec: Hashable {
    var size: CGFloat
    var weight: Double = 400
    var italic = false
    var mono = false
}

/// DM Sans and DM Mono at the weights the editor needs, built the way
/// DesignKit builds its own (CoreText variation axes), as platform fonts.
@MainActor
enum EditorFonts {
    private static var cache: [FontSpec: PlatformFont] = [:]
    private static let weightAxis = 0x7767_6874
    private static let opticalSizeAxis = 0x6F70_737A

    static func font(_ spec: FontSpec) -> PlatformFont {
        if let cached = cache[spec] { return cached }
        Typography.register()
        let descriptor: CTFontDescriptor
        if spec.mono {
            descriptor = CTFontDescriptorCreateWithNameAndSize(
                (spec.weight > 450 ? "DMMono-Medium" : "DMMono-Regular") as CFString, spec.size)
        } else {
            let variation: [Int: Double] = [
                weightAxis: spec.weight, opticalSizeAxis: Double(min(max(spec.size, 9), 40)),
            ]
            descriptor = CTFontDescriptorCreateWithAttributes(
                [
                    kCTFontNameAttribute: spec.italic ? "DMSans-9ptItalic" : "DMSans-9ptRegular",
                    kCTFontVariationAttribute: variation,
                ] as CFDictionary)
        }
        let ctFont = CTFontCreateWithFontDescriptor(descriptor, spec.size, nil)
        let font = unsafeBitCast(ctFont, to: PlatformFont.self)
        cache[spec] = font
        return font
    }

    /// The font hidden markers use: too small to take any room.
    static var hidden: PlatformFont { PlatformFont.systemFont(ofSize: 0.01) }
}

/// Sizes from DesignKit's type scale.
enum EditorScale {
    static let body = TextStyle.note.size
    static let code = (TextStyle.title.size * 0.88).rounded()
    static let small = TextStyle.small.size
    static let micro = TextStyle.micro.size
    static let bodyLineHeight = TextStyle.note.lineHeight
    static let codeLineHeight = (TextStyle.title.size * 1.5).rounded()
    /// About 70 characters of body text, the comfortable reading measure.
    static let maxColumnWidth: CGFloat = 600

    static func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: TextStyle.display.size
        case 2: TextStyle.heading.size
        default: TextStyle.title.size + 1
        }
    }
}
