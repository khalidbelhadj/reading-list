import SwiftUI

private let sampleCard =
    "What does the MESI protocol's **E (Exclusive)** state guarantee?"
private let sampleBack =
    "The line is present only in this cache and matches memory, so it can be written without a bus transaction."

private let sampleNotes = """
    # Dynamic dispatch

    Two ways to do it, compared in **Logan Smith's** video:

    - An embedded vtable pointer, the C++ way
    - A fat pointer, the Rust way (`&dyn Trait`)

    - [x] Watch the video
    - [ ] Write the card

    $$
    \\text{cost} = \\frac{n_{\\text{calls}}}{2} \\cdot t_{\\text{load}} % per call
    $$

    ```card id=3f9a2c1e
    What does a trait object's vtable store besides method pointers?
    ---
    The size and alignment of the concrete type, and a drop pointer.
    ```

    > The trade-off is memory layout against call-site cost.

    ```rust
    fn call(x: &dyn Shape) -> f64 { x.area() }
    ```
    """

private struct ItemRowsDemo: View {
    @State private var starred = true
    @State private var read = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Quick actions on hover").textStyle(.small).foregroundStyle(Theme.mutedForeground)
                ItemRow(
                    title: "Algorithms behind Modern Storage Systems", domain: "queue.acm.org",
                    url: "https://queue.acm.org/detail.cfm?id=3220266", starred: starred, read: read, cardCount: 3,
                    hidesTrailing: true
                )
                .overlay(alignment: .trailing) {
                    RowQuickActions(
                        starred: starred, read: read, onOpen: {}, onStar: { starred.toggle() },
                        onRead: { read.toggle() }
                    )
                    .padding(.trailing, 4)
                }
            }
            ForEach(ItemRowDensity.allCases, id: \.self) { density in
                VStack(alignment: .leading, spacing: 2) {
                    Text(density.rawValue).textStyle(.small).foregroundStyle(Theme.mutedForeground)
                    ItemRow(
                        title: "FoundationDB: A Distributed Unbundled Transactional KeyValue Store",
                        domain: "foundationdb.org", url: "https://foundationdb.org/paper.pdf", starred: true,
                        cardCount: 4, meta: "2d ago", density: density,
                        sticky: "Stopped at section 4, the proof of serializability is the hard part")
                    ItemRow(
                        title: "Multicast and the Markets with Brian Nigito", domain: "youtube.com",
                        url: "https://www.youtube.com/watch?v=x1npPrzyKfs", meta: "1w ago", density: density,
                        selected: true, sticky: "Read before Thursday")
                    ItemRow(
                        title: "Sequential consistency (already read)", domain: "en.wikipedia.org",
                        url: "https://en.wikipedia.org/wiki/Sequential_consistency", read: true, meta: "3w ago",
                        density: density, sticky: "Sam recommended this")
                }
            }
        }
        .frame(maxWidth: 448)
    }
}

private struct SidebarRowsDemo: View {
    @State private var active = "list"

    var body: some View {
        VStack(spacing: 2) {
            SidebarRow(icon: .circlePlus, label: "New item")
            SidebarRow(icon: .cards, label: "Flashcards", count: 155, active: active == "cards") { active = "cards" }
            SidebarRow(icon: .list, label: "Reading list", count: 198, active: active == "list") { active = "list" }
        }
        .padding(8)
        .frame(maxWidth: 260)
        .frost()
        .onBackdrop()
    }
}

private struct ListRowsDemo: View {
    var body: some View {
        VStack(spacing: 2) {
            ListRow(title: "Linux Container Primitives: cgroups, namespaces, and more", meta: "13m ago") {
                Icon(.brandYoutube).foregroundStyle(Theme.destructive)
            } trailing: {
                Icon(.pinFilled, size: 12).foregroundStyle(Theme.mutedForeground)
            }
            ListRow(title: "How AWS's Firecracker virtual machines work", meta: "22m ago", selected: true) {
                Icon(.brandYoutube).foregroundStyle(Theme.destructive)
            }
            ListRow(title: "A systematic review of fuzzing", meta: "2d ago", muted: true) { Icon(.fileText) }
        }
        .frame(maxWidth: 448)
    }
}

