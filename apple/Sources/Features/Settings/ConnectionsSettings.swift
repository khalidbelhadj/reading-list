import DesignKit
import SwiftUI

/// Connections: Claude (the MCP server) and the Chrome extension, each a
/// card with its tile, what it does, and the few rows needed to set it up.
/// Signing out lives in Account.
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
        VStack(spacing: 16) {
            claude
            chrome
        }
        .padding(20)
    }

    private var claude: some View {
        SettingsCard(
            "Claude", description: "Search your reading list, edit notes and write flashcards from Claude.",
            icon: .claude, color: Theme.brandClaude
        ) {
            if claudeInstalled {
                Button("Open Claude") { open("claude://") }.buttonStyle(.kit(.secondary, .sm))
            }
        } content: {
            if let serverURL {
                SettingsRow(
                    "Server URL", hint: model.config?.isLocal == true ? "The local development server" : nil
                ) {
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
            steps([
                "In Claude, open Settings, then Connectors.",
                "Choose Add custom connector and paste the server URL.",
                "Sign in when Claude asks.",
            ])
        }
    }

    private var chrome: some View {
        SettingsCard(
            "Chrome extension", description: "Save the page you are on with one click or ⌘⇧S.",
            icon: .brandChrome, color: Theme.brandChrome
        ) {
            EmptyView()
        } content: {
            steps([
                "Open chrome://extensions and turn on Developer mode.",
                "Choose Load unpacked and pick the extension folder in the project.",
                "In the extension's options, set Open links in to Mac app.",
            ])
        }
    }

    /// Setup, as numbered steps in one row.
    private func steps(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(String(index + 1))
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedForeground)
                        .frame(width: 12, alignment: .trailing)
                    Text(line)
                        .foregroundStyle(Theme.foreground)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textStyle(.small)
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
