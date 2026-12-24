# Reading List for Mac and iPhone

The native rebuild: one Swift package and two thin app shells. Local first:
every screen reads a SQLite copy of your library and writes go to an outbox
that syncs in the background, so nothing waits on the network.

## Run it

You need Xcode 26, XcodeGen (`brew install xcodegen`) and Docker.

1. Start the local backend from `server/`:

   ```bash
   cd server && bunx supabase start
   ```

   ```bash
   bun run dev
   ```

   The local database already holds a copy of your data under
   `dev@reading.local` / `devpassword123`.
2. Build both apps:

   ```bash
   apple/scripts/build.sh
   ```

3. Open one:

   ```bash
   open "apple/build/DerivedData/Build/Products/Debug/Reading List.app"
   ```

   For the iPhone app, `apple/scripts/shot.sh ios home` installs and launches
   it on the iPhone 17 Pro simulator, or open `apple/ReadingList.xcodeproj`
   in Xcode and run the `ReadingListiOS` scheme.

Sign in with "Developer sign-in" on the welcome screen. Google sign-in needs
the callback URL added to Supabase's redirect allow list (see
`docs/decisions.md`, entry 8).

## Look around

- `-screen design` opens the design board (every component, light and dark).
- `-screen <name>` opens any screen directly; see `Sources/Features/DebugRoute.swift`.
- `scripts/shot.sh mac|ios <screen> [light|dark]` saves a screenshot to
  `build/shots/`.

## Releases

Merging to main publishes the Mac app as a GitHub release once Check passes, if
the app changed (`.github/workflows/release-mac.yml`; run it by hand to force
one). When GitHub has no macOS machine free,
`scripts/publish-mac.sh` does the same from this Mac. The installed app finds the
release, downloads it and restarts into it. The workflow needs two
repository variables, `RL_SUPABASE_URL` and `RL_SUPABASE_ANON_KEY`.

Versions look like 1.0.670: the first two numbers are `MARKETING_VERSION` in
`project.yml`, the third is the count of commits. `scripts/install-mac.sh` still
installs straight from a checkout.

## Build folders

Each worktree's builds take 5-10 GB. `scripts/clean-builds.sh` deletes them from
worktrees that have been idle for 6 hours, never from the main checkout. Run it
alone to see its status and what it would clear, `start` or `stop` to switch the
hourly background run on or off, and `log` for what it has cleared. Screenshots
in `build/shots/` go too, so copy out any you want to keep.

## Where things are

| Folder | What |
| --- | --- |
| `Sources/ReadingCore` | Models, database, search, sync and conflict merging, card format, scheduler |
| `Sources/DesignKit` | Tokens, fonts, icons, sounds, haptics, components, the design board |
| `Sources/NoteEditor` | The native markdown editor with card blocks |
| `Sources/Features` | Screens both apps share: setup, list, item, capture, review, palette, settings |
| `Sources/ReadingIntents`, `Sources/ReadingWidgets` | App Intents, widgets, Control Center controls |
| `Apps/Mac`, `Apps/iOS`, `Apps/Widgets` | The app shells |

## Read next

- `AGENTS.md`: the rules for working here (also `CLAUDE.md`).
- `docs/architecture.md`: the layers and how a write travels.
- `docs/data-model.md`: server and local tables, ids, settings.
- `docs/sync.md`: the outbox, pulls, conflicts.
- `docs/interaction.md`: gestures, keyboard, palette, review, haptics.
- `docs/decisions.md`: the choices worth questioning.
- `../server/docs/card-format.md`: the flashcard format.
- `../server/docs/agents.md`: what agents can do through the MCP server.
