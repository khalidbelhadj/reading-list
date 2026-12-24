#if os(macOS)
    import AppKit
    import SwiftUI

    /// Behind the control that asks: puts the question over its whole window, title bar and all.
    /// Not a system popover, which centres itself on its control and so hangs out of the window
    /// from a button near the edge.
    struct ConfirmAnchor: NSViewRepresentable {
        let question: ConfirmQuestion?

        func makeNSView(context: Context) -> ConfirmAnchorView { ConfirmAnchorView() }

        func updateNSView(_ view: ConfirmAnchorView, context: Context) { view.question = question }

        /// The control went away with its question open, as a deleted row does.
        static func dismantleNSView(_ view: ConfirmAnchorView, coordinator: ()) { view.question = nil }
    }

    final class ConfirmAnchorView: NSView {
        var question: ConfirmQuestion? {
            didSet {
                if let question { ask(question) } else { leave() }
            }
        }
        private var state: ConfirmState?
        /// The view whose question is open: a menu command can ask while a row is asking.
        private static weak var asking: ConfirmAnchorView?
        private var overlay: NSView?
        private var keyMonitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil, let question { ask(question) }
        }

        private func ask(_ question: ConfirmQuestion) {
            if let state {
                state.question = question
                return
            }
            // The window's frame view, not its content view: the title bar is drawn over the content.
            guard let window, let frameView = Self.host(of: window).contentView?.superview else { return }
            Self.asking?.question?.onCancel()
            Self.asking = self
            let state = ConfirmState(question: question)
            let overlay = ConfirmHostingView(rootView: ConfirmOverlay(state: state))
            overlay.safeAreaRegions = []
            overlay.sizingOptions = []
            overlay.frame = frameView.bounds
            overlay.autoresizingMask = [.width, .height]
            frameView.addSubview(overlay, positioned: .above, relativeTo: nil)
            self.state = state
            self.overlay = overlay
            follow()
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowResized), name: NSWindow.didResizeNotification, object: overlay.window)
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.takes(event) == true ? nil : event
            }
        }

        /// In full screen the title bar is a window of its own, over the one to dim.
        private static func host(of window: NSWindow) -> NSWindow {
            window.toolbar == nil ? window.parent ?? NSApp.mainWindow ?? window : window
        }

        /// Fades out, then leaves the window.
        private func leave() {
            guard let state, let overlay else { return }
            if Self.asking === self { Self.asking = nil }
            self.state = nil
            self.overlay = nil
            NotificationCenter.default.removeObserver(self)
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
            keyMonitor = nil
            state.isShown = false
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                overlay.removeFromSuperview()
            }
        }

        @objc private func windowResized() {
            // Once this view has its new place too.
            Task { [weak self] in self?.follow() }
        }

        private func follow() {
            guard let window, let overlay, let host = overlay.window else { return }
            let onScreen = window.convertToScreen(convert(bounds, to: nil))
            state?.anchor = overlay.convert(host.convertFromScreen(onScreen), from: nil)
        }

        /// The question has the keyboard without taking the focus, which stays where it was for
        /// afterwards. A ⌘ shortcut cancels it and still does its own work.
        func takes(_ event: NSEvent) -> Bool {
            guard let question, event.window === overlay?.window else { return false }
            if event.modifierFlags.contains(.command) {
                question.onCancel()
                return false
            }
            let (escape, enter, keypadEnter): (UInt16, UInt16, UInt16) = (53, 36, 76)
            // Held down, the key that asked must not also answer.
            guard !event.isARepeat else { return true }
            switch event.keyCode {
            case escape: question.onCancel()
            case enter, keypadEnter: question.onConfirm()
            default: break
            }
            return true
        }
    }

    /// Over the title bar, where a press would otherwise start dragging the window.
    private final class ConfirmHostingView: NSHostingView<ConfirmOverlay> {
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
#endif
