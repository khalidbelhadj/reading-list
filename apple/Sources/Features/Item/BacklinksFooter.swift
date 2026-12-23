import DesignKit
import ReadingCore
import SwiftUI

/// "Linked from": the items whose notes link here, quietly under the notes.
struct BacklinksFooter: View {
    let model: AppModel
    let itemId: String

    var body: some View {
        let linking = model.library?.backlinks(to: itemId) ?? []
        if !linking.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Linked from")
                    .textStyle(.small, .medium)
                    .foregroundStyle(Theme.mutedForeground)
                    .padding(.bottom, 2)
                ForEach(linking.prefix(4)) { linked in
                    Button {
                        model.follow(.item(linked.id))
                    } label: {
                        Text(linked.displayTitle)
                            .textStyle(.body)
                            .foregroundStyle(Theme.link)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: Theme.isPhone ? 36 : 22, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 12)
        }
    }
}
