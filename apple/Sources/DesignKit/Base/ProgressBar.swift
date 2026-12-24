import SwiftUI

/// How far along something is, 0 to 1: a thin track that fills. For work with a known length, such
/// as a download.
public struct ProgressBar: View {
    let value: Double

    public init(value: Double) { self.value = value }

    public var body: some View {
        Capsule()
            .fill(Theme.fg(0.1))
            .frame(height: 4)
            .overlay {
                GeometryReader { track in
                    Capsule()
                        .fill(Theme.primary)
                        .frame(width: max(4, track.size.width * min(max(value, 0), 1)))
                }
            }
            .animation(Theme.selectionMotion, value: value)
    }
}
