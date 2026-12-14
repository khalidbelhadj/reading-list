import DesignKit
import Features
import SwiftUI

@main
struct ReadingListiOSApp: App {
    private let route = DebugRoute.current

    var body: some Scene {
        WindowGroup {
            Group {
                if route.screen == "design" {
                    DesignBoard()
                } else {
                    Text("Reading List")
                }
            }
            .preferredColorScheme(route.appearance)
        }
    }
}
