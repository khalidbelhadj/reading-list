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
            .preferredColorScheme(route.appearance)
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
