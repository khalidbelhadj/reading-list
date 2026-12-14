import AppIntents
import Foundation
import ReadingCore
import WidgetKit

public enum ListSourceOption: String, AppEnum {
    case recent, starred, unread

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Show")
    public static let caseDisplayRepresentations: [ListSourceOption: DisplayRepresentation] = [
        .recent: "Recent", .starred: "Starred", .unread: "Unread",
    ]

    var source: ItemSource { ItemSource(rawValue: rawValue) ?? .recent }
}

public struct ListConfigurationIntent: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Reading list"
    public static let description = IntentDescription("Choose which items the widget lists.")

    @Parameter(title: "Show", default: .recent)
    public var show: ListSourceOption

    public init() {}
}

/// The reading list widget's timeline: the newest items (or starred, or
/// unread) with their favicons already fetched. Items change when the app
/// syncs, which asks for a reload, so one entry and a slow refresh do.
public struct ListProvider: AppIntentTimelineProvider {
    public init() {}

    public func placeholder(in context: Context) -> ListEntry {
        ListEntry(date: Date(), rows: SampleData.listRows, source: .recent)
    }

    public func snapshot(for configuration: ListConfigurationIntent, in context: Context) async -> ListEntry {
        context.isPreview
            ? placeholder(in: context)
            : await Self.entry(source: configuration.show.source, limit: Self.limit(context.family), now: Date())
    }

    public func timeline(for configuration: ListConfigurationIntent, in context: Context) async -> Timeline<ListEntry> {
        let now = Date()
        let entry = await Self.entry(source: configuration.show.source, limit: Self.limit(context.family), now: now)
        return Timeline(entries: [entry], policy: .after(now.addingTimeInterval(60 * 60)))
    }

    static func limit(_ family: WidgetFamily) -> Int { family == .systemLarge ? 6 : 3 }

    static func entry(source: ItemSource, limit: Int, now: Date, state: SharedState = .app) async -> ListEntry {
        guard let reader = LibraryReader.open(state: state) else {
            return ListEntry(date: now, rows: nil, source: source)
        }
        let items = reader.items(source, limit: limit)
        let rows = await withTaskGroup(of: (String, Data?).self) { group in
            for item in items {
                group.addTask { (item.id, await FaviconCache.data(stored: item.faviconUrl, url: item.url)) }
            }
            var icons: [String: Data] = [:]
            for await (id, data) in group { if let data { icons[id] = data } }
            return icons
        }
        return ListEntry(
            date: now,
            rows: items.map {
                ListRow(
                    id: $0.id, title: $0.displayTitle, domain: $0.domain ?? "", starred: $0.starred,
                    favicon: rows[$0.id])
            },
            source: source)
    }
}

public struct CaptureProvider: TimelineProvider {
    public init() {}

    public func placeholder(in context: Context) -> CaptureEntry { CaptureEntry() }

    public func getSnapshot(in context: Context, completion: @escaping @Sendable (CaptureEntry) -> Void) {
        completion(CaptureEntry())
    }

    public func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<CaptureEntry>) -> Void) {
        completion(Timeline(entries: [CaptureEntry()], policy: .never))
    }
}
