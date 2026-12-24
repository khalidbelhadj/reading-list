// Compares models at saying formulas aloud, through the local Claude Code.
//
//   bun extension/eval/run.js                       print the last results
//   bun extension/eval/run.js haiku sonnet          test these models
//   bun extension/eval/run.js haiku --no-context    without the text around it
//   bun extension/eval/run.js rules                 the player's own wording
//   bun extension/eval/run.js --check-judge         does the judge catch mistakes?
//
// Finished runs are kept in results/ and reused until the prompt, the cases or
// the judge change. Add --fresh to run one again.
import { mkdir, readdir } from "node:fs/promises";
import { join } from "node:path";

import { askClaude, readJson } from "../helper/claude.js";
import { ask, SYSTEM } from "../helper/prompt.js";
import { askJudge, JUDGE } from "./prompt.js";

const JUDGE_MODEL = "opus";
const AT_ONCE = 4;
const results = join(import.meta.dir, "results");
const casesFile = Bun.file(join(import.meta.dir, "cases.json"));
if (!(await casesFile.exists())) {
  console.error("Gather the test paragraphs first: bun extension/eval/collect.js");
  process.exit(1);
}
const cases = await casesFile.json();
const version = Bun.hash(
  JSON.stringify([cases, SYSTEM, JUDGE, JUDGE_MODEL]),
).toString(36);

// One request per page, about what the player would send at a time.
const batches = Object.values(Object.groupBy(cases, ({ url }) => url));

// Every batch through one model. Returns { answers, model, cost, seconds }.
const askAll = async (model, system, toPrompt) => {
  const answers = {};
  const seconds = [];
  let cost = 0;
  let retries = 0;
  let fullName = model;
  const waiting = [...batches];
  const work = async () => {
    for (let batch = waiting.shift(); batch; batch = waiting.shift()) {
      for (let attempt = 1; ; attempt++) {
        const reply = await askClaude(model, system, toPrompt(batch));
        cost += reply.total_cost_usd;
        seconds.push(reply.duration_ms / 1000);
        [fullName] = Object.keys(reply.modelUsage);
        try {
          const parsed = readJson(reply);
          let isComplete = true;
          for (const { id, formulas } of batch) {
            answers[id] = formulas.map((_, index) => parsed[id]?.[index + 1] ?? null);
            isComplete &&= !answers[id].includes(null);
          }
          if (isComplete || attempt === 3) break;
        } catch (error) {
          if (attempt === 3) throw new Error(model + " gave no usable answer: " + error);
        }
        retries++;
      }
    }
  };
  await Promise.all(Array.from({ length: AT_ONCE }, work));
  seconds.sort((a, b) => a - b);
  return {
    answers,
    model: fullName,
    cost,
    retries,
    seconds: seconds[Math.floor(seconds.length / 2)],
  };
};

const judge = async (answers) => {
  const { answers: grades, cost } = await askAll(JUDGE_MODEL, JUDGE, (batch) =>
    askJudge(batch, answers),
  );
  for (const { id } of cases) {
    if (grades[id].includes(null)) throw new Error("The judge skipped part of " + id);
  }
  return { grades, judgeCost: cost };
};

// The player's wording is spelled for the voice; the judge reads it as text.
const SPELLINGS = {
  eigh: "a", mew: "mu", new: "nu", zye: "xi", pie: "pi", row: "rho",
  fie: "phi", kai: "chi", sigh: "psi", kay: "k", en: "n", eye: "i", jay: "j",
};
const unspell = (words) =>
  words.replace(/\b[a-z]+\b/g, (word) =>
    Object.hasOwn(SPELLINGS, word) ? SPELLINGS[word] : word,
  );
const rulesAnswers = () =>
  Object.fromEntries(
    cases.map(({ id, formulas }) => [
      id,
      formulas.map(({ rules }) => unspell(rules).replace(/[,.]$/, "")),
    ]),
  );

const runModel = async (name, { hasContext, isFresh }) => {
  const label = name + (hasContext || name === "rules" ? "" : " without context");
  const path = join(results, label.replaceAll(" ", "-") + ".json");
  const saved = Bun.file(path);
  if (!isFresh && (await saved.exists())) {
    if ((await saved.json()).version === version) {
      console.log(label + ": already done");
      return;
    }
  }
  console.log(label + ": running");
  const run =
    name === "rules"
      ? { answers: rulesAnswers(), model: "rules", cost: 0, retries: 0, seconds: 0 }
      : await askAll(name, SYSTEM, (batch) => ask(batch, { hasContext }));
  const graded = await judge(run.answers);
  const record = { label, version, date: new Date().toISOString(), ...run, ...graded };
  await Bun.write(path, JSON.stringify(record, null, 2) + "\n");
};

