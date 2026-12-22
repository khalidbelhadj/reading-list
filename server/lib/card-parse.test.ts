import { describe, expect, it } from "bun:test";

import {
  normalizeCardIds,
  parseCardAttributes,
  parseCardsFromNotes,
  replaceCardInNotes,
  scanCards,
  serializeCard,
  serializeCardAttributes,
} from "@/lib/card-parse";

const lines = (...rows: string[]) => rows.join("\n");

const legacy = (id: string, front: string, back: string) =>
  lines(
    `<card id="${id}">`,
    "<front>",
    front,
    "</front>",
    "<back>",
    back,
    "</back>",
    "</card>",
  );

describe("parseCardAttributes", () => {
  it("reads bare and quoted values, with escapes", () => {
    expect(
      parseCardAttributes('id=abc12345 deck="Systems \\"II\\"" path="a\\\\b"'),
    ).toEqual([
      { key: "id", value: "abc12345" },
      { key: "deck", value: 'Systems "II"' },
      { key: "path", value: "a\\b" },
    ]);
  });

  it("skips malformed tokens and keeps the first of a repeated key", () => {
    expect(
      parseCardAttributes('  junk ID=x id=one id=two k="open x=1 =v  '),
    ).toEqual([
      { key: "id", value: "one" },
      { key: "x", value: "1" },
    ]);
  });

  it("round-trips through serializeCardAttributes", () => {
    const attributes = [
      { key: "id", value: "abc" },
      { key: "note", value: "two words" },
      { key: "empty", value: "" },
      { key: "q", value: 'say "hi" \\ bye' },
    ];
    const text = serializeCardAttributes(attributes);
    expect(text).toBe(
      'id=abc note="two words" empty="" q="say \\"hi\\" \\\\ bye"',
    );
    expect(parseCardAttributes(text)).toEqual(attributes);
  });

  it("drops attributes that cannot be written on one line", () => {
    expect(
      serializeCardAttributes([
        { key: "Bad", value: "x" },
        { key: "ok", value: "line\nbreak" },
        { key: "fine", value: "y" },
      ]),
    ).toBe("fine=y");
  });
});

describe("parseCardsFromNotes (fenced)", () => {
  it("parses id, front and back", () => {
    expect(
      parseCardsFromNotes(
        lines("```card id=3f9a2c1e", "Q?", "---", "A.", "```"),
      ),
    ).toEqual([{ id: "3f9a2c1e", front: "Q?", back: "A." }]);
  });

  it("accepts tildes, longer fences, any case and spaces before `card`", () => {
    const notes = lines(
      "~~~ CARD id=aaaa1111",
      "q1",
      "---",
      "a1",
      "~~~~",
      "",
      "`````card id=bbbb2222",
      "q2",
      "  ---  ",
      "a2",
      "`````",
    );
    expect(parseCardsFromNotes(notes)).toEqual([
      { id: "aaaa1111", front: "q1", back: "a1" },
      { id: "bbbb2222", front: "q2", back: "a2" },
    ]);
  });

  it("does not take `cards` or an indented fence as a card", () => {
    const notes = lines(
      "```cards id=x",
      "q",
      "```",
      " ```card id=y",
      "q",
      "---",
      "a",
      " ```",
    );
    expect(parseCardsFromNotes(notes)).toEqual([]);
  });

  it("keeps a code block inside a card, with a longer card fence", () => {
    const notes = lines(
      "````card id=code0001",
      "What does this print?",
      "```js",
      "---",
      "console.log('```')",
      "```",
      "---",
      "Three backticks.",
      "````",
    );
    expect(parseCardsFromNotes(notes)).toEqual([
      {
        id: "code0001",
        front: lines(
          "What does this print?",
          "```js",
          "---",
          "console.log('```')",
          "```",
        ),
        back: "Three backticks.",
      },
    ]);
  });

  it("closes at the first matching fence, per CommonMark", () => {
    const notes = lines("```card id=x", "q", "```js", "code", "```", "rest");
    expect(scanCards(notes)[0]?.end).toBe(4);
  });

  it("reads `\\---` as `---` and leaves later raw `---` lines in the back", () => {
    const notes = lines(
      "```card id=esc00001",
      "above",
      "\\---",
      "below",
      "---",
      "a",
      "---",
      "\\\\---",
      "```",
    );
    expect(parseCardsFromNotes(notes)).toEqual([
      {
        id: "esc00001",
        front: lines("above", "---", "below"),
        back: lines("a", "---", "\\---"),
      },
    ]);
  });

  it("treats a card with no `---` as all front", () => {
    expect(
      parseCardsFromNotes(lines("```card id=x", "only a front", "```")),
    ).toEqual([{ id: "x", front: "only a front", back: "" }]);
  });

  it("drops blank edge lines and the editor's blank-line sentinel", () => {
    const notes = lines(
      "```card id=x",
      "",
      "q",
      "&nbsp;",
      "more",
      "",
      "---",
      "&nbsp;",
      " ",
      "```",
    );
    expect(parseCardsFromNotes(notes)).toEqual([
      { id: "x", front: lines("q", "", "more"), back: "" },
    ]);
  });

  it("treats an unsafe id as no id", () => {
    expect(
      parseCardsFromNotes(lines('```card id="a b"', "q", "---", "a", "```")),
    ).toEqual([{ id: null, front: "q", back: "a" }]);
  });

  it("ignores an unterminated card, and still reads later cards", () => {
    const notes = lines(
      "````card id=open0001",
      "never closed",
      "",
      "```card id=real0001",
      "q",
      "---",
      "a",
      "```",
    );
    expect(parseCardsFromNotes(notes)).toEqual([
      { id: "real0001", front: "q", back: "a" },
    ]);
  });

  it("ignores a card shown inside another code block", () => {
    const notes = lines(
      "````markdown",
      "```card id=example1",
      "q",
      "---",
      "a",
      "```",
      "````",
      "",
      "```card id=real0001",
      "q",
      "---",
      "a",
      "```",
    );
    expect(parseCardsFromNotes(notes).map((card) => card.id)).toEqual([
      "real0001",
    ]);
  });

  it("does not let an unclosed code fence hide the cards after it", () => {
    const notes = lines("```python", "x = 1", "", "~~~card id=x", "q", "~~~");
    expect(parseCardsFromNotes(notes).map((card) => card.id)).toEqual(["x"]);
  });
});

