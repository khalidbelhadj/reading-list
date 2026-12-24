# Sticky format

A sticky is a short note about an item, such as where you stopped or who
recommended it. It is a fenced code block whose language is `sticky`, in the
item's notes:

````markdown
```sticky
Stopped at section 4, the proof is the hard part
```
````

The last sticky in the notes shows under the item's title in the lists. The
notes are the only place it is stored: there is no column or table for it.

## Rules

1. **Fences** follow the card format's rules (`card-format.md`, rules 1, 4 and
   5): no indent, three or more backticks or tildes, the word `sticky` in any
   case, and a closing line. Anything else after the word is ignored. A block
   that never closes is not a sticky.
2. **Top level only.** One inside a card or another code block is that block's
   text.
3. **The text is plain**, not markdown. Several lines read as one, joined by
   spaces, with blank lines dropped.
4. **The last one wins**, by its place in the notes. The ones above it are
   history: the editor draws them fainter.
5. **An empty last sticky** shows nothing in the lists, which clears the row
   and keeps the history.

The apps read it in `apple/Sources/ReadingCore/Cards/StickyFormat.swift`. The
server stores it with the rest of the notes and gives it no meaning.
