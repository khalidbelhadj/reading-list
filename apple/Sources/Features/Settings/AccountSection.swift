import DesignKit
import SwiftUI

/// Who is signed in, and signing out of this device or of every device.
/// Used by the Account tab and by Connections (as "Devices").
struct AccountSection: View {
    let model: AppModel
    var title: String? = "Account"
    @State private var confirmsSignOut = false
    @State private var confirmsSignOutEverywhere = false

    var body: some View {
        SettingsSection(title) {
            SettingsRow(model.accountEmail.map { "Signed in as \($0)" } ?? "Signed out") { EmptyView() }
                .padding(.vertical, 4)
            SettingsRow("This device", hint: "Removes the local copy from this Mac") {
                Button("Sign out") { confirmsSignOut = true }
                    .buttonStyle(.kit(.secondary, .md))
            }
            .padding(.vertical, 6)
            SettingsRow("Every device", hint: "Ends every session, on your Mac, iPhone and the web") {
                Button("Sign out everywhere") { confirmsSignOutEverywhere = true }
                    .buttonStyle(.kit(.destructive, .md))
            }
            .padding(.vertical, 6)
        }
        .confirmDestructive(
            "Sign out of this device?",
            message: "Your reading list stays in your account and comes back when you sign in.",
            actionTitle: "Sign out", isPresented: $confirmsSignOut
        ) { model.signOut() }
        .confirmDestructive(
            "Sign out everywhere?",
            message: "Every device and browser signed in to this account is signed out, including this one.",
            actionTitle: "Sign out everywhere", isPresented: $confirmsSignOutEverywhere
        ) { model.signOut(everywhere: true) }
    }
}

/// The Account tab.
public struct AccountSettings: View {
    let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        AccountSection(model: model, title: nil).padding(20)
    }
}
