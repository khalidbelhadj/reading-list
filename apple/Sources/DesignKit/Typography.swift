import CoreText
import Foundation
import OSLog
import SwiftUI

/// DM Sans for everything, DM Mono for code (DESIGN.md: one family). The
/// variable TTFs live in Resources/Fonts and are registered with CoreText
/// the first time a font is asked for (or at launch via `register()`);
/// weight and optical size go through the font's variation axes, the way the
/// browser does for `font-variation-settings`. CoreText only, so the same
/// code serves macOS and iOS.
public enum Typography {
    public enum Weight: Sendable {
        case regular, medium, semibold, bold

        var value: Double {
            switch self {
            case .regular: 400
            case .medium: 500
            case .semibold: 600
            case .bold: 700
            }
        }
    }

    private static let logger = Logger(subsystem: "DesignKit", category: "fonts")
    private static let weightAxis = 0x7767_6874  // 'wght'
    private static let opticalSizeAxis = 0x6F70_737A  // 'opsz'
    private static let files = ["DMSans-Variable", "DMSans-Italic-Variable", "DMMono-Regular", "DMMono-Medium"]

    private static let registered: Bool = {
        for file in files {
            guard let url = Resources.url(file, extension: "ttf", subdirectory: "Fonts") else {
                logger.error("missing \(file).ttf")
                continue
            }
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                logger.error("could not register \(file)")
            }
        }
        return true
    }()

    /// Registers the bundled fonts. Safe to call more than once.
    public static func register() { _ = registered }

    static func sansFont(size: CGFloat, weight: Weight = .regular, italic: Bool = false) -> CTFont {
        register()
        let variation: [Int: Double] = [
            weightAxis: weight.value,
            opticalSizeAxis: Double(min(max(size, 9), 40)),
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(
            [
                kCTFontNameAttribute: italic ? "DMSans-9ptItalic" : "DMSans-9ptRegular",
                kCTFontVariationAttribute: variation,
            ] as CFDictionary)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    static func monoFont(size: CGFloat, weight: Weight = .regular) -> CTFont {
        register()
        return CTFontCreateWithName((weight == .regular ? "DMMono-Regular" : "DMMono-Medium") as CFString, size, nil)
    }

    /// The font's natural line height, which `textStyle` tops up to the
    /// style's own.
    static func naturalLineHeight(_ font: CTFont) -> CGFloat {
        CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
    }

    public static func sans(_ size: CGFloat, _ weight: Weight = .regular, italic: Bool = false) -> Font {
        Font(sansFont(size: size, weight: weight, italic: italic))
    }

    public static func mono(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        Font(monoFont(size: size, weight: weight))
    }
}

/// The six type styles: micro, small, body, title, heading, display, with
/// their line heights. The Mac is dense (13 body); iPhone steps everything up
/// so text reads at arm's length (16 body).
public enum TextStyle: Sendable {
    case micro, small, body, title, heading, display
    /// Running text in the notes, and on a review card, which turns into its block there.
    case note

    public var size: CGFloat {
        if Theme.isPhone {
            switch self {
            case .micro: return 12
            case .small: return 14
            case .body: return 16
            case .title, .note: return 18
            case .heading: return 24
            case .display: return 34
            }
        }
        switch self {
        case .micro: return 11
        case .small: return 12
        case .body: return 13
        case .title, .note: return 15
        case .heading: return 20
        case .display: return 28
        }
    }

    /// What is added between lines to reach `lineHeight`.
    public var leading: CGFloat {
        let natural = Typography.naturalLineHeight(Typography.sansFont(size: size, weight: .regular))
        // On the Mac SwiftUI lays a line out in whole points. On iPhone it does not, and rounding
        // here left each line of a review card half a point short of its twin in the notes.
        return max(0, lineHeight - (Theme.isPhone ? natural : natural.rounded(.up)))
    }

    public var lineHeight: CGFloat {
        switch self {
        case .micro: size * 1.3
        case .small: size * 1.35
        case .body: size * 1.4
        case .title: size * 1.3
        case .note: (size * 1.58).rounded()
        case .heading: size * 1.2
        case .display: size * 1.05
        }
    }
}

private struct TextSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = 13
}

extension EnvironmentValues {
    /// The size of the surrounding `textStyle`, so inline runs (bold, code)
    /// can pick a matching font.
    var textSize: CGFloat {
        get { self[TextSizeKey.self] }
        set { self[TextSizeKey.self] = newValue }
    }
}

struct TextStyleModifier: ViewModifier {
    let style: TextStyle
    let weight: Typography.Weight

    func body(content: Content) -> some View {
        let font = Typography.sansFont(size: style.size, weight: weight)
        return
            content
            .font(Font(font))
            .environment(\.textSize, style.size)
            .lineSpacing(
                style == .note ? style.leading : max(0, style.lineHeight - Typography.naturalLineHeight(font)))
    }
}

extension View {
    public func textStyle(_ style: TextStyle, _ weight: Typography.Weight = .regular) -> some View {
        modifier(TextStyleModifier(style: style, weight: weight))
    }
}
