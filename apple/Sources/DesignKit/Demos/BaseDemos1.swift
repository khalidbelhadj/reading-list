import SwiftUI

private struct ButtonDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DemoRow(label: "Variants") {
                Button("Review 110") {}.buttonStyle(.kit(.primary))
                Button("Flip") {}.buttonStyle(.kit(.secondary))
                Button("Next") {}.buttonStyle(.kit(.ghost))
                Button("Delete") {}.buttonStyle(.kit(.destructive))
            }
            DemoRow(label: "Sizes") {
                Button("Small") {}.buttonStyle(.kit(.primary, .sm))
                Button("Medium") {}.buttonStyle(.kit(.primary, .md))
                Button("Large") {}.buttonStyle(.kit(.primary, .lg))
            }
            DemoRow(label: "With icon") {
                Button(action: {}) {
                    Icon(.plus)
                    Text("Add")
                }.buttonStyle(.kit(.primary))
                Button(action: {}) {
                    Text("Open")
                    Icon(.arrowRight)
                }.buttonStyle(.kit(.secondary))
                Button(action: {}) {
                    Icon(.trash)
                    Text("Remove")
                }.buttonStyle(.kit(.ghost))
            }
            DemoRow(label: "Icon only") {
                Button(action: {}) { Icon(.plus) }.buttonStyle(.kit(.ghost, .iconSm))
                Button(action: {}) { Icon(.plus) }.buttonStyle(.kit(.secondary, .iconMd))
                Button(action: {}) { Icon(.plus) }.buttonStyle(.kit(.primary, .iconLg))
            }
            DemoRow(label: "Glass") {
                HStack(spacing: 8) {
                    Button("Review 110") {}.buttonStyle(.kit(.glassProminent))
                    Button("Flip") {}.buttonStyle(.kit(.glass))
                    Button(action: {}) { Icon(.plus) }.buttonStyle(.kit(.glass, .iconMd))
                }
                .onBackdrop()
            }
            DemoRow(label: "Disabled") {
                Button("Review") {}.buttonStyle(.kit(.primary)).disabled(true)
                Button("Flip") {}.buttonStyle(.kit(.secondary)).disabled(true)
                Button("Next") {}.buttonStyle(.kit(.ghost)).disabled(true)
            }
        }
    }
}

private struct ButtonGroupDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ButtonGroup {
                Button("Review 110") {}.buttonStyle(.kit(.primary))
                Button(action: {}) { Icon(.chevronDown) }.buttonStyle(.kit(.primary, .iconMd))
            }
            ButtonGroup {
                Button(action: {}) { Icon(.layoutList) }.buttonStyle(.kit(.secondary, .iconMd))
                Button(action: {}) { Icon(.layoutRows) }.buttonStyle(.kit(.secondary, .iconMd))
            }
            ButtonGroup(glass: true) {
                Button(action: {}) { Icon(.layoutList) }.buttonStyle(.kit(.glass, .iconMd))
                Button(action: {}) { Icon(.layoutRows) }.buttonStyle(.kit(.glass, .iconMd))
                Button("Review 110") {}.buttonStyle(.kit(.glass))
            }
            .onBackdrop()
        }
    }
}

private struct BadgeDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Badge("New")
                Badge("Due", variant: .accent)
                Badge(variant: .accent) {
                    Icon(.clock)
                    Text("110 due")
                }
            }
            HStack(spacing: 8) {
                Badge("distributed systems", variant: .outline)
                Badge("rust", variant: .outline)
                Badge("Glass", variant: .glass).onBackdrop(padding: 8)
            }
        }
    }
}

private struct InputDemo: View {
    @State private var title = "Two Ways To Do Dynamic Dispatch"
    @State private var search = ""
    @State private var url = ""
    @State private var invalid = "not a url"
    @State private var readOnly = "Read only"
    @State private var back = "The size and alignment of the concrete type, and a drop pointer."

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Input(text: $title, placeholder: "Untitled")
            Input(text: $search, placeholder: "Search", leading: .icon(.search), trailing: .kbd("⌘K"))
            Input(text: $url, placeholder: "https://", leading: .icon(.link))
            Field("Invalid") { Input(text: $invalid, invalid: true) }
            Field("Disabled") { Input(text: $readOnly, disabled: true) }
            Field("Back") { Textarea(text: $back, placeholder: "The answer", rows: 3) }
            Input(text: $search, placeholder: "Search", leading: .icon(.search), glass: true).onBackdrop()
        }
        .frame(maxWidth: 384)
    }
}

