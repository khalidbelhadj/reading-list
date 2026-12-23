// Chrome starts this for each request from the extension (native messaging) and
// it answers once. Messages are JSON behind a four-byte length.
// In: { model, paragraphs: [{ before, text, formulas: [latex] }] }
// Out: { words: [[words or null]] } or { error }
// { isCheck: true } only asks whether the helper is installed.
import { readSync } from "node:fs";

import { askClaude, readJson } from "./claude.js";
import { ask, SYSTEM } from "./prompt.js";

const MODELS = ["haiku", "sonnet", "opus"];
const TIMEOUT_MS = 60_000;

// Read directly: Bun's stream for standard input never delivers Chrome's pipe.
const readBytes = (length) => {
  const bytes = Buffer.alloc(length);
  let filled = 0;
  while (filled < length) {
    const count = readSync(0, bytes, filled, length - filled, null);
    if (count === 0) throw new Error("The message was cut short");
    filled += count;
  }
  return bytes;
};

const readMessage = () => {
  const length = readBytes(4).readUInt32LE(0);
  return JSON.parse(readBytes(length).toString());
};

const answer = async ({ isCheck, model, paragraphs }) => {
  if (isCheck) return { isReady: true };
  if (!MODELS.includes(model)) throw new Error("Unknown model");
  const cases = paragraphs.map(({ before, text, formulas }, index) => ({
    id: "p" + (index + 1),
    before,
    text,
    formulas: formulas.map((latex) => ({ latex })),
  }));
  const reply = await askClaude(model, SYSTEM, ask(cases, { hasContext: true }), {
    timeout: TIMEOUT_MS,
  });
  const said = readJson(reply);
  return {
    words: cases.map(({ id, formulas }) =>
      formulas.map((_, index) => {
        const words = said[id]?.[index + 1];
        return typeof words === "string" ? words : null;
      }),
    ),
  };
};

let result;
try {
  result = await answer(readMessage());
} catch (error) {
  result = { error: String(error.message ?? error) };
}
const body = Buffer.from(JSON.stringify(result));
const header = Buffer.alloc(4);
header.writeUInt32LE(body.length);
await Bun.write(Bun.stdout, Buffer.concat([header, body]));
process.exit(0);
