import AppIntents
import DesignKit
import ReadingCore
import ReadingIntents
import SwiftUI
import WidgetKit

/// Lets the system find this module's configuration intent from the widget
/// extension, which names this package in its own `AppIntentsPackage`.
public struct ReadingWidgetsPackage: AppIntentsPackage {
    public static var includedPackages: [any AppIntentsPackage.Type] { [ReadingIntentsPackage.self] }
}

/// The Lock Screen sizes, which exist on iPhone only.
private let lockScreenFamilies: [WidgetFamily] = {
    #if os(iOS)
        [.accessoryCircular, .accessoryRectangular, .accessoryInline]
    #else
        []
    #endif
}()

private let inlineFamily: WidgetFamily? = {
    #if os(iOS)
        .accessoryInline
    #else
        nil
    #endif
}()

private struct ReviewWidgetBody: View {
    let entry: ReviewEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        ReviewWidgetView(entry: entry, family: family)
            .containerBackground(for: .widget) { ReviewBackground(summary: entry.summary, family: family) }
    }
}

public struct ReviewWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ReviewWidget", provider: ReviewProvider()) { entry in
            ReviewWidgetBody(entry: entry)
        }
        .configurationDisplayName("Review")
        .description("Cards due today, and the next one to answer.")
        .supportedFamilies([.systemSmall, .systemMedium] + lockScreenFamilies)
        .contentMarginsDisabled()
    }
}

private struct ListWidgetBody: View {
    let entry: ListEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        ListWidgetView(entry: entry, family: family)
            .containerBackground(for: .widget) { Theme.background }
    }
}

public struct ReadingListWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "ReadingListWidget", intent: ListConfigurationIntent.self, provider: ListProvider()
        ) {
            entry in
            ListWidgetBody(entry: entry)
        }
        .configurationDisplayName("Reading list")
        .description("Your newest, starred or unread items.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct CaptureWidgetBody: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        CaptureView(family: family)
            .containerBackground(for: .widget) { Theme.background }
    }
}

public struct CaptureWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CaptureWidget", provider: CaptureProvider()) { _ in
            CaptureWidgetBody()
        }
        .configurationDisplayName("Capture")
        .description("Save a link or a note in one tap.")
        .supportedFamilies([.systemSmall] + lockScreenFamilies.filter { $0 != inlineFamily })
        .contentMarginsDisabled()
    }
}