private struct FieldDemo: View {
    @State private var title = "Two Ways To Do Dynamic Dispatch"
    @State private var bad = "not a url"
    @State private var newWindow = true
    @State private var suggestions = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Field("Title") { Input(text: $title) }
            Field("URL", hint: "Paste a link and the title fills itself in.") {
                Input(text: $title, placeholder: "https://")
            }
            Field("URL", error: "That does not look like a link.") { Input(text: $bad, invalid: true) }
            VStack(alignment: .leading, spacing: 8) {
                Field("Sounds", orientation: .horizontal) { KitSwitch(isOn: $newWindow) }
                Field("Suggestions", hint: "Not available yet", orientation: .horizontal) {
                    KitSwitch(isOn: $suggestions, disabled: true)
                }
            }
        }
        .frame(maxWidth: 384)
    }
}

private struct SelectDemo: View {
    @State private var sort: String? = "created-desc"
    @State private var group: String?
    @State private var fixed: String? = "a"
    @State private var density = "comfortable"
    @State private var theme = "system"
    @State private var checks = [true, false, true]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Field("Sort by") {
                Select(
                    selection: $sort,
                    items: [
                        SelectItem(value: "created-desc", label: "Newest first"),
                        SelectItem(value: "created-asc", label: "Oldest first"),
                    ])
            }
            Field("Group") {
                Select(
                    selection: $group, items: [SelectItem(value: "week", label: "By week")],
                    placeholder: "No grouping")
            }
            Field("Disabled") {
                Select(selection: $fixed, items: [SelectItem(value: "a", label: "Fixed")], disabled: true)
            }
            SegmentedControl(
                selection: $density,
                options: [
                    SegmentedOption(value: "compact", label: "Compact"),
                    SegmentedOption(value: "comfortable", label: "Comfortable"),
                ])
            SegmentedControl(
                selection: $theme,
                options: [
                    SegmentedOption(value: "system", label: "System"),
                    SegmentedOption(value: "light", label: "Light"),
                    SegmentedOption(value: "dark", label: "Dark", disabled: true),
                ])
            SegmentedControl(
                selection: $theme,
                options: [
                    SegmentedOption(value: "system", label: "System"),
                    SegmentedOption(value: "light", label: "Light"),
                    SegmentedOption(value: "dark", label: "Dark"),
                ], glass: true
            ).onBackdrop()
            HStack(spacing: 16) {
                ForEach(checks.indices, id: \.self) { index in
                    Checkbox(isOn: $checks[index])
                }
                Checkbox(isOn: .constant(false), disabled: true)
            }
        }
        .frame(maxWidth: 384)
    }
}

extension Demo {
    static let base1: [Demo] = [
        Demo(
            "Button",
            description:
                "Primary carries the accent and appears once per view. Secondary and ghost are the quiet tiers; destructive is for delete confirmations only."
        ) { ButtonDemo() },
        Demo("Button group", description: "Buttons that act as one control. Glass makes the group one floating shape.")
        {
            ButtonGroupDemo()
        },
        Demo("Badge", description: "Neutral for state, accent for the one state that matters now, outline for tags.") {
            BadgeDemo()
        },
        Demo(
            "Input",
            description:
                "A quiet fill at rest, the caret as the focus ring. Slots hold an icon, a key cap or a unit. Also Textarea."
        ) {
            InputDemo()
        },
        Demo("Field", description: "Label, control, hint or error. Horizontal for settings rows.") { FieldDemo() },
        Demo(
            "Select",
            description: "One of many in a popup, one of few in full (segmented), several of a set (checkbox)."
        ) {
            SelectDemo()
        },
    ]
}
