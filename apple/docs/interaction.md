# Interaction design

How the two apps feel to use. The iPhone app is built around the thumb and
gestures; the Mac app around the keyboard. Both share screens from
`Features`; only the shells and a few gestures differ.

## iPhone

### The side panel

Modelled on the Claude iPhone app.

- The panel is a page that already lives to the left of the item view; opening
  pans across one canvas. The item view keeps its size and slides right by the
  panel's width (a hairline shadow on its edge, no scaling, no rounded card),
  and the panel drifts in with it from about 30% to the left. A swipe from the
  left edge anywhere opens it, tracking the finger one to one and settling
  with its velocity; a swipe left or a tap on the visible strip of the item
  view closes it. With Reduce Motion the panel fades in instead.
- Top: the app title, large, left aligned.
- **Flashcards** row near the top, with the due count, opens the deck and
  review.
- **Starred** section, collapsible, then **Recent** (newest first), as plain
  text rows, generous height. "Show all" expands the full list in place.
- Bottom bar, on Liquid Glass: a round settings button, a capsule search
  field, and a tinted round **New** button. Rows scroll on under it with the
  system's soft edge (`safeAreaBar`). Typing in search filters the panel as you type
  (titles, links, notes and card text); a matching card shows its front under
  the item title.

### Rows in the panel

- One line each: favicon (28pt) and the title, cut with an ellipsis.
  Never wrapped, no second line (a search match may add one truncated
  snippet line). Rows are 56pt tall (68pt with a search snippet) and every
  tap target is at least 44pt. Row glyphs are 26 to 28pt, the link chip's
  favicon in the item view 20pt, and the round header and bottom bar buttons
  carry glyphs of about 27pt. Tabler artwork only inks the middle three
  quarters of its box, so iPhone sizes are set larger than they look: menu
  icons render at 22pt.
- **Swipe right:** star or unstar (gold fill, light haptic); a partial swipe also
  shows Lists, which opens the picker.
- **Swipe left:** mark read or unread; a full swipe left deletes, with an
  Undo notice for a few seconds.
- **Long press:** a preview (title, domain, the first lines of notes, card
  count) with Open link, Copy link, Star, Mark read, Hide from review, Delete.

### Lists on the iPhone

- The panel's Group by, Sort by and Show read items are in its settings menu; All
  items has its own, beside its search.
- With Group by set to List, the panel or All items shows each list as a header
  with its dot, count and chevron, its items indented under it. The name opens the
  list's page, the chevron folds it, a long press has colour, order and delete.
- **Hold and move** lifts the list, its items with it, onto a pane of glass that swings from
  the finger, as on the Mac; the others make room, and the page scrolls near its ends. The
  menu a hold opens closes as the finger moves on.
- **Swiping a list's header** right stars it, left deletes it (it asks first).
- The picker is a sheet: tap to tick, or type a new name and tap "New list". It
  also opens from the chip under the title of an item that is in one.
