#if os(macOS)
    import DesignKit
    import SwiftUI

    /// The version in use, and one control that follows an update along: check, download, its
    /// progress, restart.
    struct UpdateSection: View {
        let updater: Updater

        private var hint: String {
            if let problem = updater.problem { return problem }
            switch updater.state {
            case .idle: return "Checks by itself while the app is open"
            case .checking: return "Checking for updates"
            case .upToDate: return updater.lastCheck.map { "Up to date, checked \(moment($0))" } ?? "Up to date"
            case .available(let update): return "\(update.version) is available"
            case .downloading(let update, _): return "Downloading \(update.version)"
            case .ready(let update, _): return "Restart to use \(update.version)"
            }
        }

        /// "at 17:14", with the day when that was not today.
        private func moment(_ date: Date) -> String {
            let time = date.formatted(date: .omitted, time: .shortened)
            return Calendar.current.isDateInToday(date)
                ? "at \(time)" : "\(date.formatted(.dateTime.day().month())) at \(time)"
        }

        var body: some View {
            SettingsSection("Updates") {
                SettingsRow("Version \(updater.version)", hint: hint) { control }
            }
        }

        @ViewBuilder
        private var control: some View {
            switch updater.state {
            case .idle, .checking, .upToDate:
                Button("Check for updates") { Task { await updater.check() } }
                    .buttonStyle(.kit(.secondary, .md))
                    .disabled(updater.state == .checking)
            case .available:
                Button(updater.problem == nil ? "Download" : "Try again") { updater.download() }.buttonStyle(
                    .kit(.primary, .md))
            case .downloading(_, let fraction):
                HStack(spacing: 8) {
                    ProgressBar(value: fraction).frame(width: 140)
                    Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                        .textStyle(.small)
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedForeground)
                        .frame(width: 36, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Download")
                .accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
            case .ready:
                Button("Restart") { updater.restart() }.buttonStyle(.kit(.primary, .md))
            }
        }
    }
#endif
