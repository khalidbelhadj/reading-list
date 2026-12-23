// How the judge grades. Changing this makes old results out of date.
export const JUDGE = `You check spoken versions of formulas for an app that reads articles aloud. You get paragraphs in which each formula is replaced by a number in brackets, then each formula as LaTeX with the words proposed for it. The words are spliced in where the number is. The LaTeX is sometimes rebuilt from the page, so ignore odd spacing, layout marks and equation numbers.

Grade every formula on its own:
- accurate: the words say this formula and nothing else. False if a term, sign, index, bound or relation is wrong, missing or added, if a symbol is given a meaning the context contradicts, or if a listener would group it differently from the formula. Reading the letters plainly is accurate.
- fits: spliced in, the sentence is still grammatical and nothing is said twice. False for a full sentence where a phrase belongs, or for repeating the text around it.
- natural: a good lecturer could say it this way. False for reading notation symbol by symbol when its meaning is clear from context or common usage, or for clumsy wording.

Be strict but fair: accept any wording that does the job. When something is false, say why in under fifteen words, otherwise leave the problem empty.

Reply with only a JSON object from each paragraph's id to its formulas' numbers and grades. Grade every number, also when a formula repeats:
{"demo-1": {"1": {"accurate": true, "fits": true, "natural": true, "problem": ""}}}`;

export const askJudge = (cases, answers) =>
  cases
    .map(({ id, before, text, formulas }) =>
      [
        "## " + id,
        before && "Before: " + before,
        "Text: " + text,
        ...formulas.map(
          ({ latex }, index) =>
            `[${index + 1}] ${latex}\n    Words: ${answers[id]?.[index] ?? "(missing)"}`,
        ),
      ]
        .filter(Boolean)
        .join("\n"),
    )
    .join("\n\n");
