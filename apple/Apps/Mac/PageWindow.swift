import AppKit
import Features
import SwiftUI

/// A window opened for one page. It is a whole app window, with its own
/// history and its sidebar tucked away.
struct PageWindow: View {
    @State private var model: AppModel

    init(core: AppCore, page: WindowPage) {
        _model = State(initialValue: AppModel(core: core, startPage: page.content))
    }

    var body: some View {
        RootView(model: model) { MacShell(model: model) }
            .frame(minWidth: 640, minHeight: 420)
            .mainWindowLook(model)
    }
}

extension View {
    /// The title bar and appearance every app window has.
    func mainWindowLook(_ model: AppModel) -> some View {
        transparentTitleBar(showsTitle: model.phase == .ready)
            // The whole app, Settings window included. A window's preferredColorScheme lost to an
            // outer nil, and SwiftUI does not take a Mac window back to the system's on nil.
            .onChange(of: model.preferredColorScheme, initial: true) { _, scheme in
                NSApp.appearance = scheme.map { NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) } ?? nil
            }
            // Coming back from System Settings, where the glass may have changed.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.transparency.refresh()
            }
    }
}
