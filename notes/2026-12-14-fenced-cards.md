# Fenced card blocks: traps found while switching formats

Cards moved from `<card>` tags to fenced ```` ```card ```` blocks
(docs/card-format.md). Three things that were not obvious:

- **tiptap-markdown always fences code blocks with three backticks.** A code
  block holding a ``` line (a markdown example, or a card shown as an
  example) was saved with a fence that closed early, so on the next load the
  rest became live markdown. Harmless-looking before; with fenced cards it
  turns an example into a real card, which the sync then inserts as a row.
  Fix: `CodeBlockWithLineNav` serialises with a fence one longer than any
  backtick run starting a line. Anything that writes a fence must do this.
- **An unclosed fence must not swallow the document.** CommonMark runs an
  unclosed fence to the end; the old scanner did too, so a stray ``` above
  the cards would hide them all, and the next sync would delete their rows
  and schedules. card-parse treats a fence without a closing line as plain
  text. The web editor's markdown-it still follows CommonMark there, so an
  unclosed fence in hand-written notes shows as a code block in the editor.
- **Drizzle's relational API (`tx.query.x.findMany`) re-aliases every
  column in `where` to the root table.** A raw `exists (select … from
  flashcards where flashcards.item_id = items.id)` came out as
  `"items"."item_id" = "items"."id"` and failed at runtime only. Use a core
  `select().from()` when a filter needs a correlated subquery (get_items).
