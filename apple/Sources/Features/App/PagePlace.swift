import SwiftUI

/// How a page with a long list was left: its search, the row the keyboard was on and how far it was
/// scrolled. The page itself goes away with every navigation, so the window keeps this for its return.
@MainActor
@Observable
final class PagePlace {
    /// A row and where its top was, from the top of the visible list.
    private struct Row {
        let id: String
        let top: CGFloat
        let height: CGFloat
    }

    var searchQuery = ""
    /// Mac: the row the keyboard is on.
    var cursor: String?
    /// Flashcards: the cards due or all of them, once chosen.
    var deckFilter: DeckFilter?
    /// Flashcards on iPhone: the groups whose long list of cards is fully shown.
    var openedGroupIds: Set<String> = []

    /// One near the top of the list. Not the scroll offset: a lazy list guesses the height of rows it
    /// has not drawn, so the same offset shows other rows the next time.
    @ObservationIgnored private var row: Row?
    /// The visible list, in the window.
    @ObservationIgnored fileprivate var list = CGRect.zero
    #if os(iOS)
        @ObservationIgnored fileprivate let scroller = ListScroller()
        /// The row on its way back to where it was.
        @ObservationIgnored private var returning: Row?
    #endif

    /// Further than a section's header is tall, so that a row is always in reach.
    private static let reach: CGFloat = 80

    /// A row moved. Any row in sight would do; the one followed stays until another reaches the top.
    fileprivate func moved(_ id: String, to frame: CGRect) {
        guard list.height > 0 else { return }
        let next = Row(id: id, top: frame.minY - list.minY, height: frame.height)
        #if os(iOS)
            if let returning, returning.id == id {
                self.returning = nil
                scroller.scroll(by: next.top - returning.top)
            }
        #endif
        guard id == row?.id || (next.top < Self.reach && next.top + next.height > 0) else { return }
        row = next
    }

    fileprivate func restore(_ proxy: ScrollViewProxy) {
        guard let row else { return }
        #if os(iOS)
            // A `List` scrolls a row to its top, middle or end and nowhere between; the rest of the
            // way is made up once the row says where it landed. It may be gone, and is not waited for.
            returning = row
            proxy.scrollTo(row.id, anchor: .top)
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                returning = nil
            }
        #else
            // Scrolling lines up the same point of the row and of the list: the one that puts the row back.
            let room = list.height - row.height
            proxy.scrollTo(row.id, anchor: abs(room) < 1 ? .top : UnitPoint(x: 0.5, y: row.top / room))
        #endif
    }
}

/// Which cards Flashcards shows.
enum DeckFilter: Hashable { case due, all }

/// On a page's list: opens it where it was left.
private struct RestoresPlace: ViewModifier {
    let place: PagePlace
    @State private var isRestored = false

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                #if os(iOS)
                    .background { ListScrollerProbe(scroller: place.scroller) }
                #endif
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: { frame in
                    place.list = frame
                    guard !isRestored, frame.height > 0 else { return }
                    isRestored = true
                    place.restore(proxy)
                }
        }
    }
}

extension View {
    func restoresPlace(_ place: PagePlace) -> some View { modifier(RestoresPlace(place: place)) }

    /// On each row of that list, in place of `id`.
    func placeRow(_ id: String, in place: PagePlace) -> some View {
        onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            place.moved(id, to: $0)
        }
        .id(id)
    }
}