describe("parseCardsFromNotes (legacy)", () => {
  it("reads the old shape", () => {
    expect(parseCardsFromNotes(legacy("abc12345", "Q", "A"))).toEqual([
      { id: "abc12345", front: "Q", back: "A" },
    ]);
  });

  it("is fence-aware inside and outside the card", () => {
    const notes = lines(
      "```",
      '<card id="fake0001">',
      "</card>",
      "```",
      legacy("real0001", lines("```", "</front>", "</card>", "```"), "b"),
    );
    expect(parseCardsFromNotes(notes)).toEqual([
      {
        id: "real0001",
        front: lines("```", "</front>", "</card>", "```"),
        back: "b",
      },
    ]);
  });

  it("reads a mixed document in order", () => {
    const notes = lines(
      legacy("old00001", "q1", "a1"),
      "",
      "```card id=new00001",
      "q2",
      "---",
      "a2",
      "```",
    );
    expect(scanCards(notes).map((block) => [block.format, block.id])).toEqual([
      ["legacy", "old00001"],
      ["fenced", "new00001"],
    ]);
  });
});

describe("serializeCard", () => {
  it("writes the canonical shape, id first and other attributes kept", () => {
    expect(
      serializeCard({
        id: "abc12345",
        attributes: [
          { key: "deck", value: "os" },
          { key: "id", value: "ignored" },
        ],
        front: "\nQ\n",
        back: "A",
      }),
    ).toBe(lines("```card id=abc12345 deck=os", "Q", "---", "A", "```"));
  });

  it("always writes `---`, even with an empty back", () => {
    expect(serializeCard({ id: "x", front: "Q", back: "" })).toBe(
      lines("```card id=x", "Q", "---", "```"),
    );
  });

  it("uses a fence one longer than any backtick run starting a line", () => {
    const front = lines("  ````", "code", "  ````", "``inline``");
    expect(serializeCard({ id: "x", front, back: "a" })).toBe(
      lines("`````card id=x", front, "---", "a", "`````"),
    );
  });

  it("escapes `---` lines outside code and reads them back exactly", () => {
    const front = lines("a", "---", " \\---", "```", "---", "```");
    const back = lines("---", "b");
    const text = serializeCard({ id: "x", front, back });
    expect(text).toBe(
      lines(
        "````card id=x",
        "a",
        "\\---",
        " \\\\---",
        "```",
        "---",
        "```",
        "---",
        "\\---",
        "b",
        "````",
      ),
    );
    expect(parseCardsFromNotes(text)).toEqual([{ id: "x", front, back }]);
  });

  it("closes a code block a side left open", () => {
    const text = serializeCard({ id: "x", front: "```\nx", back: "```\ny" });
    expect(parseCardsFromNotes(text)).toEqual([
      { id: "x", front: "```\nx\n```", back: "```\ny\n```" },
    ]);
  });
});

