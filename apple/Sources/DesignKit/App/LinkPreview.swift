import SwiftUI

/// What the preview's page area shows: the page's picture once it is taken.
public enum LinkPreviewPhase {
    case loading, ready(Image), failed
}

/// The link under an item's title. Collapsed, a pill: click it and the page
/// opens in the browser; hover it and a chevron offers the preview.
/// Expanded, the same shape unfolds into a small window: the favicon and
/// domain stay in its top row, the chevron folds it back, and below them is
/// a still picture of the page with Open in browser on it. It is one view
/// throughout, so the window grows rather than being swapped in. The caller
/// owns `expanded`, says how wide the window may grow (`width`, its column)
/// and loads the picture.
public struct LinkPreview: View {
    let url: String
    let domain: String
    var storedFaviconURL: String?
    let phase: LinkPreviewPhase
    @Binding var expanded: Bool
    let onOpen: () -> Void
    let onCopy: () -> Void
    /// A preview is or may soon be wanted: a chance to start taking the picture.
    var onIntent: () -> Void = {}
    /// The width the window takes when open: the column it sits in.
    let width: CGFloat
    @State private var hovering = false
    /// The pill's or the window's own size.
    @State private var size = CGSize.zero

    public init(
        url: String, domain: String, storedFaviconURL: String? = nil, phase: LinkPreviewPhase,
        expanded: Binding<Bool>, width: CGFloat, onOpen: @escaping () -> Void, onCopy: @escaping () -> Void,
        onIntent: @escaping () -> Void = {}
    ) {
        self.width = width
        self.url = url
        self.domain = domain
        self.storedFaviconURL = storedFaviconURL
        self.phase = phase
        _expanded = expanded
        self.onOpen = onOpen
        self.onCopy = onCopy
        self.onIntent = onIntent
    }

    /// The window opens a little slower than a control changes, so the eye can follow it.
    public static let motion = Animation.smooth(duration: 0.42, extraBounce: 0.02)
    // On iPhone a thumb, not a pointer: 44pt rows, Apple's comfortable minimum.
    private static let pillHeight: CGFloat = Theme.isPhone ? 44 : 26
    private static let barHeight: CGFloat = Theme.isPhone ? 44 : 34
    private static let inset: CGFloat = Theme.isPhone ? 6 : 5
    private static let faviconSize: CGFloat = Theme.isPhone ? 20 : 14
    private static let chevronSize: CGFloat = Theme.isPhone ? 32 : 22
    /// A desktop window's proportions, whatever the picture is doing.
    private static let pageAspect: CGFloat = 1.6

