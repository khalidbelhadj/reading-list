# Lists

A list groups items under a name and a colour. An item can be in several.

## A list is an item

A list is a row of `items` with `kind = 'list'`, not a row of a table of its
own, because it has a note with flashcards in it. Cards belong to an item,
and the editor, safe note edits, merging, search, review and the MCP note
tools all work on items; a separate table would need a second copy of each.

- `color` is a preset's name (`lib/lists.ts`, `ListColor.swift` in the apps),
  so the shades can change without touching data.
- `position` is a number to sort by. Moving a list takes one between its
  neighbours, so a move writes one row.
- `starred` works as it does for an item. `url` and `read` mean nothing for a
  list and are left at their defaults.
- `list_items` says which items are in which lists. Deleting either side
  deletes the row; the items in a deleted list stay.

**The cost:** whatever shows "all items" has to leave lists out. In the apps
`Library.items` holds only items, and `Library.lists` the lists; on the
server `get_items` filters on `kind`.

## Colour and place are not edits

A change to only `color` or `position` leaves `updated_at` alone
(`lib/items.server.ts`). It is the version a notes save is checked against:
if moving a list changed it, a note being written on another device would come
back as a conflict and be merged for nothing.

## Lists and nothing else

The foreign keys can't say that `list_id` must be a list and `item_id` must
not, nor that both belong to the same person (they ignore row-level
security). `addToList` in `lib/lists.server.ts` checks all three.