- **Reorder lists** (a list's menu, or Group and sort) is a sheet of drag handles,
  the way to do it with VoiceOver.
- Deleting a list asks first, and says its items stay.

### The item view

- A round glass menu button at the top left opens the panel; a round button
  at the top right opens the item menu (Chat with Claude, star, read, share,
  hide from review, delete). Opening the panel slides the whole screen
  right; nothing fades or dims.
- The title is large and editable in place. Under it, the link as a quiet
  chip: tap opens it in an in-app browser sheet, long press copies it. The
  chips beside it are the same size (44pt) and move to a second line when they
  don't fit.
- The title and chip scroll away with the notes (the editor hosts them above
  the first line), so the page belongs to the notes. Once the title has gone
  under the top buttons, a small title with its favicon fades up between
  them, and the notes blur and fade under the bar (`ScrollEdgeFade`). At
  rest the top of the page is plain.
- The notes editor fills the rest and runs to the bottom edge of the screen;
  only its last line stops above the home indicator. Its keyboard toolbar has bold, italic,
  code (a menu: inline or a block), list, task, formula, make card and dismiss.
- Typing in the notes never moves the text around the caret: syntax that
  shows on the caret's line (a bullet's "- ", a block's fences) takes the room
  its drawn form had. Return after a just-typed opening fence (```` ```java ````)
  adds the closing fence and puts the caret inside. Selections show over cards
  and code blocks like anywhere else.
- **Make card** (also right-click, edit menu and ⌘⇧K): a selection that
  covers whole lines becomes the card's front in place; a selection inside a
  paragraph leaves the paragraph alone and puts the card right after it. The
  caret lands in the back either way.
- Tapping the **Card** label on a card block opens a card sheet: front and
  back fields, Review now, Delete card. Edits write back into the notes.

### Capture

The New button is not a form. It opens a small popover anchored to it with
two choices:

- **Paste**, enabled when the clipboard probably holds a web link (checked
  without reading it, so there is no paste prompt). It is the system's paste
  control, so tapping it reads the clipboard without the "Allow Paste"
  prompt; the cost is that its label is the system's and the host cannot be
  shown beforehand. It creates the item at once (local first) and opens it
  with the caret in the notes. The title stays empty locally and shows as the
  host until the server has fetched the page title; a title typed meanwhile
  is a pending edit that goes out after the create, so it is never overwritten.
- **New note** creates an empty item at once and opens it with the title
  focused and the keyboard up. Return in the title moves the caret to the
  notes.

A light haptic marks the create. A New note item left completely empty (no
title, no link, no notes) when you navigate away is deleted silently, so
nothing litters the list. There is no long press shortcut on New: reading the
clipboard without the paste control would raise the system prompt.

`CaptureSheet` remains only for the iPhone's widget and intent deep link. The
Mac has no capture dialog: New (the + button, ⌘N, the palette) calls
`createNote()` and opens the item with the title focused, and ⌘V in the
sidebar saves a copied link. Later: a share extension and a Control Center
control.

### Flashcards

- The deck: the title, one full-width **Review** button with the due count
  ("Review 103 cards"), a small Due / All filter with the count shown, then the
  cards grouped by the item they came from. A group header is the item's
  favicon (28pt) and title on one line, semibold; tapping it opens the item.
  Under it, the item's cards: the question (up to two lines, markdown
  rendered) and a quiet due label on the right ("Due", "3d", "2w", "New").
  Groups are spaced generously, cards within a group tightly, with hairline
  separators inset to the text. A group shows its first three cards, then
  "Show N more".
- Tap a card to open it in place: the answer appears beneath, muted, with an
  "Open in notes" link; tap again to close. Long press: Open in notes, Review
  this item's cards, Delete. Swipe left deletes the card (removes its block
  from the notes, with Undo).
- **Review** is the Mac's, for a thumb: one flat card as tall as its text, in
  the middle of the page, its item's icon and title above it. A long card
  scrolls between the bar and the controls. The bar has what is being reviewed
  and how many are left, Undo and close.
  - **Reveal:** tap the card (or the Show answer button) and the answer unfolds
    under the question, behind a hairline.
  - **Rate by swiping:** after the reveal, drag the card. Right is Good,
    left is Again, up is Easy, down is Hard. The card follows the finger; past
    a threshold it takes on a tint of the rating's colour, the rating and its
    interval ("Good", "4d") fade in where the card was, and its button below
    lights up, with one selection tick as the threshold is crossed. Releasing
    past it throws the card off screen in that direction with the release
    velocity and the next card rises into place; releasing short springs it
    back. A card that scrolls rates sideways only: up and down scroll it.
  - Before the reveal, a drag does nothing but a small rubber band, so a
    card can't be rated unseen.
  - Show answer gives its place at the bottom to the ratings, one capsule in
    four parts, each with its next interval ("10m", "1d", "4d"); tapping one
    throws the card the same way. Skip, Edit and Notes sit above it.
  - **Undo:** a small button brings the last card back (it flies back in)
    and restores its schedule.
  - The end: the last card leaves, then a short summary (reviewed, again) and Done.

### Feel

Haptics matter on the iPhone, and they are kept rare so each one means
something. These are all of them:

| Moment | Haptic |
| --- | --- |
| The answer is revealed | soft impact |
| A swipe crosses a rating threshold | selection tick (once per crossing) |
| A card is rated (swipe or button) | Again: rigid impact; Hard, Good, Easy: light impact, Easy slightly stronger |
| Review finished | success notification |
| A card is made in the notes | medium impact |
| An item is created from the New menu | light impact |
| Star, mark read (swipe or menu) | light impact |
| A full swipe that deletes | warning notification |

Nothing else vibrates: no haptics on scrolling, typing, opening the panel,
or ordinary taps. UI sounds follow the settings switch. Animations are quick
(under 300 ms) and never block input: the next card can be dragged while the
last is still flying away.

## Review and notes, back and forth (both)

While reviewing, the card's item is one step away and the review waits for
you:

- **Both:** the card is its block in the notes. Its text stays where it is
  while its surface becomes the block's and the notes fade in around it. Going back,
  the card lifts off its block with any edit applied and settles in the middle,
  answer showing, since the notes showed it. There is no separate card editor: it
  is the notes editor, everywhere.
- **iPhone:** the item title above the card and Notes under it open the notes;
  Edit does the same with the caret in the question and the keyboard up. A round
  back button at the top left, or a swipe from the left edge, goes back.
- **Mac:** ⌘O, the item title above the card and Notes under it all open them;
  E (or Edit) does the same with the caret in the question. A glass "Back to
  review" pill floats at the bottom; Escape, ⌘O and ⌘[ do the same. Its x only
  puts the pill away until the next visit.
- The review session never resets for this: position, progress and undo
  survive, and the queue is not rebuilt until you leave review.
- From an item, "Review this item's cards" starts a short review of just
  those cards; leaving it returns to the item.

## Mac

- A sidebar: New item, All items and Flashcards pinned at the top on the
  sidebar itself, then Starred and the date groups in a list that fades out
  under them. A glass bar floats over the list's end: a search field that
  filters the list in place (same sections, folded ones included, only the
  rows that match), and Group and sort beside it, as on the iPhone's All items.
  With the sidebar hidden there is no search button; ⌘F brings both back. Rows are one line (favicon and title, no domain) with a
  context menu; no swipes (the list is a lazy stack, not a List, which drew
  a blue ring on right-click). The selection highlight slides from row to
  row; rows close up over a deleted item; a star pops in; counts roll.
  Hovering an item row swaps its trailing marks for Star and Mark read (or
  unread), so neither needs the menu; the title fades out before them.
- All items: every item with its preview, grouped and sorted its own way, whatever the sidebar does; title,
  view menu and search in the title bar. Flashcards: title, due and total
  counts, card search, a Due / All switch and Review in the title bar; cards
  grouped by item, each its question and answer on a quiet fill, each group
  with its own Review. Search looks through every card (question, answer,
  item title); on iPhone it sits in the bottom bar. Leaving either page and coming back finds
  its search and scroll as they were.
- **Lists.** With its Group by set to List, the sidebar or All items shows lists
  in the user's order, their items indented on a guide that curves into each row,
  then No list. A list's name opens its page; the chevron folds it. Every group
  folds, dates too. Dragging
  a header lifts the whole group onto a pane of glass that swings from the
  pointer, and the others make room; held at an end, the list scrolls. A starred list's
  row in Starred is dragged among the lists instead (a line shows where it lands). Let go outside
  the window, either opens in a window of its own, like any row. ⌘⇧A opens the
  picker: type to filter, Return ticks, an unknown name offers to make the list.
- **Several at once.** In the sidebar and All items, ⌘-click adds or takes away a row (the
  first one keeps the row already highlighted), shift-click takes everything from the row
  clicked last, a plain click opens as ever, and Escape lets go. Chosen neighbours share one
  highlight. Right-click on one acts on them all: Lists, Star, Mark as read, Hide from review,
  Delete. So do ⌘⇧S, ⌘⇧M, ⌘⇧A and ⌘⌫. Each is one ⌘Z.
- **Dragging items.** A row, or all the chosen ones, lifts onto a pane of glass that swings from
  the pointer and leaves gaps behind; more than five end in "3 more". Over the sidebar the pane
  hangs under the pointer, in the sidebar's row size. Dropped on Starred they are starred, on a
  list (its header or its rows) they go in it and stay in their other lists. The header turns
  grey when it would take them, and only if something would change. At an end the list scrolls;
  Escape, or letting go elsewhere, puts them back.
- A list's page: title, its items, then its own note and cards. The dot before the
  title is its colour; clicking it shows the presets.
- A list is reviewed as one: Review on its page, or ⌘⇧R, goes through every card its
  header counts and leaves the schedule alone. Its menu also has the due ones, which count.
- A list's header counts its flashcards (its note's and its items') and its items. A
  starred list also sits at the top of Starred, whatever the grouping.
- An item in no list says nothing about lists under its title; the item menu, a drag
  or ⌘⇧A adds it.
- Items without a preview image show their favicon on a plain tile.
- The link pill under an item's title: clicking it opens the page in the
  browser; hovering it shows a chevron that unfolds the pill into a small
  window with a still picture of the page (one view growing, the picture
  revealed as it opens, the notes sliding down with it). The window's top
  row is the favicon and domain (still the link) and the chevron that folds
  it back; Open in browser sits on the picture. While the picture is taken
  the page area is a still surface saying so, and the picture fades in.
  Open or closed is one choice for every item, kept across launches.
  Right-click for Open and Copy link.
- Settings groups are filled, borderless cards, as in System Settings.
- The sidebar toggle sits beside the traffic lights. With the sidebar
  hidden it moves to the detail toolbar, before back and forward.
- The item view: title, link, Review n cards (when it has cards), notes; the
  item menu in the toolbar. The title and link scroll with the notes, up
  through the title bar while it is still clear. Once the large title has
  left the window, the bar's glass and a one-line title with the favicon
  arrive together, on the left where every page's title sits. The glass
  never blurs a title the bar does not also show.
- Review is a page like the others: "Reviewing due cards" (or new cards, or
  the item's title) in the title bar with a faint "n left" under it, and
  Undo and End on the right. Under the card, Skip, Reveal (Hide once
  the answer shows), Edit and Notes sit side by side. The
  ratings under them are one group, from red to green. A short card sits in the middle of the
  page; a long one starts at its top and scrolls between the bar and the
  ratings, fading at an edge while more lies beyond it. They and the
  ratings never move.
- Windows: ⌘-click All items, Flashcards, a list's header or a Review button to open
  it in a new window, or drag it, or one item, out of the window and let go: the window opens
  there, in the Space showing. ⌘-click on an item chooses it. A card group dragged by its title starts a
  review of that item's cards. "Open in new window" is in the item menu and on
  ⌘⌥N. A new window is a whole one, with its own history and its sidebar
  closed. Dropping back on one of the app's windows does nothing.
- Scroll bars are the thin overlay kind everywhere, shown only while
  scrolling or hovering, whatever the Mac's setting or a mouse.
- Ending a review with cards left, and deleting an item, ask first in a small
  glass popover pointing at what was clicked (the review's x, the item menu's
  button, the row). The rest of the window dims, with a soft pool of light
  around the popover. Return confirms; Escape or a click elsewhere cancels. A
  finished review closes without asking.
- Deleting an item or a card is undone with ⌘Z (and redone with ⌘⇧Z), not a
  notification. ⌘⌫ in a text field deletes to the line's start; elsewhere
  it deletes the item.
- Notes sit in a column of about 70 characters. Spelling is checked only
  while writing: marks appear after the first edit and go when the editor
  loses focus, so a note being read stays clean.
- Keyboard: ⌘N new item, ⌘F search, ⌘[ and ⌘] back and forward, ⌘⇧K make a
  card from the selection, ⌘⌥K web link, ⌘⌫ delete item. In review: Space flips, 1 to 4
  rate, S skips, E edits, ⌘O shows the notes, Escape leaves.

### Lists from the keyboard

Every list moves the same way (`ListKey` in DesignKit): ↓ or ⌃N next, ↑ or
⌃P previous, ⌘↑ or Home first, ⌘↓ or End last, Return opens, `/` searches,
Escape goes back. Moves stop at the ends (the palette wraps, as VS Code's
does).

- **Sidebar.** Has the keyboard when the window opens. Moving opens the
  row at once, as the Finder's sidebar does, so ↓ ↓ ↓ reads down the list.
  Return goes into the page: the notes for an item, the list for All items
  and Flashcards. `/` goes to the search under it; Escape there clears it and
  goes back to the list.
- **Grouped by list.** ← folds the list the current row is in and lands on its
  header; → on the header unfolds it.
- **All items and Flashcards.** The row the keyboard is on gets the
  selected fill. Return opens the item (for a card, the item whose notes
  hold it) with the caret in its notes. `/` goes to the title bar's search;
  typing there, ↓ and ↑ still move through the results and Return opens the
  current one, or the first. Escape in the search clears it; Escape in the
  list goes back to the sidebar.
- **Notes.** Escape leaves the notes for the sidebar (when it is showing).
- **Shortcuts settings.** ↓ and ↑ move over the commands that can be
  rebound, from the list or the search field; Return starts recording the
  current one. The list itself has an "In lists" group for these keys.
- `/` is only a key in a list. In a text field it types a slash, except in
  the notes (below).

### Slash menu in the notes

Typing `/` at the start of a line or after a space opens a menu of what the
notes can hold under the slash: headings, a link to an item, lists, quote, code block, equation,
divider, flashcard (with a fresh id, caret in the front), sticky, and the inline
styles with their shortcuts. Letters after the slash filter it (titles,
then other names such as `todo`, `hr`, `card`); ↑ ↓ (or ⌃P ⌃N) move,
Return or Tab picks, Escape or a space closes it and leaves the text as
typed. Picking replaces the `/query` with the command as one undo step.
Inside a card the block commands that would break it (card, sticky, code, divider)
are left out; inside code the menu never opens.

### Links to other items (both)

A link to an item or a list shows as a pill with its icon (a list's dot, a note's page) and
title. Web links stay blue words.

- **To make one:** type `[[`, pick "Link to item" in the slash menu, or press the link button
  over the iPhone's keyboard. A menu at the caret finds items by title, the recent ones
  first while nothing is typed. ↑ ↓ move, Return or Tab picks. Nothing is offered in code.
- **From words already written:** select them first. They become the search, and the pill
  keeps them as its words.
- **An item that isn't there yet:** the last row, "New note", makes it and links it, and the
  caret stays where it was.
- **Escape** closes the menu. Brackets the command wrote go; brackets typed by hand stay.
- **To open one:** click or tap it. On the Mac ⌘-click opens a new window, and right-click
  has "Open item". Return opens a selected one.
- **The caret passes a pill as one character.** Backspace beside it selects it, a second press
  deletes it. A pill never breaks over two lines; a long title is cut short.
- **A deleted item** leaves its pill grey with a broken link. Opening it says it is not in the list.
- **The way back:** ⌘[ on the Mac. On the iPhone a back button shows beside the panel's
  after following a link, until something is opened another way.

### Stickies in the notes (both)

`/sticky` adds a short note that also shows under the item in the lists; the
last one in the notes is the one shown. Return leaves it. Backspace at its
start turns it into a paragraph, or removes it when it is empty. Leaving the
last one empty clears the row. "Show stickies" in Settings hides them there; the
notes always show them.

### Math in the notes (both)

LaTeX between dollars shows typeset: `$x^2$` in a line, or an equation of its
own between lines of `$$`.

- The caret passes a formula or equation as one character and never opens it
  by passing. On the Mac, ← and → select it on the way, and the next press moves on.
- **To open one:** click or tap it, press Return while it is selected, or ⌘⇧E
  beside it. Its LaTeX shows with the live result under it. An equation is
  written in what looks like a code block, with the result below it on the
  page, as part of the note.
- **To leave:** Escape, ⌘⇧E, or move the caret out. In a line, Return and the
  closing `$` also finish it. In an equation Return is a new line.
- **To write one:** type it, or ⌘⇧E (Formula) and `/equation`. `$$` and Return
  makes an equation. The result shows from the first `$`, before it is closed.
  ⌘⇧E on selected text makes it a formula.
- LaTeX that can't be read keeps its source showing. While writing, the last
  result stays, dimmed, with what is wrong.
- Backspace beside a formula selects it; a second press deletes it.
  Deleting by word stops at a formula instead of cutting into it. Typing or
  pasting on selected math never replaces it: it goes after a formula, and on
  a line under an equation.
- ↑ or ← on an equation that starts the note adds a line above it (Mac).
- On the iPhone the keyboard toolbar turns into LaTeX keys while a formula is
  open (backslash, super and subscript, fraction, root, next part, done), and
  autocorrection is off.
- Tab (next part on the iPhone) goes to the next braces, so from a fraction's
  top to its bottom, then to the end, then out.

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
| ⌘K or ⌘P | Go to item | Items by fuzzy title and domain, typos forgiven when nothing matches, recent first when empty |
| `>` prefix, or ⌘⇧P | Commands | Every available command, with its shortcut |
| `/` prefix, or ⌘⇧F | Search notes and cards | Full-text matches in notes and cards, with a snippet, typos forgiven when nothing matches; opens the item at the match |

Typing switches mode by prefix, which becomes a blue chip in the field;
Backspace in an empty field removes the chip. Arrow keys or ⌃N and ⌃P move (the
highlight slides), Return runs, ⌘Return opens an item's link, Escape closes. Matched characters are highlighted. The
palette opens instantly: everything it searches is local. It drops in with
a short scale and fade. Menus (the menu bar, context menus, the item menu)
are system menus and animate the way macOS draws them.

### Settings window

A Settings window (⌘,) laid out like System Settings: a sidebar of sections,
the chosen section beside it, one surface from the title down:

- **General:** appearance, transparency, sounds. How a list is grouped and
  sorted is set beside that list, not here. The transparency slider sits where the system's setting is
  until it is moved; Match system then appears beside it to undo that.
- **Shortcuts:** every command and its shortcut, grouped, searchable by name
  or by keys. Click a shortcut and type a new one (it needs ⌘, ⌥ or ⌃);
  Backspace clears it, Escape cancels, a clash names the command that has
  it. Custom shortcuts are kept on this Mac and drive the menu bar and the
  palette.
- **Connections:** a card each for Claude (MCP) and the Chrome extension, as
  System Settings draws them: a brand tile, what it does, then the server
  URL and numbered setup steps. Set apart by fill, no border.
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
