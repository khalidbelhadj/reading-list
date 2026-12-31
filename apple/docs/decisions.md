# Decisions

Each entry says what was decided, why, and what it costs. Entries marked
**Watch** are the ones most likely to need revisiting.

## 1. One Swift package for Mac and iPhone (December 2026)

Both apps are SwiftUI on macOS 26 and iOS 26, sharing everything except
their navigation shells. The old `mac/` app, the Electron wrapper and the
web app were removed on 2026-12-21. **Cost:** no Windows, Linux or browser
client at all; the extension and Claude (MCP) are the only ways in from
elsewhere. Older OS versions are not supported, because Liquid Glass needs
26.

## 2. The apps talk to the HTTP API, not to the database directly

Writes go through the server's `/api/*`, which normalises urls, catches
duplicates, fetches titles and reconciles cards from notes. MCP and the
extension use the same code, so every client behaves the same. **Cost:** a
running server is required, locally too.

## 3. Local first: a full copy in SQLite plus an outbox

Every screen reads from the device, so there are no loading states and the
apps work offline. **Watch:** pulls fetch everything because the API has no
"changes since" endpoint. Fine at a few hundred items; past a few thousand,
add a `since` parameter to the list endpoints.

## 4. Field-level updates and a three-way merge for notes

Updates send only changed fields. Notes carry the server version they were
edited from (`baseUpdatedAt`); a stale edit is answered with 409 and merged
line by line against the common ancestor, keeping both sides where they
overlap (see `sync.md`, Conflicts). **Cost:** no CRDT, so two edits to the
same lines come out as both versions, mine first, for the person to tidy;
a card block is merged whole. **Watch:** the base is the whole notes text per
item, stored twice locally. Same-field conflicts on title and flags are
still last write wins.

## 5. Notes stay markdown; the editor styles markdown live

The editor works on the markdown text itself (TextKit 2) and styles it as you
type: headings look like headings, `**bold**` looks bold with its markers
faded, card blocks look like cards. The stored text is exactly what the web,
MCP and other editors read. **Watch:** this is not a true rich-text document
model, so some constructs (tables) show as styled source until they get their
own rendering. Math has its own: see "Math is typeset natively".

## 6. Cards are fenced code blocks

