#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// Where the lists' rows are. The iPhone's list draws a group as loose rows, and only those
    /// on screen, so a group's height is added up from them.
    @MainActor
    final class ListDragRows {
        /// The headers' frames on the screen, by list.
        var headers: [String: CGRect] = [:]
        /// The rows shown under each list's header.
        var entries: [String: [String]] = [:]
        var heights: [String: CGFloat] = [:]

        var frames: [String: CGRect] {
            // Rows not drawn yet are as tall as the others.
            let usual = heights.values.max() ?? 0
            return headers.reduce(into: [:]) { frames, header in
                let below = (entries[header.key] ?? []).map { heights[$0] ?? usual }.reduce(0, +)
                frames[header.key] = CGRect(
                    x: header.value.minX, y: header.value.minY, width: header.value.width,
                    height: header.value.height + below)
            }
        }
    }

    /// Begins once a finger that was held still moves on. The system's own long press gives way
    /// to a menu's; this one does not, and stops nothing itself until it begins.
    private final class HoldAndMove: UIGestureRecognizer {
        private let hold: TimeInterval
        /// How far a finger strays before it has moved.
        private static let slack: CGFloat = 10
        private(set) var start = CGPoint.zero
        private var began: TimeInterval = 0
        private weak var touch: UITouch?
        /// A finger is down on it and has not moved on.
        var isHolding: Bool { touch != nil && state == .possible }

        init(after hold: TimeInterval) {
            self.hold = hold
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
        }

        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            // One finger's: others don't join in, or end it.
            guard self.touch == nil, let touch = touches.first else {
                return touches.forEach { ignore($0, for: event) }
            }
            touches.dropFirst().forEach { ignore($0, for: event) }
            self.touch = touch
            start = touch.location(in: nil)
            began = touch.timestamp
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            guard state == .possible else { return state = .changed }
            let location = touch.location(in: nil)
            guard hypot(location.x - start.x, location.y - start.y) > Self.slack else { return }
            state = touch.timestamp - began >= hold ? .began : .failed
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            state = state == .possible ? .failed : .ended
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            state = state == .possible ? .failed : .cancelled
        }

        override func reset() {
            super.reset()
            touch = nil
            began = 0
        }
    }

    /// Picks a list's group up by its header: hold it, then move. The hold also opens the header's
    /// menu, which closes as the finger moves on. Not the system's drag and drop, where a finger
    /// that moves towards the menu chooses from it instead.
    @MainActor
    final class PhoneListDrag: NSObject, UIGestureRecognizerDelegate {
        private unowned let drag: ListDrag
        /// The headers' own views, by list: which one is held.
        private let anchors = NSMapTable<NSString, UIView>.strongToWeakObjects()
        private var handles: [String: Handle] = [:]
        private weak var scrollView: UIScrollView?
        private let press = HoldAndMove(after: 0.3)
        /// Once the menu is open the same touch comes again, new, on the menu's cover of the window:
        /// the first recognizer has it taken away, and this one goes on with it.
        private let handover = HoldAndMove(after: 0)
        private var held: (listId: String, handle: Handle)?

        /// What a header has to say about moving its list.
        struct Handle {
            let model: AppModel
            /// The lists it can go among.
            let order: [String]
            let swings: Bool
        }

        init(drag: ListDrag) {
            self.drag = drag
            super.init()
            for recognizer in [press, handover] {
                recognizer.addTarget(self, action: #selector(changed))
                recognizer.delegate = self
            }
        }

        isolated deinit {
            for recognizer in [press, handover] { recognizer.view?.removeGestureRecognizer(recognizer) }
        }

        /// One pair of recognizers, on the window, serves all the list's headers. SwiftUI's own
        /// wrapper for one never hears of a touch that a button inside it takes.
        func register(_ listId: String, _ handle: Handle, anchor: UIView) {
            handles[listId] = handle
            // A cell is used again for another list: its header stands for one at a time.
            for other in handles.keys where anchors.object(forKey: other as NSString) === anchor {
                anchors.removeObject(forKey: other as NSString)
            }
            anchors.setObject(anchor, forKey: listId as NSString)
            var ancestor = anchor.superview
            while let next = ancestor, !(next is UIScrollView) { ancestor = next.superview }
            guard let list = ancestor as? UIScrollView, list !== scrollView else { return }
            scrollView = list
            for recognizer in [press, handover] { list.window?.addGestureRecognizer(recognizer) }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let scrollView else { return false }
            let isInList = touch.view?.isDescendant(of: scrollView) == true
            if gestureRecognizer === handover { return !isInList && press.isHolding }
            return isInList && handles.keys.contains { isOn($0, touch.location(in: nil)) }
        }

        private func isOn(_ listId: String, _ location: CGPoint) -> Bool {
            guard let anchor = anchors.object(forKey: listId as NSString), anchor.window != nil else { return false }
            return anchor.convert(anchor.bounds, to: nil).contains(location)
        }

        private var last: (location: CGPoint, time: TimeInterval)?
        private var velocity = CGSize.zero

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }

        @objc private func changed(_ recognizer: UIGestureRecognizer) {
            let location = recognizer.location(in: nil)
            switch recognizer.state {
            case .began:
                last = nil
                velocity = .zero
                let start = (recognizer as? HoldAndMove)?.start ?? location
                held = handles.first { isOn($0.key, start) }.map { ($0.key, $0.value) }
                if held != nil { pickUp() }
                fallthrough
            case .changed:
                if let held { follow(held, to: location) }
            case .ended: letGo(dropped: true)
            case .cancelled, .failed: letGo(dropped: false)
            default: break
            }
        }

        private func pickUp() {
            var ancestor: UIView? = scrollView
            while let next = ancestor {
                for case let menu as UIContextMenuInteraction in next.interactions { menu.dismissMenu() }
                ancestor = next.superview
            }
            // The finger moves the group now, not the list or its swipes.
            setPans(enabled: false)
        }

        private func letGo(dropped: Bool) {
            setPans(enabled: true)
            guard let held else { return }
            self.held = nil
            guard drag.isDragging, drag.id == held.listId else { return }
            let handle = held.handle
            guard dropped else { return drag.cancel(to: handle.order) }
            guard let order = drag.drop() else { return }
            handle.model.moveList(held.listId, asIn: order)
        }

        private func setPans(enabled: Bool) {
            for case let pan as UIPanGestureRecognizer in scrollView?.gestureRecognizers ?? [] {
                pan.isEnabled = enabled
            }
        }

        private func follow(_ held: (listId: String, handle: Handle), to location: CGPoint) {
            drag.frames = drag.rows.frames
            let now = CACurrentMediaTime()
            guard drag.isDragging, let last else {
                scrollsAtEdges()
                drag.begin(held.listId, among: held.handle.order, at: location)
                last = (location, now)
                return
            }
            let elapsed = max(now - last.time, 0.008)
            let latest = CGSize(
                width: (location.x - last.location.x) / elapsed, height: (location.y - last.location.y) / elapsed)
            // Smoothed: a finger's speed jitters from one report to the next.
            velocity.width += (latest.width - velocity.width) * 0.4
            velocity.height += (latest.height - velocity.height) * 0.4
            self.last = (location, now)
            drag.move(to: location, velocity: velocity, swings: held.handle.swings)
        }

        private func scrollsAtEdges() {
            guard let scrollView else { return }
            drag.viewport = scrollView.convert(scrollView.bounds, to: nil).inset(by: scrollView.adjustedContentInset)
            drag.scrollBy = { [weak scrollView, weak drag] distance in
                guard let scrollView else { return }
                let start = -scrollView.adjustedContentInset.top
                let end = max(
                    scrollView.contentSize.height + scrollView.adjustedContentInset.bottom - scrollView.bounds.height,
                    start)
                let from = scrollView.contentOffset.y
                let target = min(max(from + distance, start), end)
                guard target != from else { return }
                scrollView.contentOffset.y = target
                drag?.scrolled(by: target - from)
            }
        }
    }

    /// Tells the drag where a header is.
    private struct ListDragAnchor: UIViewRepresentable {
        let listId: String
        let drag: ListDrag
        let handle: PhoneListDrag.Handle

        func makeUIView(context: Context) -> Anchor { Anchor() }

        func updateUIView(_ view: Anchor, context: Context) {
            view.register = { drag.phone.register(listId, handle, anchor: $0) }
        }

        final class Anchor: UIView {
            var register: (UIView) -> Void = { _ in } {
                didSet { if window != nil { register(self) } }
            }

            override func didMoveToWindow() {
                super.didMoveToWindow()
                isUserInteractionEnabled = false
                if window != nil { register(self) }
            }
        }
    }

    /// On a list's header in the iPhone's list: holding it and moving picks the whole group up.
    private struct ListDragHandle: ViewModifier {
        let model: AppModel
        let drag: ListDrag
        let listId: String
        /// The lists it can go among.
        let order: [String]
        /// The rows shown under it.
        let entries: [String]
        /// Kept over the header, but left behind when the group is lifted.
        let gap: CGFloat
        @Environment(\.isLiftedList) private var isLifted
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func body(content: Content) -> some View {
            if isLifted { content } else { handle(content).padding(.top, gap) }
        }

        private func handle(_ content: Content) -> some View {
            content
                // Its own ground, for when the menu raises it over the other rows.
                .background(Theme.background, in: Theme.controlShape)
                .background {
                    ListDragAnchor(
                        listId: listId, drag: drag, handle: .init(model: model, order: order, swings: !reduceMotion))
                }
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: {
                    drag.rows.headers[listId] = $0
                }
                .onChange(of: entries, initial: true) { drag.rows.entries[listId] = entries }
                .opacity(drag.id == listId ? 0 : 1)
        }
    }

    /// A row under a list's header, which goes with the group.
    private struct ListDragRow: ViewModifier {
        let drag: ListDrag
        let listId: String?
        let entry: String
        @Environment(\.isLiftedList) private var isLifted

        private var isInList: Bool { listId != nil && !isLifted }

        func body(content: Content) -> some View {
            content
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    if isInList { drag.rows.heights[entry] = $0 }
                }
                .opacity(isInList && drag.id == listId ? 0 : 1)
        }
    }

    extension EnvironmentValues {
        /// In the copy of a group that is being dragged, not the list itself.
        @Entry fileprivate var isLiftedList = false
    }

    extension View {
        func listDragHandle(
            model: AppModel, drag: ListDrag, listId: String, order: [String], entries: [String], gap: CGFloat = 0
        ) -> some View {
            modifier(
                ListDragHandle(
                    model: model, drag: drag, listId: listId, order: order, entries: entries, gap: gap))
        }

        /// Before the row's insets, which the list doesn't see through this.
        func listDragRow(_ drag: ListDrag, listId: String?, entry: String) -> some View {
            modifier(ListDragRow(drag: drag, listId: listId, entry: entry))
        }

        /// The list being dragged, over the page. The drag is in the screen's coordinates.
        func liftedListLayer(_ drag: ListDrag, @ViewBuilder rows: @escaping (String) -> some View) -> some View {
            overlay {
                GeometryReader { geometry in
                    let origin = geometry.frame(in: .global).origin
                    if let id = drag.id {
                        LiftedList(drag: drag) { VStack(spacing: 0) { rows(id) } }
                            .environment(\.isLiftedList, true)
                            .offset(x: -origin.x, y: -origin.y)
                    }
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
        }
    }
#endif
