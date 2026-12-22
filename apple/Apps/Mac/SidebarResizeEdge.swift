import AppKit
import SwiftUI

/// The sidebar's trailing edge as a resize handle. The split view's own
/// divider moves the sidebar but never shows the resize pointer, so nothing
/// says the edge can be dragged. This thin AppKit view shows the
/// column-resize pointer and moves the divider itself. Outside a split view
/// it lets clicks through, so the system's divider still works.
struct SidebarResizeEdge: NSViewRepresentable {
    func makeNSView(context: Context) -> EdgeView { EdgeView() }
    func updateNSView(_ view: EdgeView, context: Context) {}

    final class EdgeView: NSView {
        /// Where in the sidebar's width the drag started, so the edge stays under the pointer.
        private var grabOffset: CGFloat = 0
        private var trackingArea: NSTrackingArea?

        private var splitView: NSSplitView? {
            sequence(first: superview, next: { $0?.superview }).lazy.compactMap { $0 as? NSSplitView }.first
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            splitView == nil ? nil : super.hitTest(point)
        }

        override func resetCursorRects() { addCursorRect(bounds, cursor: .columnResize) }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let trackingArea { removeTrackingArea(trackingArea) }
            let area = NSTrackingArea(
                rect: .zero, options: [.cursorUpdate, .activeInKeyWindow, .inVisibleRect], owner: self)
            addTrackingArea(area)
            trackingArea = area
        }

        override func cursorUpdate(with event: NSEvent) { NSCursor.columnResize.set() }

        override func mouseDown(with event: NSEvent) {
            guard let splitView, let sidebar = splitView.arrangedSubviews.first else { return }
            grabOffset = splitView.convert(event.locationInWindow, from: nil).x - sidebar.frame.maxX
        }

        override func mouseDragged(with event: NSEvent) {
            guard let splitView else { return }
            let x = splitView.convert(event.locationInWindow, from: nil).x
            splitView.setPosition(x - grabOffset, ofDividerAt: 0)
            NSCursor.columnResize.set()
        }
    }
}
