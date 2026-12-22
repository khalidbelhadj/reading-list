import DesignKit
import SwiftUI

/// Connections: Claude (the MCP server), the Chrome extension and, on the
/// Mac, open tabs, each a card with its tile, what it does, and the few rows
/// needed to set it up.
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
            #if os(macOS)
                openTabs
            #endif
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

    #if os(macOS)
        /// Reading the browsers' tabs. Turning it on is what asks macOS for permission, once per browser.
        private var openTabs: some View {
            let tabs = model.browserTabs
            return SettingsCard(
                "Open tabs",
                description:
                    "See which items are open in Chrome or Safari, and go straight to their tab. "
                    + "Read on this Mac only, never saved or synced.",
                icon: .appWindow, color: Theme.tileNeutral
            ) {
                KitSwitch(isOn: Binding(get: { tabs.isEnabled }, set: { tabs.isEnabled = $0 }))
            } content: {
                if !tabs.denied.isEmpty {
                    SettingsRow(
                        "Not allowed for \(tabs.denied.map(\.name).sorted().formatted(.list(type: .and)))",
                        hint: "Allow Reading List under Automation, then turn this off and on again."
                    ) {
                        Button("Open Privacy settings") {
                            open("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
                        }
                        .buttonStyle(.kit(.secondary, .sm))
                    }
                }
            }
        }
    #endif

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
