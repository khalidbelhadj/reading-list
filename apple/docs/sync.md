# Sync

The apps never wait on the network to show or change anything. Every read
comes from the local database. Every write lands in the local database first
and is queued in the outbox; the sync engine sends it later.

## Writing

1. A screen calls a `Library` method, for example `setNotes(itemId, notes)`.
2. In one database transaction, `Library` updates the row (and, for notes,
   reconciles the item's cards) and appends an operation to `outbox`.
3. The UI updates from the database observation, in the same frame.
4. The sync engine is nudged. Text edits wait 600 ms for typing to settle;
   everything else goes at once.

### Outbox operations

| Kind | Payload | API call |
| --- | --- | --- |
| `createItem` | id, url, title, notes | `POST /api/items` |
| `updateItem` | id, a patch of changed fields | `PATCH /api/items/{id}` |
| `deleteItem` | id | `DELETE /api/items/{id}` |
| `addToList` | list id, item id | `PUT /api/lists/{id}/items/{itemId}` |
| `removeFromList` | list id, item id | `DELETE /api/lists/{id}/items/{itemId}` |
| `rateCard` | id, rating, affectsSchedule | `POST /api/flashcards/{id}/rate` |
| `updateSettings` | a patch | `PATCH /api/settings` |

A rating is written the moment it is made: the card's schedule moves in the
local database and a `rateCard` entry joins the outbox in one transaction, so
a kill loses nothing. The server's rate endpoint cannot be told "set this
card back to that state" (a card's schedule changes only by rating it), so
Undo must happen before the server has seen the rating. `Library.rate(hold:)`
therefore marks the card's newest rating as held in memory (`RatingHolds`,
shared by the store and the engine): the engine's drain skips held ratings.
The review releases the hold when the next card is rated or skipped, when
the run ends, or when the app leaves the foreground. `Library.undoRating`
deletes the held outbox entry and writes the card's previous schedule back,
and refuses once the hold is released. Holds do not survive a relaunch, so
an unreleased rating is just an ordinary outbox entry and goes out at the
next launch.

Adding and removing are each their own operation, never "the list now holds
these", so two devices filling one list both succeed. Both are harmless to
repeat. Adding to a list, or adding an item, that another device deleted is a
404 and is dropped.

Consecutive `updateItem` operations for the same item merge into one before
sending, so typing produces one request per pause, not per keystroke.

### Sending

- One operation at a time, in order. Order matters: an item must exist
  before its update.
- Success removes the operation. A create can come back as a duplicate (the
  link is already saved): the local copy is removed, its notes are merged into
  the existing item if any, and the user is told.
- A network failure or a 5xx keeps the operation and retries with backoff
  (2 s doubling to 5 minutes).
- A 4xx other than 401 drops the operation, records the error and pulls, so
  the local copy returns to the server's truth. A 401 refreshes the session
  and retries once.

## Reading from the server (pull)

The API has no "changes since" endpoint, so a pull fetches all items (lists
among them), which items are in which lists, all cards and the settings (about 330 items and 200 cards today, well under a
second). Then, in one transaction:

- Rows with an operation still in the outbox keep their local values: the
  local change is newer than what the server has.
- Every other row takes the server's values.
- Local rows the server no longer has are deleted, unless a pending create
  explains them.

A pull runs at launch, when the app comes to the foreground, after the
outbox drains, when Realtime says something changed, and every five minutes.

## Realtime

The server broadcasts `data-changed` on the private channel
`items-sync:<userId>` after every write to items or cards. Each client stamps
its API requests with its own sync origin (a cookie the server copies into the
broadcast), so it ignores the echo of its own writes and pulls only for
changes from elsewhere: another device, the web, the extension or Claude.

## Conflicts

Nothing is overwritten silently.

- **Fields.** An `updateItem` sends only the fields that changed, so a flag
  or title edit on one device and another field on another device both
  survive.
- **Notes.** Each local item keeps a sync base: `baseNotes` (the notes as the
  server last confirmed them) and `baseUpdatedAt` (the server's `updatedAt`
  at that point, kept as the exact string the server sent, since the server
  compares it for equality). Both are set by every pull, by a merge, and by
  a successful push (the server's 200 returns the new `updatedAt`).
- **Push.** An `updateItem` that includes notes sends `baseUpdatedAt`. If the
  item was written since, the server answers 409 with the current item.
  `SyncEngine` then merges the notes three ways (base = `baseNotes`, mine =
  local notes, theirs = the server's) with `NotesMerge`, saves the result
  locally, makes the server's version the new base, re-queues the update and
  tells the person "Merged changes from another device into <title>".
- **Pull.** If an item has a pending notes edit and the server's version
  differs from `baseUpdatedAt`, the same merge runs at once, without
  waiting for the 409, and the pending edit is rewritten to carry the merged
  text.
- **The merge** is a line-based diff3. Changes to different lines merge
  cleanly. When both sides changed the same lines, both versions are kept,
  mine first, with a blank line between and nothing else inserted. A card
  block counts as one line, so a block is never split between the two sides
  (two edits to one card keep both copies of the block; the duplicate id
  gets a fresh one on save).
- **Deleted elsewhere.** An update for an item the server no longer has (404)
  re-creates it from the local copy with the same id and tells the person
  "Restored <title>, which was deleted on another device". A list comes back with
  its colour, place and items.

What is still last write wins: the same field (a title, say) changed on two
devices; the later push takes it.

## First launch

Signing in triggers the one pull that has nothing local to show, so it gets
a progress line. Every launch after that opens straight from the database.
