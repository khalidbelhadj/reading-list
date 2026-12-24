import AppKit
import DesignKit
import Features
import NoteEditor
import SwiftUI

@main
struct ReadingListMacApp: App {
    private let route = DebugRoute.current
    @State private var core: AppCore
    @State private var model: AppModel

    init() {
        OverlayScrollers.install()
        let core = AppCore()
        _core = State(initialValue: core)
        _model = State(initialValue: AppModel(core: core))
        if route.background { BackgroundLaunch.install() }
    }

    var body: some Scene {
        // The main window: a link to an item opens in it rather than in a new one.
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
            .mainWindowLook(model)
        }
        .defaultSize(width: 1120, height: 760)
        .commands {
            AppMenu(main: model, windows: core.windows)
            NoteEditorCommands()
        }
        // One page each: an item, the deck or a review, opened with ⌘ held or by dragging it out.
        WindowGroup("Reading List", id: "page", for: WindowPage.self) { $page in
            if let page { PageWindow(core: core, page: page) }
        }
        .defaultSize(width: 820, height: 760)
        // They are for the task at hand: a relaunch starts with the main window alone.
        .restorationBehavior(.disabled)
        // Links go to the main window.
        .handlesExternalEvents(matching: [])
        .commandsRemoved()
        Settings {
            SettingsWindow(model: model)
        }
    }
}
