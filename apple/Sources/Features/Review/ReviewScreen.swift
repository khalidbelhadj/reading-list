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
        .background(Theme.background)
    }

    @ViewBuilder
    private var stageWithNotes: some View {
        #if os(macOS)
            HStack(spacing: 0) {
                ReviewStage(model: model, review: review)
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
                    if let itemId = review.current?.itemId {
                        ItemView(model: model, itemId: itemId, isEmbedded: true)
                            .id(itemId)
                            .presentationDetents([.large])
                            .presentationBackground(Theme.background)
                    }
                }
        #endif
    }
}

private struct ReviewSummary: View {
    let model: AppModel
    let review: ReviewModel

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text(review.totalCount == 0 ? "Nothing to review" : "Review finished")
                    .textStyle(.heading, .semibold)
                    .foregroundStyle(Theme.foreground)
                Text(detail)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
                    .multilineTextAlignment(.center)
            }
            Button("Done") { model.endReview() }
                .buttonStyle(.kit(.primary, Theme.isPhone ? .lg : .md))
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.pageMargin)
    }

    private var detail: String {
        if review.totalCount == 0 { return "No cards are due. Come back later." }
        let cards = review.reviewedCount == 1 ? "1 card" : "\(review.reviewedCount) cards"
        return review.againCount == 0 ? "\(cards) reviewed." : "\(cards) reviewed, \(review.againCount) to see again."
    }
}
