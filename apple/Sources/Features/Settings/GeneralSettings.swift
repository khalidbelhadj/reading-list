import DesignKit
import ReadingCore
import SwiftUI

/// General: how the app looks and sounds, and how the list is shown.
public struct GeneralSettings: View {
    let model: AppModel

    private typealias AppSettings = ReadingCore.Settings

    public init(model: AppModel) { self.model = model }

    private func setting<Value: Equatable>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(
            get: { model.library?.settings[keyPath: keyPath] ?? AppSettings()[keyPath: keyPath] },
            set: { value in model.library?.updateSettings { $0[keyPath: keyPath] = value } })
    }

    private func optional<Value: Equatable>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value?> {
        let wrapped = setting(keyPath)
        return Binding(get: { wrapped.wrappedValue }, set: { if let value = $0 { wrapped.wrappedValue = value } })
    }

    public var body: some View {
        VStack(spacing: 20) {
            SettingsSection("Appearance") {
                SettingsRow("Theme") {
                    SegmentedControl(
                        selection: setting(\.theme),
                        options: [
                            SegmentedOption(value: AppSettings.Theme.system, label: "System"),
                            SegmentedOption(value: .light, label: "Light"),
                            SegmentedOption(value: .dark, label: "Dark"),
                        ])
                }
                SettingsRow("Sounds", hint: "Soft taps for starring and reviewing") {
                    KitSwitch(isOn: setting(\.sounds))
                }
            }
            SettingsSection("List") {
                SettingsRow("Show read items") { KitSwitch(isOn: setting(\.showRead)) }
                SettingsRow("Group by") {
                    Select(
                        selection: optional(\.groupBy),
                        items: [
                            SelectItem(value: AppSettings.GroupBy.day, label: "Date"),
                            SelectItem(value: .none, label: "Nothing"),
                        ]
                    )
                    .frame(width: 180)
                }
                SettingsRow("Sort by") {
                    Select(
                        selection: optional(\.sortBy),
                        items: [
                            SelectItem(value: AppSettings.SortBy.createdDescending, label: "Newest first"),
                            SelectItem(value: .createdAscending, label: "Oldest first"),
                            SelectItem(value: .updatedDescending, label: "Recently updated"),
                            SelectItem(value: .updatedAscending, label: "Least recently updated"),
                        ]
                    )
                    .frame(width: 180)
                }
                SettingsRow("Density") {
                    SegmentedControl(
                        selection: setting(\.density),
                        options: [
                            SegmentedOption(value: AppSettings.Density.compact, label: "Compact"),
                            SegmentedOption(value: .cozy, label: "Comfortable"),
                        ])
                }
            }
        }
        .padding(20)
    }
}
