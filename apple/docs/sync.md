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
| `rateCard` | id, rating, affectsSchedule | `POST /api/flashcards/{id}/rate` |
| `updateSettings` | a patch | `PATCH /api/settings` |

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

The API has no "changes since" endpoint, so a pull fetches all items, all
cards and the settings (about 330 items and 200 cards today, well under a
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

The last write to reach the server wins, field by field for item updates.
Two devices editing the same notes offline will keep the later one's text;
the earlier one's edits are lost. This is the main known limitation (see
`decisions.md`).

## First launch

Signing in triggers the one pull that has nothing local to show, so it gets
a progress line. Every launch after that opens straight from the database.
