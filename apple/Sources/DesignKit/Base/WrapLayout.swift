import SwiftUI

/// A row that carries on in a new line when it runs out of width, so its views
/// keep their size and their words.
public struct WrapLayout: Layout {
    let spacing: CGFloat

    public init(spacing: CGFloat) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, within: proposal.width ?? .infinity).size
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(subviews, within: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, within width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        var size = CGSize.zero
        for subview in subviews {
            var fitted = subview.sizeThatFits(.unspecified)
            if fitted.width > width { fitted = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            // An empty view (a group with no chips) takes no room, nor a gap.
            guard fitted.width > 0 else {
                frames.append(CGRect(origin: origin, size: .zero))
                continue
            }
            // Half a point: the width a row asked for can come back rounded down.
            if origin.x > 0, origin.x + fitted.width > width + 0.5 {
                origin = CGPoint(x: 0, y: origin.y + lineHeight + spacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: origin, size: fitted))
            size.width = max(size.width, origin.x + fitted.width)
            lineHeight = max(lineHeight, fitted.height)
            size.height = origin.y + lineHeight
            origin.x += fitted.width + spacing
        }
        return (frames, size)
    }
}
