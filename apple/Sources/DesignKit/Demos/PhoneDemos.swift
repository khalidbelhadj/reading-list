import SwiftUI

private let deckCards: [(String, String)] = [
    (
        "What does the MESI protocol's **E (Exclusive)** state guarantee?",
        "The line is present only in this cache and matches memory."
    ),
    ("What does FTS5 stand for?", "Full-text search, version 5: the SQLite extension."),
    ("Why does Rust need `dyn` for trait objects?", "The concrete type is erased, so calls go through a vtable."),
    ("What is a fat pointer?", "A pointer plus metadata: a vtable or a length."),
]

private let deckIntervals: [Rating: String] = [.again: "10m", .hard: "1d", .good: "4d", .easy: "9d"]

/// Tap the card, then drag it right, left, up or down.
/// The gesture lives here only; in the app it is Features'.
private struct SwipeCardDemo: View {
    @State private var index = 0
    @State private var revealed = false
    @State private var drag = CGSize.zero

    private var preview: RatingPreview? {
        guard revealed, let rating = SwipeCard.rating(for: drag) else { return nil }
        return RatingPreview(rating: rating, interval: deckIntervals[rating])
    }

    var body: some View {
        VStack(spacing: 20) {
            SwipeCard(
                front: deckCards[index].0, back: deckCards[index].1, isRevealed: revealed, dragOffset: drag,
                preview: preview
            )
            .background { CardSwipeLabel(preview: preview, dragOffset: drag) }
            .onTapGesture { withAnimation(Theme.layoutMotion) { revealed = true } }
            .gesture(
                DragGesture()
                    .onChanged { drag = revealed ? $0.translation : SwipeCard.rubberBand($0.translation) }
                    .onEnded { _ in
                        if let preview {
                            rate(preview.rating)
                        } else {
                            withAnimation(.spring(duration: 0.3, bounce: 0.15)) { drag = .zero }
                        }
                    }
            )
            .frame(height: 220)
            RatingBar(intervals: deckIntervals, highlighted: preview?.rating, onRate: rate)
        }
        .frame(maxWidth: 420)
    }

    private func rate(_ rating: Rating) {
        drag = .zero
        revealed = false
        index = (index + 1) % deckCards.count
    }
}

private struct SwipeStatesDemo: View {
    private let states: [(CGSize, Rating)] = [
        (CGSize(width: 110, height: 6), .good), (CGSize(width: -110, height: 0), .again),
        (CGSize(width: 0, height: -60), .easy),
    ]

    var body: some View {
        VStack(spacing: 60) {
            ForEach(states, id: \.1) { offset, rating in
                let preview = RatingPreview(rating: rating, interval: deckIntervals[rating])
                SwipeCard(
                    front: deckCards[0].0, back: deckCards[0].1, isRevealed: true, dragOffset: offset, preview: preview
                )
                .background { CardSwipeLabel(preview: preview, dragOffset: offset) }
            }
        }
        .frame(maxWidth: 420)
    }
}

private struct GlassButtonsDemo: View {
    @State private var search = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 12) {
                GlassIconButton(.layoutSidebar, label: "Menu") {}
                GlassIconButton(.pencil, label: "Compose") {}
                GlassIconButton(.plus, label: "New", prominent: true) {}
                Menu {
                    ItemMenuItems(item: ItemMenuState(url: "https://example.com"))
                } label: {
                    RoundGlassLabel(.dots)
                }
                .buttonStyle(.plain)
            }
            .onBackdrop()
            BottomBar {
                GlassIconButton(.settings, label: "Settings") {}
            } center: {
                SearchField(text: $search)
            } trailing: {
                GlassIconButton(.plus, label: "New item", prominent: true) {}
            }
            .onBackdrop(padding: 0)
        }
        .frame(maxWidth: 420)
    }
}

private struct HeadersDemo: View {
    @State private var starred = true
    @State private var recent = true

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            LargeTitle("Reading List")
            SidebarRow(icon: .cards, label: "Flashcards", count: 110)
            CollapsibleSectionHeader(
                "Starred", icon: .starFilled, iconTint: Theme.starred, count: 3, expanded: $starred)
            if starred {
                PlainRow("FoundationDB: A Distributed Unbundled Transactional KeyValue Store")
                PlainRow("Two Ways To Do Dynamic Dispatch", subtitle: "a vtable pointer, the C++ way")
            }
            CollapsibleSectionHeader("Recent", expanded: $recent)
            if recent {
                PlainRow("Multicast and the Markets with Brian Nigito", selected: true)
                PlainRow("Sequential consistency")
            }
        }
        .frame(maxWidth: 420)
    }
}

private struct HapticsDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rare on purpose: each fires only on iPhone.")
                .textStyle(.small).foregroundStyle(Theme.mutedForeground)
            ForEach(HapticsDemo.moments, id: \.0) { moment in
                Button(moment.0, action: moment.1).buttonStyle(.kit(.secondary, .sm))
            }
        }
    }

    static let moments: [(String, @MainActor () -> Void)] = [
        ("Reveal", { Haptics.flip() }), ("Threshold tick", { Haptics.thresholdTick() }),
        ("Rated Again", { Haptics.rated(.again) }), ("Rated Good", { Haptics.rated(.good) }),
        ("Rated Easy", { Haptics.rated(.easy) }), ("Finished", { Haptics.finished() }),
        ("Card made", { Haptics.cardMade() }), ("Saved", { Haptics.saved() }),
        ("Toggled", { Haptics.toggled() }), ("Destructive", { Haptics.destructive() }),
    ]
}

extension Demo {
    static let phone: [Demo] = [
        Demo(
            "Review card", section: .iPhone,
            description:
                "The review card, as tall as its text: the answer unfolds under the question, then a drag rates it. Try it: tap, then drag."
        ) { SwipeCardDemo() },
        Demo(
            "Review states", section: .iPhone,
            description: "Mid-drag toward Good, Again and Easy."
        ) { SwipeStatesDemo() },
        Demo(
            "Round glass buttons", section: .iPhone,
            description:
                "48pt glass circles, a filled accent one for the primary action, and the bottom bar with settings, search and New."
        ) { GlassButtonsDemo() },
        Demo(
            "Headers and rows", section: .iPhone,
            description: "Large title, collapsible section headers and plain text rows with generous height."
        ) { HeadersDemo() },
        Demo("Haptics", section: .iPhone, description: "The whole vocabulary, one button each. No-ops on the Mac.") {
            HapticsDemo()
        },
    ]
}
