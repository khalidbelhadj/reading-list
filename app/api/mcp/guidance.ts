// What the MCP server offers besides tools: the docs agents need as
// resources, and the make_flashcards prompt (docs/agents.md). The docs are
// inlined at build time, so the server serves the same text the repo holds.
import agentsDoc from "@/docs/agents.md?raw";
import cardFormatDoc from "@/docs/card-format.md?raw";

// One "## " section of a markdown document, heading included.
const section = (markdown: string, heading: string): string => {
  const start = markdown.indexOf(`\n## ${heading}\n`);
  if (start === -1) return "";
  const end = markdown.indexOf("\n## ", start + 1);
  return markdown.slice(start + 1, end === -1 ? undefined : end).trim();
};

export const RESOURCES = [
  {
    uri: "reading-list://docs/card-format",
    name: "Card format",
    description:
      "How flashcards are stored in item notes. The card tools write this for you.",
    mimeType: "text/markdown",
    text: cardFormatDoc,
  },
  {
    uri: "reading-list://docs/linking",
    name: "Linking items",
    description: "How a note links to another item, and how citations work.",
    mimeType: "text/markdown",
    text: section(agentsDoc, "Linking items"),
  },
];

export const PROMPTS = [
  {
    name: "make_flashcards",
    description:
      "Read an item and propose atomic flashcards for it, then add the ones the user accepts.",
    arguments: [
      { name: "item_id", description: "The item's id.", required: true },
    ],
  },
];

export const makeFlashcardsPrompt = (itemId: string): string =>
  [
    `Make spaced-repetition flashcards for the reading list item ${itemId}.`,
    "",
    `1. Read it with get_item (id ${itemId}): its title, notes and existing flashcards. Don't duplicate cards it already has.`,
    "2. Propose cards, numbered, as front and back. Follow these principles:",
    "   - Atomic: one fact, idea or step per card, so each is answered in a few seconds.",
    "   - Precise questions with one right answer; no yes/no questions and no lists to recite (split them).",
    "   - Self-contained: the front makes sense without the source in front of you.",
    "   - Cover the concepts and how they relate (why, when, compared with what), not only definitions; add the reverse direction where recalling both ways matters.",
    "   - Use the item's own terms and notation; keep backs short, with markdown, code or LaTeX ($...$) where it helps.",
    "3. Ask which to keep or change. Then add only the accepted ones with add_flashcards (item_id and a list of { front, back }). Never write card blocks into the notes yourself.",
  ].join("\n");
