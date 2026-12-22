// Fixtures for the card format (docs/card-format.md), replayed by the Swift
// card parser in apple/. Every case runs through lib/card-parse.ts here; the
// Swift side must produce the same output from the same input.
//
//   parse      notes → every block (scanCards) and the stored cards
//              (parseCardsFromNotes)
//   attributes opening-line text → attributes → written back
//   serialize  a card → its canonical text
//   normalize  notes → normalised notes, fresh ids taken in order from `ids`
//   replace    notes + id + sides → rewritten notes (null when no such card)
import {
  type CardAttribute,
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

const NOTES: Record<string, string> = {
  basic: lines(
    "```card id=3f9a2c1e",
    "What is FTS5?",
    "---",
    "Full-text search.",
    "```",
  ),
  empty: "",
  "no cards": lines("# Heading", "", "Plain notes.", "---", "More."),
  "surrounding text": lines(
    "Intro.",
    "```card id=aaaa1111",
    "q",
    "---",
    "a",
    "```",
    "Outro.",
  ),
  "interrupts a paragraph": lines(
    "para line",
    "```card id=p1",
    "q",
    "---",
    "a",
    "```",
  ),
  tildes: lines("~~~card id=t1", "q", "---", "a", "~~~~~"),
  "case and spacing": lines(
    "```  CaRd   id=c1   ",
    "q",
    "  ---  ",
    "a",
    "```   ",
  ),
  "longer card fence around code": lines(
    "````card id=code1",
    "What prints?",
    "",
    "```js",
    "---",
    "console.log('```')",
    "```",
    "---",
    "Three backticks.",
    "````",
  ),
  "tilde code inside backtick card": lines(
    "```card id=t2",
    "~~~",
    "---",
    "~~~",
    "---",
    "a",
    "```",
  ),
  "closes at the first matching fence": lines(
    "```card id=early",
    "q",
    "```js",
    "code",
    "```",
    "rest",
    "```",
  ),
  "escaped rules": lines(
    "```card id=esc1",
    "above",
    "\\---",
    "  \\\\---  ",
    "---",
    "a",
    "---",
    "\\---",
    "```",
  ),
  "no separator": lines("```card id=nosep", "", "only a front", "", "```"),
  "empty sides": lines("```card id=e1", "---", "```"),
  "blank-line sentinel": lines(
    "```card id=s1",
    "q",
    "",
    "&nbsp;",
    "",
    "q2",
    "---",
    " ",
    "```",
  ),
  attributes: lines(
    '```card deck="Systems \\"II\\"" id=attr1 junk x=1 id=ignored',
    "q",
    "---",
    "a",
    "```",
  ),
  "no id": lines("```card", "q", "---", "a", "```"),
  "unsafe id": lines('```card id="a b"', "q", "---", "a", "```"),
  "not a card": lines(
    "```cards id=x",
    "```",
    " ```card id=indented",
    "q",
    " ```",
    "```card-x",
    "```",
  ),
  unterminated: lines(
    "````card id=open",
    "never closed",
    "",
    "```card id=after",
    "q",
    "---",
    "a",
    "```",
  ),
  "unclosed code fence": lines(
    "```python",
    "x = 1",
    "",
    "~~~card id=after2",
    "q",
    "~~~",
  ),
  "example inside a code block": lines(
    "````markdown",
    "```card id=example",
    "q",
    "---",
    "a",
    "```",
    "````",
    "",
    "```card id=real",
    "q",
    "---",
    "a",
    "```",
  ),
  legacy: legacy("old00001", "What is **x**?\n", "- a\n- b"),
  "legacy fence-aware": lines(
    "```",
    '<card id="fake">',
    "</card>",
    "```",
    legacy("real0002", lines("```", "</front>", "</card>", "```"), "b"),
  ),
  "legacy missing back": lines(
    '<card id="nb">',
    "<front>",
    "q",
    "</front>",
    "</card>",
  ),
  "legacy no id": lines("<card>", "<front>", "q", "</front>", "</card>"),
  mixed: lines(
    legacy("old00003", "q1", "a1"),
    "",
    "```card id=new00003",
    "q2",
    "---",
    "a2",
    "```",
  ),
  duplicates: lines(
    "```card id=dup1",
    "q1",
    "```",
    "~~~card id=dup1 deck=x",
    "q2",
    "~~~",
    legacy("dup1", "q3", "a3"),
  ),
};

const ATTRIBUTE_TEXTS = [
  "",
  "id=abc12345",
  'id=abc deck="Systems II" path="a\\\\b" q="say \\"hi\\""',
  "  junk ID=x id=one id=two =v x=1 ",
  'k="unclosed x=1',
  'a="x"y b=2',
  "tab\tsep=1\tother=2",
];

const SERIALIZE: {
  name: string;
  card: {
    id: string;
    attributes: CardAttribute[];
    front: string;
    back: string;
  };
}[] = [
  {
    name: "simple",
    card: { id: "abc12345", attributes: [], front: "Q", back: "A" },
  },
  {
    name: "attributes",
    card: {
      id: "abc12345",
      attributes: [
        { key: "deck", value: "two words" },
        { key: "id", value: "ignored" },
        { key: "Bad", value: "x" },
        { key: "nl", value: "a\nb" },
        { key: "empty", value: "" },
      ],
      front: "Q",
      back: "A",
    },
  },
  {
    name: "empty back",
    card: { id: "x", attributes: [], front: "Q", back: "" },
  },
  {
    name: "both empty",
    card: { id: "x", attributes: [], front: "", back: "" },
  },
  {
    name: "blank edges",
    card: { id: "x", attributes: [], front: "\n\nQ\n \n", back: "\t\nA\n\n" },
  },
  {
    name: "backtick runs",
    card: {
      id: "x",
      attributes: [],
      front: lines("  ````", "code", "  ````", "``inline``"),
      back: "```\nok\n```",
    },
  },
  {
    name: "rules",
    card: {
      id: "x",
      attributes: [],
      front: lines("a", "---", " \\---", "```", "---", "```"),
      back: lines("---", "b", "\\\\---"),
    },
  },
  {
    name: "open code block",
    card: { id: "x", attributes: [], front: "```\nx", back: "~~~~\ny\n---" },
  },
];

const REPLACE_NOTES = lines(
  "intro",
  legacy("aaaa1111", "old front", "old back"),
  "middle",
  "```card id=bbbb2222 deck=x",
  "keep front",
  "---",
  "keep back",
  "```",
  "````",
  "```card id=cccc3333",
  "```",
  "````",
  "```card id=cccc3333",
  "real",
  "```",
  "outro",
);

const REPLACE = [
  { id: "aaaa1111", front: "new front", back: "new\nback" },
  { id: "bbbb2222", front: "f", back: "" },
  { id: "cccc3333", front: "```\n---\n```", back: "---" },
  { id: "missing", front: "f", back: "b" },
];

export const cardFormatFixtures = () => ({
  parse: Object.entries(NOTES).map(([name, notes]) => ({
    name,
    notes,
    blocks: scanCards(notes),
    cards: parseCardsFromNotes(notes),
  })),
  attributes: ATTRIBUTE_TEXTS.map((text) => {
    const attributes = parseCardAttributes(text);
    return {
      text,
      attributes,
      serialized: serializeCardAttributes(attributes),
    };
  }),
  serialize: SERIALIZE.map(({ name, card }) => {
    const text = serializeCard(card);
    return { name, card, text, reparsed: parseCardsFromNotes(text) };
  }),
  normalize: Object.entries(NOTES).map(([name, notes]) => {
    let next = 0;
    const ids = ["fresh001", "fresh002", "fresh003", "fresh004"];
    const result = normalizeCardIds(notes, () => ids[next++] ?? "overflow");
    return { name, notes, ids, result: result.notes, changed: result.changed };
  }),
  replace: REPLACE.map((input) => ({
    notes: REPLACE_NOTES,
    ...input,
    result: replaceCardInNotes(
      REPLACE_NOTES,
      input.id,
      input.front,
      input.back,
    ),
  })),
});
