/// The Settings window's tabs, in order.
public enum SettingsTab: String, CaseIterable, Sendable {
    case general, shortcuts, connections, account

    public var title: String {
        switch self {
        case .general: "General"
        case .shortcuts: "Shortcuts"
        case .connections: "Connections"
        case .account: "Account"
        }
    }

    /// The section's icon in the sidebar of the Settings window.
    public var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .shortcuts: "keyboard"
        case .connections: "link"
        case .account: "person.crop.circle"
        }
    }
}
