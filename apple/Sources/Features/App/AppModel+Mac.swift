import Foundation
import SwiftUI

extension AppModel {
    /// Opens Settings (the Settings window on the Mac, a sheet on iPhone),
    /// on a tab when one is asked for.
    public func openSettings(_ tab: SettingsTab? = nil) {
        if let tab { settingsTab = tab }
        isShowingSettings = true
    }
}

extension AppModel {
    /// The appearance the person asked for (a screenshot route first, then
    /// the setting); nil follows the system.
    public var preferredColorScheme: ColorScheme? {
        if let forced = route.appearance { return forced }
        switch library?.settings.theme {
        case .light: return .light
        case .dark: return .dark
        default: return nil
        }
    }
}
