import DesignKit
import NoteEditor
import ReadingCore
import SwiftUI

/// One item: its title (edited in place), the link as a chip, the notes
/// editor, and the items that link here. Notes are saved to the library a
/// moment after typing stops, and when the view goes away.
struct ItemView: View {
    let model: AppModel
    let itemId: String
    /// Opened from a review, around one of its cards: finds the card's block.
    let cardAnchor: NoteCardAnchor?
    /// On the way back to the review: what was typed is saved now, for the card to show.
    let isLeaving: Bool
    @State private var title: String
    @State private var notes: String
    /// The notes as the library had them last. Only what was typed here since is saved: the same
    /// item can be open in another window, and its text must not be written over with an older copy.
    @State private var savedNotes: String
    @State private var saveTask: Task<Void, Never>?
    /// A new item opens with the caret in its title or its notes.
    @State private var focusesTitle: Bool
    @State private var notesFocusToken: Int
    /// iPhone: the notes have scrolled under the top bar, and so has the title.
    @State private var isScrolled = false
    @State private var isTitleInBar = false
    @State private var titleHeight: CGFloat = 0
    /// The header column's width, which the link preview grows to.
    @State private var headerWidth: CGFloat = 0
    /// Mac: how far the large title has passed under the title bar, 0 to 1.
    /// The bar's title follows it frame by frame rather than on a timer.
    /// Mac: the title bar shows its glass and the small title. Only once the large title
    /// reaches the window's top edge, so the bar never blurs a title it does not also show.
    @State private var isBarShown = false
    @Environment(\.scenePhase) private var scenePhase

    init(model: AppModel, itemId: String, cardAnchor: NoteCardAnchor? = nil, isLeaving: Bool = false) {
        self.model = model
        self.itemId = itemId
        self.cardAnchor = cardAnchor
        self.isLeaving = isLeaving
        let item = model.item(itemId)
        _title = State(initialValue: item?.title ?? "")
        _notes = State(initialValue: item?.notes ?? "")
        _savedNotes = State(initialValue: item?.notes ?? "")
        let pending = model.pendingFocus?.itemId == itemId ? model.pendingFocus?.field : nil
        _focusesTitle = State(initialValue: pending == .title)
        _notesFocusToken = State(initialValue: pending == .notes ? 1 : 0)
    }

    private var item: Item? { model.item(itemId) }

    var body: some View {
        if let item {
            content(item)
        } else {
            // Deleted elsewhere: move on (back where you were, else the latest
            // item) rather than show a dead end.
            Theme.background
                .onAppear { model.itemVanished(itemId) }
        }
    }

    private func content(_ item: Item) -> some View {
        // The stack keeps to the safe area while the notes in it run past, so what is laid over it
        // starts below the title bar.
        VStack(alignment: .leading, spacing: 0) {
            NoteEditorView(
                text: $notes, placeholder: "Write notes", onUploadImage: nil,
                reveal: model.reveal, contentInset: ReadingColumn.gutter,
                focusToken: notesFocusToken,
                header: AnyView(scrollingHeader(item)),
                onScroll: { scrolled(to: $0) }, cardAnchor: cardAnchor, onEscape: { model.leaveNotes() },
                itemLinks: model.noteLinks(from: itemId)
            )
            #if os(macOS)
                // Under the title bar, so the notes blur away beneath its glass as they scroll.
                // The scroll view insets its content by the bar's height, so at rest nothing is under it.
                .ignoresSafeArea(.container, edges: .top)
            #endif
            #if os(iOS)
                // The notes run to the screen's bottom edge; the editor keeps the last line clear.
                .ignoresSafeArea(.container, edges: .bottom)
            #endif
        }
        #if os(iOS)
            .frame(maxWidth: 760)
        #endif
        .frame(maxWidth: .infinity)
        // The iPhone floats its own bar; the Mac's title bar draws its own glass edge.
        // In a review's notes it would come and go in one step, so there the edge is ours.
        .overlay(alignment: .top) {
            if Theme.isPhone {
                topBar(item)
            } else if cardAnchor != nil {
                ScrollEdgeFade(height: Self.macTitleBarHeight + 20)
                    .ignoresSafeArea(.container, edges: .top)
                    .allowsHitTesting(false)
            }
        }
        #if os(macOS)
            // The small title is the window's own, as on every page: it shortens to fit. A toolbar
            // item never does, and a wide one sent the buttons beside it into the system's "»" menu.
            // In a review's notes the review's own bar has it.
            .navigationTitle(
                isBarShown && cardAnchor == nil ? (title.isEmpty ? item.displayTitle : title) : ""
            )
            // Clear until the large title reaches the window's top: the title scrolls up
            // through the bar as text, then the glass and the small title take over together.
            .toolbarBackgroundVisibility(isBarShown ? .visible : .hidden, for: .windowToolbar)
        #endif
        .pageBackground()
        .onAppear { if model.pendingFocus?.itemId == itemId { model.pendingFocus = nil } }
        .onChange(of: notes) { if notes != savedNotes { scheduleSave() } }
        .onChange(of: item.notes) { _, stored in
            guard saveTask == nil, let stored, stored != notes else { return }
            savedNotes = stored
            notes = stored
        }
        .onChange(of: item.title) { _, stored in if stored != title { title = stored } }
        .onChange(of: isLeaving) { if isLeaving { flush() } }
        .onChange(of: scenePhase) { if scenePhase != .active { flush() } }
        .onDisappear {
            flush()
            if model.editingLinkId == itemId { model.editingLinkId = nil }
        }
    }

