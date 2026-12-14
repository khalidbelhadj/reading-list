import DesignKit
import ReadingCore
import SwiftUI
import WidgetKit

#if os(iOS)

    /// Lock Screen: a ring with the count, the next card's front, one line.
    /// Colours come from the system (these widgets are tinted by it), so only
    /// weight and opacity do the work.
    struct ReviewCircular: View {
        let entry: ReviewEntry

        var body: some View {
            let summary = entry.summary
            ZStack {
                Circle().stroke(.tertiary, lineWidth: 4)
                Circle()
                    .trim(from: 0, to: max(summary?.progress ?? 0, 0.001))
                    .stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .widgetAccentable()
                if let summary, summary.dueCount > 0 {
                    VStack(spacing: -2) {
                        Text("\(summary.dueCount)").font(Typography.sans(24, .medium)).minimumScaleFactor(0.6)
                        Text("due").font(Typography.sans(10, .regular)).foregroundStyle(.secondary)
                    }
                    .padding(7)
                } else {
                    Icon(.check, size: 20)
                }
            }
            .padding(3)
            .widgetURL(DeepLink.review.url(scheme: AppConfig.urlScheme()))
        }
    }

    struct ReviewRectangular: View {
        let entry: ReviewEntry

        var body: some View {
            VStack(alignment: .leading, spacing: 2) {
                if let summary = entry.summary, let card = summary.nextCard {
                    HStack(spacing: 5) {
                        Icon(.cards, size: 12)
                        Text("\(summary.dueCount) \(Wording.cardsDue(summary.dueCount))")
                            .font(Typography.sans(13, .semibold))
                    }
                    .widgetAccentable()
                    Text(PlainText.of(card.front)).font(Typography.sans(13, .regular)).lineLimit(2)
                        .foregroundStyle(.secondary)
                } else if let summary = entry.summary {
                    Text("All caught up").font(Typography.sans(14, .semibold)).widgetAccentable()
                    Text(Wording.nextCardLine(summary, from: entry.date)).font(Typography.sans(12, .regular))
                        .foregroundStyle(.secondary).lineLimit(2)
                } else {
                    Text("Reading list").font(Typography.sans(14, .semibold)).widgetAccentable()
                    Text("Open the app to sign in").font(Typography.sans(12, .regular)).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(DeepLink.review.url(scheme: AppConfig.urlScheme()))
        }
    }

    struct ReviewInline: View {
        let entry: ReviewEntry

        var body: some View {
            Group {
                if let summary = entry.summary {
                    Text(
                        summary.dueCount > 0
                            ? "\(summary.dueCount) \(Wording.cardsDue(summary.dueCount))" : "All caught up")
                } else {
                    Text("Reading list")
                }
            }
            .widgetURL(DeepLink.review.url(scheme: AppConfig.urlScheme()))
        }
    }
#endif
