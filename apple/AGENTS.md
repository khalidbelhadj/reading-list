# Reading List for Mac and iPhone: working rules

This folder is the native rebuild: one Swift package (`Package.swift`) and two
thin app shells (`project.yml`, generated with XcodeGen). These are the
product. `../server/` is the server they sync through: the HTTP API, the
MCP server and the extension endpoint.

Read `docs/architecture.md`, `docs/data-model.md` and `docs/sync.md` before
changing anything in `ReadingCore`. Record any decision a future reader would
question in `docs/decisions.md`.

## What the product is

Save links, take rich notes on them, turn notes into flashcards, review on a
schedule, search everything. Instant and local first. No AI features: no
extraction, indexing, embeddings, semantic search or Ask. Mental maths is out
for now.

## Modules and what may import what

| Module | Holds | May import |
| --- | --- | --- |
| `ReadingAPI` | The generated HTTP client | OpenAPI runtime only |
| `ReadingCore` | Models, local database, search, sync, session, card format, scheduler, settings | `ReadingAPI`, GRDB, Supabase. Never SwiftUI. |
| `DesignKit` | Tokens, type, icons, sounds, base and app components, demos | SwiftUI only. Never `ReadingCore`: components take plain values. |
| `NoteEditor` | The TextKit 2 notes editor and its card blocks | `ReadingCore`, `DesignKit` |
| `Features` | Screens both apps share | `ReadingCore`, `DesignKit`, `NoteEditor` |
| `ReadingIntents` | App Intents, entities and shortcuts (run in the app and the widget extension) | `ReadingCore`. Never SwiftUI. |
| `ReadingWidgets` | Widgets, Lock Screen widgets, Control Center controls, the widget gallery | `ReadingCore`, `DesignKit`, `ReadingIntents` |
| `Apps/Mac`, `Apps/iOS`, `Apps/Widgets` | Window, navigation shell, app lifecycle | everything above |

`scripts/lint.sh` fails when an import breaks this table.

## Code rules

- **Simple first.** The smallest design that works. No protocols with one
  conformer, no managers of managers, no speculative options. Delete code
  that nothing uses.
- **One type per job, one file per type** (small helpers may share). Files
  stay under 400 lines and functions under 60; split rather than grow.
- **State:** `@Observable` models, owned by the screen that needs them and
  passed down. No singletons except the app's one `AppModel`. Views do not
  call the network; they call a model method, which writes locally and lets
  sync push.
- **Concurrency:** Swift 6 strict concurrency. UI models are `@MainActor`.
  The database is accessed through `ReadingCore`'s store only.
- **No loading states** for anything that is in the local database. A
  spinner is allowed only for work that truly needs the network and has
  nothing local to show: the first sync after sign-in, sign-in itself, an
  image upload. `scripts/lint.sh` flags `ProgressView` outside an allow list.
- **Errors** surface as a notification (DesignKit's `Notification`), never an
  alert for routine failures, and never silently swallowed: log them with
  `Logger` (os) at least.
- **No `print`**, no force-try, no force-unwrap outside tests and literal
  URLs. `swift-format lint` and `scripts/lint.sh` enforce this.
- **Names in full** (`searchQuery`, not `q`). Comments say why, not what.
- **Platform differences** go behind `#if os(macOS)` / `#if os(iOS)` in as
  few places as possible, ideally one file per component.
- **Design tokens only** (`Theme`, `TextStyle`, spacing and radius constants).
  No literal colours or font sizes in Features or the apps.
- **Copy:** sentence case, no all-caps labels, no `·` separators, no em
  dashes, no exclamation marks.

## Verifying work

Never declare UI work done from reading the code. Build it, run it, look:

- `scripts/build.sh` builds the package and both apps.
- `scripts/test.sh` runs `swift test` (card format and scheduler fixtures
  from the TypeScript originals, database, search, sync).
- `scripts/shot.sh mac <screen>` and `scripts/shot.sh ios <screen>` launch the
  app straight onto a screen (launch argument `-screen <name>`, see
  `Features/DebugRoute.swift`) and save a screenshot to `build/shots/`. Open
  the PNG and check it, in light and dark (`-appearance dark`).
- **Don't take the user's focus.** Mac shots run in the background, so the
  window looks inactive. Ask before `ACTIVATE=1`, keystrokes or mouse events.
- `scripts/lint.sh` must pass before a change is done.
- **Fresh-eyes review.** After building a screen or component, hand its
  screenshots (light and dark, both platforms) and its goal to a reviewer
  with a clean context: a subagent that has not seen your reasoning. Ask for
  ranked, concrete criticism of usability and polish. Apply what is worth
  applying, re-shoot, and only then call it done.

`docs/interaction.md` is the interaction design (gestures, keyboard, flows).

## Backend while developing

The local Supabase stack runs in Docker (`bunx supabase start` in
`server/`) with a copy of production data under the dev user
`dev@reading.local` / `devpassword123`. The server must be running on
port 3000 (`bun run dev` in `server/`). Never point a development build
at production.

On a real iPhone, `scripts/device.sh` builds, signs (with the Apple ID added
in Xcode) and installs the app pointed at this Mac's Bonjour name, since the
phone can't reach `localhost`. Start the server listening on the network
for it: `__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS=.local bun run dev --host`.
