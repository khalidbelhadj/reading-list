import SwiftUI

/// Launch arguments for opening an app straight onto a screen, so
/// `scripts/shot.sh` can capture any screen repeatably:
/// `-screen home|item:<id or first>|review|review:revealed|review:autoplay|review:longest|review:list|review:notes|review:edit|review:return|review:end|delete|window[:deck|drop]|deck|capture|new-menu|new-note|new-list|edit-link[:<id>]|setup|first-sync|panel[:autoplay]|search:<query>|settings[:general|shortcuts|connections|account]|palette[:commands|search:<query>]|reveal:<query>|list[:<title>]|list-picker[:<title>]|reorder-lists|list-drag[:page]`,
/// `-appearance dark`, `-muted` (no sounds, whatever the setting), `-fake-tabs` (debug Mac builds: the first items show as open in Chrome, in the sidebar), `-fake-update available|downloading|ready|current|failed` (debug Mac builds: an update at that stage), `-scroll <points>` (the Mac notes open scrolled), `-signin-dev` (debug builds: sign in as the local
/// dev user when signed out, so shots run unattended), and `-background` (debug Mac builds: never take focus, windows stay behind everything).
public struct DebugRoute: Sendable, Equatable {
    public let screen: String?
    public let appearance: ColorScheme?
    public let signInDev: Bool
    public let fakeTabs: Bool
    public let background: Bool
    public let fakeUpdate: String?

    public static let current = DebugRoute(arguments: ProcessInfo.processInfo.arguments)

    public init(arguments: [String]) {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
                return nil
            }
            return arguments[index + 1]
        }
        screen = value(after: "-screen")
        switch value(after: "-appearance") {
        case "dark": appearance = .dark
        case "light": appearance = .light
        default: appearance = nil
        }
        #if DEBUG
            signInDev = arguments.contains("-signin-dev")
            fakeTabs = arguments.contains("-fake-tabs")
            background = arguments.contains("-background")
            fakeUpdate = value(after: "-fake-update")
        #else
            signInDev = false
            fakeTabs = false
            background = false
            fakeUpdate = nil
        #endif
    }

    /// The screen's name before any `:`.
    public var name: String? { screen?.split(separator: ":", maxSplits: 1).first.map(String.init) }

    /// What follows the first `:`.
    public var argument: String? {
        guard let screen, let colon = screen.firstIndex(of: ":") else { return nil }
        return String(screen[screen.index(after: colon)...])
    }
}
