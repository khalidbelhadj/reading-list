import SwiftUI

/// What the preview's page area shows: the page's picture once it is taken.
public enum LinkPreviewPhase {
    case loading, ready(Image), failed
}

/// The link under an item's title. Collapsed, a pill: favicon, domain, and
/// an arrow that opens the page. Clicked, the pill grows into a small
/// browser window: the favicon and domain slide into its title bar and the
/// body is a still picture of the page. Hovering the picture offers Open and
/// Copy. The caller owns `expanded` and loads the picture.
public struct LinkPreview: View {
    let url: String
    let domain: String
    var storedFaviconURL: String?
    let phase: LinkPreviewPhase
    @Binding var expanded: Bool
    let onOpen: () -> Void
    let onCopy: () -> Void
    /// The pointer reached the pill: a chance to start taking the picture.
    var onIntent: () -> Void = {}
    @Namespace private var space
    @State private var hoveringPill = false
    @State private var hoveringPage = false

    public init(
        url: String, domain: String, storedFaviconURL: String? = nil, phase: LinkPreviewPhase,
        expanded: Binding<Bool>, onOpen: @escaping () -> Void, onCopy: @escaping () -> Void,
        onIntent: @escaping () -> Void = {}
    ) {
        self.url = url
        self.domain = domain
        self.storedFaviconURL = storedFaviconURL
        self.phase = phase
        _expanded = expanded
        self.onOpen = onOpen
        self.onCopy = onCopy
        self.onIntent = onIntent
    }

    /// The window opens a little slower than a control changes, so the eye can follow the pill.
    static let motion = Animation.smooth(duration: 0.42, extraBounce: 0.04)
    private static let pillHeight: CGFloat = Theme.isPhone ? 36 : 26

    public var body: some View {
        Group {
            if expanded { window } else { pill }
        }
        .animation(Self.motion, value: expanded)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Link, \(domain)")
    }

    private func setExpanded(_ value: Bool) {
        withAnimation(Self.motion) { expanded = value }
    }

    // MARK: Pill

    private var pill: some View {
        HStack(spacing: 6) {
            Button {
                onIntent()
                setExpanded(true)
            } label: {
                HStack(spacing: 6) {
                    favicon(size: Theme.isPhone ? 20 : 14)
                    domainText
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show a preview of \(domain)")
            .tooltip("Show a preview")
            RoundIconButton(
                icon: .externalLink, label: "Open in browser", size: Theme.isPhone ? 28 : 20, action: onOpen)
        }
        .padding(.leading, 10)
        .padding(.trailing, 3)
        .frame(height: Self.pillHeight)
        .background { frame(fill: Theme.fg(hoveringPill ? 0.1 : 0.06), radius: Self.pillHeight / 2) }
        .contentShape(Capsule())
        .onHover { hovering in
            hoveringPill = hovering
            if hovering { onIntent() }
        }
        .animation(Theme.stateMotion, value: hoveringPill)
        .contextMenu { linkMenu }
    }

    @ViewBuilder
    private var linkMenu: some View {
        Button(action: onOpen) { MenuLabel("Open in browser", .externalLink) }
        Button(action: onCopy) { MenuLabel("Copy link", .copy) }
    }

    // MARK: Window

    private var window: some View {
        VStack(spacing: 0) {
            titleBar
            page
                .clipShape(Theme.shape(8))
                .padding([.horizontal, .bottom], 5)
        }
        .frame(maxWidth: .infinity)
        .background { frame(fill: Theme.fg(0.06), radius: 13) }
        .contextMenu { linkMenu }
    }

    /// As a browser draws one: three quiet lights, then the site, then the window's own buttons.
    private var titleBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(Theme.fg(0.14)).frame(width: 8, height: 8) }
            }
            .padding(.trailing, 6)
            .transition(.opacity)
            favicon(size: 14)
            domainText
            Spacer(minLength: 8)
            RoundIconButton(icon: .copy, label: "Copy link", size: 24, action: onCopy)
            RoundIconButton(icon: .externalLink, label: "Open in browser", size: 24, action: onOpen)
            RoundIconButton(icon: .chevronUp, label: "Hide preview", size: 24) { setExpanded(false) }
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(height: 34)
        .contentShape(Rectangle())
        .onTapGesture { setExpanded(false) }
    }

    @ViewBuilder
    private var page: some View {
        // A desktop window's proportions, whatever the picture is doing.
        Button(action: onOpen) {
            Color.clear
                .aspectRatio(1.6, contentMode: .fit)
                .overlay { pageContent }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(domain) in the browser")
        .overlay(alignment: .bottomTrailing) { pageButtons }
        .onHover { hoveringPage = $0 }
        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
    }

    @ViewBuilder
    private var pageContent: some View {
        switch phase {
        case .ready(let image):
            image
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()
                .transition(.opacity)
        case .loading:
            LoadingPage()
        case .failed:
            ZStack {
                Theme.fg(0.04)
                Text("No preview for this page").textStyle(.small).foregroundStyle(Theme.mutedForeground)
            }
        }
    }

    /// Over the picture once the pointer is on it; always there where there is no pointer.
    private var pageButtons: some View {
        HStack(spacing: 6) {
            Button(action: onCopy) {
                Icon(.copy)
            }
            .buttonStyle(.kit(.glass, .iconMd))
            .accessibilityLabel("Copy link")
            .tooltip("Copy link")
            Button(action: onOpen) {
                Icon(.externalLink)
                Text("Open in browser")
            }
            .buttonStyle(.kit(.glassProminent, .md))
        }
        .padding(10)
        .opacity(hoveringPage || Theme.isPhone ? 1 : 0)
        .offset(y: hoveringPage || Theme.isPhone ? 0 : 4)
        .animation(Theme.stateMotion, value: hoveringPage)
    }

    // MARK: Shared pieces

    /// The pill's fill, which becomes the window's: one shape, growing.
    private func frame(fill: Color, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(fill)
            .matchedGeometryEffect(id: "frame", in: space)
    }

    private func favicon(size: CGFloat) -> some View {
        Favicon(url: url, storedFaviconURL: storedFaviconURL, size: size)
            .matchedGeometryEffect(id: "favicon", in: space)
    }

    private var domainText: some View {
        Text(domain)
            .textStyle(.small)
            .foregroundStyle(Theme.foreground)
            .lineLimit(1)
            .fixedSize()
            .matchedGeometryEffect(id: "domain", in: space)
    }
}

/// A small round icon button that answers the pointer: the glyph darkens
/// and a soft fill shows behind it.
private struct RoundIconButton: View {
    let icon: TablerIcon
    let label: String
    let size: CGFloat
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Icon(icon, size: size * 0.55)
                .foregroundStyle(hovering ? Theme.foreground : Theme.mutedForeground)
                .frame(width: size, height: size)
                .background(Theme.fg(hovering ? 0.08 : 0), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.stateMotion, value: hovering)
        .accessibilityLabel(label)
        .tooltip(label)
    }
}

/// The page area while the picture is taken: a quiet surface that breathes.
private struct LoadingPage: View {
    @State private var bright = false

    var body: some View {
        ZStack {
            Theme.fg(bright ? 0.07 : 0.035)
            Text("Loading preview").textStyle(.small).foregroundStyle(Theme.mutedForeground)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { bright = true }
        }
    }
}
