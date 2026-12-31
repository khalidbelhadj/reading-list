#if os(macOS)
    import AppKit
    import DesignKit
    import SwiftUI

    /// What rows can be dropped on.
    enum RowDestination: Hashable {
        case starred
        case list(String)
    }

    /// Where the drag's surroundings are. Asked when needed, from real views: the sidebar and the page are
    /// separate hosting views, so SwiftUI's coordinate spaces do not reach from one to the other.
    @MainActor
    final class RowDragViews {
        /// The layer the pane is drawn in, over the whole window.
        fileprivate(set) weak var layer: NSView?
        private let destinations = NSHashTable<RowDestinationView>.weakObjects()
        private var lists: [ListPlace: (view: Weak, scroll: (CGFloat) -> Void)] = [:]

        private struct Weak { weak var view: NSView? }

        fileprivate func add(_ view: RowDestinationView) { destinations.add(view) }

        fileprivate func setList(_ view: NSView, in place: ListPlace, scroll: @escaping (CGFloat) -> Void) {
            lists[place] = (Weak(view: view), scroll)
        }

        func point(of event: NSEvent) -> CGPoint? {
            guard let layer, let window = layer.window else { return nil }
            // Outside the window, the event may belong to another one, or none.
            let screen = event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
            return layer.convert(window.convertPoint(fromScreen: screen), from: nil)
        }

        /// A view's frame in the layer; nil while it is not on screen.
        private func frame(of view: NSView?) -> CGRect? {
            guard let view, let layer, view.window != nil, view.window === layer.window,
                !view.isHiddenOrHasHiddenAncestor
            else { return nil }
            return layer.convert(view.convert(view.bounds, to: nil), from: nil)
        }

        private func list(_ place: ListPlace) -> CGRect? { frame(of: lists[place]?.view.view) }

        var sidebarWidth: CGFloat { (list(.sidebar)?.width ?? 280) - 16 }

        /// Its full height, pinned rows and title bar too.
        func isOverSidebar(_ point: CGPoint) -> Bool {
            guard let sidebar = list(.sidebar) else { return false }
            return (sidebar.minX...sidebar.maxX).contains(point.x)
        }

        /// What is under the pointer, and which half of it.
        func destination(at point: CGPoint) -> (destination: RowDestination, place: ListPlace, half: VerticalEdge)? {
            for view in destinations.allObjects {
                // Rows scrolled out of the list are still there.
                guard let place = view.place, let destination = view.destination, list(place)?.contains(point) == true,
                    let frame = frame(of: view), frame.contains(point)
                else { continue }
                return (destination, place, point.y < frame.midY ? .top : .bottom)
            }
            return nil
        }

        /// Scrolls the list held at one of its ends. False when it is at none.
        func scroll(at point: CGPoint) -> Bool {
            for (place, list) in lists {
                guard let frame = self.list(place), (frame.minX...frame.maxX).contains(point.x),
                    let step = ListDrag.edgeStep(at: point.y, in: frame)
                else { continue }
                list.scroll(step)
                return true
            }
            return false
        }
    }

    /// Top-left coordinates, like SwiftUI's, and never in the way of a click.
    private class ProbeView: NSView {
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    private final class RowDestinationView: ProbeView {
        var destination: RowDestination?
        var place: ListPlace?
    }

    private struct RowDestinationProbe: NSViewRepresentable {
        let views: RowDragViews
        let destination: RowDestination
        let place: ListPlace

        func makeNSView(context: Context) -> RowDestinationView {
            let view = RowDestinationView()
            views.add(view)
            return view
        }

        func updateNSView(_ view: RowDestinationView, context: Context) {
            view.destination = destination
            view.place = place
        }
    }

    /// On the layer's background.
    struct RowDragLayerProbe: NSViewRepresentable {
        let views: RowDragViews

        func makeNSView(context: Context) -> NSView {
            let view = ProbeView()
            views.layer = view
            return view
        }

        func updateNSView(_ view: NSView, context: Context) { views.layer = view }
    }

    /// On a scrolling list's background.
    struct RowDragListProbe: NSViewRepresentable {
        let views: RowDragViews
        let place: ListPlace
        let scroll: (CGFloat) -> Void

        func makeNSView(context: Context) -> NSView { ProbeView() }
        func updateNSView(_ view: NSView, context: Context) { views.setList(view, in: place, scroll: scroll) }
    }

    private struct RowDropTarget: ViewModifier {
        let drag: RowDrag
        let destination: RowDestination
        let place: ListPlace

        func body(content: Content) -> some View {
            content
                .background { RowDestinationProbe(views: drag.views, destination: destination, place: place) }
                // The line a moved list would land on.
                .overlay(alignment: edge == .bottom ? .bottom : .top) {
                    if edge != nil { Capsule().fill(Theme.primary).frame(height: 2).padding(.horizontal, 8) }
                }
        }

        private var edge: VerticalEdge? {
            guard let target = drag.target, target.destination == destination, target.place == place else { return nil }
            return target.edge
        }
    }

    extension View {
        /// On a group, or each of its rows: rows can be dropped on it.
        func rowDropTarget(_ drag: RowDrag, _ destination: RowDestination, in place: ListPlace) -> some View {
            modifier(RowDropTarget(drag: drag, destination: destination, place: place))
        }
    }
#endif
