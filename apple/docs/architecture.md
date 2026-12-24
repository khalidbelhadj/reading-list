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

- **`AppCore`** (one per app): owns the `Session`, and once signed in, the
  `Library` for that user, and whatever else every window shares.
- **`AppModel`** (one per window, so one on iPhone): where that window is, its
  history, its review and its palette, over the `AppCore`.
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

## Features: how the screens are laid out

`Sources/Features` holds everything both apps share; `Apps/Mac` and
`Apps/iOS` only supply the window, the navigation shell and the menu bar.

- `App/`: `AppCore` (session, library), `AppModel` (one window: destination,
  back/forward history, item actions), `RootView` (setup, first sync, or the shell the app passes
  in, plus app-wide sheets, delete confirmation, notifications),
  `DetailView` (item, deck or review), `Platform` (clipboard, open url).
- `Windows/` (Mac): `WindowPage` (what a window opens on; `follow` is every
  click that ⌘ sends to a new window), `AppWindows` (the open windows and the
  one the menu bar acts on), `dragsToWindow` (a row dropped outside opens there).
- `Commands/`: `AppCommands.all`, the one list of `Command`s (id, title,
  shortcut, group, availability, run). The Mac menu bar is built from it
  (`Apps/Mac/AppMenu.swift`); the palette and shortcuts page will be too.
- `List/`: `PanelView` (iPhone side panel, a `List` with swipe actions and
  long-press previews), `SidebarView` (Mac), shared `ItemListRow` and the
  list and search queries on `AppModel`.
- `Item/`: `ItemView` (editable title, link chip, `NoteEditorView` saved to
  the library 300 ms after typing stops and on disappear, backlinks),
  `ItemMenu`/`ItemMenuContent`, the iPhone in-app browser sheet.
- `Review/`: `ReviewModel` (one run: fixed queue, skip, single-step Undo),
  `ReviewStage` (the iPhone's: reveal, drag to rate, flying cards, keys), `ReviewScreen`,
  `PhoneReviewPage` and `MacReviewPage` (the card and its notes as one place),
  `NotesPassage` (the way between them, shared), `DeckView`.
- `Palette/`: `PaletteView` (the Mac command palette over `DesignKit.PalettePanel`) and `PaletteResults`, the pure functions that turn items, commands and search hits into rows (fuzzy matching is `Fuzzy` in `ReadingCore`).
- `Settings/`: the Settings window's pages (`GeneralSettings`, `ShortcutsSettings`, `ConnectionsSettings`, `AccountSettings`), shared by the Mac Settings scene (`Apps/Mac/SettingsWindow.swift`); `SettingsSheet` is the iPhone's.
- `Capture/`, `Setup/`: the New sheet, the settings sheet,
  welcome and first sync (`ASWebAuthenticationSession` for Google).

A rating is written to `Library` at once; the newest one is held back from the server until the next card, the end of the run or the background, so Undo can take it back (see `sync.md`). The iPhone shell (`PhoneShell`) keeps
the panel under the item view and pushes it aside with an edge swipe.

## Debugging and verification

`-screen home|item:<id>|review[:revealed|notes|edit|return]|window[:deck|drop]|deck|capture|setup|first-sync|panel|search:<q>|settings[:general|shortcuts|connections|account]|palette[:commands|search:<q>|items:<q>]|reveal:<q>`
(and `flow`, a debug write-path run) with `-signin-dev` to sign in as the
local dev user; `SHOT_ARGS=-signin-dev scripts/shot.sh ...` passes launch
arguments through.


Both apps accept `-screen <name>` to open straight onto a screen and
`-appearance light|dark`, so `scripts/shot.sh` can capture any screen
repeatably. The design board shows every DesignKit component in both
appearances.
