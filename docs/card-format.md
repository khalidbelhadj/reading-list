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

Notes are split into lines on `\n`. "Spaces" below means spaces and tabs; a
blank line is one holding nothing else.

1. **Opening line.** At the start of a line (no indent): a fence of three or
   more backticks or tildes, optional spaces, then the word `card` (any case)
   followed by a space or the end of the line (so ` ```cards ` is not a
   card), then optional attributes separated by spaces.
2. **Attributes** are `key=value`. A value is either bare (no spaces and no
   `"`) or double-quoted, with `\"` for a quote and `\\` for a backslash
   inside (any other backslash is literal). Keys are lowercase letters,
   digits and `-`. The one key in use is `id`. A token that is not a
   well-formed `key=value` is ignored, and dropped when the card is
   rewritten; when a key repeats, the first value counts and the rest are
   dropped. Unknown keys are kept, in order, whenever the card is rewritten.
3. **Ids.** An id is 1 to 64 letters, digits, `_` or `-` (older cards have
   ids like `ema-buffer` or a UUID, and keep them). Any other value counts as
   no id.
4. **Closing line.** The same fence character, at least as many times as the
   opening, and nothing else on the line but spaces (before or after). This
   is the CommonMark rule, so other editors agree on where the card ends: the
   first such line closes the card, even one meant to close a code block
   inside it (see rule 7). A card with no closing line is not a card; its
   opening line is ordinary text and reading carries on with the next line.
5. **Code blocks**, for rules 6 and 9: a line that, after any spaces, starts
   with three or more backticks or tildes opens a code block, which ends at
   the next line holding only that character, at least as many times, and
   spaces. A fence that never closes opens nothing: its line is ordinary text.
   (CommonMark runs an unclosed fence to the end of the document; we don't,
   so one stray fence can't hide, and so delete, every card after it.) Inside
   a card, only the card's own lines are searched for the closing fence.
6. **Front and back** are split by the first line that is exactly `---`
   (spaces around it allowed) and is not inside a code block within the card.
   Blank lines at the start and end of each side are dropped. A card with no
   `---` line is all front, with an empty back.
7. **Both sides are markdown**, including code blocks. A code block inside a
   card needs a shorter fence than the card's own (or the other fence
   character), so a card holding a three-backtick block is written with four.
8. **A literal `---` line** inside a side is written `\---`, and read back as
   `---`. Markdown shows `\---` as the literal text. Precisely: outside code
   blocks, reading removes one backslash from a line that is one or more
   backslashes then `---` (spaces around kept), and writing adds one to a line
   that is zero or more backslashes then `---`, so every side reads back
   exactly as written. A raw `---` line after the separator stays `---`.
9. **Only top-level blocks count.** A ` ```card ` block shown inside another
   code block (an example in a `markdown` block, say) is content, not a card.
   Reading walks the lines in order: a line that opens a card (with its
   closing line) is a card and reading resumes after it; otherwise a line
   that opens a code block skips to after that block; otherwise it moves to
   the next line.
10. **Stored sides.** The web editor writes an empty paragraph as a line
    holding only `&nbsp;` (or a no-break space, U+00A0), with optional spaces
    around. When a card is read for storage or review, such a line is an empty
    line (and so dropped at either edge). An editor showing the card keeps it.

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
  backticks that starts a line (after any spaces) in either side, whichever
  is larger.
- `<id>` comes first, then the other attributes in their order, separated by
  one space. A value is written bare when it can be (not empty, no
  whitespace, no `"`), else quoted with `\"` and `\\`. An attribute whose key
  is malformed or whose value holds a line break is dropped.
- A new `<id>` is eight lowercase hex characters (`lib/card-id.ts`). A card
  written by hand without an id, or with an id another card in the same notes
  already has, gets a fresh one on the next save.
- Each side has its blank edge lines dropped. A side that leaves a code block
  open gets a closing fence (the same character and length) as its last line;
  markdown renders it the same, and the separator can't end up inside it.
  Then `---` lines outside code blocks are escaped (rule 8).
- The `---` line is always written, even when the back is empty. An empty
  side is no lines at all.

When ids are normalised on save, a legacy block (below) is rewritten whole in
this shape, id kept. A fenced card that needs a fresh id has only its opening
line rewritten (its fence characters and the rest of the block are kept). Any
other card is left byte for byte.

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

Reading the old shape, with the same code-block rule (5):

- The opening line, trimmed of spaces, is `<card>` or `<card ` + anything
  without `>` + `>` (any case, any indent). The id is the first
  `id="…"` in it (case-insensitive key, spaces allowed around `=`); there are
  no other attributes.
- The card ends at the first later line, outside code blocks, that trimmed is
  `</card>` (any case). Without one, it is not a card.
- Inside, the front is the lines between the first `<front>` line and the
  next `</front>` line, each a whole trimmed line outside code blocks within
  the card; the back likewise with `<back>` and `</back>`. A missing side is
  empty. Blank edge lines are dropped; nothing is unescaped.

## Where the code is

- TypeScript: `lib/card-parse.ts` (parse, serialise, id normalising), used by
  the server's notes sync (`lib/flashcard-sync.server.ts`) and the web editor's
  card node (`components/app/flashcard-node.tsx`).
- Swift: the shared core's card parser in `apple/`, checked against
  `apple/Tests/ReadingCoreTests/Fixtures/card-format.json`, which
  `bun run gen:fixtures` writes from the TypeScript parser
  (`scripts/card-fixtures.ts`). Fresh ids in the `normalize` cases are taken
  in order from each case's `ids`.
