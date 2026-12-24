import SwiftUI

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

/// A colour in OKLCH, written exactly as in app/globals.css.
struct OKLCH: Sendable {
    var l: Double
    var c: Double
    var h: Double
    var alpha: Double = 1

    /// Gamma-encoded sRGB, clamped to the gamut (the same conversion the
    /// browser does for `oklch()`).
    var srgb: (red: Double, green: Double, blue: Double) {
        let hue = h * .pi / 180
        let a = c * cos(hue)
        let b = c * sin(hue)
        let lPrime = l + 0.3963377774 * a + 0.2158037573 * b
        let mPrime = l - 0.1055613458 * a - 0.0638541728 * b
        let sPrime = l - 0.0894841775 * a - 1.2914855480 * b
        let l3 = lPrime * lPrime * lPrime
        let m3 = mPrime * mPrime * mPrime
        let s3 = sPrime * sPrime * sPrime
        let red = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3
        let green = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3
        let blue = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3
        return (Self.gamma(red), Self.gamma(green), Self.gamma(blue))
    }

    private static func gamma(_ linear: Double) -> Double {
        let value = min(max(linear, 0), 1)
        return value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
    }

    #if os(macOS)
        var platformColor: NSColor {
            let (red, green, blue) = srgb
            return NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
        }
    #else
        var platformColor: UIColor {
            let (red, green, blue) = srgb
            return UIColor(red: red, green: green, blue: blue, alpha: alpha)
        }
    #endif
}

func oklch(_ l: Double, _ c: Double, _ h: Double, alpha: Double = 1) -> OKLCH {
    OKLCH(l: l, c: c, h: h, alpha: alpha)
}

/// The design tokens. Colours, radii and row heights come from
/// app/globals.css through Theme.generated.swift, resolved per appearance on
/// both platforms; this file keeps what has no CSS token: derived colours,
/// shapes, platform density and the motion from DESIGN.md.
public enum Theme {
    /// A colour with a light and a dark value.
    /// Claude's brand colour (#cc785c), for the spark on "Chat with Claude".
    public static let claude = Color(red: 0.8, green: 0.471, blue: 0.361)

    static func dynamic(_ light: OKLCH, _ dark: OKLCH) -> Color {
        #if os(macOS)
            Color(
                nsColor: NSColor(name: nil) { appearance in
                    let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                    return (isDark ? dark : light).platformColor
                })
        #else
            Color(uiColor: UIColor { traits in (traits.userInterfaceStyle == .dark ? dark : light).platformColor })
        #endif
    }

    // MARK: Colours

    /// `foreground/[0.05]` and friends: the foreground at an alpha.
    public static func fg(_ opacity: Double) -> Color { foreground.opacity(opacity) }

    /// The page behind review cards: a step off the white cards in light, the page colour in dark.
    public static let reviewPage = dynamic(oklch(0.97, 0.0025, 80), oklch(0.18, 0.0035, 70))

    /// The Mac sidebar with no desktop showing through: the colour the system's
    /// sidebar glass has over nothing but the page.
    public static let sidebarSolid = dynamic(oklch(0.942, 0.0025, 70), oklch(0.248, 0.0035, 70))

    /// The four review ratings, from red through orange and lime to green.
    /// Calm, and dark enough in light mode to read as text.
    public static let ratingAgain = destructive
    public static let ratingHard = dynamic(oklch(0.56, 0.13, 58), oklch(0.78, 0.13, 65))
    public static let ratingGood = dynamic(oklch(0.54, 0.12, 118), oklch(0.82, 0.15, 118))
    public static let ratingEasy = dynamic(oklch(0.51, 0.12, 152), oklch(0.75, 0.14, 152))

    /// Code syntax, from the web app's highlight.js theme: violet keywords,
    /// teal types, green strings, orange numbers and grey comments, toned
    /// down where they were louder than the rest of the app.
    public static let syntaxKeyword = dynamic(oklch(0.5, 0.13, 298), oklch(0.75, 0.14, 290))
    public static let syntaxType = dynamic(oklch(0.55, 0.13, 200), oklch(0.78, 0.085, 195))
    public static let syntaxString = dynamic(oklch(0.55, 0.13, 145), oklch(0.78, 0.13, 145))
    public static let syntaxNumber = dynamic(oklch(0.54, 0.13, 50), oklch(0.78, 0.13, 60))
    public static let syntaxComment = dynamic(oklch(0.55, 0.01, 85), oklch(0.65, 0.01, 85))