` ```card id=… ` blocks, specified in `../../server/docs/card-format.md`. Readable in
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

## 11. How ReadingCore is shaped

`Library` is the only object screens touch. It reads everything from the
local database at once (no empty first frame), keeps `items`, `cards` and
`settings` live with GRDB observation, and reloads after each of its own
writes. Item rows hold full notes, so a notes keystroke re-publishes the item
list; fine at a few hundred items. A card count is derived from the cards,
not stored on the item. The first-sync flag (`hasCompletedFirstSync`) and
`syncState` live on `Library`, not `Session`, because the sync engine belongs
to the library. The local database has no foreign keys: deleting an item
deletes its cards in the same transaction, and full-text search is kept in
step by triggers. **Cost:** the FTS delete on an item edit scans the index,
measured well under a millisecond at 1,000 items with 3 KB of notes each.

## 11. DesignKit: how the look carries over to two platforms

The Mac kit's look is kept as is (DM Sans and DM Mono, Tabler
icons, quiet density, glass used sparingly). What changed to serve iOS 26:

- **Icons are drawn, not loaded.** iOS cannot load an SVG file as an image,
  so `IconArtwork` parses the Tabler `<path>` data (including arcs) and
  `Icon` draws it in a `Canvas`; it follows `foregroundStyle` on both
  platforms. Places that only take an image (menu items, swipe actions) get
  the same drawing rendered once through `ImageRenderer`. The `claude` and
  `google` brand SVGs were dropped from the set; `GoogleMark` draws the
  four-colour G for the sign-in button.
- **Type and density step up on iPhone.** One `TextStyle` scale per
  platform (Mac 11/12/13/15/20/28, iPhone 12/14/16/18/24/34), button heights
  32/40/48 instead of 24/28/32, list rows 52 instead of 26. Tokens still
  come from `Theme`; only the metrics differ, in `Theme.isPhone`.
- **Resources:** `Package.swift` copies `Resources/Fonts` and
  `Resources/Icons` separately: a folder named `Resources` inside an iOS
  bundle makes codesign reject the bundle.
- **Generated token files** (`Theme.generated.swift`, `TablerIcon.generated.swift`)
  were copied with `public` added; regenerate them from the web tokens with
  the same edit if the generator is ever run again.
- **Haptics are a fixed vocabulary** (`Haptics`), prepared generators, no-ops
  on the Mac.

## 12. NoteEditor: styling by attributes, hiding by tiny font

The editor never changes the text to style it. A line scan (`MarkdownParser`)
classifies lines and fenced blocks on every edit (cheap), a pure
`MarkdownStyler` turns a line into inline runs, syntax markers and a block
decoration, and `StyleApplier` writes them as attributes on only the edited
lines and the blocks whose extent changed (`DirtyRegions`).

- **Hidden markers are a 0.01pt font with a clear colour**, not removed
  characters, so the stored text is exactly the markdown and caret movement
  still steps over them (one keypress per hidden character: backspace at the
  start of an item removes the whole marker to compensate). Markers show,
  faded, on the lines the caret or selection touches; a caret inside a code
  block shows its fences.
- **Cards, code blocks, checkboxes, bullets, quote bars and rules are drawn
  by an `NSTextLayoutFragment` subclass** from a `BlockDecoration` attribute.
  Their source text is hidden. Tasks keep the checkbox even with the caret on
  the line.
- **The TextKit 2 stack is built by hand on both platforms.** On iOS
  `UITextView(usingTextLayoutManager:)` silently drops a delegate set on its
  layout manager, so no custom fragments are ever created; supplying our own
  `NSTextLayoutManager` through `UITextView(frame:textContainer:)` fixes it.
- **Restyling runs in `didChangeText` / `textViewDidChange`**, not in a text
  storage delegate, because NSTextContentStorage owns that delegate. Cost: one
  extra layout pass per edit.
- **Cards are written with `CardFormat.write`.** The format writes an empty
  side as no lines, but the editor keeps an empty line for the caret; the
  parser drops blank edge lines, so it normalises on the next save.
- **Make flashcard** converts whole-line selections in place; a selection
  inside a paragraph leaves the paragraph alone and inserts the card after it.
  Markers reveal only while the editor has focus. After restyling, the dirty
  lines' layout is invalidated explicitly: without it iOS kept stale fragments
  (no card surface, no bullets) after programmatic edits.
- **Card and code rows paint the selection themselves (Mac).** NSTextView
  draws its selection behind the layout fragments, so an opaque surface hid
  it. Each block row paints the selected part of its text over its surface,
  pre-blended to an opaque colour so neighbouring rows meet without a seam,
  and the engine invalidates the block rows an old or new selection touches.
  Surfaces reach a point down under the next row for the same reason.
- **The caret is fitted to its text**, 1.2em around the baseline, from the
  font beside it that is not a hidden marker. Lines are set taller than
  their text, and the system sizes the caret to the line (and to a marker's
  0.01pt font beside one). On the Mac this resizes the system's
  `NSTextInsertionIndicator` each time it is placed; `drawInsertionPoint` is
  no longer called.
- **Rows never change height when their syntax shows**: fences, card rows
  and rules keep one height, and a shown "- " is kerned to the dot's hang, so
  moving the caret never moves the text. A link's brackets and url show only
  while the caret or selection is at that link, not on its whole line: a long
  url reflowed the paragraph each time the caret entered it. Bullets, tasks
  and numbers share one text column. Return after an opening fence with
  no closing one closes it; an unclosed block's surface still closes at its
  last line.

## Widgets: ReadingCore imports WidgetKit (for the reload call only)

`WidgetReload` calls `WidgetCenter` under `canImport(WidgetKit)` so the app's
own `Library` can ask for rebuilds with no hook in the shells. WidgetKit is not
used for any view; ReadingCore still draws nothing.

## Widget buttons rate cards from the extension

Review's Show answer and Again/Good run as App Intents in the widget
extension, writing through `Library.openLocal()` into the shared database.
No sync runs there; the outbox drains when the app next opens. A rating is
skipped if the card is no longer due (rated elsewhere meanwhile).

## 12. Review ratings are written one card late

Undo must not leave the server with a rating the person took back, and the
API has no way to set a card's schedule. So `ReviewModel` holds the last
rating and writes it to `Library` when the next card is rated, the run ends
or the app goes to the background. **Cost:** Undo goes back one step only; a
rating is lost if the app is killed on the last card before the summary is
left. Restoring a deleted item (the Undo on delete) re-creates it on the
server with new cards, so the card schedules are kept locally only until the
next pull.

## Mac: a main window and page windows, palette on ⌘K, link on ⌘⌥K

- The main window is a single `Window` scene, so a
  `readinglist-app-dev://item/<id>` link opens in the running window instead
  of a new one. Pages opened on purpose (⌘-click, drag, ⌘⌥N) are a separate
  `WindowGroup` that takes no links and is not restored at launch.
- `AppModel` is one window's; what windows share moved to `AppCore`. The menu
  bar acts on `AppWindows.front`, the last window used, rather than on a
  focused value, which is nil while Settings is in front.
