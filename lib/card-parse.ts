// Flashcards in notes: reading and writing them, per docs/card-format.md (the
// contract; the Swift parser in apple/ follows the same document and is
// checked against fixtures that scripts/gen-fixtures.ts writes from this
// file). Shared by the server's notes→DB sync and the web editor's card node,
// so it stays pure: no DB, no server-only modules.
//
// Two shapes are read: the fenced block (```card id=…) and the `<card>` tags
// used before December 2026. Only the fenced shape is written.
//
// The hard requirement is robustness against card-looking text: a card shown
// inside a code block is content, a `---` inside a code block within a card
// is not the separator, and a fence that never closes swallows nothing. A
// mis-parse here deletes rows, and their review schedules, on the next sync.
import { newCardId } from "@/lib/card-id";
import { stripBlankLineSentinel } from "@/lib/markdown";

export type CardAttribute = { key: string; value: string };

export type ParsedCard = {
  id: string | null;
  front: string;
  back: string;
};

// One card block as it sits in the notes. `front` and `back` are the sides'
// markdown as written (escapes undone, blank edge lines dropped, the editor's
// blank-line sentinel kept); `parseCardsFromNotes` cleans them for storage.
export type CardBlock = {
  format: "fenced" | "legacy";
  // Line indexes of the opening and closing lines.
  start: number;
  end: number;
  // The opening fence as written ("" for the legacy shape).
  fence: string;
  attributes: CardAttribute[];
  id: string | null;
  front: string;
  back: string;
};

// Ids round-trip through markdown and DOM attributes; anything outside this
// alphabet counts as no id, and the card gets a fresh one on the next save.
const SAFE_ID = /^[A-Za-z0-9_-]{1,64}$/;
export const safeCardId = (id: unknown): string | null =>
  typeof id === "string" && SAFE_ID.test(id) ? id : null;

const trimSpaces = (line: string) => line.replace(/^[ \t]+|[ \t]+$/g, "");
const isBlank = (line: string) => trimSpaces(line) === "";

const dropBlankEdges = (lines: string[]): string[] => {
  let start = 0;
  let end = lines.length;
  while (start < end && isBlank(lines[start] ?? "")) start++;
  while (end > start && isBlank(lines[end - 1] ?? "")) end--;
  return lines.slice(start, end);
};

// --- code blocks ---

type Fence = { char: string; length: number };

const FENCE_OPEN = /^[ \t]*(`{3,}|~{3,})/;

const fenceAt = (line: string): Fence | null => {
  const run = FENCE_OPEN.exec(line)?.[1];
  return run ? { char: run.charAt(0), length: run.length } : null;
};

const closesFence = (line: string, fence: Fence): boolean => {
  const trimmed = trimSpaces(line);
  return (
    trimmed.length >= fence.length &&
    trimmed === fence.char.repeat(trimmed.length)
  );
};

const findClose = (lines: string[], fence: Fence, from: number): number => {
  for (let index = from; index < lines.length; index++) {
    if (closesFence(lines[index] ?? "", fence)) return index;
  }
  return -1;
};

// The closing line of the code block that opens at `index`, or -1 when the
// line opens none. A fence with no closing line opens nothing: the line is
// ordinary text, so it can't hide every card after it.
const codeBlockEnd = (lines: string[], index: number): number => {
  const fence = fenceAt(lines[index] ?? "");
  return fence ? findClose(lines, fence, index + 1) : -1;
};

// Which lines sit inside a code block (its fence lines included).
const codeMask = (lines: string[]): boolean[] => {
  const mask = lines.map(() => false);
  for (let index = 0; index < lines.length; index++) {
    const close = codeBlockEnd(lines, index);
    if (close === -1) continue;
    for (let inner = index; inner <= close; inner++) mask[inner] = true;
    index = close;
  }
  return mask;
};

// The first line at or after `from`, outside code blocks, that `matches`.
const findOutsideCode = (
  lines: string[],
  from: number,
  matches: (line: string) => boolean,
): number => {
  for (let index = from; index < lines.length; index++) {
    const close = codeBlockEnd(lines, index);
    if (close !== -1) {
      index = close;
      continue;
    }
    if (matches(lines[index] ?? "")) return index;
  }
  return -1;
};

// --- attributes ---

const ATTRIBUTE = /([a-z0-9-]+)=(?:"((?:[^"\\]|\\.)*)"|([^ \t"]+))(?=[ \t]|$)/y;
const KEY = /^[a-z0-9-]+$/;
const BARE_VALUE = /^[^\s"]+$/;

/**
 * `key=value` pairs, values bare or double-quoted (`\"` and `\\` escape a
 * quote and a backslash). A token that isn't a well-formed pair is skipped;
 * a repeated key keeps its first value.
 */
