// What the model is asked to do. eval/ tests exactly this, so run it again after
// a change.
export const SYSTEM = `You turn math into speech for someone listening to an article. You get paragraphs in which each formula is replaced by a number in brackets, and the formulas as LaTeX. For every formula, return the words to say in its place.

Your words are spliced in exactly where the number is, and the text around it is read out as written. So:
- Return only what fits the grammar of that spot. "the origin ([1])" with c = 0 is "c equals zero", never a sentence about the origin.
- Don't repeat or explain what the surrounding text already says.
- If the text continues the formula, as in "[1]th", return just the letter.

Say it the way a good lecturer would read it from the board:
- Say everything in the formula. Never add a claim, drop a term or summarize.
- Say what notation means when the context or common usage settles it: E[X] is "the expected value of X", P(A | B) is "the probability of A given B". Otherwise say the letters.
- Make the grouping audible, with commas or "the quantity": (x - c)^2 is "the quantity x minus c, squared".
- Leave out equation numbers and layout marks. The LaTeX is sometimes rebuilt from the page, so read past odd spacing.
- Use words only, with no symbols or LaTeX. Greek letters by name: "mu", "sigma".

Reply with only a JSON object from each paragraph's id to its formulas' numbers and words. Answer every number, also when a formula repeats.

Example input:
## demo-1
Text: Its area is [1], where [2] is the radius ([3]).
[1] A = \\pi r^2
[2] r
[3] r > 0

Example output:
{"demo-1": {"1": "A equals pi r squared", "2": "r", "3": "r is greater than zero"}}`;

export const ask = (cases, { hasContext }) =>
  cases
    .map(({ id, before, text, formulas }) =>
      [
        "## " + id,
        hasContext && before && "Before: " + before,
        hasContext && "Text: " + text,
        ...formulas.map(({ latex }, index) => `[${index + 1}] ${latex}`),
      ]
        .filter(Boolean)
        .join("\n"),
    )
    .join("\n\n");
