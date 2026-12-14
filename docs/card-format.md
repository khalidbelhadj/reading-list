# Flashcard format

A flashcard is a fenced code block whose language is `card`. It lives in an
item's notes, which are markdown, so any markdown editor shows a card as a
readable code block and our apps show it as a card.

````markdown
```card id=3f9a2c1e
What does FTS5 stand for?
---
Full-text search, version 5: the SQLite extension.
```
````

The notes are the source of truth. Every save of an item's notes parses its
cards and reconciles the `flashcards` table to match: a new block makes a row,
an edited block updates its row, a removed block deletes its row. The `id`
ties a block to its row, and so to its review schedule.

## Rules

1. **Opening line.** At the start of a line (no indent): a fence of three or
   more backticks or tildes, then the word `card` (any case), then optional
   attributes separated by spaces.
2. **Attributes** are `key=value`. A value is either bare (no spaces or
   quotes) or double-quoted, with `\"` for a quote inside. Keys are lowercase
   letters, digits and `-`. The one key in use is `id`. Unknown keys are kept,
   in order, whenever the card is rewritten.
3. **Closing line.** The same fence character, at least as many times as the
   opening, and nothing else on the line but spaces. This is the CommonMark
   rule, so other editors agree on where the card ends. A card with no
   closing line is not a card; its lines stay ordinary text.
4. **Front and back** are split by the first line that is exactly `---`
   (spaces around it allowed) and is not inside a code block within the card.
   Blank lines at the start and end of each side are dropped. A card with no
   `---` line is all front, with an empty back.
5. **Both sides are markdown**, including code blocks. A code block inside a
   card needs a shorter fence than the card's own, so a card holding a
   three-backtick block is written with four.
6. **A literal `---` line** inside a side is written `\---`, and read back as
   `---`. Markdown shows `\---` as the literal text.
7. **Only top-level blocks count.** A ` ```card ` block shown inside another
   code block (an example in a `markdown` block, say) is content, not a card.

## Writing a card

Apps write cards in one shape, so the same card always serialises to the same
text:

```
<fence>card id=<id>[ <other attributes>]
<front>
---
<back>
<fence>
```

- `<fence>` is backticks: three, or one more than the longest run of
  backticks that starts a line in either side, whichever is larger.
- `<id>` is eight lowercase hex characters (`lib/card-id.ts`). A card written
  by hand without an id, or with an id another card in the same notes already
  has, gets a fresh one on the next save.
- The `---` line is always written, even when the back is empty.

## The old format

Before December 2026, cards were HTML-like blocks:

```
<card id="3f9a2c1e">
<front>
What does FTS5 stand for?
</front>
<back>
Full-text search, version 5.
</back>
</card>
```

Parsers read both shapes. Every save writes only the new one, so a note
converts the first time it is saved. `scripts/migrate-card-format.ts` converts
every item's notes at once, keeping each card's id, so no card loses its
schedule. It runs against the local stack by default and needs an explicit
`--env=prod` for production.

## Where the code is

- TypeScript: `lib/card-parse.ts` (parse, serialise, id normalising), used by
  the server's notes sync (`lib/flashcard-sync.server.ts`) and the web editor's
  card node (`components/app/flashcard-node.tsx`).
- Swift: the shared core's card parser in `apple/`, checked against fixtures
  that `bun run gen:fixtures` writes from the TypeScript parser.
