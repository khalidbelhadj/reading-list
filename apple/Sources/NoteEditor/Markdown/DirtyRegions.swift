import Foundation

/// Which parts of the text must be restyled after an edit besides the
/// paragraphs it touched: the fenced blocks whose extent or existence
/// changed, since their lines' styles depend on the fence far away.
enum DirtyRegions {
    /// `editRange` is in the old text; `replacementLength` is what replaced it.
    static func changedBlocks(old: [Block], new: [Block], editRange: NSRange, replacementLength: Int) -> [NSRange] {
        let delta = replacementLength - editRange.length
        var dirty: [NSRange] = []
        var survivors: [Block] = []
        for block in old {
            if NSMaxRange(block.range) <= editRange.location {
                survivors.append(block)
            } else if block.range.location >= NSMaxRange(editRange) {
                var shifted = block
                shifted.range.location += delta
                survivors.append(shifted)
            } else {
                // The edit is inside it: the whole block is restyled.
                let length = max(0, block.range.length + delta)
                dirty.append(NSRange(location: block.range.location, length: length))
            }
        }
        func isSame(_ left: Block, _ right: Block) -> Bool {
            left.kind == right.kind && left.range == right.range && left.isCurrent == right.isCurrent
        }
        for block in new where !survivors.contains(where: { isSame($0, block) }) {
            dirty.append(block.range)
        }
        for block in survivors where !new.contains(where: { isSame($0, block) }) {
            dirty.append(block.range)
        }
        return dirty
    }
}
