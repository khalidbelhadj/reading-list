import SwiftUI

private struct MenuItems: View {
    var body: some View {
        ItemMenuItems(item: ItemMenuState(read: false, starred: true, url: "https://example.com"))
    }
}

private struct MenuDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Menu {
                MenuItems()
            } label: {
                Icon(.dots)
            }
            .menuStyle(.button)
            .buttonStyle(.kit(.secondary, .iconMd))
            .menuIndicator(.hidden)
            .fixedSize()
            Surface(padding: .sm) {
                Text(Theme.isPhone ? "Long press here" : "Right-click here")
                    .textStyle(.body)
                    .foregroundStyle(Theme.mutedForeground)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .contextMenu { MenuItems() }
            HStack(spacing: 14) {
                ForEach([TablerIcon.star, .starOff, .trash, .copy], id: \.self) { icon in
                    Label {
                        Text(icon.rawValue).textStyle(.small)
                    } icon: {
                        MenuLabelPreview(icon: icon)
                    }
                }
            }
        }
        .frame(maxWidth: 384)
    }
}

/// The menu image path rendered visibly, to check what menus receive.
private struct MenuLabelPreview: View {
    let icon: TablerIcon
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        IconStore.menuImage(icon, scheme: scheme).foregroundStyle(Theme.foreground)
    }
}

private struct PopoverDemo: View {
    @State private var open = false
    @State private var confirm = false
    @State private var ending = false
    @State private var rename = false
    @State private var tag = "distributed systems"

    var body: some View {
        HStack(spacing: 8) {
            Button("Review 110") { open = true }
                .buttonStyle(.kit(.secondary))
                .popover(isPresented: $open, arrowEdge: .bottom) {
                    PopoverContent(title: "Review 110 cards?", description: "You can end the session at any time.") {
                        Button("Not now") { open = false }.buttonStyle(.kit(.ghost))
                        Button("Start") { open = false }.buttonStyle(.kit(.primary))
                    }
                    .presentationCompactAdaptation(.popover)
                }
            Button("Delete item") { confirm = true }
                .buttonStyle(.kit(.secondary))
                .confirmDestructive(
                    "Delete this item?", message: "Its notes and 4 flashcards go with it.", isPresented: $confirm
                ) {}
            #if os(macOS)
                Button("End review") { ending = true }
                    .buttonStyle(.kit(.secondary))
                    .confirmPopover(
                        "End this review?", detail: "12 cards left", icon: .cards, actionTitle: "End review",
                        isPresented: $ending
                    ) {}
            #endif
            Button("Rename") { rename = true }
                .buttonStyle(.kit(.secondary))
                .alert("Rename", isPresented: $rename) {
                    TextField("Name", text: $tag)
                    Button("Cancel", role: .cancel) {}
                    Button("Save") {}
                }
        }
    }
}

private let longError = """
    Client encountered an error invoking the operation "listItems", underlying error: Error Domain=NSURLErrorDomain \
    Code=-1004 "Could not connect to the server." NSLocalizedDescription=Could not connect to the server.
    """

private struct NotificationDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                Button("Plain") {
                    Notifier.shared.notify(
                        NotifyOptions(title: "Marked as read", icon: .check, iconColor: Theme.primary, meta: "now"))
                }
                Button("Undo") {
                    Notifier.shared.notify(
                        NotifyOptions(
                            title: "Item deleted", icon: .trash, actions: [NotifyAction(label: "Undo", primary: true)]))
                }
                Button("Error") {
                    Notifier.shared.notify(
                        NotifyOptions(
                            title: "Could not save", description: "Could not connect to the server.",
                            detail: longError, meta: "now", actions: [NotifyAction(label: "Retry", primary: true)],
                            tone: .error))
                }
            }
            .buttonStyle(.kit(.secondary))
            NotificationCard(
                options: NotifyOptions(
                    title: "110 cards due", description: "Your daily review is waiting.", icon: .cards,
                    iconColor: Theme.primary, meta: "2m ago",
                    actions: [NotifyAction(label: "Later"), NotifyAction(label: "Start review", primary: true)]),
                onClose: {})
            NotificationCard(
                options: NotifyOptions(
                    title: "Could not save", description: "The server did not respond. Your edit is still here.",
                    meta: "now", tone: .error), onClose: {})
        }
    }
}

private struct EmptyDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Surface {
                EmptyState(title: "No flashcards yet", description: "Cards you add to items will collect here.")
                    .frame(maxWidth: .infinity, minHeight: 100)
            }
            Surface {
                EmptyState(title: "Item not found", description: "It may have been deleted on another device.") {
                    Button("Back to the list") {}.buttonStyle(.kit(.secondary))
                }
                .frame(maxWidth: .infinity, minHeight: 100)
            }
            NonIdealState(title: "Page not found", description: "The page you are looking for does not exist.") {
                Button("Back to your list") {}.buttonStyle(.kit(.primary))
            }
            NonIdealState(title: "Something went wrong", description: "Could not load items.", tone: .error, size: .sm)
            {
                Button("Retry") {}.buttonStyle(.kit(.secondary, .sm))
            }
        }
        .frame(maxWidth: 448)
    }
}

private struct SmallPartsDemo: View {
    @State private var title = "Two Ways To Do Dynamic Dispatch"
    @State private var search = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                Kbd("⌘")
                Kbd("K")
                Kbd("Space")
                ShortcutKeys("⌘⇧P")
            }
            Button(action: {}) {
                Text("Reveal")
                Kbd("Space", variant: .onPrimary)
            }.buttonStyle(.kit(.primary))
            HStack(spacing: 16) {
                TextLink(variant: .quiet, action: {}) {
                    Text("All 198")
                    Icon(.chevronRight, size: 12)
                }
                TextLink("Open item", variant: .quiet) {}
                TextLink("Start review", variant: .accent) {}
                TextLink("Underlined", action: {})
            }
            .textStyle(.small)
            EditableText(text: $title, placeholder: "Untitled")
                .textStyle(.heading, .semibold)
            SearchField(text: $search)
            ProgressLine()
            ProgressLine(value: 0.4)
            HStack(spacing: 12) {
                Surface(padding: .sm) { Text("Opaque").textStyle(.body) }
                Surface(kind: .frost, padding: .sm) { Text("Frost").textStyle(.body) }.onBackdrop()
            }
        }
        .frame(maxWidth: 384)
    }
}

extension Demo {
    static let base2: [Demo] = [
        Demo(
            "Menu",
            description:
                "The system glass menu: dropdown from a trigger, context menu on right-click or long press. Icon left, destructive last."
        ) {
            MenuDemo()
        },
        Demo(
            "Popover",
            description:
                "A quick confirm anchored to its trigger, the destructive confirmation, and a short form in an alert."
        ) {
            PopoverDemo()
        },
        Demo(
            "Notification",
            description:
                "The toast card: icon, title, meta, description (the rest behind Show more), text actions, close."
        ) {
            NotificationDemo()
        },
        Demo(
            "Empty state",
            description:
                "Empty, error and not-found share one block. Say what is missing, then the one thing to do about it."
        ) {
            EmptyDemo()
        },
        Demo(
            "Small parts",
            description:
                "Key caps, links, editable text, the search field, the quiet progress line, and the two surfaces."
        ) {
            SmallPartsDemo()
        },
    ]
}
