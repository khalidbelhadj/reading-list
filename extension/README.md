# Reading List — Chrome extension

Save the current page in one click — and when a page is already saved, the same
click takes you straight to its notes. Or listen to the page read aloud. A
right-click menu covers links and pages outside the popup.

## How it works

- The extension POSTs to `/api/extension/items` on your reading-list app.
- Auth rides a **Supabase cookie session**: sign in once at the server's
  `/login` page in the same browser. (Requests use `credentials: include`;
  the server allows the `chrome-extension://` origin with credentials.)
- **Open notes** opens the item in the Mac app through
  `readinglist-app://item/<id>`.

## Set up

```
extension/setup.sh
```

It fetches the speech runtime into `vendor/` (not committed), lets the extension
use the Claude Code on this Mac to read math if you have it, and prints the three
steps left in Chrome. Pull a new version? Run it again and reload the extension.

By default the extension talks to **production**
(`https://reading-list.khalidbelhadj.com`). To point it at a local server,
open the extension's settings (right-click the icon, **Options**), turn on
**Developer mode**, and enter the **App URL** (e.g. `http://localhost:3000`).

## Build a distributable zip

```
extension/build.sh
```

Produces `reading-list-extension.zip` in the repo root (manifest at the archive
root), ready to drag into `chrome://extensions` or upload to the Chrome Web
Store. The zip is gitignored — rebuild it from source any time.

## Using it

- **Toolbar badge**: a ✓ on the icon means the page is already in your list, so
  the usual question is answered without opening anything.
- **Keyboard shortcut** (⌘⇧S / Ctrl+Shift+S): saves the current page with no
  popup at all — the fastest path. Rebind it at `chrome://extensions/shortcuts`.
- **Popup** (toolbar icon): two buttons, save and listen.
  - The save button is also the saved state. **Save** (or press Enter) becomes
    **Saved**, then **Open notes**, which jumps to the item. Signed out it reads
    **Sign in**, and after a failure **Retry save**.
  - Once saved, **Mark read** and **Favorite** appear to its left. Each is a
    toggle that writes straight away.
  - **Listen** closes the popup and opens the player on the page. While the
    player is open the button reads **Pause** or **Resume**.
- **Player**: play, previous and next sentence, a timeline to drag, speed and
  voice (both remembered). Click any sentence on the page to start there. Space
  and the arrow keys work while the player has focus.
- **Settings**: right-click the toolbar icon, then **Options**.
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

## How listening works

- The popup injects `player/` into the tab on demand (`scripting` with
  `activeTab`), so no page is touched until you press **Listen**.
- `player/text.js` finds the article and splits it into sentences tied to their
  text nodes. `player/view.js` draws the capsule in a shadow root.
  `player/player.js` owns the position and the highlights, which use the CSS
  Custom Highlight API and leave the page's DOM alone.
- English is spoken by [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), an
  open speech model that runs on the Mac's GPU, so page text never leaves the
  machine. `voice/voice.js` is an offscreen document that plays the audio and
  prepares the next sentences; `voice/worker.js` runs the model.
- The model is about 330 MB. It downloads from Hugging Face the first time you
  listen, then stays in the browser. It is unloaded after five idle minutes.
- It uses full precision on purpose. The half-precision file came out at about
  half the volume and distorted, and the 8-bit one on the CPU is too slow for
  2x speed.
- The model reports how long it spends on each sound, which gives exact word
  timings. A sentence's length is an estimate until it has been spoken.
- Other languages, and machines without WebGPU, use the Mac's own voices through
  `chrome.tts`. A page's own `speechSynthesis` needs a click on that page first,
  and the click was in the popup.
- Formulas are said in words by `player/math.js`, from their MathML or MathJax
  structure, on English pages. Some names are spelled by sound ("mew", "eigh")
  because of how the voice pronounces them.
- A Claude model can word them better. `player/explain.js` sends formulas a minute
  or so ahead, with the paragraphs around them, to `helper/host.js`, which asks the
  Claude Code on this Mac (so the text goes to Anthropic). Answers are kept in the
  extension's storage. The rules in `math.js` speak until an answer arrives, or
  when there is none. The model is picked in the player, and is Sonnet at first.
- `setup.sh` installs the helper with `helper/install.sh`, which
  `helper/install.sh --remove` undoes.
- `eval/` compares models at saying formulas aloud.
  `bun extension/eval/run.js <model>` tests one through the local Claude Code; with
  no model it prints the last results. The test paragraphs come from other people's
  articles, so they aren't committed; `bun extension/eval/collect.js` gathers them.
- It reads ordinary web pages, not PDFs or canvas apps such as Google Docs.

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
