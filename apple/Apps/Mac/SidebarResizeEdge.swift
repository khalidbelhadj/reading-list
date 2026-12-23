import AppKit
import SwiftUI

/// A handle straddling the line between the sidebar and the page, laid over
/// the whole split view at the sidebar's width. The split view's own divider
/// moves the sidebar, but it is one point wide and the pointer never changes
/// over it. Nor does a pointer style set inside a column: each column is its
/// own hosting view, and the window's root hosting view, which knows nothing
/// of it, sets the arrow back on every move. Laid over from the root, this
/// one's `pointerStyle` holds. Dragging it moves the split view's divider.
struct SidebarResizeEdge: View {
    /// The sidebar's own limits: the divider, moved directly, would not keep to them.
    let widths: ClosedRange<CGFloat>
    @State private var anchor = SplitViewAnchor()
    /// The sidebar's width when the drag began, so the edge follows the pointer.
    @State private var startWidth: CGFloat?

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .background(SplitViewFinder(anchor: anchor))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { value in
                        guard let splitView = anchor.splitView, let sidebar = splitView.arrangedSubviews.first
                        else { return }
                        let start = startWidth ?? sidebar.frame.width
                        startWidth = start
                        let width = min(max(start + value.translation.width, widths.lowerBound), widths.upperBound)
                        splitView.setPosition(width, ofDividerAt: 0)
                    }
                    .onEnded { _ in startWidth = nil }
            )
    }
}

/// The window's split view, found once the edge is in a window.
@MainActor
private final class SplitViewAnchor {
    weak var splitView: NSSplitView?
}

private struct SplitViewFinder: NSViewRepresentable {
    let anchor: SplitViewAnchor

    func makeNSView(context: Context) -> FinderView { FinderView(anchor: anchor) }
    func updateNSView(_ view: FinderView, context: Context) {}

    final class FinderView: NSView {
        let anchor: SplitViewAnchor

        init(anchor: SplitViewAnchor) {
            self.anchor = anchor
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        /// The split view is below the root, not above the edge: search the window, outermost first.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            var queue = window?.contentView.map { [$0] } ?? []
            while !queue.isEmpty {
                let view = queue.removeFirst()
                if let splitView = view as? NSSplitView {
                    anchor.splitView = splitView
                    return
                }
                queue += view.subviews
            }
        }
    }
}
