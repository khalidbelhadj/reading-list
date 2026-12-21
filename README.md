# Reading List

Save links, take notes on them, turn the notes into flashcards and review
them on a schedule. Native apps for Mac and iPhone, a Chrome extension for
saving from the browser, and an MCP server so Claude can read and write the
same library.

| Folder | What |
| --- | --- |
| `apple/` | The Mac and iPhone apps: one Swift package, two thin app shells, widgets and App Intents. Start with `apple/README.md`. |
| `app/`, `lib/`, `db/` | The server (TanStack Start on Vercel, Supabase Postgres): the HTTP API the apps sync through, the MCP server, the extension endpoint, note-image storage, and the sign-in and consent pages. |
| `extension/` | The Chrome extension: save the current page, see whether it is saved. |
| `docs/` | The card format, what agents can do, and how to develop. |
| `notes/` | Why things are the way they are: past bugs and decisions. |

## Run it

```bash
bunx supabase start      # the local backend (Docker)
bun install
bun run dev              # the server on :3000, against the local stack
apple/scripts/build.sh   # both apps
```

See [docs/dev.md](docs/dev.md) for backends, sign-in, checks and deploying.
