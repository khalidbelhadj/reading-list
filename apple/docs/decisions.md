# Decisions

Each entry says what was decided, why, and what it costs. Entries marked
**Watch** are the ones most likely to need revisiting.

## 1. One Swift package for Mac and iPhone (December 2026)

Both apps are SwiftUI on macOS 26 and iOS 26, sharing everything except
their navigation shells. The old `mac/` app and the Electron wrapper are
retired once this reaches parity. **Cost:** no Windows or Linux desktop app;
the web app covers those. Older OS versions are not supported, because
Liquid Glass needs 26.

## 2. The apps talk to the HTTP API, not to the database directly

Writes go through the web server's `/api/*`, which already normalises urls,
catches duplicates, fetches titles and reconciles cards from notes. MCP, the
extension and the web use the same code, so every client behaves the same.
**Cost:** a running web server is required, locally too.

## 3. Local first: a full copy in SQLite plus an outbox

Every screen reads from the device, so there are no loading states and the
apps work offline. **Watch:** pulls fetch everything because the API has no
"changes since" endpoint. Fine at a few hundred items; past a few thousand,
add a `since` parameter to the list endpoints.

## 4. Last write wins

**Watch:** two devices editing the same notes while both are offline: the
later sync overwrites the earlier one's text. Acceptable for one person's
reading list; a merge (or per-block versions) would be the fix if it bites.

## 5. Notes stay markdown; the editor styles markdown live

The editor works on the markdown text itself (TextKit 2) and styles it as you
type: headings look like headings, `**bold**` looks bold with its markers
faded, card blocks look like cards. The stored text is exactly what the web,
MCP and other editors read. **Watch:** this is not a true rich-text document
model, so some constructs (tables, math) show as styled source until they get
their own rendering.

## 6. Cards are fenced code blocks

` ```card id=… ` blocks, specified in `../../docs/card-format.md`. Readable in
any markdown editor and robust to edit by hand. The server reads the old
`<card>` form too until the migration has run everywhere.

## 7. The database lives in an App Group container

So the widgets, the Control Center control and the share extension read the
same data as the app without a network call. **Cost:** the App Group
entitlement needs a signing team for device builds; simulator builds work
without one.

## 8. Sign-in through the system browser sheet

Google through Supabase, with a PKCE code returned on the app's own URL
scheme (`readinglist-app://auth/callback`, `readinglist-app-dev://` for
development builds). **Action needed before production use:** add both
callback urls to the hosted Supabase project's redirect allowlist.

## 9. No AI features

Extraction, indexing, embeddings, semantic search, Ask and Topic review are
not in the apps. Their server code is untouched for now and can be removed
from the web app separately.

## 10. Where the code lives

The rebuild is the `apple/` folder of the main repo, on the `apple-rebuild`
branch, so the card-format change to the server and the apps land together.
It can move to its own repository later with `git subtree split`.
