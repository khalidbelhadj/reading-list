import SwiftUI

/// An item's sticky under its title: one quiet line that hugs its text, and
/// fades out like a title when it is longer than the row.
struct StickyPill: View {
    let text: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            pill(Text(text).lineLimit(1).fixedSize())
            // Only a cut off one needs its whole text on hover.
            pill(Text(text).fadeRight()).tooltip(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pill(_ label: some View) -> some View {
        label
            .textStyle(Theme.isPhone ? .small : .micro)
            .foregroundStyle(Theme.mutedForeground)
            .padding(.horizontal, Theme.isPhone ? 10 : 7)
            .padding(.vertical, Theme.isPhone ? 3 : 2)
            .background(Theme.fg(0.06), in: Capsule())
    }
}
