import SwiftUI

/// The colours other products are known by, for their tiles in settings.
extension Theme {
    /// Claude's terracotta.
    public static let brandClaude = Color(red: 0.851, green: 0.467, blue: 0.341)
    /// Google's blue, for Chrome.
    public static let brandChrome = Color(red: 0.102, green: 0.451, blue: 0.910)
    /// A warm grey, for the app's own features, as System Settings greys its general panes.
    public static let tileNeutral = Color(red: 0.459, green: 0.447, blue: 0.427)
}

/// A rounded square holding a white glyph on a brand colour, as System
/// Settings marks each of its panes.
public struct IconTile: View {
    let icon: TablerIcon
    let color: Color
    var size: CGFloat = 32

    public init(_ icon: TablerIcon, color: Color, size: CGFloat = 32) {
        self.icon = icon
        self.color = color
        self.size = size
    }

    public var body: some View {
        Icon(icon, size: size * 0.56)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: Theme.shape(size * 0.25))
    }
}

/// One thing in settings, as a card: its tile, its name and what it does on
/// top, an action on the right, and its rows beneath, hairline between each.
public struct SettingsCard<Accessory: View, Content: View>: View {
    let title: String
    let description: String
    let icon: TablerIcon
    let color: Color
    @ViewBuilder let accessory: () -> Accessory
    @ViewBuilder let content: () -> Content

    public init(
        _ title: String, description: String, icon: TablerIcon, color: Color,
        @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() },
        @ViewBuilder content: @escaping () -> Content = { EmptyView() }
    ) {
        self.title = title
        self.description = description
        self.icon = icon
        self.color = color
        self.accessory = accessory
        self.content = content
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                IconTile(icon, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textStyle(.body, .semibold).foregroundStyle(Theme.foreground)
                    Text(description)
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                accessory()
            }
            .padding(12)
            Group(subviews: content()) { subviews in
                ForEach(subviews.indices, id: \.self) { index in
                    Rectangle().fill(Theme.hairline).frame(height: 1).padding(.horizontal, 12)
                    subviews[index]
                }
            }
        }
        .settingsSurface()
    }
}