    /// Room for the glass buttons the iPhone shell floats over the top corners.
    private var topInset: CGFloat { Theme.isPhone ? 72 : 32 }

    /// The title and link scroll away with the notes, making room for them,
    /// and the title settles into the bar: between the top buttons on iPhone,
    /// in the title bar on the Mac.
    private func scrollingHeader(_ item: Item) -> some View {
        header(item)
            .readingColumn()
            .padding(.top, topInset)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.background)
    }

    /// Where the bar ends, measured from the top of the item view: the iPhone's
    /// buttons float over the page, the Mac's title bar sits above it.
    private static let barBottom: CGFloat = Theme.isPhone ? 4 + Theme.roundButtonSize : 0
    /// The Mac window's title bar, which the notes scroll under.
    private static let macTitleBarHeight: CGFloat = 52

    private func scrolled(to offset: CGFloat) {
        #if os(macOS)
            // The offset counts from the first line below the title bar. The large title rises
            // through the clear bar as text; once all of it has left the window, the glass and
            // the small title arrive together, so the glass never blurs the title.
            let shown = offset >= Self.macTitleBarHeight + topInset + titleHeight
            if shown != isBarShown { withAnimation(.easeOut(duration: 0.2)) { isBarShown = shown } }
        #endif
        let scrolled = offset > 4
        let titleInBar = offset > topInset + titleHeight - Self.barBottom
        guard scrolled != isScrolled || titleInBar != isTitleInBar else { return }
        withAnimation(.smooth(duration: 0.28)) {
            isScrolled = scrolled
            isTitleInBar = titleInBar
        }
    }

    /// The title, with its favicon, settles between the top buttons once the
    /// large one has scrolled away. Under the bar, notes blur and fade into
    /// the page, as they do under the system's bars.
    private func topBar(_ item: Item) -> some View {
        ZStack(alignment: .top) {
            ScrollEdgeFade(height: Self.windowTopInset + Self.barBottom + 20)
                .padding(.top, -Self.windowTopInset)
                // Only once something is under it: at rest the page is plain.
                .opacity(isScrolled ? 1 : 0)
            if isTitleInBar, Theme.isPhone {
                compactTitle(item)
                    .padding(.horizontal, 16 + Theme.roundButtonSize + 12)
                    .padding(.horizontal, model.showsLinkBack ? Theme.roundButtonSize + 8 : 0)
                    .frame(height: Theme.roundButtonSize)
                    .padding(.top, 4)
                    .transition(.opacity.combined(with: .offset(y: 10)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }

    private func compactTitle(_ item: Item) -> some View {
        HStack(spacing: 8) {
            if item.isList || item.domain != nil { ItemIcon(item: item, size: 20) }
            Text(title.isEmpty ? item.displayTitle : title)
                .textStyle(.body, .semibold)
                .foregroundStyle(Theme.foreground)
                .lineLimit(1)
        }
    }

    /// The status bar's height: the edge reaches up behind it.
    private static var windowTopInset: CGFloat {
        #if os(iOS)
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?
                .safeAreaInsets.top ?? 0
        #else
            0
        #endif
    }

    private func header(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: Theme.isPhone ? 10 : 12) {
                if item.isList {
                    // Set on a line of its own: an empty field on the iPhone has its baseline at its top.
                    ZStack(alignment: Alignment(horizontal: .center, vertical: .firstTextBaseline)) {
                        Text(verbatim: " ").textStyle(Theme.isPhone ? .heading : .display, .semibold).hidden()
                        ListColorButton(model: model, list: item)
                    }
                }
                EditableText(
                    text: $title, placeholder: item.isList ? "List name" : item.domain ?? "Untitled", multiline: true,
                    autofocus: focusesTitle,
                    onReturn: { notesFocusToken += 1 },
                    onCommit: { model.rename(itemId, to: $0) }
                )
                .textStyle(Theme.isPhone ? .heading : .display, .semibold)
                .tracking(-0.3)
                .foregroundStyle(Theme.foreground)
                .lineLimit(1...4)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    titleHeight = $0
                }
            }
            if item.isList { ListPageHeader(model: model, list: item) } else { chips(item) }
        }
    }

    private func chips(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // A row of chips, on a second line when they don't fit; the link's preview needs the column's width, so the row
            // becomes a column while it is open. One layout, so the pill keeps its identity and morphs.
            let chips =
                model.isLinkPreviewOpen
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(WrapLayout(spacing: 8))
            chips {
                ItemLinkChip(model: model, item: item, width: headerWidth)
                // Together, beside the link or below it, also when the open preview makes a column.
                WrapLayout(spacing: 8) {
                    // A review of just these would end the one this was opened from.
                    if cardAnchor == nil, model.cardCount(for: itemId) > 0 {
                        CardsChip(count: model.cardCount(for: itemId)) {
                            model.startReview(scope: .item(itemId), cram: true)
                        }
                    }
                    if item.starred {
                        StatusChip(icon: .starFilled, label: "Starred", tint: Theme.starred)
                    }
                    if item.read {
                        StatusChip(icon: .check, label: "Read")
                    }
                    if !Theme.isPhone, !lists.isEmpty { listsChip }
                }
            }
            // Exactly the column's width, however wide the chips: a wider row measured halfway
            // through opening would widen the preview, which would then hold the row that wide.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                headerWidth = $0
            }
            .animation(.smooth(duration: 0.42, extraBounce: 0.02), value: model.isLinkPreviewOpen)
            // A phone's row has no room left for names.
            if Theme.isPhone, !lists.isEmpty { listsChip }
        }
    }

    private var lists: [Item] { model.library?.lists(of: itemId) ?? [] }

    private var listsChip: some View {
        ListsChip(
            lists: lists.map {
                ListsChip.Entry(id: $0.id, title: $0.displayTitle, color: $0.dot ?? Theme.mutedForeground)
            }
        ) { model.chooseLists(for: [itemId]) }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            flush()
        }
    }

    private func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard item != nil, notes != savedNotes else { return }
        savedNotes = notes
        model.library?.setNotes(itemId, notes)
    }
}

/// The column the title and the notes share, so their left edges line up:
/// the editor centres its text at a comfortable measure and the header
/// follows the same arithmetic.
private struct ReadingColumn: ViewModifier {
    /// Room beside the column, which the editor keeps as its own inset.
    static let gutter: CGFloat = Theme.isPhone ? Theme.pageMargin : 32

    func body(content: Content) -> some View {
        #if os(macOS)
            content
                .frame(maxWidth: NoteEditorView.readingWidth, alignment: .leading)
                .padding(.horizontal, Self.gutter)
                .frame(maxWidth: .infinity)
        #else
            content.padding(.horizontal, Self.gutter)
        #endif
    }
}

extension View {
    fileprivate func readingColumn() -> some View { modifier(ReadingColumn()) }
}
