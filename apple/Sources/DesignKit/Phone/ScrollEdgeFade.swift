import SwiftUI

/// The soft edge a scroll view gets under the system's bars, for bars we
/// float ourselves: content under it blurs and fades into the page,
/// strongest at the screen's edge.
public struct ScrollEdgeFade: View {
    var height: CGFloat

    public init(height: CGFloat) { self.height = height }

    public var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(fade(solidUntil: 0.7))
            fade(solidUntil: 0.55, color: Theme.background, peak: 0.94)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
    }

    private func fade(solidUntil: CGFloat, color: Color = .black, peak: Double = 1) -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: color.opacity(peak), location: 0),
                .init(color: color.opacity(peak), location: solidUntil),
                .init(color: color.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom)
    }
}