private struct FaviconDemo: View {
    private let sites = [
        "https://www.youtube.com/watch?v=x1npPrzyKfs", "https://arxiv.org/abs/1908.01262",
        "https://github.com/google/brotli", "",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) { ForEach(sites, id: \.self) { Favicon(url: $0, size: 20) } }
            HStack(alignment: .top, spacing: 12) {
                ItemThumbnail(url: sites[0], title: "Linux Container Primitives")
                ItemThumbnail(url: sites[1], title: "A systematic review of fuzzing based on machine learning")
            }
        }
    }
}

private struct FlashcardDemo: View {
    @State private var revealed = false

    var body: some View {
        VStack(spacing: 16) {
            Flashcard(front: sampleCard, back: sampleBack, scale: .review, revealed: $revealed)
            Flashcard(front: sampleCard, back: sampleBack)
            Button(revealed ? "Hide" : "Reveal") { revealed.toggle() }.buttonStyle(.kit(.ghost, .sm))
            MarkdownView(text: sampleNotes)
        }
        .frame(maxWidth: 420)
    }
}

private struct ItemMenuDemo: View {
    @State private var starred = true
    @State private var read = false

    var body: some View {
        ItemRow(
            title: "\(Theme.isPhone ? "Long press" : "Right-click") this row", domain: "example.com",
            url: "https://example.com", starred: starred, read: read, density: Theme.isPhone ? .comfortable : .compact
        )
        .frame(maxWidth: 320)
        .contextMenu {
            ItemMenuItems(
                item: ItemMenuState(read: read, starred: starred, url: "https://example.com"),
                onToggleRead: { read.toggle() }, onToggleStar: { starred.toggle() })
        }
    }
}

private struct ListOptionsDemo: View {
    @State private var showRead = true
    @State private var groupBy = ListGroupBy.day
    @State private var sortBy = ListSortBy.createdDesc
    @State private var density = ItemRowDensity.compact

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ListViewOptions(showRead: $showRead, groupBy: $groupBy, sortBy: $sortBy, density: $density)
            Text(
                "\(showRead ? "showing read" : "hiding read"), \(groupBy.rawValue), \(sortBy.rawValue), \(density.rawValue)"
            )
            .textStyle(.micro)
            .foregroundStyle(Theme.mutedForeground)
        }
    }
}

private struct SwipeDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(
                [
                    SwipeKind.star(isStarred: false), .star(isStarred: true), .read(isRead: false), .read(isRead: true),
                    .delete,
                ],
                id: \.title
            ) { kind in
                HStack(spacing: 12) {
                    SwipeLabel(kind)
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(kind.tint, in: Theme.controlShape)
                    Text("tint").textStyle(.small).foregroundStyle(Theme.mutedForeground)
                }
            }
            Text("Use inside .swipeActions on a List row; the label and tint come from the kind.")
                .textStyle(.small).foregroundStyle(Theme.mutedForeground)
        }
    }
}

private struct ChipsDemo: View {
    @State private var expanded = false
    @State private var failedExpanded = true
    @State private var editingLink = false
    @State private var savedLink = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LinkPreview(
                url: "https://www.youtube.com/watch?v=x1npPrzyKfs", domain: "youtube.com", phase: .loading,
                expanded: $expanded, width: 448, onOpen: {}, onCopy: {})
            LinkPreview(
                url: "https://arxiv.org/abs/1908.01262", domain: "arxiv.org", phase: .failed,
                expanded: $failedExpanded, width: 448, onOpen: {}, onCopy: {})
            HStack(spacing: 8) {
                LinkField(editing: $editingLink, link: savedLink) { text in
                    guard text.isEmpty || text.contains(".") else { return false }
                    savedLink = text
                    return true
                }
                if !savedLink.isEmpty, !editingLink {
                    Text(savedLink).textStyle(.small).foregroundStyle(Theme.mutedForeground)
                }
            }
            ClipboardChip(domain: "example.com") {}
            HStack(spacing: 8) {
                StatusChip(icon: .starFilled, label: "Starred", tint: Theme.starred)
                StatusChip(icon: .check, label: "Read")
            }
        }
    }
}

