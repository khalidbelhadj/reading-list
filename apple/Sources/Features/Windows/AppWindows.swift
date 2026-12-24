#if os(macOS)
    import AppKit
    import Observation
    import ReadingCore

    /// The Mac app's open windows: which one the menu bar acts on, opening
    /// more of them, and what one window's change means for the others.
    @MainActor
    @Observable
    public final class AppWindows {
        private struct Entry {
            let model: AppModel
            weak var window: NSWindow?
        }

        private var entries: [Entry] = []
        /// The window last in use. It stays when Settings or another app takes the keyboard.
        public private(set) var front: AppModel?
        /// SwiftUI's own action, handed over by the first window.
        @ObservationIgnored var openWindow: ((WindowPage) -> Void)?
        /// Where the next window goes: under the pointer that dropped it.
        @ObservationIgnored private var dropPoint: NSPoint?

        var models: [AppModel] { entries.map(\.model) }

        func add(_ model: AppModel, window: NSWindow) {
            entries.removeAll { $0.model === model }
            entries.append(Entry(model: model, window: window))
            if front == nil || window.isKeyWindow { front = model }
            if let dropPoint, model.startPage != nil {
                self.dropPoint = nil
                place(window, at: dropPoint)
            }
        }

        func remove(_ model: AppModel) {
            model.review?.flushPending()
            entries.removeAll { $0.model === model }
            if front === model { front = entries.last?.model }
            guard model.startPage != nil else { return }
            Task {
                // Once what was typed last has been saved.
                try? await Task.sleep(for: .milliseconds(500))
                model.discardUntouchedNote(leaving: model.destination)
            }
        }

        func open(_ page: WindowPage.Content) {
            if page == .dueReview, showDueReview(besides: nil) { return }
            openWindow?(WindowPage(page))
        }

        /// A page was dropped where nothing took it: it opens there, in whichever Space is showing.
        /// False when it stays where it was.
        @discardableResult
        func drop(_ page: WindowPage.Content) -> Bool {
            let point = NSEvent.mouseLocation
            // Still pressed: the drag was called off with Escape. Over one of our own windows: put back.
            guard NSEvent.pressedMouseButtons & 1 == 0,
                !entries.contains(where: { entry in
                    guard let window = entry.window else { return false }
                    return window.isVisible && window.isOnActiveSpace && window.frame.contains(point)
                })
            else { return false }
            if page == .dueReview, showDueReview(besides: nil) { return true }
            dropPoint = point
            open(page)
            return true
        }

        /// The title bar ends up under the pointer, the whole window on the screen.
        private func place(_ window: NSWindow, at point: NSPoint) {
            // After SwiftUI has put the window where it would have gone.
            DispatchQueue.main.async {
                let size = window.frame.size
                var origin = NSPoint(x: point.x - size.width / 2, y: point.y - size.height + 20)
                if let area = NSScreen.screens.first(where: { $0.frame.contains(point) })?.visibleFrame {
                    origin.x = max(area.minX, min(origin.x, area.maxX - size.width))
                    origin.y = max(area.minY, min(origin.y, area.maxY - size.height))
                }
                window.setFrameOrigin(origin)
            }
        }

        // MARK: Reviews

        /// Due cards are reviewed in one window at a time, so no card is asked twice.
        /// Brings the window already doing it forward; false when there is none.
        func showDueReview(besides model: AppModel?) -> Bool {
            guard
                let entry = entries.first(where: {
                    $0.model !== model && $0.model.review?.queue.scope == .due
                        && $0.model.review?.isFinished == false
                }), let window = entry.window
            else { return false }
            // It may have wandered off to another page.
            entry.model.navigate(to: .review)
            window.makeKeyAndOrderFront(nil)
            return true
        }

        /// A card was rated in one window: the others need not ask it again.
        func cardRated(_ cardId: String, in review: ReviewModel) {
            for model in models where model.review !== review { model.review?.cardRatedElsewhere(cardId) }
        }
    }
#endif