- One review of the due cards at a time: asking for a second brings the first
  forward. Two would ask the same cards. A card rated in another review
  (an item's own cards) leaves every other queue.
- A dragged row's payload is visible to this app only. With a link or text in
  it, Finder would take the drop on the desktop and leave a file there.
- ⌘K is the command palette (go to item), as in the spec; the editor's Link
  shortcut moved from ⌘K to ⌘⌥K. ⌘P also opens the palette (a hidden shortcut
  in `MacShell`; Print is removed).
- The palette's `/` mode lists full-text hits grouped under their item, and
  picking one opens the item and scrolls the editor to the first match
  (`EditorReveal`, `NoteReveal`).

## Backslash escapes are hidden like other markers

Notes written by the web editor escape punctuation (`\~50PB`, `\*`). The
backslash before ASCII punctuation is a marker: faded while the caret is on
its line, hidden elsewhere, never removed from the text. Unescaping on load
instead would change the stored markdown on the next save and could turn
literal characters into syntax (`\*a\*` becoming italic).

## Overlay scroll bars, whatever the setting

With a mouse attached, macOS's Automatic setting gives every scroll view the
legacy bars: a permanent grey track that takes a gutter out of each list.
The app sets its own `AppleShowScrollBars` preference to `WhenScrolling` at
launch (`Apps/Mac/OverlayScrollers.swift`); the app's domain outranks the
global one, so bars are thin and appear only while scrolling or hovering.
Replacing `NSScroller.preferredScrollerStyle` was tried first and did not
reach every SwiftUI scroll view: Settings kept a legacy gutter.

## Images are cached decoded, not loaded by AsyncImage

AsyncImage keeps nothing: in a lazy list every row that scrolled back into
view fetched and decoded its favicon or preview again, drawing empty
meanwhile, which made scrolling hitch and flicker. `CachedImage` (DesignKit)
keeps decoded images in an NSCache shared by every row, and a row that has
been seen draws its image in its first frame. The shared cache is the one
exception to "no singletons besides AppModel": it holds no app state, and
NSCache empties itself under memory pressure.

It takes a list of sources, best first. A site's stored icon is often an SVG,
which AppKit draws and UIKit does not, so those icons were missing on the
iPhone only; Google's PNG for the host is the second source. A fetch that got
no answer used to count as a check, so one bad moment on the network left the
fallback glyph for an hour. Failures now retry after 5 seconds, then up to a
minute apart, while the image is on screen. **Watch:** test an icon change on
the iPhone, not only the Mac.

## Transparency overrides the system's own setting, per app

macOS keeps its glass setting (System Settings, Appearance) as
`NSGlassTintAmount`, 0 clear to 1 tinted, in the global defaults. AppKit reads it
through the app's defaults, so writing the same key in our own domain overrides
it for this app only, and removing it matches the system again. Every glass
control follows without an environment value threaded through DesignKit.
`Transparency` (Features) owns it. Kept on this Mac, not synced: it answers to
this Mac's setting and desktop. The iPhone app has no such setting.

- **The key is not documented** (seen on macOS 27.3). If an update drops it, the
  slider stops moving the buttons and fields; nothing else breaks.
- **A changed default alone shows only at the next launch.** Posting
  `accessibilityDisplayOptionsDidChangeNotification` inside the app makes glass
  on screen read it again.
- **The sidebar ignores the tint**, so the app moves it itself. Below the
  system's setting, `Theme.sidebarSolid` covers the glass, solid at 0. Above it
  the page behind the glass fades out, so the desktop comes through the frost.
  It stops there on purpose: `NSGlassEffectView`'s clear style shows the desktop
  unblurred, and the list on it can't be read.
- **Pages stop at the sidebar's edge** (`pageBackground`). The split view runs
  them on beneath the sidebar, where an opaque page hides the desktop. A new page
  needs `pageBackground`, not `background(Theme.background)`.
- **The Settings window's sidebar** only turns solid: its window is opaque.

## Glass containers do not wrap the iPhone bottom bar

`GlassEffectContainer` around the bottom bar's round buttons stopped their
taps (Settings and New did nothing). The buttons are glass on their own.

## Settings are merged on the server, not appended

A legacy settings row stored as a JSON array made the server return the
defaults, and the `||` jsonb merge appended each change to the array, so
every switch snapped back. `parseSettings` folds an array (later entries
win), and `updateSettings` locks the row, merges in TypeScript and writes
the whole object (`server/docs/notes/settings-snap-back.md`).

## The Mac's title bar is the system's

Pages scroll under the title bar and get the system's edge there: glass
blur with a dividing line. The toolbar background stays visible, since
hiding it removes the edge altogether. A soft, drawn fade was tried and
looked out of place; `.scrollEdgeEffectStyle(.soft)` does not reach the
NSScrollView behind a SwiftUI `ScrollView` under a window toolbar. The
item's notes are an AppKit scroll view, so they run under the bar
(`ignoresSafeArea`), inset their content by its height, and report scrolling
from that inset.

## Link previews are photographed locally

Clicking the link pill under an item's title grows it into a small browser
window showing a still picture of the page (`DesignKit/App/LinkPreview.swift`).
The picture is taken in the app (`Features/Item/PageSnapshots.swift`): an
offscreen `WKWebView` at 1280 by 800, in a borderless window far off screen
on the Mac (WebKit draws only inside a window), with a non-persistent data
store so no cookies are kept, photographed 1.2 s after the load ends, and
given up after 20 s. Pictures are kept as JPEGs under the app's caches
folder, so a second look is instant. Taking starts when the pointer reaches
the pill. No server or third-party screenshot service is involved.

## The item page's bar arrives with the small title

On the Mac the title bar's glass is hidden until the large title has fully
left the window, then the glass and the one-line title appear together
(`ItemView.scrolled(to:)`). Showing the glass earlier, as soon as anything
scrolled under it, blurred the large title behind a bar that had no title
of its own, which read as a mistake. The large title scrolls up through the
clear bar as plain text instead.

The small title is the window's own (`navigationTitle`), without the favicon.
It used to be a toolbar item with one, but a toolbar item never shortens to
fit: in a narrow window it pushed the item menu into the system's "»" button,
even while the title was still invisible. Capping its width from the page's
did not help, since the toolbar kept the old size when the window shrank.

## Dark mode's blue is deeper than the web's

The web pairs a pale dark-mode blue (oklch 0.76 0.11 260) with near-black
text on it. macOS and iOS draw white on the app's accent themselves (the
highlighted row of every native menu, glass tints, toggles), and white on
that pale blue read as washed out, worst on a red Delete. The native apps
use oklch 0.62 0.19 257 (#2b83f5, close to the system's own dark blue) for
`Theme.primary` and the AccentColor asset in dark, with white on it.

## The app icon is an Icon Composer document

`Icon/AppIcon.icon` is the only icon source, compiled by Xcode for both apps:
a blue gradient (`Theme.primary`) under one glass bookmark layer. Dark mode
swaps to a warm near-black ground with the bookmark in the dark-mode blue,
the way Apple's own icons do; tinted and clear are derived by the system.
Edit it in Icon Composer and check every rendition with `ictool` (inside
Icon Composer.app) before committing. It replaced hand-made PNG sets, which
had no dark, tinted or glass versions. **Watch:** XcodeGen gives the bundle
the type `wrapper.icon`; actool compiles it, but if a new XcodeGen changes
that, the icon silently falls back to none.

## Open tabs are read from the browsers with Apple Events, on the Mac

The sidebar's Open tabs section lists items open in a browser tab, and
Open link goes to that tab instead of opening a second copy
(`Features/Browser/`). Tabs are read with JavaScript for Automation in
`osascript`, off the main thread: NSAppleScript is not safe off it, and on
it a busy browser stalls the window. Reads happen when the app comes to the
front and every 10 s while it stays there, never in the background.

Each running copy of a browser is addressed by process id
(`Application(pid)`), which is why the scripts are JavaScript and not
AppleScript: AppleScript can only name an app, and with two copies of Chrome
open (Playwright's beside yours) macOS picked the test one, so the section
stayed empty. Addressing by pid also never launches a browser. A copy that
takes no Apple Events (Playwright's answers -2700) is skipped. `osascript`
is killed after 4 s, since JavaScript has no `with timeout`.

It is off until turned on in Connections, so the Automation prompt appears
when asked for, not on launch; the choice is per Mac (UserDefaults), not in
the synced settings, because the permission is. Tab urls stay in memory.

Chrome, Brave, Edge and Chromium share one dictionary; Safari has its own
and no tab ids, so its tabs are found again by url. Firefox and Zen have no
`tab` class, so they would need a browser extension. Two traps from the
Electron version: a Chrome tab id compared bare never equals anything (coerce
it to a string), and a script that matches nothing still exits 0. Matching uses
`URLMatchKey` (ReadingCore), looser than duplicate detection.

**Watch:** release builds are ad hoc signed, and macOS keys the Automation
permission to the signature, so each new build may ask again.

## Adding a link is the chip itself

An item without a link shows an "Add link" chip where the link pill would
be; clicking it grows the same capsule into a field (also Edit link in the
item menu and ⌘L). Return or clicking away saves, Escape cancels, and text
that isn't a link stays in the field outlined in red. The favicon replaces
the link icon as soon as the text is a valid link. A changed link drops the
stored favicon, on the client and the server, so the new site's icon is
fetched. Which item is editing its link lives on `AppModel.editingLinkId`,
read by `ItemLinkChip` itself: the Mac header is hosted in the notes
editor through `rootView` reassignment, and state handed down to it that
way changes without animating.

## The sidebar's edge is our own resize handle

On macOS 26 the split view's divider moves the Mac sidebar but never shows
the resize pointer (a bare `NavigationSplitView` behaves the same), so
nothing said the edge could be dragged. `SidebarResizeEdge` is an 8pt
SwiftUI strip with `pointerStyle(.columnResize)`, laid over the whole split
view at the sidebar's measured width (6pt over the sidebar, 2pt over the
page). Dragging it moves the `NSSplitView`'s divider, clamped to the
column's min and max.

`navigationSplitViewColumnWidth` must be the last modifier on the sidebar.
With `onGeometryChange` or `toolbar` outside it, SwiftUI silently dropped it:
the split view item kept a 140pt minimum and no maximum, so dragging the real
divider, just past our strip, squashed the sidebar to 140pt. Verified by
reading `minimumThickness` off the `NSSplitViewItem`.

The first version, an AppKit view inside the sidebar column with a cursor
rect and `cursorUpdate`, never changed the pointer, and neither did a
`pointerStyle` or an explicit `NSCursor.set()` inside a column: each column
is its own hosting view, and the root `NSHostingView`'s `cursorUpdate`
sets the arrow back on every mouse move (found by logging every
`NSCursor.set`). Only a pointer style laid on from the root holds. On a
note, the text view's I-beam still wins just right of the line, which is
why the strip sits mostly over the sidebar. Verified by moving the mouse
with CGEvents and reading `NSCursor.currentSystem`, not by eye.

## The Mac item header reports its own height

The header (title, link, preview) is hosted in the notes' scroll view, which
needs its height to place the notes. Measuring it when `rootView` changed read
a stale height: `ItemLinkChip` reads the model in its own body and had not
updated yet, so opening the preview left the header a few hundred points short.
Hosting centres content that doesn't fit, so the title went above the top of
the page, where no scrolling reaches. `MacEditorDocument` now takes the height
SwiftUI reports after layout, and draws the header at the top of a fixed tall
canvas under the notes, as the iPhone does, so nothing is ever centred.

The notes are always placed at that height straight away, and only their
drawing glides there (an additive layer animation). Animating the frame itself
with `animator()` could be dropped by AppKit while the window was first
appearing, with nothing to put it right: the app opened with the notes on top
of the link preview. While a page opens nothing glides at all.

## The Mac notes lay out all their text to measure the page

TextKit 2 only estimates the height of text it has not laid out. Laying out
just the last line and taking its bottom kept the estimate for everything
above it, so a long note with cards could get a page too short to scroll to
its end. `MacEditorDocument` lays out the whole note before measuring; text
already laid out is not laid out again.

## Return in the palette is picked by the panel, not the field

On the Mac a `TextField` can keep an old `onSubmit` closure until its text
changes. The arrows move the palette's selection without touching the text, so
Return picked the row that was selected before them. The field now only counts
submissions and the panel picks in `onChange`, which always sees the current
rows and selection. Do the same wherever `onSubmit` needs state that changes
while the text does not.

## Code is highlighted by our own small tokenizer

Fenced code in the notes editor and in read-only markdown is coloured by
`CodeHighlighter` (DesignKit): one left-to-right pass that finds comments,
strings, character literals, numbers and words, with a table per language
(`CodeLanguages.swift`) for keywords, built-in types and comment and string
syntax. It covers the languages the web app highlighted, plus Swift and
LaTeX (also the source of math while it is edited, or when it can't be read).
We chose this over Highlightr/HighlightSwift (highlight.js in
JavaScriptCore: about 1 MB of JS, slow to start, and asynchronous, which
doesn't fit a styling pass that runs on every keystroke) and over
tree-sitter (a compiled grammar per language, heavy for notes' snippets).
The cost is that it reads words, not grammar: a function name isn't told
apart from a variable. The editor tokenizes each code block whole, once per
restyle pass (`CodeTokenCache`), because comments and strings can span
lines; a 1,000-line block takes about 4 ms in a release build. Tokens set
only the colour, never the font, so highlighting can't move the text.

## Math is typeset natively

LaTeX in notes and cards is laid out and drawn by SwaTex, a Swift port of
KaTeX's layout over Core Text (MIT, half a megabyte of fonts). No web view:
one per formula is slow, blurs selection and never sits on the text's
baseline. SwiftMath, the older choice, reads far less LaTeX. **Watch:** SwaTex
is young and nearly one person's work, so only `MathFormula` imports it and the
version is held to its minor; replacing it means rewriting that file.

- **What counts as math** (`MathScanner`, shared by the editor and read-only
  markdown): `$x$` with no space inside the dollars and no digit after the
  last one, so prices stay prices, `$$x$$` in a line, and blocks between lines
  of `$$`. An odd `$$` never swallows the rest of the note.
- **The text stays the markdown.** The content storage's delegate hands
  TextKit a paragraph where each formula is one attachment followed by
  zero-width joiners up to the source's length, so every offset still matches.
  It has to be U+200C: after a word joiner UIKit ignores the attachment's
  height and tall formulas ran over the lines around them. An equation's
  attachment fills its line with the formula drawn in the middle, so a
  selected one highlights as an even block.
- **Math opens on purpose.** Other syntax shows when the caret reaches its
  line; LaTeX is long and reflows the paragraph, so a typeset formula counts as
  one character and the caret steps over it (`EditorEngine.snapped`). One
  formula at a time can be open (`OpenMath`). Math that is empty or can't be
  read has nothing to click, so there the caret alone opens it.
- **The live result keeps up with half-typed LaTeX.** Open braces are closed
  for it, and while the source still can't be read it holds the last result,
  dimmed, with the problem. An equation's source looks like a
  code block and its result sits on the page under it, where the closed
  equation would be, not in a box with it. The source, inline or not, has a
  `latex` code block's colours. The result is drawn in the spacing after
  its last line. The text's last paragraph gets no such spacing, so there the
  fragment adds it as a bottom margin.
- **AppKit's undo moves the selection before it reports the edit**, with the
  document still describing the old text. `selectionDidChange` waits when the
  lengths differ; it crashed otherwise. Undoing a command's edit may not
  call `didChangeText` at all, so `NoteTextView.undo` reports the change itself;
  without that the undone text was neither restyled nor saved.

## Mac review: the card becomes its block in the notes

The first version showed the notes in a split beside the card: two copies of
the same text, and the card moved to make room. Now `NotesPassage` (shared with
the iPhone; the pages are `MacReviewPage` and `PhoneReviewPage`) lays the
real `ItemView` under the card, scrolled by `NoteCardAnchor` so that the
card's block sits under it. The card's surface settles into the block's while
the rest of the notes fades in, and only then does the card, by now the same
picture, fade out.

- The review card is set line for line as the notes set a block
  (`TextStyle.note`, the "Back" row's height around its hairline). A plain
  crossfade between two settings of the same text read as a smudge and a snap.
- The card is a `compositingGroup` while it fades: without it each layer
  fades alone, and the text dims halfway.
- The answer unfolds in an overlay on the way in. Revealing the card itself
  would recentre it, so that waits until the card is hidden.
- The title bar's items stay put and hand over by opacity (`MacReviewBar`),
  and the bar has no system glass in review: swapping items blinked, and
  changing `toolbarBackgroundVisibility` mid-way stalled for three frames.
- The bar's title is a toolbar item so that it can fade, and those never
  shorten to fit: `MacReviewPage` works out its room and a new width remakes
  it. Without that a long title made Undo and End vanish in a narrow window.
- A card near either end of the notes can't scroll all the way; the card
  glides the difference instead.
- Judge changes here from a 60 fps recording of `-screen review:return`, not
  from stills: every frame of the motion should differ a little from the last.

## iPhone review: the Mac's flat card, still swiped

The iPhone had a deck of tall white cards that flipped, unlike anything on the
Mac. It now shows the same `Flashcard` as the Mac, set the same way.

- Swipes stay, all four of them. Up and down clash with scrolling, so a card
  taller than its page rates sideways only. SwiftUI's `DragGesture` can't
  choose by direction, so the drag is a UIKit pan (`CardPan`) that declines a
  mostly vertical one, and the scroll view waits for that answer.
- The rating's label sits in the space the card leaves, not on the card, where
  it covered the text or hung over its edge.
- A thrown card is a copy (`FlyingCard`) laid where the card was, so the next
  card is in place at once.
- The card turns into its block in the notes, as on the Mac. That only works if
  the two set their text alike: the card's side padding is the block's inset,
  the block keeps that inset on its right too, and `TextStyle.leading` is not
  rounded on iPhone, where half a point a line slid the answer off its twin.
- The review ignores the keyboard, so after an edit the card settles where it
  was before.

## The same item open in two windows

`ItemView` saves its notes only when they differ from the text it last took
from the library (`savedNotes`), not from what the library has now. Taking
over the other window's text used to schedule a save of its own, which could
write an older copy over the last words typed there.

## Stickies live in the notes

The short note under an item in the lists is a fenced `sticky` block in its
notes (`../../server/docs/sticky-format.md`), not a field on the item. It syncs,
merges, searches and undoes with the notes, needs no migration, and older ones
stay where they were written. **Cost:** the lists parse notes to draw a row, so
`StickyFormat.current` gives up early on notes without the word.

- The last one wins, by place and not by time: blocks carry no date. An empty
  last one clears the row.
- The fences never show, not even with the caret inside, unlike a code block's.
  So the caret skips their rows, and a delete that would cut one is widened or
  refused (`EditorEngine+Sticky.swift`).
- A merge treats one as a unit, like a card, so two edits can't leave half a
  fence.
- A search snippet takes the sticky's place in a row: it says why the row is
  there.

## The Mac's confirmation popover is drawn in the window

`confirmPopover` (`ConfirmAnchor`, `ConfirmOverlay`) is not a system popover.
`NSPopover` centres itself on its control and only moves for the screen's edge,
so from the buttons at the end of the title bar it hung out of the window. Ours
stays inside and moves its arrow instead.

- The overlay goes in the window's frame view, above the content view: the
  title bar is drawn over the content, and has to dim too.
- It never takes the focus. A key monitor answers Return and Escape, so the
  review still has its keys after a Cancel.
- The iPhone keeps the system alert.

## Lists are items (December 2026)

A list is a row in `items` with `kind = 'list'`, plus a `list_items` table of
who is in what. A list has a note with cards of its own, and everything that
makes a note work (the editor, card sync, the three-way merge, search, undo,
MCP) is built on items; a separate table would have needed a second copy of
each, or a nullable owner on every card. **Cost:** every query that means
"things to read" must leave lists out. `Library.items` does that once for the
apps; the server does it per query. **Watch:** a new count or listing written
straight against the table.

- **An app from before lists** shows one as an ordinary note and groups by date.
- **Undoing a delete** restores the note, colour, place and items. The server has
  already dropped the list's cards by then, so their schedules start again there,
  as they do for a deleted item.
- **Folding is per device**, not synced: a phone and a Mac show different amounts.
- **Header, two targets.** The name opens the list's page and the chevron folds, so
  neither needs a modifier or a menu.
- **Menu icons are not decorative images.** An iPhone menu drops an item whose
  image is `Image(decorative:)` from the accessibility tree, so VoiceOver (and a UI
  test) could not reach it. `Icon.menuImage` gives them an empty label instead.

## The sidebar and All items are grouped and sorted apart (December 2026)

They shared one setting, changed in Settings, so tidying one list rearranged the
other. Each now has its own three (`Settings.sidebar`, `Settings.page`), set
from a menu beside its search. The iPhone's panel follows the sidebar's, and a
list's page follows All items.

- **The sidebar's start from the defaults**, not from what the shared ones were:
  falling back to All items' while unset would keep the two tied together until
  the first change.
- **The server names the keys** and drops ones it doesn't know from a patch, so it
  has to be deployed before an app that sends new ones, or the choice snaps back.

## An empty note scrolled by the title bar's height

The notes run under the title bar, and the clip view's height counts the part
the bar covers. `MacEditorDocument` made the page at least that tall, 52pt more
than can be seen, so a note with nothing in it scrolled. The least height now
leaves the clip view's insets out, and a page that fits has no bounce either.
**Generalises:** under `ignoresSafeArea`, visible height is bounds less insets.

## Button menus are placed by us, inside the window

SwiftUI's `Menu` hangs below its button from the leading edge and moves only for
the screen's edge, so the sidebar's Group and sort and the item menu opened outside
the window. `WindowMenu` (DesignKit) turns the same SwiftUI content into a system
menu (`NSHostingMenu`) and pops it up where `MenuPlacement` says: under the button,
over it when only that fits, slid in from the side. **Cost:** it opens on the
click's release, so press, drag and let go no longer chooses. The iPhone keeps
`Menu`.

## A list is dragged by us, not the system (December 2026)

A system drag carries a picture and leaves the row where it was, so reordering was a
line between headers. `ListDrag` follows a `DragGesture` instead: the group is
drawn again over the sidebar or All items on glass (`LiftedList`), and its own place in the list is
an empty gap that moves.

- **The gap is computed, not measured** (`ListReorder`). While the groups slide, their
  frames say where they are, not where they will be, and the drag would flip back and forth.
  A group's height must not depend on its place, so the room above the first is separate.
- **The lifted group is outside the page's `.animation(_:value:)`s**, which would take
  over how it settles when the new order is saved.
- **The tilt is in the glass's shape** (`TiltedPane`). Glass turned with `rotationEffect` grows
  to its bounding box, so the pane swelled as it swung.
- **In All items a list is one child of the lazy stack**, header and rows together, or there
  is no one view to lift. The rows of a list on screen are all built; dates stay loose rows.
- **`ScrollPosition.scrollTo(y:)` counts from the content's top**, `contentOffset` from under
  the title bar. Mixing them up left All items still when a list was held at its end.

On the iPhone (`PhoneListDrag`) the header has a menu on a hold, and the rows are loose
cells of a `List`, for their swipes. So:

- **Not the system's drag there either.** It hands over from the menu only when the finger
  moves away from it; towards it, the finger chooses, and Delete list is the nearest. A list low
  on the screen has its menu above it, so it could not be dragged up.
- **Opening the menu takes the touch away** from every recognizer and offers it again, as a
  new one, on the menu's cover of the window. Two recognizers on the window share the job:
  `press` has the touch until then, `handover` takes the new one, only while `press` still holds.
  A long press recognizer, or SwiftUI's wrapper for one, never began: the menu's or the button's won.
- **A group's height is added up from its rows** (`ListDragRows`), as no view holds them.
- **A modifier that measures a row goes before `listRowInsets`.** After it, the list lost
  the insets and gave the rows its own.

## The Mac app updates itself (December 2026)

`release-mac.yml` publishes a GitHub release (`mac-v1.0.670`) whenever Check passes on
main and the Mac app changed since the last one. `Updater` asks GitHub for the latest
release on launch and on coming to the front, hourly at most, and says so in a
notification; the download runs in the background, and Settings, General follows it.

- **Our own, not Sparkle.** Its window blocks, and its care for sandboxes, deltas and old
  systems is for apps with many users. **Cost:** the swap is ours to keep working.
- **The version counts commits.** `MARKETING_VERSION` in `project.yml` gives the first two
  numbers, `git rev-list --count HEAD` the third and the build number, which is what is
  compared (`scripts/prod-env.sh`). A build installed from a branch with more commits than
  main is therefore "newer" until main catches up.
- **A script swaps the apps after the app has quit** (`UpdateInstaller.swapAfterQuit`): two
  renames on one volume, with the old app put back if the second fails.
- **Trust is GitHub over HTTPS**, plus GitHub's checksum, the bundle id, the build number
  and an intact signature. The app is ad hoc signed, so that signature says nothing about
  who made it: whoever can publish a release here can ship an update. Sign the archives
  before giving the app to other people.
- **Only release builds have a feed** (`RL_UPDATE_FEED`), so development builds never check.
  `-fake-update <stage>` shows each stage for screenshots.

**Watch:** each update is a new ad hoc signature, so macOS may ask again for Automation
(Open tabs). The release runner builds with Xcode 26, this Mac with 27, so a system
control can look different in a release than in a local build. GitHub's macOS machines can
be out for hours; `scripts/publish-mac.sh` publishes from this Mac instead.

## Reviewing a list (December 2026)

`ReviewQueue.Scope.list` holds the list and who was in it when the run started. Due cards
skip items hidden from review, as Flashcards does; all cards include them, so the run is
as long as the count beside the list says.

## A page is opened again where it was left (December 2026)

`DetailView` builds a page anew on every navigation, so All items and Flashcards lost their
search and scroll. `PagePlace`, on the window's `AppModel`, keeps them (with the keyboard's
cursor and the Due / All choice) until the app quits or the account changes. Notes still open
at their top.

- **A row and where it was, not the scroll offset.** A lazy list guesses the height of rows it
  has not drawn: put back to the same offset, All items was nine rows off.
- **On the Mac one `scrollTo` does it**, with an anchor worked out to put the row at that
  height. It may lie outside 0 to 1.
- **An iPhone `List` takes only the top, middle or end as an anchor**, and centres the row for
  anything else. So the row goes to the top, says where it landed, and `ListScroller` moves the
  collection view the rest of the way, before anything is drawn.
- **The keyboard's cursor is kept too**, or the list taking the focus would put it on the
  first row and scroll there.

## Links to items are pills over plain markdown (December 2026)

A link to an item is stored as `[Title](readinglist://item/<id>)`, so the server, MCP and
other editors need nothing new. The editor draws it as a pill, the way it draws a formula:
one attachment stands in for the source, with the same length, and the caret passes it whole.

- **A click opens it**, though a click on a web link only places the caret (⌘-click opens).
  A pill has no place inside for a caret. On the iPhone a tap opens it while typing too.
- **Only the apps' own schemes make pills.** `https://…?item=` stays a web link, since any site
  may have such an address.
- **The words are the note's, not the item's.** Renaming an item leaves its links as written;
  the icon follows the item. Rewriting them would mean edits, and merges, in notes nobody
  touched. **Watch:** a title typed with a mistake stays in every link made before it was fixed.
- **`[[` is only a way to type.** A pick replaces it with the link. Brackets a command wrote are
  left out of what is saved while the menu is open (`savedText`), so an autosave, a sync or
  leaving the page can't strand them; brackets typed by hand are the note's own text.
- **Search leaves out `readinglist://item/`**, or "item" and "readinglist" would find every
  note with a link. It is done in the index's SQL triggers, not a custom function, so an older
  build can still write to the same database.
- **The iPhone's toolbar keeps seven tools:** bullet list and task list share one button, which
  made the room for the link.
- **Nothing lists the items that link here.** "Linked from", under the notes, was removed: Back
  and Forward already lead between linked items.
- **Cards in review show these links as blue words**, not pills. They open the item.
- **Watch:** VoiceOver reads a pill's source, address and all, as it does a formula's.

## Search forgives typos (December 2026)

A search that finds nothing is tried again with each word swapped for the nearest ones there
are (`TypoCorrection`): one mistake in 4 to 7 letters, two in longer words, none in shorter
ones or numbers. Full-text search takes its words from the index (`searchTerm`), Go to item
from titles and domains, Flashcards from the cards.

- **Only when nothing matches**, so a search that works keeps its results, order and speed.
  **Cost:** a typo that is also in a note finds that note and nothing else.
- **Compared with the start of words too**, as a search runs on every keystroke and the last
  word is usually half typed. A whole word as near wins, or "cats" would find "category".
- **Results carry the words that found them** (`matchedQuery`). Highlighting or scrolling to
  what was typed would find nothing.
- **Not SQLite's trigram index.** One wrong letter in a short word breaks most of its
  trigrams, and the index would be much bigger.

## The neutrals have no hue (December 2026)

Khalid asked for greys that are "more neutral, not warm". Every neutral kept its lightness and
lost its chroma (it was 0.002 to 0.01 at hue 70 to 85), in the apps, the server's pages and the
extension, so contrast is as it was. Colours with a meaning (accent, starred, ratings, lists,
Claude) are untouched. **Watch:** cool greys were tried in August and rejected twice; the
answer to "less warm" is no tint, not a blue one.

## Choosing and dragging several items (December 2026)

- **⌘-click chooses an item; it no longer opens a window.** That is what ⌘-click does in every
  Mac list. New windows are still in the menu, on ⌘⌥N and by dragging out.
- **Item drags are our own, not the system's** (`RowDrag`). The system draws a dragged group its
  own way, with a count badge, and it was to look like dragging a list: rows on a pane of glass.
  **Cost:** the pane stops at the window's edge, and items can't be dropped in another window.
- **The pane is drawn over the split view, and places come from real views** (`RowDragViews`).
  The sidebar and the page are separate hosting views, so no SwiftUI coordinate space covers both.
- **A row's gesture only starts the drag; an event monitor follows it.** The row can be scrolled
  out of the lazy stack, which ends its gesture.
- **Watch:** while the button is down, AppKit hands on only mouse events, so Escape never reaches
  a monitor or a key handler. `RowDrag.takeKeys` takes it from the queue.
- **Drops only add**, and only lists on screen take them. Taking out is in the menu.
