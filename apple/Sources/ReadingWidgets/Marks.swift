import DesignKit
import SwiftUI

/// A thin line with a filled part, for medium widgets.
struct ProgressLine: View {
    let progress: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.fg(0.09))
                Capsule().fill(Theme.primary)
                    .frame(width: max(3, geometry.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: 3)
    }
}

/// The favicon, or the first letter of the site on a faint tile when there is none.
struct SiteMark: View {
    let domain: String
    let favicon: Data?
    let size: CGFloat

    var body: some View {
        Group {
            if let image = favicon.flatMap(platformImage) {
                image.resizable().scaledToFit().padding(size * 0.12)
            } else {
                if let letter = domain.first {
                    Text(String(letter).uppercased())
                        .font(Typography.sans(size * 0.5, .semibold))
                        .foregroundStyle(Theme.mutedForeground)
                } else {
                    Icon(.world, size: size * 0.55).foregroundStyle(Theme.mutedForeground)
                }
            }
        }
        .frame(width: size, height: size)
        .background(favicon == nil ? Theme.fg(0.06) : Color.white.opacity(0.92), in: Theme.shape(size * 0.28))
        .clipShape(Theme.shape(size * 0.28))
    }
}

#if canImport(UIKit)
    import UIKit

    private func platformImage(_ data: Data) -> Image? {
        UIImage(data: data).map(Image.init(uiImage:))
    }
#elseif canImport(AppKit)
    import AppKit

    private func platformImage(_ data: Data) -> Image? {
        NSImage(data: data).map(Image.init(nsImage:))
    }
#endif