    public static func syntax(_ kind: CodeTokenKind) -> Color {
        switch kind {
        case .keyword: syntaxKeyword
        case .type: syntaxType
        case .string: syntaxString
        case .number: syntaxNumber
        case .comment: syntaxComment
        }
    }

    /// A disabled icon or label: the foreground at about 40%, still visible.
    public static let disabledForeground = fg(0.4)

    // Surface edge (`shadow-surface`): a 1px inset hairline and two shadows.
    public static let hairline = dynamic(oklch(0.22, 0.004, 70, alpha: 0.06), oklch(0.96, 0.003, 80, alpha: 0.09))
    public static let shadowSoft = dynamic(oklch(0, 0, 0, alpha: 0.04), oklch(0, 0, 0, alpha: 0.2))
    public static let shadowAmbient = dynamic(oklch(0, 0, 0, alpha: 0.1), oklch(0, 0, 0, alpha: 0.4))

    /// Over a window whose popover is asking something: around the popover, and away from it.
    static let spotlightGlow = dynamic(oklch(1, 0, 0, alpha: 0), oklch(1, 0, 0, alpha: 0.05))
    static let spotlightDim = dynamic(oklch(0, 0, 0, alpha: 0.13), oklch(0, 0, 0, alpha: 0.32))
    /// The popover's glass and edge: lighter than the page around it in both modes.
    static let confirmGlass = dynamic(oklch(1, 0, 0, alpha: 0.6), oklch(1, 0, 0, alpha: 0.03))
    static let confirmEdge = dynamic(oklch(0, 0, 0, alpha: 0), oklch(1, 0, 0, alpha: 0.12))
    /// `destructive` as a label on a wash of itself, where it needs more contrast.
    static let destructiveLabel = dynamic(oklch(0.5, 0.19, 27), oklch(0.77, 0.13, 25))

    // MARK: Shape and density

    /// True on iPhone: touch targets and type are larger.
    public static let isPhone: Bool = {
        #if os(iOS)
            true
        #else
            false
        #endif
    }()

    public static let menuRowHeight: CGFloat = 24
    /// A list row: dense on the Mac, a comfortable touch target on iPhone.
    public static let listRowHeight: CGFloat = isPhone ? 56 : rowHeight
    /// The round icon buttons on iPhone (menu, compose, settings).
    public static let roundButtonSize: CGFloat = 48
    /// Where a list's text column starts, inside its row: every row, section
    /// header, title and "Show all" in a list shares it.
    public static let listInset: CGFloat = 12
    /// Horizontal page margin.
    public static let pageMargin: CGFloat = isPhone ? 20 : 16

    public static var controlShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: radiusControl, style: .continuous)
    }
    public static var surfaceShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: radiusSurface, style: .continuous)
    }
    public static func shape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }

    // MARK: Motion (ease-out quint)

    public static let stateMotion = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.15)
    public static let layoutMotion = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.25)
}

extension View {
    /// `shadow-surface`: the opaque surface's edge.
    public func surfaceEdge(radius: CGFloat = Theme.radiusSurface) -> some View {
        self
            .overlay(Theme.shape(radius).strokeBorder(Theme.hairline, lineWidth: 1))
            .shadow(color: Theme.shadowSoft, radius: 1, y: 1)
            .shadow(color: Theme.shadowAmbient, radius: 10, y: 6)
    }

    /// The frost surface: Liquid Glass with a wash of the surface colour.
    public func frost(radius: CGFloat = Theme.radiusSurface) -> some View {
        glassEffect(.regular.tint(Theme.surface.opacity(0.5)), in: Theme.shape(radius))
    }

    /// A page's opaque surface. On the Mac it stops at the sidebar's edge: the
    /// split view runs pages on beneath the sidebar, where an opaque one would
    /// hide the desktop from the sidebar's glass.
    public func pageBackground(_ color: Color = Theme.background) -> some View {
        #if os(macOS)
            background(color, ignoresSafeAreaEdges: [.top, .bottom, .trailing])
        #else
            background(color)
        #endif
    }

    /// Liquid Glass only when `enabled`, so a variant can opt in.
    @ViewBuilder
    func glassEffect(_ glass: Glass, in shape: some Shape, when enabled: Bool) -> some View {
        if enabled {
            glassEffect(glass, in: shape)
        } else {
            self
        }
    }
}
