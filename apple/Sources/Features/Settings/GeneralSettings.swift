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
                    Picker("Group by", selection: setting(\.groupBy)) {
                        Text("Date").tag(AppSettings.GroupBy.day)
                        Text("Nothing").tag(AppSettings.GroupBy.none)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }
                SettingsRow("Sort by") {
                    Picker("Sort by", selection: setting(\.sortBy)) {
                        Text("Newest first").tag(AppSettings.SortBy.createdDescending)
                        Text("Oldest first").tag(AppSettings.SortBy.createdAscending)
                        Text("Recently updated").tag(AppSettings.SortBy.updatedDescending)
                        Text("Least recently updated").tag(AppSettings.SortBy.updatedAscending)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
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
