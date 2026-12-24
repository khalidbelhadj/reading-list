import SwiftUI

/// The soft edge a scroll view gets under the system's bars, for bars we
/// float ourselves: content under it blurs and fades into the page,
/// strongest at the screen's edge.
public struct ScrollEdgeFade: View {
    var height: CGFloat

    public init(height: CGFloat) { self.height = height }

    public var body: some View {
        ZStack {
            // On the Mac the material is greyer than the page, and showed as a band.
            if Theme.isPhone {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask(fade(solidUntil: 0.7))
            }
            fade(
                solidUntil: Theme.isPhone ? 0.55 : 0.7, color: Theme.background, peak: Theme.isPhone ? 0.94 : 1)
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
