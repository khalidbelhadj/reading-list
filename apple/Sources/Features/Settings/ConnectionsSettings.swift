import DesignKit
import SwiftUI

/// Connections: Claude (the MCP server), the Chrome extension, and the
/// account on this device. Short on purpose: what it is, what to copy, what
/// to click.
public struct ConnectionsSettings: View {
    let model: AppModel
    @State private var copied = false

    public init(model: AppModel) { self.model = model }

    private var serverURL: String? {
        model.config?.apiBase.appendingPathComponent("api/mcp").absoluteString
    }

    private var claudeInstalled: Bool {
        URL(string: "claude://").map(Platform.canOpen) ?? false
    }

    public var body: some View {
        VStack(spacing: 20) {
            SettingsSection(
                "Claude", footer: model.config?.isLocal == true ? "This is the local development server." : nil
            ) {
                note("Let Claude search your reading list, read and edit notes, and write flashcards.")
                if let serverURL {
                    SettingsRow("Server URL") {
                        HStack(spacing: 8) {
                            Text(serverURL)
                                .font(Typography.mono(TextStyle.small.size))
                                .foregroundStyle(Theme.mutedForeground)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            Button(copied ? "Copied" : "Copy") { copy(serverURL) }
                                .buttonStyle(.kit(.secondary, .sm))
                        }
                    }
                }
                note("In Claude, open Settings, then Connectors, choose Add custom connector, and paste the URL.")
                if claudeInstalled {
                    SettingsRow("Claude app") {
                        Button("Open Claude") { open("claude://") }.buttonStyle(.kit(.secondary, .sm))
                    }
                }
            }
            SettingsSection("Chrome extension") {
                note("Save the page you are on with one click or ⌘⇧S.")
                DisclosureGroup("How to install") {
                    Text(
                        "Load the extension folder from the project at chrome://extensions (Developer mode, Load unpacked), then set Open links in to Mac app."
                    )
                    .textStyle(.small)
                    .foregroundStyle(Theme.mutedForeground)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                }
                .textStyle(.body)
                .foregroundStyle(Theme.foreground)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            AccountSection(model: model, title: "Devices")
        }
        .padding(20)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .textStyle(.body)
            .foregroundStyle(Theme.foreground)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
    }

    private func open(_ link: String) {
        if let url = URL(string: link) { Platform.open(url) }
    }

    private func copy(_ text: String) {
        Platform.copy(text)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }
}
