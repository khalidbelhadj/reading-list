// Builds cases.json: paragraphs with formulas from real pages, exactly as the
// player extracts them. Only needed to change the test set, because new cases
// make old results incomparable.
// Usage: bun extension/eval/collect.js
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PAGES = [
  "https://gregorygundersen.com/blog/2020/04/11/moments/",
  "https://gregorygundersen.com/blog/2018/12/10/svd/",
  "https://lilianweng.github.io/posts/2021-07-11-diffusion-models/",
  "https://lilianweng.github.io/posts/2018-06-24-attention/",
  "https://colah.github.io/posts/2015-09-Visual-Information/",
  "https://francisbach.com/chebyshev-polynomials/",
  "https://distill.pub/2017/momentum/",
  "https://plato.stanford.edu/entries/logic-classical/",
  "https://ncatlab.org/nlab/show/group",
  "https://mbernste.github.io/posts/elbo/",
];
const PARAGRAPHS_PER_PAGE = 5;
const MOST_FORMULAS = 8;

const here = import.meta.dir;
const player = async (name) => Bun.file(join(here, "../player", name)).text();
const scripts = (await player("math.js")) + (await player("text.js"));

// Runs in the page.
const readBlocks = () => {
  const { extractSentences } = globalThis.readingListText;
  const { latexOf } = globalThis.readingListMath;
  const blocks = [...new Set(extractSentences().map(({ block }) => block))];
  const cases = blocks.map((block) => {
    let text = "";
    let plain = "";
    let end = 0;
    const formulas = [];
    for (const part of block.parts) {
      const gap = block.text.slice(end, part.at);
      const said = block.text.slice(part.at, part.at + part.length);
      end = part.at + part.length;
      if (part.isMath) {
        const latex = latexOf(part.node);
        formulas.push({ latex, rules: said });
        text += gap + "[" + formulas.length + "]";
        plain += gap + "$" + latex + "$";
      } else {
        text += gap + said;
        plain += gap + said;
      }
    }
    return { text: text.trim(), plain: plain.trim(), formulas };
  });
  return cases.map(({ text, formulas }, index) => ({
    before: cases
      .slice(Math.max(0, index - 2), index)
      .map((block) => block.plain)
      .join("\n"),
    text,
    formulas,
  }));
};

const profile = await mkdtemp(join(tmpdir(), "reading-list-eval-"));
const chrome = Bun.spawn(
  [CHROME, "--headless=new", "--remote-debugging-port=0", "--no-first-run",
    "--user-data-dir=" + profile, "about:blank"],
  { stdout: "ignore", stderr: "pipe" },
);

const findAddress = async () => {
  let printed = "";
  for await (const chunk of chrome.stderr) {
    printed += new TextDecoder().decode(chunk);
    const address = /ws:\/\/\S+/.exec(printed)?.[0];
    if (address) return address;
  }
  throw new Error("Chrome didn't start: " + printed);
};

try {
  const socket = new WebSocket(await findAddress());
  await new Promise((resolve) => socket.addEventListener("open", resolve));
  const waiting = new Map();
  socket.addEventListener("message", ({ data }) => {
    const message = JSON.parse(data);
    waiting.get(message.id)?.(message);
  });
  let lastId = 0;
  const send = async (method, params, sessionId) => {
    const id = ++lastId;
    const answer = new Promise((resolve) => waiting.set(id, resolve));
    socket.send(JSON.stringify({ id, method, params, sessionId }));
    const { result, error } = await answer;
    if (error) throw new Error(error.message);
    return result;
  };

  const cases = [];
  for (const url of PAGES) {
    const { targetId } = await send("Target.createTarget", { url });
    const { sessionId } = await send("Target.attachToTarget", {
      targetId,
      flatten: true,
    });
    await Bun.sleep(7000);
    const { result, exceptionDetails } = await send(
      "Runtime.evaluate",
      {
        expression: scripts + ";(" + readBlocks + ")()",
        returnByValue: true,
      },
      sessionId,
    );
    if (exceptionDetails) throw new Error(url + ": " + exceptionDetails.exception?.description);
    if (result.value.length === 0) throw new Error(url + ": no text found");
    const usable = result.value.filter(
      ({ formulas }) =>
        // Skip paragraphs whose only math is a lone letter or number.
        formulas.some(({ latex }) => latex.length > 6) &&
        formulas.length <= MOST_FORMULAS &&
        formulas.every(({ latex }) => latex && latex.length < 400),
    );
    const name = decodeURIComponent(url.replace(/\/$/, "").split("/").at(-1));
    // Spread over the whole page, so early definitions don't dominate.
    const pick = (blocks, count) =>
      blocks.filter(
        (_, index) =>
          Math.floor((index * count) / blocks.length) !==
          Math.floor(((index - 1) * count) / blocks.length),
      );
    const chosen = [
      ...pick(usable.filter(({ formulas }) => formulas.length > 1), PARAGRAPHS_PER_PAGE),
      // And one equation on a line of its own.
      ...pick(usable.filter(({ text }) => text === "[1]"), 1),
    ];
    chosen.forEach((block, index) => {
      cases.push({ id: name + "-" + (index + 1), url, ...block });
    });
    console.log(name, chosen.length, "of", usable.length);
  }
  await Bun.write(join(here, "cases.json"), JSON.stringify(cases, null, 2) + "\n");
  const total = cases.reduce((sum, { formulas }) => sum + formulas.length, 0);
  console.log(cases.length + " paragraphs, " + total + " formulas");
} finally {
  chrome.kill();
  await chrome.exited;
  await rm(profile, { recursive: true, force: true });
}
