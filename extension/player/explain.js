// Asks a Claude model how to say the formulas coming up, a few paragraphs ahead
// of the voice. The rules in math.js speak until an answer arrives, and whenever
// none does.
(() => {
  const { describeBlock } = globalThis.readingListText;

  const MODELS = [
    { id: "sonnet", label: "Sonnet", detail: "Accurate, light on your plan" },
    { id: "opus", label: "Opus", detail: "Slightly better, uses more" },
    { id: "haiku", label: "Haiku", detail: "Fastest, more mistakes" },
    { id: "off", label: "Built in", detail: "On this Mac, reads the symbols" },
  ];
  const DEFAULT_MODEL = "sonnet";

  // Ask once a formula is this close, in seconds, and then for everything up to
  // the further one, so there are few requests and little is asked in vain.
  const NEAR = 60;
  const FAR = 180;
  const MOST_PARAGRAPHS = 8;
  const PARAGRAPHS_BEFORE = 2;

  // onWords(block, words) gets the answers, onProblem(code) why there are none.
  const createExplainer = (blocks, { onWords, onProblem }) => {
    const paragraphs = new Map();
    const described = blocks.map(describeBlock);
    described.forEach(({ formulas, text }, index) => {
      if (formulas.length === 0) return;
      const before = described
        .slice(Math.max(0, index - PARAGRAPHS_BEFORE), index)
        .map(({ plain }) => plain)
        .join("\n");
      paragraphs.set(blocks[index], { before, text, formulas });
    });

    let model = "off";
    let hasFailed = false;
    let asked = new Set();

    const fail = (code) => {
      if (hasFailed || model === "off") return;
      hasFailed = true;
      onProblem(code);
    };

    const ask = async (batch) => {
      const askedModel = model;
      batch.forEach((block) => asked.add(block));
      let reply;
      try {
        reply = await chrome.runtime.sendMessage({
          type: "say-math",
          model,
          paragraphs: batch.map((block) => paragraphs.get(block)),
        });
      } catch {
        // The extension was reloaded; the player finds out for itself.
        return;
      }
      if (askedModel !== model) return;
      if (reply?.words) {
        batch.forEach((block, index) => onWords(block, reply.words[index]));
      } else {
        fail(reply?.code);
      }
    };

    // Whether the helper is there at all, without asking Claude anything.
    const check = async () => {
      if (model === "off") return;
      const reply = await chrome.runtime
        .sendMessage({ type: "check-math" })
        .catch(() => null);
      if (reply?.code) fail(reply.code);
    };

    // upcoming: { block, seconds } from the current one on, in reading order.
    const prepare = (upcoming) => {
      if (model === "off" || hasFailed) return;
      const waiting = upcoming.filter(
        ({ block }) => paragraphs.has(block) && !asked.has(block),
      );
      if (waiting.length === 0 || waiting[0].seconds > NEAR) return;
      void ask(
        waiting
          .filter(({ seconds }) => seconds < FAR)
          .slice(0, MOST_PARAGRAPHS)
          .map(({ block }) => block),
      );
    };

    const setModel = (next) => {
      model = next;
      hasFailed = false;
      asked = new Set();
      if (next === "off") {
        for (const block of paragraphs.keys()) onWords(block, null);
      }
    };

    return {
      check,
      hasFormulas: paragraphs.size > 0,
      isWorking: () => model !== "off" && !hasFailed,
      prepare,
      setModel,
    };
  };

  globalThis.readingListExplain = { DEFAULT_MODEL, MODELS, createExplainer };
})();
