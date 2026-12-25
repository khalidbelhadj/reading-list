import SwiftUI

/// A short list of choices that follows the caret, as the notes' `/` menu
/// does. Rows are the palette's. It has no field of its own: the typing
/// stays in the text, which filters the rows and moves the selection.
public struct SuggestionMenu: View {
    let rows: [PaletteRow]
    let selection: Int
    let wide: Bool
    let onHover: (Int) -> Void
    let onPick: (Int) -> Void
    /// The one selection highlight, sliding between rows.
    @Namespace private var selectionSpace

    /// `wide` is for rows with titles as long as an item's.
    public static func width(wide: Bool) -> CGFloat {
        if Theme.isPhone { wide ? 320 : 280 } else { wide ? 340 : 256 }
    }
    /// Tighter than a list's rows on iPhone (still a full touch target), so
    /// more fit above the keyboard.
    static let rowHeight: CGFloat = Theme.isPhone ? 44 : Theme.listRowHeight
    /// About five rows on iPhone, where the keyboard takes half the screen; ten on the Mac.
    static let maxHeight: CGFloat = Theme.isPhone ? 5.5 * (rowHeight + 2) : 300

    public init(
        rows: [PaletteRow], selection: Int, wide: Bool = false, onHover: @escaping (Int) -> Void = { _ in },
        onPick: @escaping (Int) -> Void
    ) {
        self.rows = rows
        self.selection = selection
        self.wide = wide
        self.onHover = onHover
        self.onPick = onPick
    }

    public var body: some View {
        ScrollViewReader { proxy in
            FadingScroll(fade: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        PaletteRowView(row: row, selected: index == selection, height: Self.rowHeight)
                            .id(row.id)
                            .onHover { if $0 { onHover(index) } }
                            .onTapGesture { onPick(index) }
                    }
                }
                .environment(\.selectionNamespace, selectionSpace)
                .animation(Theme.selectionMotion, value: selection)
            }
            .frame(maxHeight: Self.maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: selection) { _, index in
                if rows.indices.contains(index) { proxy.scrollTo(rows[index].id) }
            }
        }
        .padding(6)
        .frame(width: Self.width(wide: wide))
        // As the palette: mostly the surface colour, so the note never reads through.
        .background(Theme.surface.opacity(0.88), in: Theme.surfaceShape)
        .frost()
        .foregroundStyle(Theme.foreground)
    }
}
