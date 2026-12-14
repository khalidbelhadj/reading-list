import SwiftUI

/// A row of the Shortcuts settings tab: what a command does and its
/// shortcut as key caps, or "None" when it has none. Presentation only.
public struct ShortcutRow: View {
    let title: String
    var shortcut: String?

    public init(title: String, shortcut: String?) {
        self.title = title
        self.shortcut = shortcut
    }

    public var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .textStyle(.body)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let shortcut {
                ShortcutKeys(shortcut)
            } else {
                Text("None")
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground.opacity(0.7))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: Theme.isPhone ? 44 : 32)
    }
}
