import SwiftUI

/// The top of a review: where you are ("8 of 20"), a quiet progress line,
/// and an optional close.
public struct ReviewHeader: View {
    let position: Int
    let total: Int
    var onClose: (() -> Void)?

    public init(position: Int, total: Int, onClose: (() -> Void)? = nil) {
        self.position = position
        self.total = total
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("\(position) of \(total)")
                    .textStyle(.small, .medium)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mutedForeground)
                Spacer(minLength: 0)
                if let onClose {
                    Button(action: onClose) { Icon(.x) }
                        .buttonStyle(.kit(.ghost, .iconSm))
                        .accessibilityLabel("End review")
                }
            }
            ProgressLine(value: total == 0 ? 0 : Double(position - 1) / Double(total))
        }
    }
}
