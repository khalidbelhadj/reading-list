import DesignKit
import ReadingCore
import SwiftUI

/// Dragging a list among the others, in the sidebar, the iPhone's panel or All items. The group leaves a gap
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

    #if os(iOS)
        @ObservationIgnored let rows = ListDragRows()
        @ObservationIgnored private(set) lazy var phone = PhoneListDrag(drag: self)
    #endif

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
                guard let self else { return }
                scrollAtEdge()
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

    /// Let go: the group settles into its gap. Returns the lists in their new order.
    func drop() -> [String]? {
        guard let reorder else { return nil }
        settle(at: reorder.gapTop)
        return reorder.order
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
        Haptics.thresholdTick()
        withAnimation(Theme.layoutMotion) { order = next }
    }

    private func scrollAtEdge() {
        guard isDragging else { return }
        if let step = Self.edgeStep(at: pointer.y, in: viewport) { scrollBy(step) }
    }

    /// How far a list scrolls each frame for something held at one of its ends: faster the further in, up to
    /// a row every few frames. Nil between the ends.
    static func edgeStep(at height: CGFloat, in viewport: CGRect) -> CGFloat? {
        let above = viewport.minY + edge - height
        let below = height - (viewport.maxY - edge)
        return above > 0 ? -min(above / 4, 12) : below > 0 ? min(below / 4, 12) : nil
    }
}

#if DEBUG && os(macOS)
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
