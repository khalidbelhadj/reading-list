import SwiftUI

extension Theme {
    /// The lists' preset colours by name; the caller knows which names exist.
    /// Only the dot wears them, so they can be livelier than the rest of the app.
    public static func listColor(_ name: String) -> Color {
        switch name {
        case "blue": dynamic(oklch(0.62, 0.17, 255), oklch(0.7, 0.15, 252))
        case "orange": dynamic(oklch(0.7, 0.17, 52), oklch(0.76, 0.15, 58))
        case "green": dynamic(oklch(0.65, 0.16, 148), oklch(0.74, 0.16, 150))
        case "violet": dynamic(oklch(0.6, 0.18, 295), oklch(0.71, 0.15, 295))
        case "red": dynamic(oklch(0.62, 0.2, 25), oklch(0.69, 0.17, 23))
        case "teal": dynamic(oklch(0.66, 0.11, 190), oklch(0.76, 0.11, 190))
        case "pink": dynamic(oklch(0.67, 0.19, 350), oklch(0.75, 0.15, 350))
        case "amber": dynamic(oklch(0.78, 0.155, 85), oklch(0.83, 0.15, 88))
        case "indigo": dynamic(oklch(0.52, 0.19, 277), oklch(0.64, 0.17, 278))
        default: dynamic(oklch(0.62, 0.006, 75), oklch(0.68, 0.006, 75))
        }
    }
}

/// A list's mark: a dot in its colour, centred in the box an icon or a
/// favicon of `size` would take, so titles line up under each other.
public struct ListDot: View {
    let color: Color
    var size: CGFloat

    public init(_ color: Color, size: CGFloat = 16) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Circle().fill(color)
            .frame(width: size * 0.56, height: size * 0.56)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A list among items with thumbnails: its dot on the same quiet tile.
struct ListThumbnail: View {
    let color: Color

    var body: some View {
        ListDot(color, size: 28)
            .frame(width: 96, height: 54)
            .background(Theme.fg(0.05), in: Theme.shape(4))
    }
}

/// A menu item's label with a colour's dot. Menus take an image, so the dot is drawn into one.
public struct MenuDotLabel: View {
    let title: String
    let color: Color
    @Environment(\.colorScheme) private var scheme

    public init(_ title: String, _ color: Color) {
        self.title = title
        self.color = color
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            if let image = dot { image } else { EmptyView() }
        }
        .labelStyle(.titleAndIcon)
    }

    private var dot: Image? {
        let renderer = ImageRenderer(
            content: ListDot(color, size: Theme.isPhone ? 22 : 16).environment(\.colorScheme, scheme))
        renderer.scale = 3
        guard let image = renderer.cgImage else { return nil }
        return Image(image, scale: 3, label: Text(title)).renderingMode(.original)
    }
}
