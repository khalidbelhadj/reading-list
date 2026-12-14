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

- One line each: favicon (about 24pt) and the title, cut with an ellipsis.
  Never wrapped, no second line (a search match may add one truncated
  snippet line). Rows are at least 48pt tall and every tap target is at
  least 44pt.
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
- **Make card** (also right-click, edit menu and ⌘⇧K): a selection that
  covers whole lines becomes the card's front in place; a selection inside a
  paragraph leaves the paragraph alone and puts the card right after it. The
  caret lands in the back either way.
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
- **Review** is a card stack: the current card on top, the next two
  peeking out beneath it, slightly smaller and offset, so it reads as a deck.
  Cards are clean surfaces with generous padding and the content font; the
  item's title sits small and quiet at the bottom of the card.
  - **Flip:** tap the card (or the Show answer button) and it turns over in
    a quick 3D flip (about 300 ms, a spring without bounce) to show the back
    under the front.
  - **Rate by swiping:** after the reveal, drag the card. Right is Good,
    left is Again, up is Easy, down is Hard. The card follows the finger and
    tilts a few degrees with it; past a threshold, a soft tint of the
    rating's colour and its label ("Good, 4d") fade in on the card, with one
    selection tick as the threshold is crossed. Releasing past it throws the
    card off screen in that direction with the release velocity and the next
    card rises into place; releasing short springs it back.
  - Before the reveal, a drag does nothing but a small rubber band, so a
    card can't be rated unseen.
  - The rating buttons stay along the bottom for taps, each with its next
    interval ("10m", "1d", "4d"); tapping one throws the card the same way.
  - **Undo:** a small button brings the last card back (it flies back in)
    and restores its schedule.
  - Skip is a small button. The header shows progress ("8 of 20") as a thin
    line, not a number wall.
  - The end: the deck empties, a short summary (reviewed, again) and Done.

### Feel

Haptics matter on the iPhone, and they are kept rare so each one means
something. These are all of them:

| Moment | Haptic |
| --- | --- |
| Card flips to the back | soft impact |
| A swipe crosses a rating threshold | selection tick (once per crossing) |
| A card is rated (swipe or button) | Again: rigid impact; Hard, Good, Easy: light impact, Easy slightly stronger |
| Review finished | success notification |
| A card is made in the notes | medium impact |
| An item is saved from the New sheet | success notification |
| Star, mark read (swipe or menu) | light impact |
| A full swipe that deletes | warning notification |

Nothing else vibrates: no haptics on scrolling, typing, opening the panel,
or ordinary taps. UI sounds follow the settings switch. Animations are quick
(under 300 ms) and never block input: the next card can be dragged while the
last is still flying away.

## Review and notes, back and forth (both)

While reviewing, the card's item is one tap away and the review waits for
you:

- **iPhone:** tap the item title on the card (or swipe the card's back
  face up into a sheet) and the item's notes open in a sheet over the
  review, scrolled to that card's block, which is briefly highlighted. Edit
  freely; swipe the sheet down and you are back on the same card, same side,
  with any edit to it already applied.
- **Mac:** ⌘O (or clicking the item title) opens the notes beside the card
  in a split, at that card's block; Escape or ⌘O again closes it. ⌘[ also
  returns from any item you navigated to.
- The review session never resets for this: position, progress and undo
  survive, and the queue is not rebuilt until you leave review.
- From an item, "Review this item's cards" starts a short review of just
  those cards; leaving it returns to the item.

## Mac

- A sidebar with the same sections as the iPhone panel, search and New at
  the bottom. Rows support trackpad swipes (same actions as iPhone) and a
  context menu.
- The item view: title, link, notes; the item menu in the toolbar.
- Keyboard: ⌘N new item, ⌘F search, ⌘[ and ⌘] back and forward, ⌘⇧K make a
  card from the selection, ⌘⌥K link, ⌘⌫ delete item. In review: Space flips, 1 to 4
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
| `/` prefix, or ⌘⇧F | Search notes and cards | Full-text matches in notes and cards, with a snippet; opens the item at the match |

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