    private var pageWidth: CGFloat { max(width - Self.inset * 2, 0) }
    private var pageHeight: CGFloat { pageWidth / Self.pageAspect }
    private var radius: CGFloat { expanded ? (Theme.isPhone ? 16 : 13) : Self.pillHeight / 2 }
    /// The chevron shows on hover (always on iPhone, which has none) and while open.
    private var showsChevron: Bool { expanded || hovering || Theme.isPhone }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topRow
            // The picture keeps its full size; a frame growing from nothing reveals it, so the
            // window unfolds instead of the picture popping in. Closed, it takes no room.
            page
                .frame(
                    width: expanded ? pageWidth : 0, height: expanded ? pageHeight : 0, alignment: .topLeading
                )
                .clipShape(Theme.shape(8))
                .opacity(expanded ? 1 : 0)
                .allowsHitTesting(expanded)
                .padding(.horizontal, Self.inset)
                .padding(.bottom, expanded ? Self.inset : 0)
        }
        .frame(width: expanded && width > 0 ? width : nil, alignment: .leading)
        .background(
            Theme.fg(hovering && !expanded ? 0.1 : 0.06),
            in: RoundedRectangle(cornerRadius: radius, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            size = $0
        }
        // The folded picture still reaches past the pill, unseen, and a plain onHover counts it.
        .onContinuousHover { phase in
            var inside = false
            if case .active(let point) = phase { inside = CGRect(origin: .zero, size: size).contains(point) }
            guard inside != hovering else { return }
            hovering = inside
            if inside { onIntent() }
        }
        .contextMenu { linkMenu }
        .animation(Theme.stateMotion, value: hovering)
        .animation(Self.motion, value: expanded)
        .task(id: url) { if expanded { onIntent() } }
        .onChange(of: expanded) { _, open in if open { onIntent() } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Link, \(domain)")
    }

    /// The pill's content, and the window's top row: the link itself, then the chevron.
    private var topRow: some View {
        HStack(spacing: 4) {
            Button(action: onOpen) {
                HStack(spacing: Theme.isPhone ? 8 : 6) {
                    Favicon(url: url, storedFaviconURL: storedFaviconURL, size: Self.faviconSize)
                    Text(domain)
                        .textStyle(Theme.isPhone ? .body : .small)
                        .foregroundStyle(Theme.foreground)
                        .lineLimit(1)
                        .fixedSize()
                    if !expanded {
                        Icon(.externalLink, size: Theme.isPhone ? 16 : 12)
                            .foregroundStyle(hovering ? Theme.foreground : Theme.mutedForeground)
                            .transition(.opacity)
                    }
                }
                .frame(height: rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(domain) in the browser")
            .tooltip("Open in browser")
            if expanded { Spacer(minLength: 8) }
            if showsChevron {
                RoundIconButton(
                    icon: expanded ? .chevronUp : .chevronDown, label: expanded ? "Hide preview" : "Show preview",
                    size: Self.chevronSize
                ) {
                    // Explicit: the item header is hosted inside the notes editor, which replaces it on
                    // every change, so only a transaction carries the motion through (not .animation).
                    withAnimation(Self.motion) { expanded.toggle() }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .padding(.leading, Theme.isPhone ? 14 : (expanded ? 12 : 10))
        .padding(.trailing, showsChevron ? (expanded ? 6 : (Theme.isPhone ? 6 : 2)) : 10)
        .frame(height: rowHeight)
    }

    private var rowHeight: CGFloat { expanded ? Self.barHeight : Self.pillHeight }

    @ViewBuilder
    private var linkMenu: some View {
        Button(action: onOpen) { MenuLabel("Open in browser", .externalLink) }
        Button(action: onCopy) { MenuLabel("Copy link", .copy) }
    }

    /// The picture, at its full height whatever the window's: the window's frame clips it as it opens.
    private var page: some View {
        Button(action: onOpen) {
            pageContent
                .frame(width: pageWidth, height: pageHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Picture of \(domain)")
        .overlay(alignment: .bottomTrailing) {
            Button(action: onOpen) {
                Icon(.externalLink)
                Text(URL(string: url).map(isYouTubeLink) == true ? "Open in YouTube" : "Open in browser")
            }
            .buttonStyle(.kit(.glassProminent, .md))
            .padding(10)
        }
        .fixedSize()
    }

    @ViewBuilder
    private var pageContent: some View {
        switch phase {
        case .ready(let image):
            FadingInPicture(image: image)
        case .loading:
            ZStack {
                Theme.fg(0.04)
                Text("Loading preview").textStyle(.small).foregroundStyle(Theme.mutedForeground)
            }
        case .failed:
            ZStack {
                Theme.fg(0.04)
                Text("No preview for this page").textStyle(.small).foregroundStyle(Theme.mutedForeground)
            }
        }
    }
}

/// The page's picture, fading in over the quiet surface when it arrives.
/// The fade runs from the picture's own appearance, so it plays however the
/// picture came (taken now or read from disk) and inside the notes editor,
/// which hosts the item header outside SwiftUI's transactions.
private struct FadingInPicture: View {
    let image: Image
    @State private var shown = false

    var body: some View {
        ZStack {
            Theme.fg(0.04)
            image
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()
                .opacity(shown ? 1 : 0)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.35)) { shown = true } }
    }
}
