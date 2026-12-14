import DesignKit
import SwiftUI

/// A field for the setup screen with a leading SF Symbol, in the Input
/// register (quiet fill, no ring). DesignKit's Input cannot hold a secure
/// field or these icons, so the developer sign-in uses this.
struct SetupField: View {
    @Binding var text: String
    let placeholder: String
    let symbol: String
    var isSecure = false
    var onSubmit: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .imageScale(Theme.isPhone ? .medium : .small)
                .foregroundStyle(Theme.mutedForeground)
                .frame(width: Theme.isPhone ? 18 : 14)
            field
                .textFieldStyle(.plain)
                .textStyle(.body)
                .foregroundStyle(Theme.foreground)
                .focusEffectDisabled()
                .onSubmit(onSubmit)
        }
        .padding(.horizontal, Theme.isPhone ? 14 : 10)
        .frame(height: Theme.isPhone ? 44 : 28)
        .background(Theme.fg(0.05), in: Theme.controlShape)
    }

    @ViewBuilder
    private var field: some View {
        let prompt = Text(placeholder).foregroundStyle(Theme.mutedForeground)
        if isSecure {
            SecureField(text: $text, prompt: prompt) { Text(placeholder) }
        } else {
            TextField(text: $text, prompt: prompt) { Text(placeholder) }
                #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                #endif
        }
    }
}
