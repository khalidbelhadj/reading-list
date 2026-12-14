# Reading List — Chrome extension

Save the current page in one click — and when a page is already saved, the same
click takes you straight to its notes. A right-click menu covers links and pages
outside the popup.

## How it works

- The extension POSTs to `/api/extension/items` on your reading-list app.
- Auth rides your **existing Supabase cookie session** — there's no separate
  login. Just be signed in to the app in the same browser. (Requests use
  `credentials: include`; the app's middleware allows the `chrome-extension://`
  origin with credentials.)
- New items open at `/?item=<id>` (web app) or `readinglist-app://item/<id>` (Mac app), chosen by **Open links in** in settings.

## Build a distributable zip

```
extension/build.sh
```

Produces `reading-list-extension.zip` in the repo root (manifest at the archive
root), ready to drag into `chrome://extensions` or upload to the Chrome Web
Store. The zip is gitignored — rebuild it from source any time.

## Install (unpacked, for development)

1. Open `chrome://extensions`, enable **Developer mode**.
2. **Load unpacked** → select this `extension/` folder (or drag in the zip).
3. Sign in to the app in the same browser.

By default the extension talks to **production**
(`https://reading-list.khalidbelhadj.com`). To point it at a local server,
open the extension's settings (popup gear), turn on
**Developer mode**, and enter the **App URL** (e.g. `http://localhost:3000`).

## Using it

- **Toolbar badge**: a ✓ on the icon means the page is already in your list, so
  the usual question is answered without opening anything.
- **Keyboard shortcut** (⌘⇧S / Ctrl+Shift+S): saves the current page with no
  popup at all — the fastest path. Rebind it at `chrome://extensions/shortcuts`.
- **Popup** (toolbar icon): one contextual button.
  - Page not saved yet: **Save to reading list** (or press Enter).
  - Page saved or just saved: **Open notes**, which jumps to the item.
  - Signed out: **Sign in** opens the app.
- **Right-click** a link or page → "Save … to reading list". A notification
  confirms the save and offers an **Open** button.

## Why it feels instant

The popup never blocks on the network. The service worker looks up the active
tab's url when you switch tabs and caches the answer in `chrome.storage.session`
(5 minute TTL), so the popup renders a usable button on the first frame.

Clicking **Save** flips to the saved state immediately and hands the write to
the service worker, which outlives the popup — so the request finishes whether
or not the popup is still open. The tradeoff: a save that fails server-side
reports via a notification *after* the popup already showed a tick.

## Notes

- Right-clicked links are saved with just their URL; the server fetches the page
  title automatically.
- The `tabs` permission is what lets the worker read the active tab's url on
  switch to keep the badge current. Without it there's no badge and no prefetch,
  and the popup goes back to waiting on a lookup.
- Duplicate URLs aren't saved twice — the popup shows the page as already saved
  and lets you open the existing item.

## Production vs. dev

The production URL (`https://reading-list.khalidbelhadj.com`) is the built-in
default — the extension is a static bundle and can't read server env vars, so
it's hardcoded in `api.js` (`PRODUCTION_URL`). Developer mode (in Settings)
overrides it with whatever **App URL** you enter.

The middleware already allows any `chrome-extension://` origin with credentials,
so no server env change is needed. To lock it down to a single extension id
instead, pin the extension id (manifest `key`) and gate on it server-side.

## Previewing the UI

`dev/` is a development-only harness, left out of the manifest and the zip.
Serve this folder (`python3 -m http.server 8765`) and run `dev/shoot.sh` to
render the popup and options page in every state, light and dark, into
`dev/shots/`. `dev/mock-chrome.js` fakes the `chrome.*` APIs.
