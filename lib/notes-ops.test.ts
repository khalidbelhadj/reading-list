import { describe, expect, it } from "bun:test";

import {
  normalizeCardIds,
  parseCardsFromNotes,
  replaceCardInNotes,
  serializeCard,
} from "@/lib/card-parse";
import {
  addCardsToNotes,
  appendToNotes,
  applyNoteEdits,
  linksTo,
  removeCardsFromNotes,
} from "@/lib/notes-ops";

const card = serializeCard({ id: "card0001", front: "Q", back: "A" });
const notes = `# Title\n\nSome text.\n\n${card}\n\nMore text.`;

const ids = (...values: string[]) => {
  let next = 0;
  return () => values[next++] ?? "overflow";
};

describe("applyNoteEdits", () => {
  it("applies edits in order, each seeing the previous one", () => {
    const result = applyNoteEdits("alpha beta", [
      { oldText: "alpha", newText: "gamma" },
      { oldText: "gamma beta", newText: "done" },
    ]);
    expect(result).toEqual({ ok: true, notes: "done" });
  });

  it("fails when old_text is missing, naming the edit, and saves nothing", () => {
    const result = applyNoteEdits("alpha beta", [
      { oldText: "alpha", newText: "gamma" },
      { oldText: "alpha", newText: "x" },
    ]);
    expect(result.ok).toBe(false);
    if (result.ok) return;
    expect(result.error).toStartWith("Edit 2 of 2: old_text was not found");
    expect(result.error).toContain("after the earlier edits");
    expect(result.error).toContain("Nothing was saved");
  });

  it("fails when old_text matches more than once, with the count", () => {
    const result = applyNoteEdits("a-a-a", [{ oldText: "a", newText: "b" }]);
    expect(result.ok).toBe(false);
    if (result.ok) return;
    expect(result.error).toStartWith(
      "Edit 1 of 1: old_text matches 3 places in the notes.",
    );
  });

  it("counts overlapping matches as ambiguous", () => {
    const result = applyNoteEdits("aaa", [{ oldText: "aa", newText: "b" }]);
    expect(result.ok).toBe(false);
  });

  it("rejects an empty old_text and an empty edit list", () => {
    expect(applyNoteEdits("x", [{ oldText: "", newText: "y" }]).ok).toBe(false);
    expect(applyNoteEdits("x", []).ok).toBe(false);
  });

  it("is exact: whitespace and case must match", () => {
    expect(
      applyNoteEdits("Some  text", [{ oldText: "some text", newText: "x" }]).ok,
    ).toBe(false);
  });

  it("edits text around a card but refuses to touch the card", () => {
    expect(
      applyNoteEdits(notes, [{ oldText: "More text.", newText: "Changed." }]),
    ).toEqual({ ok: true, notes: notes.replace("More text.", "Changed.") });
    const intoCard = applyNoteEdits(notes, [
      { oldText: "\nA\n", newText: "\nB\n" },
    ]);
    expect(intoCard.ok).toBe(false);
    if (intoCard.ok) return;
    expect(intoCard.error).toContain("update_flashcard");
    const removeCard = applyNoteEdits(notes, [{ oldText: card, newText: "" }]);
    expect(removeCard.ok).toBe(false);
  });
});

describe("appendToNotes", () => {
  it("adds after one blank line, trimming trailing blanks and sentinels", () => {
    expect(appendToNotes("text\n\n&nbsp;\n", "added\n")).toEqual({
      ok: true,
      notes: "text\n\nadded",
    });
    expect(appendToNotes("", "first")).toEqual({ ok: true, notes: "first" });
  });

  it("refuses card blocks and empty text", () => {
    expect(appendToNotes("x", "```card\nq\n---\na\n```").ok).toBe(false);
    expect(appendToNotes("x", "  \n").ok).toBe(false);
  });
});

describe("card operations round-trip through the parser", () => {
  it("adds cards at the end with fresh, unique ids", () => {
    const added = addCardsToNotes(
      notes,
      [
        { front: "Why?", back: "Because\n---\nreasons" },
        { front: "```js\nx\n```", back: "" },
      ],
      ids("card0001", "new00001", "new00002"),
    );
    expect(added.ids).toEqual(["new00001", "new00002"]);
    expect(added.notes.startsWith(notes)).toBe(true);
    expect(parseCardsFromNotes(added.notes)).toEqual([
      { id: "card0001", front: "Q", back: "A" },
      { id: "new00001", front: "Why?", back: "Because\n---\nreasons" },
      { id: "new00002", front: "```js\nx\n```", back: "" },
    ]);
    expect(normalizeCardIds(added.notes).changed).toBe(false);
  });

  it("updates a card's sides in place", () => {
    const updated = replaceCardInNotes(notes, "card0001", "Q2", "A2");
    expect(updated).toBe(
      notes.replace(
        card,
        serializeCard({ id: "card0001", front: "Q2", back: "A2" }),
      ),
    );
    expect(parseCardsFromNotes(updated ?? "")).toEqual([
      { id: "card0001", front: "Q2", back: "A2" },
    ]);
  });

  it("removes cards with one adjacent blank line, reporting misses", () => {
    const removal = removeCardsFromNotes(notes, ["card0001", "missing1"]);
    expect(removal.removed).toEqual(["card0001"]);
    expect(removal.notFound).toEqual(["missing1"]);
    expect(removal.notes).toBe("# Title\n\nSome text.\n\nMore text.");
    expect(parseCardsFromNotes(removal.notes)).toEqual([]);
  });

  it("removes legacy blocks too", () => {
    const legacy = 'a\n\n<card id="old1">\n<front>\nq\n</front>\n</card>';
    expect(removeCardsFromNotes(legacy, ["old1"]).notes).toBe("a");
  });
});

describe("linksTo (linkedFrom)", () => {
  const id = "4b404ba2-1be6-4d3f-9b6f-6aeca5090542";

  it("finds a markdown link to the item's deep link", () => {
    expect(linksTo(`See [the paper](readinglist://item/${id}).`, id)).toBe(
      true,
    );
  });

  it("does not match a longer id or a different item", () => {
    expect(linksTo(`readinglist://item/${id}-extra`, id)).toBe(false);
    expect(linksTo("readinglist://item/4b404ba2", id)).toBe(false);
    expect(linksTo(`https://example.com/${id}`, id)).toBe(false);
  });
});
