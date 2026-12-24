#if os(iOS)
    import DesignKit
    import ReadingCore
    import SwiftUI

    /// Settings for now: appearance, sounds and sign out. The full Settings
    /// window and Connections come next.
    struct SettingsSheet: View {
        let model: AppModel
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Settings").textStyle(.heading, .semibold)
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.kit(.ghost, Theme.isPhone ? .lg : .md))
                        .keyboardShortcut(.defaultAction)
                }
                SettingsSection("Appearance") {
                    SettingsRow("Theme") {
                        SegmentedControl(
                            selection: Binding(
                                get: { model.library?.settings.theme ?? .system },
                                set: { value in model.library?.updateSettings { $0.theme = value } }),
                            options: [
                                SegmentedOption(value: Settings.Theme.system, label: "System"),
                                SegmentedOption(value: .light, label: "Light"),
                                SegmentedOption(value: .dark, label: "Dark"),
                            ])
                    }
                    SettingsRow("Sounds") {
                        KitSwitch(
                            isOn: Binding(
                                get: { model.library?.settings.sounds ?? true },
                                set: { value in model.library?.updateSettings { $0.sounds = value } }))
                    }
                    SettingsRow("Show stickies") {
                        KitSwitch(
                            isOn: Binding(
                                get: { model.library?.settings.showStickies ?? true },
                                set: { value in model.library?.updateSettings { $0.showStickies = value } }))
                    }
                }
                SettingsSection("Account", footer: model.accountEmail) {
                    SettingsRow("Sign out") {
                        Button("Sign out") { model.signOut() }.buttonStyle(.kit(.secondary, Theme.isPhone ? .lg : .md))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(Theme.isPhone ? 24 : 20)
            #if os(macOS)
                .frame(width: 440, height: 440)
            #else
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.background)
            #endif
        }
    }
#endif
