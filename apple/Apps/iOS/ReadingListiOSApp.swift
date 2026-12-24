import DesignKit
import Features
import NoteEditor
import ReadingWidgets
import SwiftUI

@main
struct ReadingListiOSApp: App {
    private let route = DebugRoute.current
    @State private var model = AppModel(core: AppCore())

    var body: some Scene {
        WindowGroup {
            Group {
                if let screen = route.screen, screen.hasPrefix("design") {
                    DesignBoard(selection: screen.split(separator: ":").dropFirst().first.map(String.init))
                } else if let screen = route.screen, screen.hasPrefix("editor") {
                    NoteEditorPlayground(variant: screen.split(separator: ":").dropFirst().first.map(String.init))
                } else if let screen = route.screen, screen.hasPrefix("widgets") {
                    WidgetGallery(variant: screen.split(separator: ":").dropFirst().first.map(String.init))
                } else {
                    RootView(model: model) { PhoneShell(model: model) }
                }
            }
            // Once, at the window: an outer nil here overrode the setting applied inside.
            .preferredColorScheme(model.preferredColorScheme)
            .onAppear { Haptics.prepare() }
        }
    }
}
