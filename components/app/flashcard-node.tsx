import type { Node as PMNode } from "@tiptap/pm/model";
import { TextSelection } from "@tiptap/pm/state";
import {
  type Editor,
  mergeAttributes,
  Node,
  NodeViewContent,
  type NodeViewProps,
  NodeViewWrapper,
  ReactNodeViewRenderer,
} from "@tiptap/react";
import type MarkdownIt from "markdown-it";

import { newCardId } from "@/lib/card-id";
import {
  type CardBlock,
  looksLikeCardOpener,
  matchCardAt,
  parseCardAttributes,
  safeCardId,
  serializeCard,
  serializeCardAttributes,
} from "@/lib/card-parse";

/**
 * The inline flashcard for the kit markdown editor, in the notes' card
 * format (docs/card-format.md):
 *
 *   ```card id=abc12345
 *   ...front markdown...
 *   ---
 *   ...back markdown...
 *   ```
 *
 * Reading and writing go through lib/card-parse, the same code the server's
 * notes→DB sync uses, so the editor and the sync always agree on where a card
 * starts and ends. Legacy `<card>` blocks are read too and come back out in
 * the fenced shape on the next save. Ids are constrained to an alphabet
 * before they are ever interpolated into markdown or HTML, and attributes
 * other than the id ride along (as `data-attributes`) so a rewrite keeps them.
 *
 * Styled as the Sheet flashcard (board round 10): quiet surface, front
 * medium, the back beneath a hairline. Pass `flashcardExtensions` to
 * MarkdownEditor's `extensions`.
 */

type SerializerState = {
  out: string;
  nodes: unknown;
  marks: unknown;
  options: unknown;
  write: (text: string) => void;
  renderContent: (node: unknown) => void;
  closeBlock: (node: unknown) => void;
};

type SerializerStateClass = new (
  nodes: unknown,
  marks: unknown,
  options: unknown,
) => SerializerState;

declare module "@tiptap/react" {
  interface Commands<ReturnType> {
    flashcardNode: {
      insertCard: () => ReturnType;
    };
  }
}

// Attributes other than the id, canonicalised (re-parsed so hand-written or
// pasted HTML can't put a line break or junk on the card's opening line).
const otherAttributes = (text: string | null | undefined): string =>
  serializeCardAttributes(
    parseCardAttributes(text ?? "").filter(
      (attribute) => attribute.key !== "id",
    ),
  );

const escapeHtmlAttribute = (text: string) =>
  text
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");

// The card as the HTML ProseMirror's schema parses. Sides are rendered
// through the same markdown-it instance, so they get the exact same treatment
// as any other markdown; the schema then keeps only nodes it knows.
const cardHtml = (md: MarkdownIt, block: CardBlock) => {
  const extra = serializeCardAttributes(
    block.attributes.filter((attribute) => attribute.key !== "id"),
  );
  return (
    `<card${block.id ? ` id="${block.id}"` : ""}` +
    `${extra ? ` data-attributes="${escapeHtmlAttribute(extra)}"` : ""}>` +
    `<front>${md.render(block.front)}</front>` +
    `<back>${md.render(block.back)}</back>` +
    `</card>\n`
  );
};

const cardMarkdownPlugin = (md: MarkdownIt) => {
  md.block.ruler.before(
    "fence",
    "card",
    (state, startLine, endLine, silent) => {
      // Cards are top-level blocks only; inside a list or quote the opening
      // line is indented or prefixed, and the sync would not see it.
      if (state.level !== 0) return false;
      const lineAt = (index: number) =>
        state.src.slice(state.bMarks[index] ?? 0, state.eMarks[index]);
      if (!looksLikeCardOpener(lineAt(startLine))) return false;

      const lines: string[] = [];
      for (let index = startLine; index < endLine; index++) {
        lines.push(lineAt(index));
      }
      const block = matchCardAt(lines, 0);
      if (!block) return false;
      if (silent) return true;

      const token = state.push("html_block", "", 0);
      token.content = cardHtml(md, block);
      token.map = [startLine, startLine + block.end + 1];
      state.line = startLine + block.end + 1;
      return true;
    },
    // Like a code fence, a card can interrupt a paragraph.
    { alt: ["paragraph", "reference", "blockquote", "list"] },
  );
};

// A card side as markdown, rendered on a fresh serializer state so the card
// can pick its fence and escape `---` lines before writing anything.
const renderSide = (state: SerializerState, side: unknown): string => {
  const SideState = state.constructor as unknown as SerializerStateClass;
  const sideState = new SideState(state.nodes, state.marks, state.options);
  sideState.renderContent(side);
  return sideState.out;
};

// What a card side may contain: every block of the kit editor EXCEPT cards.
// A flashcard inside a flashcard is nonsense, so nesting is banned at the
// schema level — pasted or hand-written nested `<card>` markup is flattened
// to its inner blocks by ProseMirror, and insertCard refuses inside a card.
const SIDE_CONTENT =
  "(paragraph | heading | blockquote | bulletList | orderedList | taskList | codeBlock | horizontalRule | image | blockMath)+";

