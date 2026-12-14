import Foundation
import ReadingCore
import WidgetKit

/// The review widget's timeline: now, then one entry each time another card
/// comes due in the next half day, so the count climbs on its own.
public struct ReviewProvider: TimelineProvider {
    public init() {}

    public func placeholder(in context: Context) -> ReviewEntry {
        ReviewEntry(date: Date(), summary: SampleData.review)
    }

    public func getSnapshot(in context: Context, completion: @escaping @Sendable (ReviewEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : Self.entries(now: Date())[0])
    }

    public func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<ReviewEntry>) -> Void) {
        let now = Date()
        completion(Timeline(entries: Self.entries(now: now), policy: .after(now.addingTimeInterval(30 * 60))))
    }

    static func entries(now: Date, state: SharedState = .app) -> [ReviewEntry] {
        guard let reader = LibraryReader.open(state: state) else {
            return [ReviewEntry(date: now, summary: nil)]
        }
        var summary = reader.reviewSummary(now: now)
        let revealed = summary.nextCard.map { $0.id == state.revealedCardId } ?? false
        var entries = [ReviewEntry(date: now, summary: summary, revealed: revealed)]
        let horizon = now.addingTimeInterval(12 * 3600)
        while entries.count < 6, let due = summary.nextDueAt, due < horizon {
            let moment = due.addingTimeInterval(1)
            summary = reader.reviewSummary(now: moment)
            entries.append(ReviewEntry(date: moment, summary: summary))
        }
        return entries
    }
}
