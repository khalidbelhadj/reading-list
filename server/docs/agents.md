# Agents

Agents should be able to do anything a person can do in the apps, safely.
The MCP server (`app/api/mcp/server.ts`, served at `/api/mcp`) is how they
get in; on iPhone and Mac, App Intents expose the same actions to Shortcuts,
Siri and Apple Intelligence.

## Principles

- **Parity:** every action in the apps has a tool. When the apps gain an
  action, the MCP server gains it too.
- **Safe edits:** agents work alongside a person who may be typing. Notes
  are edited by exact-match replacement or appending, never by blind
  overwrite, and every notes write checks the version it was based on: a
  whole-notes replace by `base_updated_at`, an edit by its exact matches.
  Each runs under a row lock, through the same save path as the apps.
- **Agents never write card syntax by hand:** card tools write the blocks.
  `edit_item_notes` and `append_to_notes` refuse a change that would add,
  alter or remove a card block.
- **Visible:** changes from agents sync to the apps like any other, through
  the same server code.

## MCP tools

Arguments are snake_case; results are JSON with camelCase fields. Errors
come back as tool errors (`isError`) with a message an agent can act on.

### Items

| Tool | What it does |
| --- | --- |
| `get_items` | List items, newest first, each with its `updatedAt`. Filters: `starred`, `read`, `hidden_from_review`, `has_cards`, `list_id`, `created_after`, `created_before`; `limit`, `offset`. Lists are left out. |
| `get_item` | One item by `id` or `url`: fields, `updatedAt`, its `flashcards` (in notes order), `linkedFrom` (items whose notes link to it) and the `lists` it is in. For a list, also the `items` in it. |
| `search_items` | Regex search over title, url and notes (card text included, since cards live in the notes). |
| `create_items` | Create one or many (title, url, notes, starred, read). A URL already saved is skipped and returned under `existing` with its id, unless `allow_duplicates`. Card blocks in the notes become flashcards. |
| `update_items` | Change fields (title, url, notes, starred, read, `hidden_from_review`) on one or many, all or nothing. A notes change requires `base_updated_at` (the item's `updatedAt` from `get_item`) and fails with the current item if someone changed it since. Returns each item's new `updatedAt`. |
| `edit_item_notes` | Exact-match edits: a list of `{ old_text, new_text }`, applied in order, all or nothing; each `old_text` must match exactly once. The error names the failing edit and why. |
| `append_to_notes` | Add markdown to the end of an item's notes, after a blank line. |
| `delete_items` | Delete one or many. Refuses a list. |

### Lists

A list is an item other items are in (`docs/lists.md`), so its notes and
flashcards use the tools above and below with the list's id.

| Tool | What it does |
| --- | --- |
| `get_lists` | Every list in order: title, colour, star, item count. |
| `create_list` | Make a list, last in the order, optionally with `item_ids` in it. |
| `update_list` | Change its `title`, `color`, `starred` or `place` (1 is first). |
| `delete_list` | Delete a list with its own notes and cards; its items stay. |
| `add_to_list`, `remove_from_list` | Put items in a list or take them out. |

### Flashcards

| Tool | What it does |
| --- | --- |
| `get_flashcards` | Cards with their schedule, oldest first. Filters: `item_id`, `state`, `due_before`; `limit`. |
| `search_flashcards` | Text (all words) or `/regex/` search over fronts, backs and item titles. |
| `add_flashcards` | Add cards `{ front, back }` to an item; writes the card blocks at the end of its notes; returns their ids. |
| `update_flashcard` | Change a card's front or back; rewrites its block, keeping its schedule. |
| `delete_flashcards` | Remove cards; removes their blocks (a card with no item, or no block, loses its row directly). |
| `get_review_queue` | Due and new counts, and the next cards (`mode` due or new, `limit`) in the order the apps deal them. With `list_id`, only the cards of that list and the items in it. |
| `rate_flashcard` | Record a rating (again, hard, good, easy) for a card, moving its schedule, so Claude can quiz you in chat. |

### Guidance for agents

- Resource `reading-list://docs/card-format`: the card format
  (`docs/card-format.md`).
- Resource `reading-list://docs/linking`: how to link items (below).
- Prompt `make_flashcards` (argument `item_id`): reads the item and proposes
  atomic cards following the flashcard principles, then adds the ones you
  accept.

## Linking items

A note links to another item with a normal markdown link to its deep link:
`[Attention is all you need](readinglist://item/<id>)`. The apps open these
in place, and `get_item` lists them back as `linked_from`. For citations: an
agent saves each cited work as an item (its notes can say where it was cited)
and links it from the source item's notes, for example under a "Citations"
heading.

## Stickies

A `sticky` block in the notes shows under the item's title in the lists
(`docs/sticky-format.md`). It is ordinary notes text, so `append_to_notes`
adds one and `edit_item_notes` changes it.

## App Intents (iPhone and Mac)

Create item (from a url or text), search, open item, add a card to an item,
start review, show due count. These back the widgets, the Control Center
control and the share extension, and appear in Shortcuts and Spotlight.

## Later

**Trash:** deletes move items to a trash for 30 days, with `list_trash` and
`restore_items` tools and a Trash view in the apps, so anything an agent
removes can come back. It needs a `deleted_at` column and changes to every
list query, so it follows the core rebuild.
