import AppKit
import DesignKit
import Features
import NoteEditor
import SwiftUI

@main
struct ReadingListMacApp: App {
    private let route = DebugRoute.current
    @State private var model = AppModel()

    init() { OverlayScrollers.install() }

    var body: some Scene {
        // One window: a link to an item opens in it rather than in a new one.
        Window("Reading List", id: "main") {
            Group {
                if let screen = route.screen, screen.hasPrefix("design") {
                    DesignBoard(selection: screen.split(separator: ":").dropFirst().first.map(String.init))
                } else if let screen = route.screen, screen.hasPrefix("editor") {
                    NoteEditorPlayground(variant: screen.split(separator: ":").dropFirst().first.map(String.init))
                } else {
                    RootView(model: model) { MacShell(model: model) }
                }
            }
            .frame(minWidth: 820, minHeight: 560)
            .transparentTitleBar()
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
        .defaultSize(width: 1120, height: 760)
        .commands {
            AppMenu(model: model)
            NoteEditorCommands()
        }
        Settings {
            SettingsWindow(model: model)
        }
    }
}
