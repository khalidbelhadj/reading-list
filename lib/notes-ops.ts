// Pure operations on an item's notes, for agents (the MCP tools) that work
// alongside a person who may be typing. Notes change by exact-match edits or
// appends, never by blind overwrite, and card blocks change only through the
// card operations here, which write them with lib/card-parse's serializer.
import { newCardId } from "@/lib/card-id";
import {
  parseCardsFromNotes,
  scanCards,
  serializeCard,
} from "@/lib/card-parse";
import { stripBlankLineSentinel } from "@/lib/markdown";

export type NoteEdit = { oldText: string; newText: string };

export type NotesResult =
  { ok: true; notes: string } | { ok: false; error: string };

const countOccurrences = (haystack: string, needle: string): number => {
  let count = 0;
  for (
    let index = haystack.indexOf(needle);
    index !== -1;
    index = haystack.indexOf(needle, index + 1)
  ) {
    count++;
  }
  return count;
};

const cardKey = (notes: string) =>
  JSON.stringify(
    parseCardsFromNotes(notes).sort((a, b) =>
      (a.id ?? "").localeCompare(b.id ?? ""),
    ),
  );

// Text edits must leave every card as it was: cards are added, changed and
// removed with the card tools, which keep the blocks well formed.
const cardsChangedError = (before: string, after: string): string | null =>
  cardKey(before) === cardKey(after)
    ? null
    : "This would add, change or remove a flashcard block. Use add_flashcards, update_flashcard or delete_flashcards for cards. Nothing was saved.";

/**
 * Apply `{ oldText, newText }` edits in order, all or nothing. Each oldText
 * must occur exactly once in the notes as they stand after the edits before
 * it. The error says which edit failed and why.
 */
export const applyNoteEdits = (
  notes: string,
  edits: NoteEdit[],
): NotesResult => {
  if (edits.length === 0) return { ok: false, error: "No edits given." };
  let current = notes;
  for (const [index, edit] of edits.entries()) {
    const label = `Edit ${index + 1} of ${edits.length}`;
    const after = index > 0 ? " after the earlier edits were applied" : "";
    if (edit.oldText === "") {
      return {
        ok: false,
        error: `${label}: old_text is empty. To add text at the end, use append_to_notes. Nothing was saved.`,
      };
    }
    const count = countOccurrences(current, edit.oldText);
    if (count === 0) {
      return {
        ok: false,
        error: `${label}: old_text was not found in the notes${after}. It must match exactly, including whitespace and line breaks; read the current notes with get_item. Nothing was saved.`,
      };
    }
    if (count > 1) {
      return {
        ok: false,
        error: `${label}: old_text matches ${count} places in the notes${after}. Include more surrounding text so it matches exactly once. Nothing was saved.`,
      };
    }
    const start = current.indexOf(edit.oldText);
    current =
      current.slice(0, start) +
      edit.newText +
      current.slice(start + edit.oldText.length);
  }
  const cardsError = cardsChangedError(notes, current);
  return cardsError
    ? { ok: false, error: cardsError }
    : { ok: true, notes: current };
};

// The notes without trailing blank lines (or the editor's blank-paragraph
// sentinel, which would otherwise end up stranded mid-document).
const withoutTrailingBlank = (notes: string): string => {
  const lines = notes.split("\n");
  while (
    lines.length > 0 &&
    stripBlankLineSentinel(lines[lines.length - 1] ?? "").trim() === ""
  ) {
    lines.pop();
  }
  return lines.join("\n");
};

// `text` after the notes, separated by one blank line.
const appendBlock = (notes: string, text: string): string => {
  const base = withoutTrailingBlank(notes);
  return base === "" ? text : `${base}\n\n${text}`;
};

/** Markdown added at the end of the notes, after a blank line. */
export const appendToNotes = (notes: string, text: string): NotesResult => {
  if (text.trim() === "") return { ok: false, error: "Nothing to append." };
  const next = appendBlock(notes, text.replace(/\s+$/, ""));
  const cardsError = cardsChangedError(notes, next);
  return cardsError
    ? { ok: false, error: cardsError }
    : { ok: true, notes: next };
};

/** Cards written as blocks at the end of the notes; returns their new ids. */
export const addCardsToNotes = (
  notes: string,
  cards: { front: string; back: string }[],
  makeId: () => string = newCardId,
): { notes: string; ids: string[] } => {
  const taken = new Set(scanCards(notes).map((block) => block.id));
  const ids: string[] = [];
  let next = notes;
  for (const card of cards) {
    let id = makeId();
    while (taken.has(id)) id = makeId();
    taken.add(id);
    ids.push(id);
    next = appendBlock(next, serializeCard({ id, ...card }));
  }
  return { notes: next, ids };
};

/**
 * The notes without the blocks of the given card ids (and one blank line
 * each, so no gap is left behind). Reports which ids had no block.
 */
export const removeCardsFromNotes = (
  notes: string,
  cardIds: string[],
): { notes: string; removed: string[]; notFound: string[] } => {
  const wanted = new Set(cardIds);
  const lines = notes.split("\n");
  const drop = new Set<number>();
  const removed = new Set<string>();
  for (const block of scanCards(notes)) {
    if (block.id === null || !wanted.has(block.id)) continue;
    removed.add(block.id);
    for (let index = block.start; index <= block.end; index++) drop.add(index);
    const after = block.end + 1;
    const before = block.start - 1;
    if (after < lines.length && (lines[after] ?? "").trim() === "") {
      drop.add(after);
    } else if (before >= 0 && (lines[before] ?? "").trim() === "") {
      drop.add(before);
    }
  }
  return {
    notes: lines.filter((_, index) => !drop.has(index)).join("\n"),
    removed: [...removed],
    notFound: cardIds.filter((id) => !removed.has(id)),
  };
};

const escapeRegExp = (text: string) =>
  text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/** The deep link an item's notes use to link to another item. */
export const itemLink = (itemId: string) => `readinglist://item/${itemId}`;

/** Whether the notes link to the item (its deep link, not a longer id). */
export const linksTo = (notes: string, itemId: string): boolean =>
  new RegExp(`${escapeRegExp(itemLink(itemId))}(?![A-Za-z0-9_-])`).test(notes);
