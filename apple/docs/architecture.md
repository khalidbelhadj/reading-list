# Architecture

Two apps, one shared core, the existing server. See `data-model.md` for the
records, `sync.md` for how they move, and `decisions.md` for why.

## Layers

| Layer | What it is | Talks to |
| --- | --- | --- |
| App shells (`Apps/Mac`, `Apps/iOS`) | Windows, navigation, lifecycle, widgets | Features |
| `Features` | Screens: setup, list, item, flashcards, review, settings, connections, design board | `Library`, `Session`, DesignKit, NoteEditor |
| `NoteEditor` | TextKit 2 markdown editor with card blocks | `CardFormat`, DesignKit tokens |
| `DesignKit` | Look and feel: tokens, type, icons, sounds, components | nothing |
| `ReadingCore` | `Library` (the UI-facing model), `LocalStore` (SQLite), `SyncEngine`, `Session`, `CardFormat`, `SRS` | the HTTP API, Supabase Auth and Realtime |

## The main objects

- **`AppModel`** (one per app): owns the `Session`, and once signed in, the
  `Library` for that user.
- **`Session`**: the Supabase session. Signed out, signing in, or signed in
  with an `Account` (user id, email, API client).
- **`Library`** (`@MainActor @Observable`): what screens read and call.
  Holds the current items, cards and settings, kept live from the database.
  Every write method changes the database and queues an outbox operation.
- **`LocalStore`**: the GRDB database: schema, queries, full-text search,
  observation.
- **`SyncEngine`** (an actor): drains the outbox, pulls, listens to
  Realtime.
- **`CardFormat`**: parse, write and update card blocks in notes.
- **`SRS`** and **`ReviewQueue`**: the scheduler and the order cards come up
  in, ported from the web and checked against its output.

## A write, end to end

Typing in the notes editor: the editor reports the new markdown, the item
screen calls `library.setNotes`, `Library` saves the notes and reconciles the
item's cards in one transaction and queues `updateItem`. The list, the card
count and search update from the database observation. 600 ms after typing
stops, `SyncEngine` sends the patch; the server saves it and reconciles its
own card rows; Realtime tells the other devices, which pull.

## Debugging and verification

Both apps accept `-screen <name>` to open straight onto a screen and
`-appearance light|dark`, so `scripts/shot.sh` can capture any screen
repeatably. The design board shows every DesignKit component in both
appearances.
