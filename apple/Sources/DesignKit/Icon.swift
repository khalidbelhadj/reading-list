import SwiftUI

private struct IconSizeKey: EnvironmentKey {
    #if os(macOS)
        static let defaultValue: CGFloat = 16
    #else
        static let defaultValue: CGFloat = 14
    #endif
}

extension EnvironmentValues {
    /// The size an `Icon` takes when not given one: buttons and badges set it
    /// for their contents.
    public var iconSize: CGFloat {
        get { self[IconSizeKey.self] }
        set { self[IconSizeKey.self] = newValue }
    }
}

/// A Tabler icon, drawn from its SVG so it takes the current foreground
/// style on both platforms. Sizes: 14 in rows and medium buttons, 12 in
/// small ones, 16 in large (more on iPhone, where buttons set it).
public struct Icon: View {
    let icon: TablerIcon
    var size: CGFloat?
    @Environment(\.iconSize) private var environmentSize

    public init(_ icon: TablerIcon, size: CGFloat? = nil) {
        self.icon = icon
        self.size = size
    }

    public var body: some View {
        let side = size ?? environmentSize
        let artwork = IconStore.artwork(icon)
        Canvas { context, canvasSize in
            artwork.draw(in: &context, size: canvasSize)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

@MainActor
enum IconStore {
    private static var cache: [TablerIcon: IconArtwork] = [:]

    static func artwork(_ icon: TablerIcon) -> IconArtwork {
        if let cached = cache[icon] { return cached }
        let svg = Resources.url(icon.rawValue, extension: "svg", subdirectory: "Icons")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        let artwork = IconArtwork(svg: svg ?? "")
        cache[icon] = artwork
        return artwork
    }

    private struct ImageKey: Hashable {
        var icon: TablerIcon
        var tint: String?
        var dark: Bool
        var size: CGFloat
    }

    private static var imageCache: [ImageKey: Image] = [:]

    /// The icon as an image, for places that only take images (menu items).
    /// Untinted images are templates, so the menu colours them; a tint paints
    /// the icon in that colour (a destructive item, the star gold).
    static func menuImage(
        _ icon: TablerIcon, tint: Color? = nil, tintName: String? = nil, size: CGFloat? = nil, scheme: ColorScheme
    ) -> Image {
        // iPhone menus set their text for 17pt symbols; the Tabler artwork
        // only inks the middle three quarters of its box, so it needs 22.
        let size = size ?? (Theme.isPhone ? 22 : 16)
        let key = ImageKey(icon: icon, tint: tint == nil ? nil : tintName, dark: scheme == .dark, size: size)
        if let cached = imageCache[key] { return cached }
        let renderer = ImageRenderer(
            content: Icon(icon, size: size)
                .foregroundStyle(tint ?? .black)
                .environment(\.colorScheme, scheme))
        renderer.scale = 3
        let image: Image
        if let cgImage = renderer.cgImage {
            // Not decorative: an iPhone menu hides an item with a decorative
            // image from VoiceOver altogether.
            image = Image(cgImage, scale: 3, label: Text(verbatim: "")).renderingMode(
                tint == nil ? .template : .original)
        } else {
            image = Image(systemName: "questionmark")
        }
        imageCache[key] = image
        return image
    }
}

/// The four-colour Google "G", for the sign-in button.
public struct GoogleMark: View {
    private static let parts: [(String, Color)] = [
        (
            "M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z",
            Color(red: 0.259, green: 0.522, blue: 0.957)
        ),
        (
            "M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z",
            Color(red: 0.204, green: 0.659, blue: 0.325)
        ),
        (
            "M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z",
            Color(red: 0.984, green: 0.737, blue: 0.02)
        ),
        (
            "M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z",
            Color(red: 0.918, green: 0.263, blue: 0.208)
        ),
    ]

    var size: CGFloat

    public init(size: CGFloat = 18) { self.size = size }

    public var body: some View {
        Canvas { context, canvasSize in
            let scale = canvasSize.width / 24
            for (data, color) in Self.parts {
                context.fill(
                    SVGPath.parse(data).applying(CGAffineTransform(scaleX: scale, y: scale)), with: .color(color))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
