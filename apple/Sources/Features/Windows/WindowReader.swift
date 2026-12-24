#if os(macOS)
    import AppKit
    import SwiftUI

    /// Tells `AppWindows` which window a model is in, and when that window
    /// takes the keyboard or closes.
    private struct WindowReader: NSViewRepresentable {
        let model: AppModel

        func makeNSView(context: Context) -> ReaderView { ReaderView(model: model) }
        func updateNSView(_ view: ReaderView, context: Context) {}

        final class ReaderView: NSView {
            private let model: AppModel

            init(model: AppModel) {
                self.model = model
                super.init(frame: .zero)
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) { nil }

            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                let center = NotificationCenter.default
                center.removeObserver(self)
                guard let window else { return }
                center.addObserver(
                    self, selector: #selector(becameKey), name: NSWindow.didBecomeKeyNotification, object: window)
                center.addObserver(
                    self, selector: #selector(willClose), name: NSWindow.willCloseNotification, object: window)
                // Not while SwiftUI is still updating its views.
                DispatchQueue.main.async { [model, weak window] in
                    if let window { model.core.windows.add(model, window: window) }
                }
            }

            @objc private func becameKey() {
                guard let window else { return }
                // The main window can be closed and opened again with the same model.
                model.core.windows.add(model, window: window)
            }

            @objc private func willClose() { model.core.windows.remove(model) }
        }
    }

    extension View {
        func tracksWindow(of model: AppModel) -> some View { background(WindowReader(model: model)) }
    }
#endif
