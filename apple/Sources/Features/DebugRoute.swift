import SwiftUI

/// Launch arguments for opening an app straight onto a screen, so
/// `scripts/shot.sh` can capture any screen repeatably:
/// `-screen design`, `-screen item:<id>`, `-appearance dark`.
public struct DebugRoute: Sendable, Equatable {
    public let screen: String?
    public let appearance: ColorScheme?

    public static let current = DebugRoute(arguments: ProcessInfo.processInfo.arguments)

    init(arguments: [String]) {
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
    }
}
