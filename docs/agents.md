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
  overwrite, and every notes write checks the version it was based on.
- **Agents never write card syntax by hand:** card tools write the blocks.
- **Visible:** changes from agents sync to the apps like any other, through
  the same server code.

## MCP tools

### Items

| Tool | What it does |
| --- | --- |
| `get_items` | List items, newest first. Filters: `starred`, `read`, `hidden_from_review`, `has_cards`, `created_after`, `created_before`; `limit`, `offset`. |
| `get_item` | One item by id or url: fields, `updated_at`, its cards, and `linked_from` (items whose notes link to it). |
| `search_items` | Regex or text search over title, url, notes and card text. |
| `create_items` | Create one or many (url, title, notes, starred, read). Reports duplicates instead of creating them. |
| `update_items` | Change fields on one or many. A notes change requires `base_updated_at` (from `get_item`) and fails with the current item if someone changed it since. |
| `edit_item_notes` | Exact-match edits: a list of `{ old_text, new_text }`, applied in order, all or nothing; each `old_text` must match exactly once. |
| `append_to_notes` | Add markdown to the end of an item's notes. |
| `delete_items` | Delete one or many. |

### Flashcards

| Tool | What it does |
| --- | --- |
| `get_flashcards` | Cards with their schedule. Filters: `item_id`, `state`, `due_before`. |
| `search_flashcards` | Text search over fronts and backs. |
| `add_flashcards` | Add cards `{ front, back }` to an item; writes the card blocks into its notes; returns their ids. |
| `update_flashcard` | Change a card's front or back; rewrites its block. |
| `delete_flashcards` | Remove cards; removes their blocks. |
| `get_review_queue` | Due and new counts, and the next cards in review order. |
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

## App Intents (iPhone and Mac)

Create item (from a url or text), search, open item, add a card to an item,
start review, show due count. These back the widgets, the Control Center
control and the share extension, and appear in Shortcuts and Spotlight.

## Later

**Trash:** deletes move items to a trash for 30 days, with `list_trash` and
`restore_items` tools and a Trash view in the apps, so anything an agent
removes can come back. It needs a `deleted_at` column and changes to every
list query, so it follows the core rebuild.
