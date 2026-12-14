import AppIntents
import DesignKit
import ReadingCore
import ReadingIntents
import SwiftUI
import WidgetKit

/// The review widget at every size. The numbers are the picture: a large,
/// quiet count of what is due, a thin line of how far today has got, and on
/// the medium widget the next card's front as a quotation.
public struct ReviewWidgetView: View {
    let entry: ReviewEntry
    let family: WidgetFamily

    public init(entry: ReviewEntry, family: WidgetFamily) {
        self.entry = entry
        self.family = family
    }

    public var body: some View {
        switch family {
        case .systemMedium: ReviewMedium(entry: entry)
        #if os(iOS)
            case .accessoryCircular: ReviewCircular(entry: entry)
            case .accessoryRectangular: ReviewRectangular(entry: entry)
            case .accessoryInline: ReviewInline(entry: entry)
        #endif
        default: ReviewSmall(entry: entry)
        }
    }
}

/// The surface behind the home screen sizes.
public struct ReviewBackground: View {
    public init(summary: ReviewSummary?, family: WidgetFamily) {}

    public var body: some View { Theme.background }
}

private let hero = Typography.sans(68, .regular)

private struct SignedOutNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Reading list").textStyle(.small, .medium).foregroundStyle(Theme.mutedForeground)
            Spacer(minLength: 0)
            Text("Open the app to sign in.").textStyle(.title, .medium).foregroundStyle(Theme.foreground)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(16)
    }
}

struct ReviewSmall: View {
    let entry: ReviewEntry
    private let link = DeepLink.review.url(scheme: AppConfig.urlScheme())

    var body: some View {
        Group {
            if let summary = entry.summary { content(summary) } else { SignedOutNote() }
        }
        .widgetURL(link)
    }

    private func content(_ summary: ReviewSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Review").textStyle(.small, .medium).foregroundStyle(Theme.mutedForeground)
                Spacer(minLength: 0)
                if summary.reviewedToday > 0 {
                    Text("\(summary.reviewedToday) done").textStyle(.micro).foregroundStyle(Theme.mutedForeground)
                }
            }
            Spacer(minLength: 0)
            if summary.dueCount > 0 {
                Text("\(summary.dueCount)")
                    .font(hero)
                    .tracking(-2)
                    .foregroundStyle(Theme.foreground)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(Wording.cardsDue(summary.dueCount))
                    .textStyle(.small).foregroundStyle(Theme.mutedForeground)
                ProgressLine(progress: summary.progress).padding(.top, 10).widgetAccentable()
            } else {
                Text("Caught up")
                    .font(Typography.sans(30, .regular)).tracking(-0.6)
                    .foregroundStyle(Theme.foreground)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .widgetAccentable()
                Text(
                    Wording.nextCardLine(summary, from: entry.date).replacingOccurrences(of: "Next card", with: "Next")
                )
                .textStyle(.micro).foregroundStyle(Theme.mutedForeground).lineLimit(1)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(16)
    }
}

struct ReviewMedium: View {
    let entry: ReviewEntry
    private let link = DeepLink.review.url(scheme: AppConfig.urlScheme())

    var body: some View {
        Group {
            if let summary = entry.summary { content(summary) } else { SignedOutNote() }
        }
        .widgetURL(link)
    }

    private func content(_ summary: ReviewSummary) -> some View {
        HStack(alignment: .top, spacing: 20) {
            numbers(summary).frame(width: 112, alignment: .leading)
            if let card = summary.nextCard {
                CardQuote(card: card, itemTitle: summary.nextCardItemTitle, revealed: entry.revealed)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Spacer(minLength: 0)
                    Text("All caught up").font(Typography.sans(26, .regular)).tracking(-0.4)
                        .foregroundStyle(Theme.foreground)
                    Text(Wording.nextCardLine(summary, from: entry.date))
                        .textStyle(.small).foregroundStyle(Theme.mutedForeground)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .padding(16)
    }

    private func numbers(_ summary: ReviewSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Review").textStyle(.small, .medium).foregroundStyle(Theme.mutedForeground)
            Spacer(minLength: 0)
            Text("\(summary.dueCount)")
                .font(Typography.sans(60, .regular)).tracking(-1.8)
                .foregroundStyle(Theme.foreground)
                .minimumScaleFactor(0.6).lineLimit(1)
                .widgetAccentable()
            Text(Wording.cardsDue(summary.dueCount)).textStyle(.small).foregroundStyle(Theme.mutedForeground)
            ProgressLine(progress: summary.progress).padding(.top, 10).widgetAccentable()
            Text(summary.reviewedToday > 0 ? "\(summary.reviewedToday) done today" : "None done yet")
                .textStyle(.micro).foregroundStyle(Theme.mutedForeground).padding(.top, 5)
        }
        .frame(maxHeight: .infinity, alignment: .leading)
    }
}

/// The next card as a quotation, with its buttons: Show answer, then Again
/// and Good. They are real buttons (iOS 17 interactive widgets); the answer
/// state lives in `SharedState`.
private struct CardQuote: View {
    let card: Card
    let itemTitle: String?
    let revealed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if revealed {
                Text(PlainText.of(card.front)).textStyle(.micro).foregroundStyle(Theme.mutedForeground).lineLimit(1)
                Text(PlainText.of(card.back))
                    .textStyle(.body, .medium).foregroundStyle(Theme.foreground)
                    .lineLimit(4).padding(.top, 4)
            } else {
                Text(PlainText.of(card.front))
                    .textStyle(.body, .medium).foregroundStyle(Theme.foreground)
                    .lineLimit(3).padding(.top, 2)
                if let itemTitle {
                    Text(itemTitle).textStyle(.micro).foregroundStyle(Theme.mutedForeground).lineLimit(1).padding(
                        .top, 6)
                }
            }
            Spacer(minLength: 6)
            buttons
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var buttons: some View {
        if revealed {
            HStack(spacing: 8) {
                Button(intent: RateCardIntent(cardId: card.id, rating: .again)) {
                    WidgetButtonLabel(title: "Again", prominent: false)
                }
                Button(intent: RateCardIntent(cardId: card.id, rating: .good)) {
                    WidgetButtonLabel(title: "Good", prominent: true)
                }
            }
            .buttonStyle(.plain)
        } else {
            Button(intent: RevealCardIntent(cardId: card.id)) {
                WidgetButtonLabel(title: "Show answer", prominent: false)
            }
            .buttonStyle(.plain)
        }
    }
}

struct WidgetButtonLabel: View {
    let title: String
    let prominent: Bool

    var body: some View {
        Text(title)
            .textStyle(.small, .medium)
            .foregroundStyle(prominent ? Theme.primaryForeground : Theme.foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(prominent ? Theme.primary : Theme.fg(0.07), in: Capsule())
    }
}
