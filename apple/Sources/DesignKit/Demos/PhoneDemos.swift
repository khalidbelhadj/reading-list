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

/// Drag the card to try it: tap to flip, then drag right, left, up or down.
/// The gesture lives here only; in the app it is Features'.
private struct ReviewDeckDemo: View {
    @State private var index = 0
    @State private var flip = 0.0
    @State private var drag = CGSize.zero
    @State private var lastTick: Rating?
    @State private var thrown: Rating?

    private var revealed: Bool { flip > 0.5 }
    private var preview: RatingPreview? {
        guard revealed, let rating = ReviewDeckCard.rating(for: drag) else { return nil }
        return RatingPreview(rating: rating, interval: deckIntervals[rating])
    }

    var body: some View {
        VStack(spacing: 20) {
            ReviewHeader(position: index + 1, total: deckCards.count)
            ReviewDeck(behind: min(2, deckCards.count - index - 1)) {
                ReviewDeckCard(
                    front: deckCards[index % deckCards.count].0, back: deckCards[index % deckCards.count].1,
                    itemTitle: "Computation Structures, lecture 21", flipProgress: flip, dragOffset: drag,
                    ratingPreview: preview
                )
                .onTapGesture(perform: toggleFlip)
                .gesture(dragGesture)
            }
            .frame(height: 340)
            RatingBar(revealed: revealed, intervals: deckIntervals, onSkip: advance) { rate($0) }
            Text(thrown.map { "Rated \($0.label)" } ?? "Tap to flip, then drag to rate")
                .textStyle(.small).foregroundStyle(Theme.mutedForeground)
        }
        .frame(maxWidth: 420)
        .onAppear { Haptics.prepare() }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                drag = revealed ? value.translation : ReviewDeckCard.rubberBand(value.translation)
                let rating = preview?.rating
                if rating != lastTick, rating != nil { Haptics.thresholdTick() }
                lastTick = rating
            }
            .onEnded { _ in
                if let rating = preview?.rating {
                    rate(rating)
                } else {
                    withAnimation(.spring(duration: 0.3, bounce: 0.15)) { drag = .zero }
                }
                lastTick = nil
            }
    }

    private func toggleFlip() {
        Haptics.flip()
        Sounds.shared.cardRevealed()
        withAnimation(.spring(duration: 0.3, bounce: 0)) { flip = flip > 0.5 ? 0 : 1 }
    }

    private func rate(_ rating: Rating) {
        Haptics.rated(rating)
        thrown = rating
        let away = CGSize(width: drag.width * 6, height: drag.height * 6)
        let direction = ReviewDeckCard.target(for: rating)
        withAnimation(.easeIn(duration: 0.22)) { drag = direction == .zero ? away : direction }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(230))
            advance()
        }
    }

    private func advance() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            drag = .zero
            flip = 0
            index = (index + 1) % deckCards.count
        }
    }
}

extension ReviewDeckCard {
    /// Where a rated card is thrown to.
    static func target(for rating: Rating) -> CGSize {
        switch rating {
        case .good: CGSize(width: 600, height: 0)
        case .again: CGSize(width: -600, height: 0)
        case .easy: CGSize(width: 0, height: -700)
        case .hard: CGSize(width: 0, height: 700)
        }
    }
}

private struct ReviewStatesDemo: View {
    var body: some View {
        VStack(spacing: 28) {
            ForEach(
                [
                    (CGSize.zero, nil, false),
                    (CGSize(width: 90, height: 6), RatingPreview(rating: .good, interval: "4d"), true),
                    (CGSize(width: -70, height: 0), RatingPreview(rating: .again, interval: "10m"), true),
                ], id: \.0.width
            ) { state in
                ReviewDeck(behind: 2) {
                    ReviewDeckCard(
                        front: deckCards[0].0, back: deckCards[0].1, itemTitle: "Computation Structures",
                        isRevealed: state.2, dragOffset: state.0, ratingPreview: state.1)
                }
                .frame(height: 220)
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
        ("Flip", { Haptics.flip() }), ("Threshold tick", { Haptics.thresholdTick() }),
        ("Rated Again", { Haptics.rated(.again) }), ("Rated Good", { Haptics.rated(.good) }),
        ("Rated Easy", { Haptics.rated(.easy) }), ("Finished", { Haptics.finished() }),
        ("Card made", { Haptics.cardMade() }), ("Saved", { Haptics.saved() }),
        ("Toggled", { Haptics.toggled() }), ("Destructive", { Haptics.destructive() }),
    ]
}

extension Demo {
    static let phone: [Demo] = [
        Demo(
            "Review deck", section: .iPhone,
            description:
                "The review stack: top card, two peeking beneath, 3D flip on tap, tilt and tint while dragging after the reveal. Try it: tap, then drag."
        ) { ReviewDeckDemo() },
        Demo(
            "Review states", section: .iPhone,
            description: "The deck at rest, and mid-drag toward Good and toward Again."
        ) { ReviewStatesDemo() },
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
