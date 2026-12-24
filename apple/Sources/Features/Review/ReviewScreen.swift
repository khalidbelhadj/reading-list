import DesignKit
import ReadingCore
import SwiftUI

/// The review pane: the stage, or the summary when the queue is empty. The
/// notes open beside the card on the Mac (⌘O) and in a sheet on iPhone, and
/// the run carries on where it was.
struct ReviewScreen: View {
    let model: AppModel

    var body: some View {
        if let review = model.review {
            ReviewContent(model: model, review: review)
        } else {
            Color.clear.onAppear { model.endReview() }
        }
    }
}

private struct ReviewContent: View {
    let model: AppModel
    @Bindable var review: ReviewModel

    var body: some View {
        Group {
            if review.isFinished {
                ReviewSummary(model: model, review: review)
            } else {
                stageWithNotes
            }
        }
        .pageBackground(Theme.isPhone ? Theme.reviewPage : Theme.background)
        #if os(macOS)
            // A page like the others: its title and a faint count in the window's bar.
            .navigationTitle(review.title)
            .navigationSubtitle(review.countLine)
        #endif
    }

    @ViewBuilder
    private var stageWithNotes: some View {
        #if os(macOS)
            HStack(spacing: 0) {
                MacReviewStage(model: model, review: review)
                if review.showsNotes, let itemId = review.current?.itemId {
                    Rectangle().fill(Theme.hairline).frame(width: 1)
                    ItemView(model: model, itemId: itemId, isEmbedded: true)
                        .id(itemId)
                        .frame(width: 440)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(Theme.layoutMotion, value: review.showsNotes)
        #else
            ReviewStage(model: model, review: review)
                .sheet(isPresented: $review.showsNotesSheet) {
                    if let card = review.current, let itemId = card.itemId {
                        CardNotesSheet(model: model, itemId: itemId, cardId: card.id)
                    }
                }
        #endif
    }
}

private struct ReviewSummary: View {
    let model: AppModel
    let review: ReviewModel

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 8) {
                if review.reviewedCount > 0 {
                    Icon(.circleCheck, size: 44)
                        .foregroundStyle(Theme.primary)
                        .padding(.bottom, 8)
                }
                Text(review.totalCount == 0 ? "Nothing to review" : "Review finished")
                    .textStyle(.heading, .semibold)
                    .foregroundStyle(Theme.foreground)
                Text(detail)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
                    .multilineTextAlignment(.center)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            VStack(spacing: 20) {
                if review.reviewedCount > 0 { grades }
                if review.queue.affectsSchedule, let next = review.nextDueLine {
                    Text(next).textStyle(.small).foregroundStyle(Theme.mutedForeground)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            Button {
                model.endReview()
            } label: {
                Text("Done").frame(maxWidth: .infinity)
            }
            .buttonStyle(.kit(.primary, Theme.isPhone ? .xl : .md))
            .frame(maxWidth: Theme.isPhone ? .infinity : 280)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("review-done")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.pageMargin)
    }

    private var grades: some View {
        HStack(spacing: 24) {
            ForEach(DesignKit.Rating.allCases, id: \.self) { rating in
                VStack(spacing: 2) {
                    Text("\(review.gradeCounts[rating, default: 0])")
                        .textStyle(.heading, .semibold)
                        .monospacedDigit()
                        .foregroundStyle(rating.tint)
                    Text(rating.label).textStyle(.small).foregroundStyle(Theme.mutedForeground)
                }
            }
        }
    }

    private var detail: String {
        if review.totalCount == 0 { return "No cards are due. Come back later." }
        let cards = review.reviewedCount == 1 ? "1 card" : "\(review.reviewedCount) cards"
        return review.againCount == 0 ? "\(cards) reviewed." : "\(cards) reviewed, \(review.againCount) to see again."
    }
}