const CardView = ({ editor, node }: NodeViewProps) => (
  // data-card-id lets the item view scroll to a specific card (e.g. jumping
  // from a review card into the notes).
  <NodeViewWrapper
    className="x-card-node"
    data-card-id={(node.attrs.cardId as string | null) ?? undefined}
  >
    <NodeViewContent
      className="x-card"
      data-editable={editor.isEditable ? "" : undefined}
    />
  </NodeViewWrapper>
);

const FlashcardBlock = Node.create({
  name: "card",
  group: "block",
  content: "cardFront cardBack",
  defining: true,
  isolating: true,

  addNodeView() {
    return ReactNodeViewRenderer(CardView);
  },

  addAttributes() {
    return {
      cardId: {
        default: null,
        parseHTML: (el) => safeCardId(el.getAttribute("id")),
        renderHTML: (attrs) => {
          const id = safeCardId(attrs.cardId);
          return id ? { id } : {};
        },
      },
      attributes: {
        default: "",
        parseHTML: (el) => otherAttributes(el.getAttribute("data-attributes")),
        renderHTML: (attrs) => {
          const extra = otherAttributes(attrs.attributes as string | null);
          return extra ? { "data-attributes": extra } : {};
        },
      },
    };
  },

  parseHTML() {
    return [{ tag: "card" }];
  },

  renderHTML({ HTMLAttributes }) {
    return ["card", mergeAttributes(HTMLAttributes, { class: "x-card" }), 0];
  },

  addStorage() {
    return {
      markdown: {
        serialize(
          state: SerializerState,
          node: PMNode & { attrs: { cardId?: string; attributes?: string } },
        ) {
          // An id that fails the alphabet is replaced rather than emitted.
          state.write(
            serializeCard({
              id: safeCardId(node.attrs.cardId) ?? newCardId(),
              attributes: parseCardAttributes(node.attrs.attributes ?? ""),
              front: renderSide(state, node.child(0)),
              back: renderSide(state, node.child(1)),
            }),
          );
          state.closeBlock(node);
        },
        parse: {
          setup(md: MarkdownIt) {
            md.use(cardMarkdownPlugin);
          },
        },
      },
    };
  },

  addCommands() {
    return {
      insertCard:
        () =>
        ({ chain, state }) => {
          const { $from, from, to } = state.selection;
          // No cards inside cards.
          if (findAncestor($from, "card")) return false;
          // Cards are top-level blocks (docs/card-format.md): from inside a
          // list or quote, the card goes after that whole block.
          const nested = $from.depth > 1;
          const insertAt = nested ? $from.after(1) : from;
          return chain()
            .insertContentAt(nested ? insertAt : { from, to }, {
              type: this.name,
              attrs: { cardId: newCardId() },
              content: [
                { type: "cardFront", content: [{ type: "paragraph" }] },
                { type: "cardBack", content: [{ type: "paragraph" }] },
              ],
            })
            .command(({ tr, dispatch }) => {
              if (!dispatch) return true;
              let cardStart = -1;
              tr.doc.nodesBetween(
                Math.max(0, insertAt - 1),
                tr.doc.content.size,
                (node, pos) => {
                  if (cardStart >= 0) return false;
                  if (node.type.name === "card") {
                    cardStart = pos;
                    return false;
                  }
                  return true;
                },
              );
              if (cardStart < 0) return true;
              // +1 enter card, +1 enter cardFront, +1 enter first paragraph
              dispatch(
                tr.setSelection(TextSelection.create(tr.doc, cardStart + 3)),
              );
              return true;
            })
            .focus()
            .run();
        },
    };
  },

  addKeyboardShortcuts() {
    return {
      "Mod-Shift-c": () => this.editor.commands.insertCard(),
      Tab: ({ editor }) => moveWithinCard(editor as Editor, "forward"),
      "Shift-Tab": ({ editor }) => moveWithinCard(editor as Editor, "backward"),
      Enter: ({ editor }) => exitOnEmptyBackTrailing(editor as Editor),
      "Mod-Enter": ({ editor }) => exitCard(editor as Editor, "forward"),
      "Mod-Shift-Enter": ({ editor }) => exitCard(editor as Editor, "backward"),
      ArrowUp: ({ editor }) => escapeAtDocEdge(editor as Editor, "backward"),
      ArrowDown: ({ editor }) => escapeAtDocEdge(editor as Editor, "forward"),
      Backspace: ({ editor }) => escapeAtDocEdge(editor as Editor, "backward"),
    };
  },
});

type ResolvedPos = ReturnType<PMNode["resolve"]>;

const findAncestor = ($pos: ResolvedPos, name: string) => {
  for (let d = $pos.depth; d > 0; d--) {
    const node = $pos.node(d);
    if (node.type.name === name) return { node, depth: d };
  }
  return null;
};

