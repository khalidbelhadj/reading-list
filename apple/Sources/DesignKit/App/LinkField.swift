import SwiftUI

/// Adding or changing an item's link in place, under its title. At rest, for
/// an item with no link, a quiet "Add link" chip; while `editing`, the same
/// capsule grows into a field. The link icon turns into the site's favicon
/// as soon as the text reads as a link. Return saves, Escape gives up, and
/// leaving the field saves a good link, closes when nothing changed, and
/// otherwise stays open, marked.
/// `onSave` answers false when the text is not a link, and the field stays
/// open, marked.
public struct LinkField: View {
    @Binding var editing: Bool
    let link: String
    let onSave: (String) -> Bool
    @State private var text = ""
    @State private var invalid = false
    @State private var hovering = false
    /// The link the favicon is for: what was typed, once it reads as a link
    /// and typing has paused, so the icon is not fetched for every letter.
    @State private var faviconLink: String?
    /// The chip's own width, so growing into the field animates between two
    /// numbers (a frame going from no limit to a limit just jumps).
    @State private var chipWidth: CGFloat?
    @FocusState private var focused: Bool

    public init(editing: Binding<Bool>, link: String, onSave: @escaping (String) -> Bool) {
        _editing = editing
        self.link = link
        self.onSave = onSave
    }

    private static let fieldWidth: CGFloat = 360
    /// "Add link" and the field's placeholder sit in the same spot: the old
    /// text leaves quickly before the new one fades in, so they never overlap.
    private static let swap = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.1)),
        removal: .opacity.animation(.easeOut(duration: 0.08)))

    public var body: some View {
        HStack(spacing: ChipMetrics.spacing) {
            leadingIcon
            if editing {
                field.transition(Self.swap)
            } else {
                Text("Add link").textStyle(ChipMetrics.text).lineLimit(1).transition(Self.swap)
            }
        }
        .foregroundStyle(Theme.mutedForeground)
        .padding(.horizontal, ChipMetrics.inset)
        .frame(height: ChipMetrics.height)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            if !editing { chipWidth = $0 }
        }
        .frame(maxWidth: editing ? Self.fieldWidth : (chipWidth ?? Self.fieldWidth), alignment: .leading)
        .background(Theme.fg(editing ? 0.06 : (hovering ? 0.08 : 0.04)), in: Capsule())
        .overlay(invalid ? Capsule().strokeBorder(Theme.destructive.opacity(0.4), lineWidth: 1.5) : nil)
        .contentShape(Capsule())
        .onTapGesture { if !editing { editing = true } }
        .onHover { hovering = $0 }
        // One capsule throughout, so the chip grows into the field rather than being swapped for it.
        .animation(LinkPreview.motion, value: editing)
        .animation(.easeOut(duration: 0.15), value: faviconLink)
        .accessibilityElement(children: editing ? .contain : .combine)
        .accessibilityAddTraits(editing ? [] : .isButton)
        .accessibilityIdentifier(editing ? "item-link-field" : "item-add-link")
    }

    @ViewBuilder
    private var leadingIcon: some View {
        if editing, let faviconLink {
            Favicon(url: faviconLink, size: ChipMetrics.iconSize).transition(.opacity)
        } else {
            Icon(.link, size: ChipMetrics.iconSize).transition(.opacity)
        }
    }

    private var field: some View {
        TextField(text: $text, prompt: Text("Paste or type a link").foregroundStyle(Theme.mutedForeground)) {
            Text("Link")
        }
        .textFieldStyle(.plain)
        .textStyle(ChipMetrics.text)
        .foregroundStyle(Theme.foreground)
        .focusEffectDisabled()
        .focused($focused)
        #if os(iOS)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
        #endif
        .onSubmit { save() }
        #if os(macOS)
            .onExitCommand { close() }
        #endif
        .onChange(of: text) { invalid = false }
        .task(id: text) {
            guard faviconLink != Self.faviconLink(for: text) else { return }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            faviconLink = Self.faviconLink(for: text)
        }
        .onChange(of: focused) { _, isFocused in
            // Clicking away saves a good link and leaves the rest as it was. Text that is
            // not a link stays in the field, marked, rather than vanishing.
            guard !isFocused, editing else { return }
            if text == Self.readable(link) {
                close()
            } else if onSave(text) {
                editing = false
            } else {
                invalid = true
            }
        }
        .onAppear {
            text = Self.readable(link)
            faviconLink = Self.faviconLink(for: link)
            // The field is not in the window yet on appear; take focus a beat later.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(60))
                focused = true
            }
        }
    }

    /// The link as a person reads it: "Hindley–Milner", not "Hindley%E2%80%93Milner".
    private static func readable(_ link: String) -> String {
        link.removingPercentEncoding ?? link
    }

    private static func faviconLink(for text: String) -> String? {
        LinkText.url(from: text)?.absoluteString
    }

    private func save() {
        if onSave(text) {
            editing = false
        } else {
            invalid = true
            focused = true
        }
    }

    private func close() {
        invalid = false
        editing = false
    }
}
