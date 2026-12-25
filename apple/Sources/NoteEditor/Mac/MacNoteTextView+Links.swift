#if os(macOS)
    import AppKit

    /// A press on a link to an item: the item, and the event to start a selection from instead if
    /// the mouse moves away.
    struct PressedLink {
        let itemId: String
        let event: NSEvent
    }

    /// Clicking links to items. A pill is a button: a click opens its item when the mouse comes
    /// back up, and a drag from it selects text as from anywhere else.
    extension NoteTextView {
        private static let dragDistance: CGFloat = 4

        func pressLink(at hit: TextHit, with event: NSEvent) -> Bool {
            guard engine.itemLinks != nil, event.modifierFlags.isDisjoint(with: [.shift, .control]),
                let itemId = hit.linkedItem
            else { return false }
            pressedLink = PressedLink(itemId: itemId, event: event)
            return true
        }

        override func mouseDragged(with event: NSEvent) {
            guard let pressed = pressedLink else { return super.mouseDragged(with: event) }
            let start = pressed.event.locationInWindow
            let end = event.locationInWindow
            guard hypot(end.x - start.x, end.y - start.y) > Self.dragDistance else { return }
            pressedLink = nil
            super.mouseDown(with: pressed.event)
        }

        override func mouseUp(with event: NSEvent) {
            guard let pressed = pressedLink else { return super.mouseUp(with: event) }
            pressedLink = nil
            engine.itemLinks?.open(pressed.itemId)
        }

        override func mouseMoved(with event: NSEvent) {
            super.mouseMoved(with: event)
            if engine.itemLinks != nil, hit(for: event)?.linkedItem != nil { NSCursor.pointingHand.set() }
        }

        /// The right-click menu's first row on a link to an item.
        func openItemMenuItem(for event: NSEvent) -> NSMenuItem? {
            guard engine.itemLinks != nil, let itemId = hit(for: event)?.linkedItem else { return nil }
            let item = NSMenuItem(title: "Open item", action: #selector(openLinkedItem(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = itemId
            return item
        }

        @objc private func openLinkedItem(_ sender: NSMenuItem) {
            guard let itemId = sender.representedObject as? String else { return }
            engine.itemLinks?.open(itemId)
        }
    }
#endif