// Tab / Shift-Tab hop between the two sides; past either end they leave the
// card entirely.
const moveWithinCard = (editor: Editor, direction: "forward" | "backward") => {
  const { state } = editor;
  const { $from, empty } = state.selection;
  if (!empty) return false;

  const inSide =
    findAncestor($from, "cardFront") ?? findAncestor($from, "cardBack");
  if (!inSide) return false;

  const cardDepth = inSide.depth - 1;
  const cardNode = $from.node(cardDepth);
  if (cardNode.type.name !== "card") return false;
  const cardStart = $from.start(cardDepth);

  const sideIndex = $from.index(cardDepth);
  const targetIndex = direction === "forward" ? sideIndex + 1 : sideIndex - 1;

  if (targetIndex < 0 || targetIndex >= cardNode.childCount) {
    return exitCard(editor, direction);
  }

  let offset = 0;
  for (let i = 0; i < targetIndex; i++) offset += cardNode.child(i).nodeSize;
  const targetSide = cardNode.child(targetIndex);
  const sideContentStart = cardStart + offset + 1; // step into side
  const targetPos =
    direction === "forward"
      ? sideContentStart + 1 // start of first paragraph content
      : sideContentStart + targetSide.content.size - 1; // end of last paragraph

  const tr = state.tr.setSelection(TextSelection.create(state.doc, targetPos));
  editor.view.dispatch(tr.scrollIntoView());
  return true;
};

// Arrow/Backspace at the very edge of a card that is also the edge of the
// document: step outside instead of being trapped.
const escapeAtDocEdge = (editor: Editor, direction: "forward" | "backward") => {
  const { state } = editor;
  const { $from, empty } = state.selection;
  if (!empty) return false;

  const sideName = direction === "backward" ? "cardFront" : "cardBack";
  const inSide = findAncestor($from, sideName);
  if (!inSide) return false;

  const cardDepth = inSide.depth - 1;
  const cardNode = $from.node(cardDepth);
  if (cardNode.type.name !== "card") return false;

  if (direction === "backward") {
    if ($from.parentOffset !== 0) return false;
    if ($from.index(inSide.depth) !== 0) return false;
    if ($from.before(cardDepth) !== 0) return false;
  } else {
    if ($from.parentOffset !== $from.parent.content.size) return false;
    if ($from.index(inSide.depth) !== inSide.node.childCount - 1) return false;
    if ($from.after(cardDepth) !== state.doc.content.size) return false;
  }

  return exitCard(editor, direction);
};

// Enter on the empty trailing paragraph of the back leaves the card, deleting
// that empty paragraph — typing flows naturally out of a finished card.
const exitOnEmptyBackTrailing = (editor: Editor) => {
  const { state } = editor;
  const { $from, empty } = state.selection;
  if (!empty) return false;
  const inBack = findAncestor($from, "cardBack");
  if (!inBack) return false;
  if ($from.parent.content.size !== 0) return false;
  const indexInBack = $from.index(inBack.depth);
  if (indexInBack !== inBack.node.childCount - 1) return false;
  return exitCard(editor, "forward", { trimEmpty: true });
};

const exitCard = (
  editor: Editor,
  direction: "forward" | "backward" = "forward",
  opts: { trimEmpty?: boolean } = {},
) => {
  const { state, schema } = editor;
  const { $from } = state.selection;
  const inCard = findAncestor($from, "card");
  if (!inCard) return false;
  const cardDepth = inCard.depth;
  const exitPos =
    direction === "forward" ? $from.after(cardDepth) : $from.before(cardDepth);

  const tr = state.tr;
  if (opts.trimEmpty) {
    tr.delete($from.before($from.depth), $from.after($from.depth));
  }

  const insertPos = tr.mapping.map(exitPos);
  const neighborBefore =
    insertPos > 0 ? tr.doc.resolve(insertPos).nodeBefore : null;
  const neighborAfter = tr.doc.resolve(insertPos).nodeAfter;
  const adjacentNode = direction === "forward" ? neighborAfter : neighborBefore;
  const needsParagraph = !adjacentNode || adjacentNode.type.name === "card";

  let selectionPos: number;
  if (needsParagraph) {
    const paragraphType = schema.nodes.paragraph;
    if (!paragraphType) return false;
    tr.insert(insertPos, paragraphType.create());
    selectionPos = insertPos + 1;
  } else if (direction === "forward") {
    selectionPos = insertPos + 1;
  } else {
    selectionPos = insertPos - 1;
  }

  tr.setSelection(TextSelection.create(tr.doc, selectionPos));
  editor.view.dispatch(tr.scrollIntoView());
  editor.view.focus();
  return true;
};

const FlashcardFront = Node.create({
  name: "cardFront",
  content: SIDE_CONTENT,
  defining: true,
  isolating: true,

  parseHTML() {
    return [{ tag: "front" }];
  },

  renderHTML() {
    return ["front", { class: "x-card-side x-card-front" }, 0];
  },
});

const FlashcardBack = Node.create({
  name: "cardBack",
  content: SIDE_CONTENT,
  defining: true,
  isolating: true,

  parseHTML() {
    return [{ tag: "back" }];
  },

  renderHTML() {
    return ["back", { class: "x-card-side x-card-back" }, 0];
  },
});

// The set to hand MarkdownEditor's `extensions`.
export const flashcardExtensions = [
  FlashcardBlock,
  FlashcardFront,
  FlashcardBack,
];
