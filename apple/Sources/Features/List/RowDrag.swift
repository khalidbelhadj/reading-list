#if os(macOS)
    import AppKit
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// Dragging a row, or the rows chosen with it, onto Starred or a list, or out of the window. The rows
    /// leave gaps and hang from the pointer on a pane of glass (`RowDragLayer`). One per window: it goes from
    /// the page to the sidebar, which a drag inside either's own views could not.
    ///
    /// A row's gesture only starts it. From there it follows the mouse itself, as the row can scroll away.
    @MainActor
    @Observable
    final class RowDrag {
        /// The rows picked up.
        struct Load {
            let rowIds: Set<String>
            let place: ListPlace
            let itemIds: [String]
            /// The item of the row under the pointer.
            let pressed: String
            /// They are All items' tall rows, which become the sidebar's over the sidebar.
            var isPreview = false
        }

        /// Where they would go.
        struct Target: Equatable {
            let destination: RowDestination
            let place: ListPlace
            /// For a dragged list: it takes the place above that list, or below.
            var edge: VerticalEdge?
        }

        /// More rows than this end in "3 more".
        static let shownLimit = 5

        private(set) var load: Load?
        private(set) var target: Target?
        /// In the layer over the window.
        private(set) var pointer = CGPoint.zero
        /// From the pane's top left to the pointer.
        private(set) var hold = CGSize.zero
        private(set) var width: CGFloat = 0
        private(set) var isOverSidebar = false
        private(set) var tilt: Double = 0
        private(set) var isLifted = false
        /// Let go over something that took them: the pane shrinks into it.
        private(set) var isTaken = false

        @ObservationIgnored let views = RowDragViews()
        @ObservationIgnored private var tracking: Tracking?

        private static let swing = Animation.spring(duration: 0.55, bounce: 0.5)
        private static let settling = Animation.spring(duration: 0.35, bounce: 0.2)
        /// The pane hangs this far under the pointer over the sidebar, so it does not cover what it is held over.
        private static let drop: CGFloat = 14
        private static let widest: CGFloat = 440

        /// What only the drag itself needs, from the press to letting go.
        private struct Tracking {
            let start: CGPoint
            let rowSize: CGSize
            /// The pressed row's, inside the pane.
            let grip: CGSize
            let swings: Bool
            /// What a drop on a destination would change; nil when nothing.
            let accepts: (RowDestination, VerticalEdge) -> Target.Offer?
            let onDrop: (Target?) -> Bool
            var monitor: Any?
            var scrolling: Task<Void, Never>?
            var rest: Task<Void, Never>?
            var last: (point: CGPoint, time: TimeInterval)
            var hasScrolled = false
        }

        var isDragging: Bool { tracking != nil }

        /// The rows on the pane: the first few, always with the one under the pointer.
        var shownItemIds: [String] {
            guard let load else { return [] }
            guard load.itemIds.count > Self.shownLimit else { return load.itemIds }
            var shown = Array(load.itemIds.prefix(Self.shownLimit))
            if !shown.contains(load.pressed) { shown[shown.count - 1] = load.pressed }
            return shown
        }

        /// Whether a row left a gap.
        func hides(_ rowId: String, in place: ListPlace) -> Bool {
            load?.place == place && load?.rowIds.contains(rowId) == true && !isTaken
        }

        func isTargeted(_ destination: RowDestination, in place: ListPlace) -> Bool {
            target == Target(destination: destination, place: place)
        }

        /// `location`: the pointer in the row, whose size is `rowSize`.
        func begin(
            _ load: Load, at location: CGPoint, rowSize: CGSize, swings: Bool,
            accepts: @escaping (RowDestination, VerticalEdge) -> Target.Offer?, onDrop: @escaping (Target?) -> Bool
        ) {
            guard tracking == nil, let event = NSApp.currentEvent, let point = views.point(of: event) else { return }
            self.load = load
            let width = min(rowSize.width, Self.widest)
            let index = CGFloat(shownItemIds.firstIndex(of: load.pressed) ?? 0)
            // The row under the pointer stays there; the others gather around it.
            let grip = CGSize(
                width: location.x / max(rowSize.width, 1) * width, height: index * rowSize.height + location.y)
            self.width = width
            pointer = point
            hold = grip
            isOverSidebar = load.place == .sidebar
            tilt = 0
            isTaken = false
            isLifted = false
            tracking = Tracking(
                start: point, rowSize: rowSize, grip: grip, swings: swings, accepts: accepts, onDrop: onDrop,
                last: (point, event.timestamp))
            tracking?.monitor = NSEvent.addLocalMonitorForEvents(
                matching: [.leftMouseDragged, .leftMouseUp, .leftMouseDown, .keyDown]
            ) { [weak self] event in self?.follow(event) == true ? nil : event }
            tracking?.scrolling = Task { [weak self] in
                while !Task.isCancelled {
                    self?.takeKeys()
                    self?.scrollAtEdge()
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
        }

        /// The glass comes in once the rows are drawn where they were picked up.
        func lift() {
            guard isDragging else { return }
            withAnimation(Theme.layoutMotion) {
                isLifted = true
                arrange()
            }
        }

        /// True for what nothing else should see.
        private func follow(_ event: NSEvent) -> Bool {
            switch event.type {
            case .leftMouseDragged: if let point = views.point(of: event) { move(to: point, at: event.timestamp) }
            case .leftMouseUp:
                if let point = views.point(of: event) { move(to: point, at: event.timestamp) }
                letGo()
            case .keyDown:
                let escape: UInt16 = 53
                guard event.keyCode == escape else { return false }
                goHome()
                return true
            // Its end went missing.
            default: goHome()
            }
            return false
        }

        private func move(to point: CGPoint, at time: TimeInterval) {
            guard let last = tracking?.last else { return }
            pointer = point
            let isOver = views.isOverSidebar(point)
            if isOver != isOverSidebar {
                withAnimation(Theme.layoutMotion) {
                    isOverSidebar = isOver
                    arrange()
                }
            }
            retarget()
            let elapsed = time - last.time
            guard tracking?.swings == true, elapsed > 0.004 else { return }
            tracking?.last = (point, time)
            let velocity = CGSize(
                width: (point.x - last.point.x) / elapsed, height: (point.y - last.point.y) / elapsed)
            withAnimation(Self.swing) { tilt = ListSway.tilt(velocity: velocity, grip: hold.width / max(width, 1)) }
            // A pointer that stops says nothing more: the pane swings back to level by itself.
            tracking?.rest?.cancel()
            tracking?.rest = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                withAnimation(Self.swing) { self?.tilt = 0 }
            }
        }

        /// How the pane hangs from the pointer, for where that is.
        private func arrange() {
            guard let load, let tracking else { return }
            let across = tracking.grip.width / max(min(tracking.rowSize.width, Self.widest), 1)
            let full = min(tracking.rowSize.width, Self.widest)
            width = isOverSidebar && load.isPreview ? min(views.sidebarWidth, full) : full
            hold = CGSize(width: across * width, height: isOverSidebar ? -Self.drop : tracking.grip.height)
        }

        private func retarget() {
            guard let tracking else { return }
            var next: Target?
            if let hit = views.destination(at: pointer), let offer = tracking.accepts(hit.destination, hit.half) {
                next = Target(
                    destination: hit.destination, place: hit.place, edge: offer == .beside ? hit.half : nil)
            }
            guard next != target else { return }
            if next != nil { Haptics.thresholdTick() }
            target = next
        }

        /// While the button is down, AppKit hands on only the mouse's events: Escape waits in the queue.
        private func takeKeys() {
            while isDragging,
                let key = NSApp.nextEvent(matching: .keyDown, until: .distantPast, inMode: .default, dequeue: true)
            { _ = follow(key) }
        }

        private func scrollAtEdge() {
            guard isDragging, views.scroll(at: pointer) else { return }
            tracking?.hasScrolled = true
            retarget()
        }

        private func letGo() {
            guard let tracking else { return }
            guard tracking.onDrop(target) else { return goHome() }
            finish(taken: true)
        }

        /// Called off, or let go where nothing takes them: back to their gaps.
        func goHome() { finish(taken: false) }

        private func finish(taken: Bool) {
            guard let tracking else { return }
            if let monitor = tracking.monitor { NSEvent.removeMonitor(monitor) }
            tracking.scrolling?.cancel()
            tracking.rest?.cancel()
            self.tracking = nil
            target = nil
            withAnimation(Self.settling) {
                tilt = 0
                isLifted = false
                // Where they came from may have scrolled away: then they fade where they are.
                isTaken = taken || tracking.hasScrolled
                if !isTaken {
                    pointer = tracking.start
                    hold = tracking.grip
                    width = min(tracking.rowSize.width, Self.widest)
                    isOverSidebar = load?.place == .sidebar
                }
            } completion: { [weak self] in
                // Unless others were picked up meanwhile.
                guard let self, !isDragging else { return }
                load = nil
                isTaken = false
            }
        }
    }

    extension RowDrag.Target {
        /// What a destination does with the rows held over it.
        enum Offer {
            /// They go in.
            case into
            /// A list goes above or below it.
            case beside
        }
    }
#endif
