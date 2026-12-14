# Interaction design

How the two apps feel to use. The iPhone app is built around the thumb and
gestures; the Mac app around the keyboard. Both share screens from
`Features`; only the shells and a few gestures differ.

## iPhone

### The side panel

Modelled on the Claude iPhone app.

- The panel slides in from the left and pushes the item view aside (the item
  view stays partly visible, dimmed, with rounded corners). A swipe from the
  left edge anywhere opens it; a swipe left or a tap on the visible item view
  closes it.
- Top: the app title, large, left aligned.
- **Flashcards** row near the top, with the due count, opens the deck and
  review.
- **Starred** section, collapsible, then **Recent** (newest first), as plain
  text rows, generous height. "Show all" expands the full list in place.
- Bottom bar: a round settings button, a capsule search field, and a filled
  round **New** button. Typing in search filters the panel as you type
  (titles, links, notes and card text); a matching card shows its front under
  the item title.

### Rows in the panel

- **Swipe right:** star or unstar (gold fill, light haptic).
- **Swipe left:** mark read or unread; a full swipe left deletes, with an
  Undo notice for a few seconds.
- **Long press:** a preview (title, domain, the first lines of notes, card
  count) with Open link, Copy link, Star, Mark read, Hide from review, Delete.

### The item view

- A round glass menu button at the top left opens the panel; a round button
  at the top right opens the item menu (star, read, share, hide from review,
  delete).
- The title is large and editable in place. Under it, the link as a quiet
  chip: tap opens it in an in-app browser sheet, long press copies it.
- The notes editor fills the rest. Its keyboard toolbar has bold, italic,
  list, task, make card and dismiss.
- Tapping the **Card** label on a card block opens a card sheet: front and
  back fields, Review now, Delete card. Edits write back into the notes.

### Capture

- The New button opens a short sheet: if the clipboard holds a link, a chip
  offers it ("Paste link from clipboard: example.com"); otherwise a link field
  and a notes field. Save creates the item at once (it is local) and opens it.
  The title fills in when the server has fetched it.
- Later: a share extension, a Control Center control and App Intents for the
  same sheet (see Widgets).

### Flashcards

- The deck: every card grouped by item, each row showing the front and when
  it is next due. Swipe left deletes a card (removes its block from the
  notes, with Undo). Tap opens the card sheet.
- **Review** is a card stack, one card at a time, full width:
  - Tap to flip the card (a quick 3D flip) and reveal the back.
  - After the reveal, drag to rate: right is Good, left is Again, up is Easy,
    down is Hard. The card tilts with the drag and a soft tint and label show
    which rating a release would give. A rigid haptic on release.
  - The rating buttons stay along the bottom for people who prefer taps,
    each with its next interval ("10m", "1d", "4d").
  - Skip is a small button. The header shows progress ("8 of 20").
  - The end shows a short summary (how many reviewed, how many again) and a
    Done button.

### Feel

Haptics: light for star and read, success for a save, rigid for a rating.
UI sounds follow the settings switch. Animations are quick (under 250 ms)
and never block input.

## Mac

- A sidebar with the same sections as the iPhone panel, search and New at
  the bottom. Rows support trackpad swipes (same actions as iPhone) and a
  context menu.
- The item view: title, link, notes; the item menu in the toolbar.
- Keyboard: ⌘N new item, ⌘F search, ⌘[ and ⌘] back and forward, ⌘⇧K make a
  card from the selection, ⌘⌫ delete item. In review: Space flips, 1 to 4
  rate, S skips, Escape leaves.

### Commands

Every action is a `Command` defined once in `Features/Commands`: an id, a
title, an optional shortcut, a group, when it is available, and what it does.
The menu bar, the command palette and the shortcuts page are all built from
that one list, so they never disagree. Adding an action means adding a
command; nothing else.

### Command palette

The centre of the Mac app, modelled on VS Code's.

| Opens with | Mode | Finds |
| --- | --- | --- |
| ⌘K or ⌘P | Go to item | Items by fuzzy title and domain, recent first when empty |
| `>` prefix, or ⌘⇧P | Commands | Every available command, with its shortcut |
| `/` prefix, or ⌘⇧F | Search in notes | Full-text matches in notes and cards, with a snippet; opens the item at the match |

Typing switches mode by prefix, arrow keys move, Return runs, ⌘Return opens
an item's link, Escape closes. Matched characters are highlighted. The
palette opens instantly: everything it searches is local.

### Settings window

A standard macOS Settings window (⌘,) with tabs:

- **General:** appearance, sounds, list options (show read, grouping, sort,
  density).
- **Shortcuts:** every command and its shortcut, grouped, searchable,
  generated from the command list.
- **Connections:** Claude (MCP), the Chrome extension, devices.
- **Account:** email, sign out, sign out everywhere.

The shortcuts list is also under Help, Keyboard shortcuts. On iPhone,
Settings is a sheet with the same sections.

## Chat with Claude (both)

"Chat with Claude" opens a new chat in the Claude app with the item as
context, ready for you to ask anything. It is in the item menu, the command
palette (⌘⇧L on the Mac) and the iPhone item view's menu.

- The link is `claude://claude.ai/new?q=<text>`, the same one the web app
  uses. If the Claude app is not installed, `https://claude.ai/new?q=<text>`
  opens in the browser instead.
- The text is context only, no instruction or question:

  ```
  From my reading list:

  - Title: <title>
  - Link: <url>
  - Item id: <id>

  Notes:

  <notes>
  ```

  The item id lets Claude find the item through the MCP server when it is
  connected. Lines without a value are left out.
- Notes longer than 6,000 characters are cut at a paragraph break, followed
  by "(Notes shortened. Ask me to read the rest from my reading list.)", so
  the link stays within what the apps accept.
- Built by `ChatWithClaude.url(for:)` in `ReadingCore`, a pure function with
  tests.

## Setup (both)

1. Welcome: the app name, one line ("Save links, take notes, remember
   them"), and Continue with Google. On the local stack, also the dev user's
   email and password.
2. Sign-in in the system browser sheet.
3. First sync with a quiet progress line, then straight into the app.

No tour, no permissions asked up front.

## Settings and connections

Settings holds appearance (system, light, dark), sounds, and Connections:
Claude (MCP) with its status and how to connect, the Chrome extension, and
sign out (this device, or everywhere).
