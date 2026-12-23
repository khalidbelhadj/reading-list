import SwiftUI

/// The way back from a detour, floating over the page on Liquid Glass: what
/// it goes back to, a quiet detail, the key, and an x that puts the pill
/// itself away.
public struct ReturnPill: View {
    let title: String
    let detail: String
    let key: String
    let onReturn: () -> Void
    let onDismiss: () -> Void

    public init(
        title: String, detail: String, key: String, onReturn: @escaping () -> Void, onDismiss: @escaping () -> Void
    ) {
        self.title = title
        self.detail = detail
        self.key = key
        self.onReturn = onReturn
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: 0) {
            Button(action: onReturn) {
                HStack(spacing: 8) {
                    Icon(.chevronLeft, size: 14)
                    Text(title).foregroundStyle(Theme.foreground)
                    Text(detail).monospacedDigit().foregroundStyle(Theme.mutedForeground)
                    Kbd(key)
                }
                .textStyle(.body, .medium)
                .padding(.leading, 14)
                .padding(.trailing, 10)
                .frame(height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityIdentifier("return-pill")
            Rectangle().fill(Theme.hairline).frame(width: 1, height: 18)
            Button(action: onDismiss) {
                Icon(.x, size: 14)
                    .foregroundStyle(Theme.mutedForeground)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hide this button")
            .tooltip("Hide this button. \(key) still goes back.")
        }
        .fixedSize()
        .glassEffect(.regular.interactive(), in: Capsule())
    }
}
