#if os(macOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// Dragging a list among the others, in the sidebar or All items. The group leaves a gap
    /// that moves through the list, and hangs from the pointer as a pane of glass (`LiftedList`).
    @MainActor
    @Observable
    final class ListDrag {
        static let space = "list-drag"
        /// What the groups' stack puts between them.
        private let spacing: CGFloat

        /// The list being dragged, until it has settled in its gap.
        private(set) var id: String?
        /// The lists in the order shown while one is dragged.
        private(set) var order: [String] = []
        private(set) var top: CGFloat = 0
        /// Where the group sits across, and how wide it is.
        private(set) var left: CGFloat = 0
        private(set) var width: CGFloat = 0
        private(set) var offset: CGFloat = 0
        private(set) var tilt: Double = 0
        private(set) var grip = UnitPoint.top
        private(set) var isLifted = false

        /// The groups' frames, and the scrolling list's, in `space`.
        @ObservationIgnored var frames: [String: CGRect] = [:]
        @ObservationIgnored var viewport = CGRect.zero
        /// Scrolls the list by a distance: the group is held at one of its ends.
        @ObservationIgnored var scrollBy: (CGFloat) -> Void = { _ in }

        @ObservationIgnored private var reorder: ListReorder?
        /// From the pointer up to the group's top.
        @ObservationIgnored private var hold = CGSize.zero
        @ObservationIgnored private var pointer = CGPoint.zero
        @ObservationIgnored private var rest: Task<Void, Never>?
        @ObservationIgnored private var scrolling: Task<Void, Never>?

        private static let swing = Animation.spring(duration: 0.55, bounce: 0.5)
        private static let settling = Animation.spring(duration: 0.35, bounce: 0.2)
        /// How near an end of the list starts it scrolling.
        private static let edge: CGFloat = 36

        init(spacing: CGFloat = 0) { self.spacing = spacing }

        var isDragging: Bool { reorder != nil }

        func begin(_ id: String, among order: [String], at start: CGPoint) {
            guard let frame = frames[id], frame.width > 0, frame.height > 0 else { return }
            reorder = ListReorder(id: id, order: order, gapTop: frame.minY)
            hold = CGSize(width: start.x, height: start.y - frame.minY)
            pointer = start
            grip = UnitPoint(x: (start.x - frame.minX) / frame.width, y: hold.height / frame.height)
            self.order = order
            top = frame.minY
            left = frame.minX
            width = frame.width
            offset = 0
            tilt = 0
            isLifted = false
            self.id = id
            scrolling?.cancel()
            scrolling = Task { [weak self] in
                while !Task.isCancelled {
                    self?.scrollAtEdge()
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
        }

        /// The glass comes in once the group is drawn where it was picked up.
        func lift() {
            guard isDragging else { return }
            withAnimation(Theme.layoutMotion) { isLifted = true }
        }

        func move(to location: CGPoint, velocity: CGSize, swings: Bool) {
            guard isDragging else { return }
            pointer = location
            top = location.y - hold.height
            makeRoom()
            guard swings else {
                offset = ListSway.offset(pull: location.x - hold.width)
                return
            }
            withAnimation(Self.swing) {
                offset = ListSway.offset(pull: location.x - hold.width)
                tilt = ListSway.tilt(velocity: velocity, grip: grip.x)
            }
            // A pointer that stops says nothing more: the group swings back to level by itself.
            rest?.cancel()
            rest = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                withAnimation(Self.swing) { self?.tilt = 0 }
            }
        }

        func scrolled(by distance: CGFloat) {
            guard isDragging else { return }
            reorder?.scroll(by: distance)
            makeRoom()
        }

        /// Let go: the group settles into its gap. Returns the list's new place among the others.
        func drop() -> Int? {
            guard let reorder else { return nil }
            settle(at: reorder.gapTop)
            return reorder.order.firstIndex(of: reorder.id)
        }

        /// Called off, or let go outside the window: everything goes back.
        func cancel(to order: [String]) {
            guard var reorder, let index = order.firstIndex(of: reorder.id) else { return }
            var home = reorder.gapTop
            let now = reorder.order.firstIndex(of: reorder.id) ?? index
            let height = { (id: String) in self.frames[id].map { $0.height + self.spacing } ?? 0 }
            if now > index { home -= reorder.order[index..<now].map(height).reduce(0, +) }
            if now < index { home += reorder.order[(now + 1)...index].map(height).reduce(0, +) }
            reorder = ListReorder(id: reorder.id, order: order, gapTop: home)
            withAnimation(Theme.layoutMotion) { self.order = order }
            settle(at: home)
        }

        private func settle(at gap: CGFloat) {
            reorder = nil
            rest?.cancel()
            scrolling?.cancel()
            let settled = id
            withAnimation(Self.settling) {
                top = gap
                offset = 0
                tilt = 0
                isLifted = false
            } completion: { [weak self] in
                // Unless it, or another, was picked up meanwhile.
                guard let self, !isDragging, id == settled else { return }
                id = nil
            }
        }

        /// The groups with the lists in the order shown. The others keep their places.
        func arrange<Group>(_ groups: [Group], list: @escaping (Group) -> Item?) -> [Group] {
            guard id != nil else { return groups }
            let places = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
            let place = { (group: Group) in list(group).flatMap { places[$0.id] } }
            var moved = groups.filter { place($0) != nil }.sorted { place($0) ?? 0 < place($1) ?? 0 }[...]
            return groups.map { place($0) == nil ? $0 : moved.removeFirst() }
        }

        private func makeRoom() {
            reorder?.move(to: top, heights: frames.mapValues { $0.height + spacing })
            guard let next = reorder?.order, next != order else { return }
            withAnimation(Theme.layoutMotion) { order = next }
        }

        private func scrollAtEdge() {
            guard isDragging else { return }
            let above = viewport.minY + Self.edge - pointer.y
            let below = pointer.y - (viewport.maxY - Self.edge)
            // Faster the further in, up to a row every few frames.
            if above > 0 { scrollBy(-min(above / 4, 12)) } else if below > 0 { scrollBy(min(below / 4, 12)) }
        }
    }

    #if DEBUG
        extension ListDrag {
            /// `-screen list-drag[:page]`: drags the first list in the sidebar or All items down past
            /// the next and back, over and over, for shooting its motion. Nothing is moved.
            func autoplay(model: AppModel, travel: CGFloat = 110) async {
                try? await Task.sleep(for: .seconds(1))
                let order = model.library?.lists.map(\.id) ?? []
                guard let first = order.first else { return }
                while !Task.isCancelled {
                    guard let frame = frames[first] else { return }
                    let start = CGPoint(x: frame.minX + 60, y: frame.minY + 18)
                    begin(first, among: order, at: start)
                    var last = start
                    for step in 0...180 {
                        let angle = Double(step) / 180 * 2 * .pi
                        let next = CGPoint(x: start.x + 60 * sin(angle * 3), y: start.y + travel * (1 - cos(angle)))
                        let velocity = CGSize(width: (next.x - last.x) * 60, height: (next.y - last.y) * 60)
                        move(to: next, velocity: velocity, swings: true)
                        last = next
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                    cancel(to: order)
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    #endif

    /// A pane `room` inside its frame, turned about the point it is held by.
    private struct TiltedPane: Shape {
        var tilt: Double
        let grip: UnitPoint
        let room: CGFloat

        var animatableData: Double {
            get { tilt }
            set { tilt = newValue }
        }

        func path(in rect: CGRect) -> Path {
            let pane = rect.insetBy(dx: room, dy: room)
            // Concentric with the rows inside it.
            return Theme.shape(Theme.radiusControl + 4)
                .rotation(.degrees(tilt), anchor: grip)
                .path(in: pane)
        }
    }

    /// The group under the pointer: its rows on a pane of glass that swings as it is moved.
    struct LiftedList<Rows: View>: View {
        let drag: ListDrag
        /// Glass under the last row, where the group has no room of its own there.
        var foot: CGFloat = 4
        @ViewBuilder let rows: Rows
        private static var room: CGFloat { 24 }

        var body: some View {
            rows
                .frame(width: drag.width)
                .padding(.horizontal, 4)
                .padding(.bottom, foot)
                .rotationEffect(.degrees(drag.tilt), anchor: drag.grip)
                .background {
                    // The tilt is in the glass's shape: turned as a view, glass grows to its bounding box.
                    // The room around it is for its corners.
                    Color.clear
                        .glassEffect(
                            .regular.tint(Theme.surface.opacity(0.4)),
                            in: TiltedPane(tilt: drag.tilt, grip: drag.grip, room: Self.room)
                        )
                        .padding(-Self.room)
                        .opacity(drag.isLifted ? 1 : 0)
                }
                // A little smaller, so there is room in a sidebar for it to swing.
                .scaleEffect(drag.isLifted ? 0.97 : 1, anchor: drag.grip)
                .offset(x: drag.left - 4 + drag.offset, y: drag.top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onAppear { drag.lift() }
        }
    }

    /// On the scrolling list: moves it while a group is held at one of its ends.
    private struct ListDragScroll: ViewModifier {
        private struct Extent: Equatable {
            var offset: CGFloat = 0
            var start: CGFloat = 0
            var end: CGFloat = 0
        }

        let drag: ListDrag
        @State private var position = ScrollPosition()
        @State private var extent = Extent()

        func body(content: Content) -> some View {
            content
                // The pointer passes over the rows under the glass; their hover controls would push the titles about.
                .allowsHitTesting(drag.id == nil)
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
            guard let index = drag.drop(), order.count > 1 else { return }
            model.library?.moveList(listId, to: index)
        }
    }

    extension View {
        func listDragScroll(_ drag: ListDrag) -> some View { modifier(ListDragScroll(drag: drag)) }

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
