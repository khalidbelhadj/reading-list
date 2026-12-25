import DesignKit
import ReadingCore
import SwiftUI

/// "Linked from": the items whose notes link here, quietly under the notes.
struct BacklinksFooter: View {
    let model: AppModel
    let itemId: String
    @State private var showsAll = false

    /// The notes keep the window: more than this many wait behind a button.
    private static let firstShown = 4

    var body: some View {
        let linking = model.library?.backlinks(to: itemId) ?? []
        if !linking.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Linked from")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.bottom, 2)
                if showsAll, linking.count > Self.firstShown {
                    ScrollView { rows(linking) }.frame(maxHeight: Self.rowHeight * 8)
                } else {
                    rows(Array(linking.prefix(Self.firstShown)))
                }
                if linking.count > Self.firstShown {
                    row {
                        showsAll.toggle()
                    } label: {
                        Text(showsAll ? "Show fewer" : "Show all \(linking.count)")
                            .foregroundStyle(Theme.mutedForeground)
                    }
                }
            }
            .padding(.vertical, 12)
        }
    }

    private static let rowHeight: CGFloat = Theme.isPhone ? 36 : 22

    private func rows(_ items: [Item]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(items) { linked in
                row {
                    model.followLink(to: linked.id)
                } label: {
                    HStack(spacing: 8) {
                        ItemIcon(item: linked, size: Theme.isPhone ? 18 : 14)
                        Text(linked.displayTitle).foregroundStyle(Theme.foreground)
                    }
                }
            }
        }
    }

    private func row(_ action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label()
                .textStyle(.body)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