// Breaks good answers on purpose and counts how many the judge notices.
const isGood = (grade) => grade.accurate && grade.fits;
const checkJudge = async () => {
  const source = (await loadRuns()).find(({ label }) => label !== "rules");
  if (!source) throw new Error("Test a model first; its good answers get broken");
  const breaks = [
    ["accurate", / minus /, " plus "],
    ["accurate", / squared/, " cubed"],
    ["accurate", / equals /, " is less than "],
    ["accurate", / sub (\w+)/, " sub z"],
    ["fits", /$/, ", which is the formula we have here"],
  ];
  const answers = structuredClone(source.answers);
  const planted = [];
  let turn = 0;
  for (const { id, formulas } of cases) {
    // One per paragraph, taking turns so every kind of mistake gets used.
    const isGoodAt = (index) => isGood(source.grades[id][index]);
    for (let tried = 0; tried < breaks.length; tried++) {
      const [kind, from, to] = breaks[turn++ % breaks.length];
      const index = formulas.findIndex(
        (_, at) => isGoodAt(at) && from.test(answers[id][at]),
      );
      if (index < 0) continue;
      answers[id][index] = answers[id][index].replace(from, to);
      planted.push({ id, index, kind });
      break;
    }
  }
  const { grades } = await judge(answers);
  const missed = planted.filter(({ id, index, kind }) => grades[id][index][kind]);
  console.log(`The judge caught ${planted.length - missed.length} of ${planted.length} planted mistakes`);
  for (const { id, index } of missed) {
    console.log("  missed:", id, "[" + (index + 1) + "]", answers[id][index]);
  }
  const untouched = cases.flatMap(({ id, formulas }) =>
    formulas
      .map((_, index) => ({ id, index }))
      .filter(({ index }) => !planted.some((p) => p.id === id && p.index === index)),
  );
  const same = untouched.filter(
    ({ id, index }) => isGood(grades[id][index]) === isGood(source.grades[id][index]),
  );
  console.log(`It graded ${same.length} of ${untouched.length} unchanged answers the same way twice`);
};

const loadRuns = async () => {
  await mkdir(results, { recursive: true });
  const names = (await readdir(results)).filter((name) => name.endsWith(".json"));
  const runs = await Promise.all(names.map((name) => Bun.file(join(results, name)).json()));
  return runs.filter((run) => run.version === version);
};

const report = async () => {
  const runs = await loadRuns();
  const total = cases.reduce((sum, { formulas }) => sum + formulas.length, 0);
  const rows = runs.map((run) => {
    const grades = cases.flatMap(({ id }) => run.grades[id]);
    const share = (test) => grades.filter(test).length / total;
    const right = share((grade) => grade.accurate && grade.fits);
    return { ...run, right, share };
  });
  rows.sort((a, b) => b.right - a.right);
  const percent = (value) => Math.round(value * 100) + "%";
  const lines = [
    total + " formulas in " + cases.length + " paragraphs, graded by " + JUDGE_MODEL + ".",
    "Right means accurate and fits the sentence. ± is the 95% margin.",
    "",
    "| Model | Right | Accurate | Fits | Natural | Retries | Seconds per page | Cost per page |",
    "| --- | --- | --- | --- | --- | --- | --- | --- |",
    ...rows.map((row) =>
      [
        "",
        row.label + (row.label.startsWith(row.model) ? "" : " (" + row.model + ")"),
        percent(row.right) +
          " ±" +
          Math.round(196 * Math.sqrt((row.right * (1 - row.right)) / total)),
        percent(row.share((grade) => grade.accurate)),
        percent(row.share((grade) => grade.fits)),
        percent(row.share((grade) => grade.natural)),
        row.retries,
        row.seconds.toFixed(1),
        "$" + (row.cost / batches.length).toFixed(4),
        "",
      ].join(" | ").trim(),
    ),
  ];
  console.log(lines.join("\n"));
  const mistakes = rows.flatMap((row) => [
    "",
    "## " + row.label,
    ...cases.flatMap(({ id, formulas }) =>
      formulas.flatMap(({ latex }, index) => {
        const grade = row.grades[id][index];
        if (grade.accurate && grade.fits) return [];
        return [
          "",
          `- ${id} [${index + 1}] \`${latex.replace(/\s+/g, " ")}\``,
          "  - Said: " + row.answers[id][index],
          "  - Problem: " + grade.problem,
        ];
      }),
    ),
  ]);
  await Bun.write(join(results, "report.md"), [...lines, ...mistakes].join("\n") + "\n");
};

const flags = Bun.argv.slice(2);
const has = (flag) => flags.includes(flag);
for (const name of flags.filter((flag) => !flag.startsWith("--"))) {
  await runModel(name, { hasContext: !has("--no-context"), isFresh: has("--fresh") });
}
if (has("--check-judge")) await checkJudge();
else await report();