private struct RatingDemo: View {
    @State private var revealed = true
    @State private var last: Rating?
    private let intervals: [Rating: String] = [.again: "10m", .hard: "1d", .good: "4d", .easy: "9d"]

    var body: some View {
        VStack(spacing: 16) {
            ReviewHeader(position: 8, total: 20, onClose: {})
            RatingBar(revealed: revealed, intervals: intervals, onSkip: { revealed.toggle() }, onRate: { last = $0 })
            Text(last.map { "Rated \($0.label)" } ?? "Tap a grade")
                .textStyle(.small).foregroundStyle(Theme.mutedForeground)
        }
        .frame(maxWidth: 448)
    }
}

private struct SoundsDemo: View {
    @State private var enabled = Sounds.shared.enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Field("Sounds", orientation: .horizontal) {
                KitSwitch(
                    isOn: Binding(
                        get: { enabled },
                        set: {
                            enabled = $0
                            Sounds.shared.enabled = $0
                        }))
            }
            SoundBoard(sounds: [
                SoundEntry(label: "Pasted", moment: "A url lands in the list") { Sounds.shared.itemCreated() },
                SoundEntry(label: "Reveal", moment: "The answer shows") { Sounds.shared.cardRevealed() },
                SoundEntry(label: "Again", moment: "Rated again") { Sounds.shared.cardRated(step: 0) },
                SoundEntry(label: "Good", moment: "Rated good") { Sounds.shared.cardRated(step: 2) },
                SoundEntry(label: "Easy", moment: "Rated easy") { Sounds.shared.cardRated(step: 3) },
                SoundEntry(label: "Finished", moment: "The queue is done") { Sounds.shared.queueFinished() },
                SoundEntry(label: "Star", moment: "Item starred") { Sounds.shared.itemStarred() },
                SoundEntry(label: "Delete", moment: "Item deleted") { Sounds.shared.itemDeleted() },
                SoundEntry(label: "Error", moment: "Something failed") { Sounds.shared.error() },
            ])
        }
        .frame(maxWidth: 448)
    }
}

extension Demo {
    static let app: [Demo] = [
        Demo(
            "Item row", section: .app,
            description:
                "Compact is one line, comfortable adds the domain, preview adds a thumbnail. Starred shows gold, read rows fade, card count at the right. A sticky sits under the title."
        ) { ItemRowsDemo() },
        Demo("Sidebar row", section: .app, description: "Navigation rows: icon, label, count. One active at a time.") {
            SidebarRowsDemo()
        },
        Demo("List row", section: .app, description: "The generic row: leading, title, meta, trailing.") {
            ListRowsDemo()
        },
        Demo(
            "Favicon", section: .app,
            description:
                "A site icon as served, nothing behind it; a file glyph when missing. And the preview thumbnail."
        ) { FaviconDemo() },
        Demo(
            "Flashcard", section: .app,
            description:
                "Front, hairline, back; reveal by tapping. Below, notes with a card block rendered as a card, not code."
        ) { FlashcardDemo() },
        Demo(
            "Item menu", section: .app,
            description: "The context menu for an item: open, copy and edit link, star, read, hide from review, delete."
        ) { ItemMenuDemo() },
        Demo(
            "List view options", section: .app,
            description: "Show read, group, sort, density: icon buttons on the Mac, one menu on iPhone."
        ) { ListOptionsDemo() },
        Demo(
            "Swipe labels", section: .app,
            description: "Label and tint for row swipe actions: star in gold, read, delete."
        ) { SwipeDemo() },
        Demo(
            "Chips", section: .app,
            description:
                "The link chip and status chips (starred, read) under an item title, the add link field for an item without one, and the clipboard offer in the capture sheet."
        ) { ChipsDemo() },
        Demo(
            "Rating bar", section: .app,
            description:
                "Review header with its thin progress line, and the grades with their next intervals (and keys on the Mac)."
        ) { RatingDemo() },
        Demo("Sound board", section: .app, description: "Every sound, to audition, with the on/off switch.") {
            SoundsDemo()
        },
    ]
}
