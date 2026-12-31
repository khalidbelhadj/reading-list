#if os(macOS)
    import ReadingCore
    import SwiftUI

    /// On the scrolling list: moves it while a group is held at one of its ends.
    private struct ListDragScroll: ViewModifier {
        private struct Extent: Equatable {
            var offset: CGFloat = 0
            var start: CGFloat = 0
            var end: CGFloat = 0
        }

        let drag: ListDrag
        let rowDrag: RowDrag
        let place: ListPlace
        @State private var position = ScrollPosition()
        @State private var extent = Extent()

        func body(content: Content) -> some View {
            content
                // The pointer passes over the rows under the glass; their hover controls would push the titles about.
                .allowsHitTesting(drag.id == nil && !rowDrag.isDragging)
                .background { RowDragListProbe(views: rowDrag.views, place: place) { drag.scrollBy($0) } }
                .scrollPosition($position)
                .onScrollGeometryChange(for: Extent.self) { geometry in
                    let end =
                        geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height
                    let start = -geometry.contentInsets.top
                    return Extent(offset: geometry.contentOffset.y, start: start, end: max(end, start))
                } action: { old, new in
                    extent = new
                    drag.scrolled(by: new.offset - old.offset)
                }
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .named(ListDrag.space))
                } action: {
                    drag.viewport = $0
                }
                .onAppear {
                    drag.scrollBy = { distance in
                        let target = min(max(extent.offset + distance, extent.start), extent.end)
                        // Counted from the top of the content, not from under the title bar.
                        if target != extent.offset { position.scrollTo(y: target - extent.start) }
                    }
                }
        }
    }

    /// On a list's header: picks the whole group up.
    private struct ListDragHandle: ViewModifier {
        let model: AppModel
        let drag: ListDrag
        let listId: String
        /// The lists it can go among.
        let order: [String]
        /// The system also ends a drag by taking the gesture away, which only this says.
        @GestureState private var isHeld = false
        @State private var hasBegun = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func body(content: Content) -> some View {
            content
                // Before the header's own buttons, which still get a click that does not move.
                .highPriorityGesture(
                    DragGesture(minimumDistance: 4, coordinateSpace: .named(ListDrag.space))
                        .updating($isHeld) { _, isHeld, _ in isHeld = true }
                        .onChanged { value in
                            if !hasBegun {
                                hasBegun = true
                                drag.begin(listId, among: order, at: value.startLocation)
                            }
                            guard drag.id == listId else { return }
                            drag.move(to: value.location, velocity: value.velocity, swings: !reduceMotion)
                        }
                )
                .onChange(of: isHeld) { _, isHeld in
                    if !isHeld { letGo() }
                }
        }

        private func letGo() {
            hasBegun = false
            guard drag.isDragging, drag.id == listId else { return }
            // Outside the app's windows it opens in one of its own, like any row.
            if model.core.windows.drop(.item(listId)) { return drag.cancel(to: order) }
            guard let order = drag.drop() else { return }
            model.moveList(listId, asIn: order)
        }
    }

    extension View {
        func listDragScroll(_ drag: ListDrag, rowDrag: RowDrag, in place: ListPlace) -> some View {
            modifier(ListDragScroll(drag: drag, rowDrag: rowDrag, place: place))
        }

        func listDragHandle(model: AppModel, drag: ListDrag, listId: String, order: [String]) -> some View {
            modifier(ListDragHandle(model: model, drag: drag, listId: listId, order: order))
        }

        /// A list's group: tells the drag where it is, and leaves a gap while it is lifted.
        func listDragSlot(_ drag: ListDrag, listId: String) -> some View {
            onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named(ListDrag.space))
            } action: {
                drag.frames[listId] = $0
            }
            // Slides as one, whatever its rows are animating.
            .geometryGroup()
            .opacity(drag.id == listId ? 0 : 1)
        }
    }
#endif
