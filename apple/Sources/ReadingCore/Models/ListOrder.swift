/// The order of the lists: a number per list, so moving one writes one row.
public enum ListOrder {
    /// By position, then age, as the server sorts them.
    public static func precedes(_ first: Item, _ second: Item) -> Bool {
        let positions = (first.position ?? 0, second.position ?? 0)
        if positions.0 != positions.1 { return positions.0 < positions.1 }
        if first.createdAt != second.createdAt { return first.createdAt < second.createdAt }
        return first.id < second.id
    }

    /// The position at `index` among the other lists' positions, in order:
    /// between its neighbours (server/lib/lists.ts does the same).
    public static func position(at index: Int, among others: [Double]) -> Double {
        let place = max(0, min(index, others.count))
        let before = place > 0 ? others[place - 1] : nil
        let after = place < others.count ? others[place] : nil
        switch (before, after) {
        case (let before?, let after?): return (before + after) / 2
        case (let before?, nil): return before + 1
        case (nil, let after?): return after - 1
        case (nil, nil): return 1
        }
    }
}