describe("normalizeCardIds", () => {
  it("converts legacy blocks to the new shape, keeping ids", () => {
    const notes = lines("intro", legacy("old00001", "q\n---", "a"), "outro");
    const result = normalizeCardIds(notes);
    expect(result.changed).toBe(true);
    expect(result.notes).toBe(
      lines(
        "intro",
        "```card id=old00001",
        "q",
        "\\---",
        "---",
        "a",
        "```",
        "outro",
      ),
    );
    expect(parseCardsFromNotes(result.notes)).toEqual(
      parseCardsFromNotes(notes),
    );
    expect(normalizeCardIds(result.notes)).toEqual({
      notes: result.notes,
      changed: false,
    });
  });

  it("assigns ids to id-less and duplicate cards, rewriting only the opener", () => {
    const notes = lines(
      "~~~card id=dup00001",
      "q1",
      "~~~",
      "~~~~card id=dup00001 deck=x",
      "q2",
      "~~~~",
      "```card",
      "q3",
      "```",
    );
    const result = normalizeCardIds(notes);
    expect(result.changed).toBe(true);
    const out = result.notes.split("\n");
    expect(out[0]).toBe("~~~card id=dup00001");
    expect(out[3]).toMatch(/^~~~~card id=[0-9a-f]{8} deck=x$/);
    expect(out[6]).toMatch(/^```card id=[0-9a-f]{8}$/);
    const ids = parseCardsFromNotes(result.notes).map((card) => card.id);
    expect(new Set(ids).size).toBe(3);
  });

  it("leaves fenced cards with unique ids byte for byte", () => {
    const notes = lines("~~~ Card  id=a  ", "q", "~~~", "```card id=b", "```");
    expect(normalizeCardIds(notes)).toEqual({ notes, changed: false });
  });

  it("does not touch cards shown inside code blocks", () => {
    const notes = lines(
      "```",
      legacy("dup", "q", "a"),
      "```",
      "```card",
      "```",
    );
    const result = normalizeCardIds(notes);
    expect(result.notes.split("\n").slice(0, 10)).toEqual(
      notes.split("\n").slice(0, 10),
    );
  });
});

describe("replaceCardInNotes", () => {
  const notes = lines(
    "intro text",
    legacy("aaaa1111", "old front", "old back"),
    "middle",
    "```card id=bbbb2222 deck=x",
    "keep front",
    "---",
    "keep back",
    "```",
    "outro",
  );

  it("rewrites the matching legacy card in the new shape", () => {
    expect(replaceCardInNotes(notes, "aaaa1111", "new front", "new back")).toBe(
      lines(
        "intro text",
        "```card id=aaaa1111",
        "new front",
        "---",
        "new back",
        "```",
        "middle",
        "```card id=bbbb2222 deck=x",
        "keep front",
        "---",
        "keep back",
        "```",
        "outro",
      ),
    );
  });

  it("rewrites a fenced card, keeping its attributes", () => {
    const result = replaceCardInNotes(notes, "bbbb2222", "f", "b");
    expect(result).toContain(
      lines("```card id=bbbb2222 deck=x", "f", "---", "b", "```"),
    );
    expect(result).toContain(legacy("aaaa1111", "old front", "old back"));
  });

  it("returns null when the id is not present", () => {
    expect(replaceCardInNotes(notes, "missing0", "f", "b")).toBeNull();
  });

  it("ignores a card with the same id shown inside a code block", () => {
    const fenced = lines(
      "````",
      "```card id=aaaa1111",
      "```",
      "````",
      "```card id=aaaa1111",
      "real",
      "```",
    );
    const result = replaceCardInNotes(fenced, "aaaa1111", "edited", "back");
    expect(result).toBe(
      lines(
        "````",
        "```card id=aaaa1111",
        "```",
        "````",
        "```card id=aaaa1111",
        "edited",
        "---",
        "back",
        "```",
      ),
    );
  });

  it("keeps delimiter-looking text typed into a side intact", () => {
    const front = lines("q", "```", "```card id=x", "```", "---");
    const result = replaceCardInNotes(notes, "aaaa1111", front, "a");
    const cards = parseCardsFromNotes(result ?? "");
    expect(cards.map((card) => card.id)).toEqual(["aaaa1111", "bbbb2222"]);
    expect(cards[0]?.front).toBe(front);
  });

  it("round-trips: rewriting with parsed values is content-stable", () => {
    const cards = parseCardsFromNotes(notes);
    let result = notes;
    for (const card of cards) {
      result =
        replaceCardInNotes(result, card.id ?? "", card.front, card.back) ??
        result;
    }
    expect(parseCardsFromNotes(result)).toEqual(cards);
  });
});
