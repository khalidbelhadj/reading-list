import SwiftUI

/// The content of a quick confirm or compact form, anchored to its trigger
/// through the system popover (glass, with its arrow). Anything that needs
/// the user's full attention is a dialog.
public struct PopoverContent<Actions: View, Content: View>: View {
    let title: String
    var description: String?
    @ViewBuilder let actions: () -> Actions
    @ViewBuilder let content: () -> Content

    public init(
        title: String, description: String? = nil, @ViewBuilder actions: @escaping () -> Actions,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.description = description
        self.actions = actions
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).textStyle(.title, .medium)
            if let description {
                Text(description)
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
            }
            content()
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                actions()
            }
            .padding(.top, 4)
        }
        .padding(16)
        .frame(width: Theme.isPhone ? 300 : 288, alignment: .leading)
        .foregroundStyle(Theme.foreground)
    }
}

extension PopoverContent where Content == EmptyView {
    public init(title: String, description: String? = nil, @ViewBuilder actions: @escaping () -> Actions) {
        self.init(title: title, description: description, actions: actions, content: { EmptyView() })
    }
}