export const parseCardAttributes = (text: string): CardAttribute[] => {
  const attributes: CardAttribute[] = [];
  let position = 0;
  while (position < text.length) {
    const char = text.charAt(position);
    if (char === " " || char === "\t") {
      position++;
      continue;
    }
    ATTRIBUTE.lastIndex = position;
    const match = ATTRIBUTE.exec(text);
    if (!match) {
      while (position < text.length && !/[ \t]/.test(text.charAt(position)))
        position++;
      continue;
    }
    position = ATTRIBUTE.lastIndex;
    const key = match[1] ?? "";
    const value =
      match[2] !== undefined
        ? match[2].replace(/\\(["\\])/g, "$1")
        : (match[3] ?? "");
    if (!attributes.some((attribute) => attribute.key === key)) {
      attributes.push({ key, value });
    }
  }
  return attributes;
};

/** The attributes as written on an opening line. Malformed ones are dropped. */
export const serializeCardAttributes = (attributes: CardAttribute[]): string =>
  attributes
    .filter(({ key, value }) => KEY.test(key) && !/[\r\n]/.test(value))
    .map(({ key, value }) =>
      BARE_VALUE.test(value)
        ? `${key}=${value}`
        : `${key}="${value.replace(/["\\]/g, "\\$&")}"`,
    )
    .join(" ");

const idOf = (attributes: CardAttribute[]) =>
  safeCardId(attributes.find((attribute) => attribute.key === "id")?.value);

// --- reading ---

const FENCED_OPEN = /^(`{3,}|~{3,})[ \t]*card(?=[ \t]|$)(.*)$/i;
const LEGACY_OPEN = /^<card(?:[ \t]([^>]*))?>$/i;
const LEGACY_ID = /\bid\s*=\s*"([^"]+)"/i;
const ESCAPED_RULE = /^([ \t]*)\\(\\*---[ \t]*)$/;

/** Whether a line could open a card (cheap pre-check for the editor). */
export const looksLikeCardOpener = (line: string): boolean =>
  FENCED_OPEN.test(line) || LEGACY_OPEN.test(trimSpaces(line));

const readFenced = (
  lines: string[],
  start: number,
  end: number,
  fence: string,
  attributeText: string,
): CardBlock => {
  const body = lines.slice(start + 1, end);
  const mask = codeMask(body);
  const separator = body.findIndex(
    (line, index) => !mask[index] && trimSpaces(line) === "---",
  );
  const unescaped = body.map((line, index) =>
    mask[index] ? line : line.replace(ESCAPED_RULE, "$1$2"),
  );
  const frontLines =
    separator === -1 ? unescaped : unescaped.slice(0, separator);
  const backLines = separator === -1 ? [] : unescaped.slice(separator + 1);
  const attributes = parseCardAttributes(attributeText);
  return {
    format: "fenced",
    start,
    end,
    fence,
    attributes,
    id: idOf(attributes),
    front: dropBlankEdges(frontLines).join("\n"),
    back: dropBlankEdges(backLines).join("\n"),
  };
};

const legacySide = (body: string[], name: "front" | "back"): string => {
  const tagLine = (tag: string) => (line: string) =>
    trimSpaces(line).toLowerCase() === tag;
  const open = findOutsideCode(body, 0, tagLine(`<${name}>`));
  if (open === -1) return "";
  const close = findOutsideCode(body, open + 1, tagLine(`</${name}>`));
  if (close === -1) return "";
  return dropBlankEdges(body.slice(open + 1, close)).join("\n");
};

const readLegacy = (
  lines: string[],
  start: number,
  attributeText: string,
): CardBlock | null => {
  const end = findOutsideCode(
    lines,
    start + 1,
    (line) => trimSpaces(line).toLowerCase() === "</card>",
  );
  if (end === -1) return null;
  const body = lines.slice(start + 1, end);
  const rawId = LEGACY_ID.exec(attributeText)?.[1];
  const attributes = rawId === undefined ? [] : [{ key: "id", value: rawId }];
  return {
    format: "legacy",
    start,
    end,
    fence: "",
    attributes,
    id: safeCardId(rawId),
    front: legacySide(body, "front"),
    back: legacySide(body, "back"),
  };
};

/** The card that opens at `lines[index]`, or null when none does. */
export const matchCardAt = (
  lines: string[],
  index: number,
): CardBlock | null => {
  const line = lines[index] ?? "";
  const fenced = FENCED_OPEN.exec(line);
  if (fenced) {
    const fence = fenced[1] ?? "```";
    const end = findClose(
      lines,
      { char: fence.charAt(0), length: fence.length },
      index + 1,
    );
    return end === -1
      ? null
      : readFenced(lines, index, end, fence, fenced[2] ?? "");
  }
  const legacy = LEGACY_OPEN.exec(trimSpaces(line));
  return legacy ? readLegacy(lines, index, legacy[1] ?? "") : null;
};

/** Every top-level card block in the notes, in document order. */
export const scanCards = (notes: string): CardBlock[] => {
  const lines = notes.split("\n");
  const blocks: CardBlock[] = [];
  for (let index = 0; index < lines.length; index++) {
    const block = matchCardAt(lines, index);
    if (block) {
      blocks.push(block);
      index = block.end;
      continue;
    }
    const close = codeBlockEnd(lines, index);
    if (close !== -1) index = close;
  }
  return blocks;
};

// A side as stored and reviewed: the editor's blank-line sentinel is an
// empty line, and blank lines at either edge go.
const cleanSide = (side: string) =>
  dropBlankEdges(stripBlankLineSentinel(side).split("\n")).join("\n");

export const parseCardsFromNotes = (notes: string): ParsedCard[] =>
  scanCards(notes).map((block) => ({
    id: block.id,
    front: cleanSide(block.front),
    back: cleanSide(block.back),
  }));

// --- writing ---

const ESCAPABLE_RULE = /^[ \t]*\\*---[ \t]*$/;
const LEADING_BACKTICKS = /^[ \t]*(`+)/;

// A side's lines ready to sit inside a card: edges trimmed, a code block left
// open closed at the end (markdown renders it the same), and every `---`
// line outside code escaped (`\---`; one more backslash on a line that
// already has some, so reading back is exact).
const prepareSide = (side: string): string[] => {
  const lines = dropBlankEdges(side.split("\n"));
  for (let index = 0; index < lines.length; index++) {
    const fence = fenceAt(lines[index] ?? "");
    if (!fence) continue;
    const close = findClose(lines, fence, index + 1);
    if (close === -1) {
      lines.push(fence.char.repeat(fence.length));
      break;
    }
    index = close;
  }
  const mask = codeMask(lines);
  return lines.map((line, index) =>
    !mask[index] && ESCAPABLE_RULE.test(line)
      ? line.replace(/^([ \t]*)/, "$1\\")
      : line,
  );
};

const openingLine = (fence: string, id: string, attributes: CardAttribute[]) =>
  `${fence}card ${serializeCardAttributes([
    { key: "id", value: id },
    ...attributes.filter((attribute) => attribute.key !== "id"),
  ])}`;

/** A card in the one shape apps write (docs/card-format.md, "Writing"). */
export const serializeCard = (card: {
  id: string;
  attributes?: CardAttribute[];
  front: string;
  back: string;
}): string => {
  const front = prepareSide(card.front);
  const back = prepareSide(card.back);
  const longest = Math.max(
    0,
    ...[...front, ...back].map(
      (line) => LEADING_BACKTICKS.exec(line)?.[1]?.length ?? 0,
    ),
  );
  const fence = "`".repeat(Math.max(3, longest + 1));
  const id = safeCardId(card.id) ?? newCardId();
  return [
    openingLine(fence, id, card.attributes ?? []),
    ...front,
    "---",
    ...back,
    fence,
  ].join("\n");
};

/**
 * Give every card a unique id (a fresh one for a card without an id or with
 * one an earlier card already has) and rewrite legacy `<card>` blocks in the
 * new shape, ids kept. Returns the notes unchanged (same string) when there
 * was nothing to do, so the caller persists only real changes. `makeId` is
 * for tests and fixtures that need predictable ids.
 */
export const normalizeCardIds = (
  notes: string,
  makeId: () => string = newCardId,
): { notes: string; changed: boolean } => {
  const lines = notes.split("\n");
  const seen = new Set<string>();
  const out: string[] = [];
  let cursor = 0;

  for (const block of scanCards(notes)) {
    const needsNew = block.id === null || seen.has(block.id);
    const id = needsNew || block.id === null ? makeId() : block.id;
    seen.add(id);
    if (!needsNew && block.format === "fenced") continue;

    out.push(...lines.slice(cursor, block.start));
    if (block.format === "legacy") {
      out.push(serializeCard({ ...block, id }));
    } else {
      out.push(
        openingLine(block.fence, id, block.attributes),
        ...lines.slice(block.start + 1, block.end + 1),
      );
    }
    cursor = block.end + 1;
  }

  if (cursor === 0) return { notes, changed: false };
  out.push(...lines.slice(cursor));
  return { notes: out.join("\n"), changed: true };
};

/**
 * Rewrite one card's sides, by id, in the canonical shape (its attributes
 * kept). Everything outside the card is preserved byte for byte. Returns
 * null when no card has that id (the caller falls back or surfaces the miss).
 */
export const replaceCardInNotes = (
  notes: string,
  cardId: string,
  front: string,
  back: string,
): string | null => {
  const block = scanCards(notes).find((candidate) => candidate.id === cardId);
  if (!block) return null;
  const lines = notes.split("\n");
  return [
    ...lines.slice(0, block.start),
    serializeCard({ id: cardId, attributes: block.attributes, front, back }),
    ...lines.slice(block.end + 1),
  ].join("\n");
};
