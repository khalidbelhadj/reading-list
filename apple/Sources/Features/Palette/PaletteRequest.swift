import DesignKit

/// Asks the shell to open the command palette in a mode, optionally with a
/// query already typed.
public struct PaletteRequest: Hashable, Sendable {
    public var mode: PaletteMode
    public var query: String

    public init(mode: PaletteMode, query: String = "") {
        self.mode = mode
        self.query = query
    }

    /// From a `-screen palette[:mode[:query]]` argument.
    init(route: String?) {
        let parts = (route ?? "").split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let name = parts.first.map(String.init) ?? ""
        switch name {
        case "commands": mode = .commands
        case "search": mode = .search
        default: mode = .items
        }
        query = parts.count > 1 ? String(parts[1]) : ""
    }
}
