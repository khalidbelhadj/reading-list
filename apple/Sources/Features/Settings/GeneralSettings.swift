import DesignKit
import ReadingCore
import SwiftUI

/// General: how the app looks and sounds, and on the Mac its updates. How a list is shown is set beside that list.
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
                #if os(macOS)
                    TransparencyRow(transparency: model.transparency)
                #endif
                SettingsRow("Sounds", hint: "Soft taps for starring and reviewing") {
                    KitSwitch(isOn: setting(\.sounds))
                }
                SettingsRow("Show stickies", hint: "The latest one, under each item's title") {
                    KitSwitch(isOn: setting(\.showStickies))
                }
            }
            #if os(macOS)
                if model.updater.isEnabled { UpdateSection(updater: model.updater) }
            #endif
        }
        .padding(20)
    }
}
