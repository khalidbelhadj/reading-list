import DesignKit
import ReadingCore
import SwiftUI
import WidgetKit

/// The widgets at their real iPhone sizes, for `-screen widgets` (and its
/// variants) in the debug build: `:list`, `:more`, `:lock`, `:real` (the
/// signed-in user's actual database), `:seed` (fills a demo database first,
/// so the real widgets on the home screen have something to show).
public struct WidgetGallery: View {
    private let variant: String
    @State private var rows: [ListRow] = SampleData.listRows
    @State private var realEntries: (review: ReviewEntry, list: ListEntry)?

    public init(variant: String? = nil) {
        self.variant = variant ?? "home"
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                switch variant {
                case "list": listScreen
                case "more": moreScreen
                case "lock": lockScreen
                case "real", "seed": realScreen
                default: homeScreen
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
        .background(variant == "lock" ? AnyShapeStyle(wallpaper) : AnyShapeStyle(Theme.secondary))
        .task { await load() }
    }

    private func load() async {
        if variant == "seed" {
            #if DEBUG
                try? Library.seedDemo()
            #endif
        }
        if variant == "real" || variant == "seed" {
            let now = Date()
            let list = await ListProvider.entry(source: .recent, limit: 3, now: now)
            realEntries = (ReviewProvider.entries(now: now)[0], list)
        } else {
            var loaded: [ListRow] = []
            for row in SampleData.listRows {
                let data = await FaviconCache.data(stored: nil, url: "https://" + row.domain)
                loaded.append(
                    ListRow(id: row.id, title: row.title, domain: row.domain, starred: row.starred, favicon: data))
            }
            rows = loaded
        }
    }

    // MARK: Screens

    private var homeScreen: some View {
        VStack(spacing: 18) {
            HStack(spacing: 24) {
                home(.systemSmall, ReviewEntry(date: Date(), summary: SampleData.review))
                home(.systemSmall, ReviewEntry(date: Date(), summary: SampleData.caughtUp))
            }
            home(.systemMedium, ReviewEntry(date: Date(), summary: SampleData.review))
            home(.systemMedium, ReviewEntry(date: Date(), summary: SampleData.review, revealed: true))
        }
    }

    private var listScreen: some View {
        VStack(spacing: 18) {
            list(.systemMedium, ListEntry(date: Date(), rows: Array(rows.prefix(3)), source: .recent))
            list(.systemLarge, ListEntry(date: Date(), rows: Array(rows.prefix(6)), source: .recent))
        }
    }

    private var moreScreen: some View {
        VStack(spacing: 18) {
            HStack(spacing: 24) {
                frame(.systemSmall) {
                    CaptureView(family: .systemSmall)
                } background: {
                    Theme.background
                }
                home(.systemSmall, ReviewEntry(date: Date(), summary: nil))
            }
            home(.systemMedium, ReviewEntry(date: Date(), summary: SampleData.caughtUp))
            list(.systemMedium, ListEntry(date: Date(), rows: [], source: .starred))
            list(.systemMedium, ListEntry(date: Date(), rows: Array(rows.filter(\.starred)), source: .starred))
        }
    }

    @ViewBuilder
    private var realScreen: some View {
        if let realEntries {
            VStack(spacing: 18) {
                home(.systemSmall, realEntries.review)
                home(.systemMedium, realEntries.review)
                list(.systemMedium, realEntries.list)
            }
        }
    }

    #if os(iOS)
        private var lockScreen: some View {
            VStack(alignment: .leading, spacing: 22) {
                lockRow {
                    lock(.accessoryCircular, ReviewEntry(date: Date(), summary: SampleData.review))
                    lock(.accessoryCircular, ReviewEntry(date: Date(), summary: SampleData.caughtUp))
                    CaptureView(family: .accessoryCircular).frame(width: 76, height: 76).plate()
                }
                lockRow {
                    lock(.accessoryRectangular, ReviewEntry(date: Date(), summary: SampleData.review))
                    CaptureView(family: .accessoryRectangular).frame(width: 172, height: 76).padding(.horizontal, 6)
                        .plate()
                }
                lockRow {
                    lock(.accessoryRectangular, ReviewEntry(date: Date(), summary: SampleData.caughtUp))
                }
                lockRow {
                    ReviewWidgetView(
                        entry: ReviewEntry(date: Date(), summary: SampleData.review), family: .accessoryInline
                    )
                    .font(.system(size: 15, weight: .medium))
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
        }

        private func lockRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
            HStack(spacing: 12) { content() }
        }

        private func lock(_ family: WidgetFamily, _ entry: ReviewEntry) -> some View {
            ReviewWidgetView(entry: entry, family: family)
                .frame(width: family == .accessoryCircular ? 76 : 172, height: 76)
                .padding(family == .accessoryCircular ? 0 : 6)
                .plate()
        }

        private var wallpaper: LinearGradient {
            LinearGradient(
                colors: [
                    Color(hue: 0.62, saturation: 0.45, brightness: 0.45),
                    Color(hue: 0.78, saturation: 0.5, brightness: 0.3),
                ],
                startPoint: .top, endPoint: .bottom)
        }
    #else
        private var lockScreen: some View { EmptyView() }
        private var wallpaper: Color { Theme.secondary }
    #endif

    // MARK: Frames

    private func home(_ family: WidgetFamily, _ entry: ReviewEntry) -> some View {
        frame(family) {
            ReviewWidgetView(entry: entry, family: family)
        } background: {
            ReviewBackground(summary: entry.summary, family: family)
        }
    }

    private func list(_ family: WidgetFamily, _ entry: ListEntry) -> some View {
        frame(family) {
            ListWidgetView(entry: entry, family: family)
        } background: {
            Theme.background
        }
    }

    private func frame<Content: View, Background: View>(
        _ family: WidgetFamily, @ViewBuilder _ content: () -> Content, @ViewBuilder background: () -> Background
    ) -> some View {
        let size = Self.size(family)
        return content()
            .frame(width: size.width, height: size.height)
            .background(background())
            .clipShape(Theme.shape(24))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
    }

    /// iPhone 17 Pro, in points.
    static func size(_ family: WidgetFamily) -> CGSize {
        switch family {
        case .systemMedium: CGSize(width: 364, height: 170)
        case .systemLarge: CGSize(width: 364, height: 382)
        default: CGSize(width: 170, height: 170)
        }
    }
}

extension View {
    /// The translucent plate the Lock Screen puts behind accessory widgets.
    fileprivate func plate() -> some View {
        background(.white.opacity(0.16), in: Theme.shape(22))
    }
}
