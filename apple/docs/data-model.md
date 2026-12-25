# Data model

Four kinds of record: **items** (saved links with notes, and the **lists**
they are grouped in, which are items too), **memberships** (which item is in
which list), **cards** (flashcards with their review schedule) and
**settings** (one record per user). The server's Postgres holds the truth across devices. Each device
keeps a full copy in a local SQLite database and works only from that.

## Server tables (Postgres, `db/schema.ts`)

| Table | Key columns | Notes |
| --- | --- | --- |
| `items` | `id` text, `user_id`, `title`, `url`, `favicon_url`, `preview_image_url`, `notes`, `starred`, `read`, `read_at`, `hidden_from_review`, `kind` (`item` or `list`), `color`, `position`, `created_at`, `updated_at` | `notes` is markdown. `id` may be chosen by the client. `color` and `position` are a list's. |
| `list_items` | `list_id`, `item_id` (primary key together, both cascade), `user_id`, `created_at` | An item can be in many lists. |
| `flashcards` | `id` text, `user_id`, `item_id` (nullable, cascade delete), `front`, `back`, `state`, `due`, `interval`, `ease_factor`, `reps`, `lapses`, `last_reviewed_at`, `created_at`, `updated_at` | Derived from card blocks in notes, except the schedule columns, which only rating changes. |
| `user_settings` | `user_id`, `data` jsonb | Validated by `lib/settings.ts`. |

Row-level security limits every row to its owner. The `item_content` and
`chunks` tables belong to the AI layer, which the apps do not use.

## Local tables (SQLite, `ReadingCore/Database`)

The database file lives in the App Group container
(`group.com.khalidbelhadj.readinglist`), one file per signed-in user, so the
widgets and the share extension read the same data as the app.

| Table | Columns | Notes |
| --- | --- | --- |
| `item` | the server's item columns in camelCase, dates as ISO 8601 text, plus `baseNotes` and `baseUpdatedAt` (the sync base, see `sync.md`) | Same ids as the server. No `userId` (one file per user) or preview image. |
| `listItem` | `listId`, `itemId` | One row per item in a list. |
| `card` | the server's flashcard columns in camelCase | Same ids as the server. |
| `settings` | `id` (always 1), `json` | The server's settings blob, as JSON text. |
| `outbox` | `seq` autoincrement, `kind`, `entityId`, `payload` JSON, `createdAt`, `attempts`, `lastError` | Local writes waiting to be sent. See `sync.md`. |
| `meta` | `key`, `value` | `lastPullAt`, `userId`, schema version. |
| `searchIndex` | FTS5: `kind` (item or card), `entityId`, `itemId`, `title`, `body` | Kept in step with `item` and `card` by triggers. |
| `searchTerm` | FTS5 vocabulary: `term`, `doc`, `cnt` | Every word in `searchIndex`, to correct typos against. A view of the index: stores nothing. |

Migrations use GRDB's `DatabaseMigrator`. The local database is a cache of
the server plus the outbox, so a migration that is hard to write can drop the
tables and pull again, as long as the outbox is empty.

## Cards come from notes

Card blocks inside an item's notes are the source of truth for a card's
front and back. The format is in `../../server/docs/card-format.md`.

- Editing notes reconciles the item's cards locally at once (`CardFormat`
  parses the notes; new blocks become `card` rows, removed blocks are
  deleted, edited blocks update front and back). Ids in the blocks tie each
  one to its row, so the schedule survives edits.
- The server does the same reconciliation when the notes arrive, with the
  same ids, so both sides agree.
- The schedule fields (`state`, `due`, `interval`, `easeFactor`, `reps`,
  `lapses`, `lastReviewedAt`) change only when a card is rated. The app runs
  the same scheduler as the server (`SRS`, a port of `lib/srs.ts`, checked
  against fixtures), so a rating moves the card at once and the server lands
  on the same values.

## Lists

A list is an `item` row whose `kind` is `list`, so its note, cards, sync,
conflict merge and undo are the ones items have. `Library.items` holds only
things to read; `Library.lists` holds the lists in order, and
`Library.item(_:)` finds either. Anything that counts or shows items must use
the first.

- `color` is one of ten names (`ListColor`), never a hex value. A new list takes
  the least used one.
- `position` is a number between its neighbours' (`ListOrder`), so moving a list
  writes one row. It is not an edit: `updatedAt` stays.
- Which groups are folded is kept on the device (`foldedGroups` in
  `UserDefaults`), not synced.

## Ids

- Items: a lowercase UUID made on the device, sent with the create call.
- Cards: eight lowercase hex characters, written into the card block by the
  editor.

## Settings the apps use

`theme` (system, light, dark), `sounds` and `showStickies` (on or off), `density`; `showRead`,
`groupBy` (none, day, list) and `sortBy` for All items and the lists' pages; and
`sidebarShowRead`, `sidebarGroupBy` and `sidebarSortBy` for the Mac's sidebar and
the iPhone's panel. Unknown keys (old Mental maths history) are
kept and sent back untouched, and the server keeps them too.

## The HTTP API the apps call

Generated from `server/http/openapi.json`, which holds only what the apps use:
list, create, update and delete items, list who is in which list, add to and
remove from a list, list flashcards, rate a card, get and
patch settings, and a signed upload url for a note image (not wired to the
editor yet).

## What the widgets and intents read

The app writes the signed-in user's id to the App Group's `UserDefaults`
(`SharedState.currentUserId`, set in `Library.open`, cleared on sign-out).
Widgets and intents find the database file with it and open it through
`LibraryReader` (read-only, never creates or migrates) or, to write,
`Library.openLocal()` (no sync: writes land in the outbox and the app sends
them the next time it syncs). The review widget's "answer shown" flag is in
the same defaults (`revealedCardId`). `Library.syncNow()` re-reads the file
first, since other processes' writes are invisible to the observation.
The app asks for widget and control rebuilds (`WidgetReload`, debounced)
whenever its items or cards change.

Deep links: `<scheme>://review`, `<scheme>://capture`, `<scheme>://item/<id>`
(`DeepLink` parses and builds them).
