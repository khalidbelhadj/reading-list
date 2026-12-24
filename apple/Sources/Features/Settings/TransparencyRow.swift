#if os(macOS)
    import DesignKit
    import SwiftUI

    /// The transparency slider. It shows the system's setting until it is moved;
    /// then a button beside it goes back to matching the system.
    struct TransparencyRow: View {
        let transparency: Transparency
        @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

        private var hint: String {
            if reduceTransparency { return "Off while Reduce transparency is on in System Settings" }
            if !transparency.isOverridden { return "Matches the system" }
            // Past the system's setting only the glass controls still change.
            return transparency.isPastSystem ? "The sidebar is at its clearest" : "Set for this app"
        }

        var body: some View {
            SettingsRow("Transparency", hint: hint) {
                HStack(spacing: 8) {
                    if transparency.isOverridden {
                        Button("Match system") { transparency.matchSystem() }
                            .buttonStyle(.kit(.secondary, .sm))
                    }
                    endLabel("Solid")
                    Slider(value: Binding(get: { transparency.amount }, set: { transparency.set($0) }), in: 0...1) {
                        Text("Transparency")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 140)
                    .accessibilityValue(transparency.amount.formatted(.percent.precision(.fractionLength(0))))
                    .disabled(reduceTransparency)
                    endLabel("Clear")
                }
            }
        }

        private func endLabel(_ text: String) -> some View {
            Text(text).textStyle(.small).foregroundStyle(Theme.mutedForeground).accessibilityHidden(true)
        }
    }
#endif
