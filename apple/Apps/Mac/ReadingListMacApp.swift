import DesignKit
import Features
import SwiftUI

@main
struct ReadingListMacApp: App {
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
            .frame(minWidth: 900, minHeight: 600)
            .preferredColorScheme(route.appearance)
        }
    }
}
