import SwiftUI

/// A quiet progress line: a hairline track with a short bar sliding along
/// it (indeterminate), or filled to `value` (0 to 1). The only progress the
/// app shows is the first sync, the review header and an upload; everything
/// else is local and instant.
public struct ProgressLine: View {
    var value: Double?
    @State private var phase = false

    public init(value: Double? = nil) { self.value = value }

    public var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.fg(0.08))
                if let value {
                    Capsule()
                        .fill(Theme.primary)
                        .frame(width: width * min(max(value, 0), 1))
                        .animation(Theme.layoutMotion, value: value)
                } else {
                    Capsule()
                        .fill(Theme.primary)
                        .frame(width: width * 0.3)
                        .offset(x: phase ? width * 0.7 : 0)
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 3)
        .onAppear {
            guard value == nil else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { phase = true }
        }
        .accessibilityLabel(value == nil ? "Loading" : "Progress")
    }
}
