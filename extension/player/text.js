// Finds the readable text on a page and splits it into sentences that still know
// which text nodes they came from, so speech, highlights and clicks all agree.
(() => {
  const {
    SELECTOR: MATH,
    isPlain,
    latexOf,
    ordinalStem,
    respell,
    sayFormula,
  } = globalThis.readingListMath;

  // Page furniture and anything that makes no sense read aloud.
  const SKIP = [
    "script, style, noscript, template, svg, canvas, video, audio, iframe, object",
    "nav, aside, footer, body > header, form, button, select, textarea, pre, figcaption",
    "[hidden], [aria-hidden=true], [role=navigation], [role=complementary]",
    "[role=banner], [role=contentinfo], [role=search], [role=dialog]",
    // Reference lists, and the parts of a wiki page that aren't the article.
    "[role=doc-endnotes], [role=doc-bibliography], .references, .reflist",
    ".mw-editsection, .infobox",
    "reading-list-player",
  ].join(", ");
  const TEXT_TAGS = /^(P|LI|BLOCKQUOTE|DD|DT|H[1-6])$/;
  const HEADING = /^H[1-6]$/;
  const ABBREVIATION =
    /(^|[\s(])(Mr|Mrs|Ms|Dr|Prof|St|vs|etc|e\.g|i\.e|Fig|No|cf|al)\.$/;
  const PROSE_LENGTH = 80;

  const isCitation = (element) =>
    element.tagName === "SUP" && /^\s*\[?\d+\]?\s*$/.test(element.textContent);

  // The nearest ancestor that is laid out as a block, whatever its tag.
  const blockElementOf = (node, root) => {
    let element = node.parentElement;
    while (
      element !== root &&
      /^(inline|contents|ruby)/.test(getComputedStyle(element).display)
    ) {
      element = element.parentElement;
    }
    return element;
  };

  // A block's text is its text nodes joined, with every whitespace character
  // swapped for a plain space. The length never changes, so an offset into the
  // text is also an offset into the page. A formula is the exception: its part
  // holds the words for it, and stands for the whole element.
  //
  // The pieces a block is made of are kept, so its formulas can be reworded:
  // { node }, { element, latex, words } or { isBreak }.
  const layOut = (block) => {
    block.text = "";
    block.parts = [];
    for (const piece of block.pieces) {
      if (piece.isBreak) {
        block.text += " ";
      } else if (piece.element) {
        // Formulas often touch their neighbours, which would join two words.
        if (/[\p{L}\p{N},.;:]$/u.test(block.text)) block.text += " ";
        block.parts.push({
          node: piece.element,
          at: block.text.length,
          length: piece.words.length,
          isMath: true,
          piece,
        });
        block.text += piece.words;
      } else {
        addText(block, piece.node);
      }
    }
  };

  const addText = (block, node) => {
    let text = node.data.replace(/\s/g, " ");
    const last = block.parts.at(-1);
    const ordinal = last?.isMath && /^-?th\b/.exec(text)?.[0];
    if (ordinal) {
      // "k-th" is said "kayth". A space in the hyphen's place keeps the length.
      block.text = ordinalStem(block.text);
      last.length = block.text.length - last.at;
      text = "th".padEnd(ordinal.length) + text.slice(ordinal.length);
    } else if (last?.isMath && /^[\p{L}\p{N}(]/u.test(text)) {
      block.text += " ";
    }
    block.parts.push({ node, at: block.text.length, length: node.length });
    block.text += text;
  };

  const collectBlocks = (root) => {
    // The words for a formula are English.
    const canSayMath = new Intl.Locale(pageLanguage()).language === "en";
    const walker = document.createTreeWalker(
      root,
      NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT,
      (node) => {
        // Accepting a formula still walks into it; its insides are not text.
        if (canSayMath && node.parentElement?.closest(MATH)) {
          return NodeFilter.FILTER_REJECT;
        }
        if (node.nodeType === Node.TEXT_NODE) return NodeFilter.FILTER_ACCEPT;
        if (canSayMath && node.matches(MATH)) {
          const isShown = getComputedStyle(node).display !== "none";
          return isShown ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT;
        }
        if (
          node.matches(SKIP) ||
          isCitation(node) ||
          getComputedStyle(node).display === "none"
        ) {
          return NodeFilter.FILTER_REJECT;
        }
        return node.tagName === "BR"
          ? NodeFilter.FILTER_ACCEPT
          : NodeFilter.FILTER_SKIP;
      },
    );
    const blocks = [];
    let block = null;
    while (walker.nextNode()) {
      const node = walker.currentNode;
      const isMath = node.nodeType !== Node.TEXT_NODE && node.matches(MATH);
      if (node.nodeType !== Node.TEXT_NODE && !isMath) {
        // Two in a row are how older pages separate paragraphs.
        if (block?.endsInBreak) block = null;
        if (block) {
          block.pieces.push({ isBreak: true });
          block.endsInBreak = true;
        }
        continue;
      }
      const element = blockElementOf(node, root);
      if (block?.element !== element) {
        block = { element, pieces: [], linkLength: 0 };
        blocks.push(block);
      }
      if (isMath) {
        const words = sayFormula(node);
        if (!words) continue;
        const latex = latexOf(node);
        block.pieces.push({ element: node, latex, words, builtIn: words });
        block.hasMath = true;
        block.endsInBreak = false;
        continue;
      }
      block.pieces.push({ node });
      if (node.data.trim()) block.endsInBreak = false;
      if (node.parentElement.closest("a")) {
        block.linkLength += node.data.trim().length;
      }
    }
    blocks.forEach(layOut);
    return blocks.filter((candidate) => {
      candidate.length = candidate.text.trim().length;
      if (candidate.length === 0) return false;
      // Text hidden for screen readers only is laid out in a 1px box.
      const box = candidate.element.getBoundingClientRect();
      return (
        box.width > 1 &&
        box.height > 1 &&
        getComputedStyle(candidate.element).visibility !== "hidden"
      );
    });
  };

  const linkShare = (block) => block.linkLength / block.length;
  const isProse = (block) =>
    block.length >= PROSE_LENGTH && linkShare(block) < 0.5;

  // The smallest element that holds most of the page's prose. A marked-up
  // article wins even when a long comment thread outweighs it.
  const findArticle = (blocks) => {
    const weights = new Map();
    for (const block of blocks.filter(isProse)) {
      let element = block.element;
      while (element) {
        weights.set(element, (weights.get(element) ?? 0) + block.length);
        element = element.parentElement;
      }
    }
    const weigh = (element) => weights.get(element) ?? 0;
    const total = weigh(document.body);
    if (total === 0) return document.body;

    const marked = (selector) =>
      [...document.querySelectorAll(selector)]
        .sort((a, b) => weigh(b) - weigh(a))
        .find((element) => weigh(element) >= total * 0.3);
    let article =
      marked("[itemprop=articleBody], article") ??
      marked("main, [role=main]") ??
      document.body;
    for (;;) {
      const inner = [...article.children].find(
        (child) => weigh(child) >= weigh(article) * 0.85,
      );
      // Stop above the paragraph itself, so short pages keep their neighbours.
      if (!inner || TEXT_TAGS.test(inner.tagName)) return article;
      article = inner;
    }
  };

  const isReadable = (block) => {
    if (HEADING.test(block.element.tagName)) return true;
    if (linkShare(block) > 0.6 && block.length < 200) return false;
    if (TEXT_TAGS.test(block.element.tagName) || block.hasMath) return true;
    // Loose text in a div is usually a label ("Share", "5 min read").
    return block.length >= 60 || /[.!?]["”’)]?\s*$/.test(block.text);
  };

  let segmenter;
  const splitSentences = (block) => {
    segmenter ??= new Intl.Segmenter(pageLanguage(), { granularity: "sentence" });
    const pieces = [];
    for (const { segment, index } of segmenter.segment(block.text)) {
      const previous = pieces.at(-1);
      if (previous && ABBREVIATION.test(previous.text.trimEnd())) {
        previous.text += segment;
      } else {
        pieces.push({ text: segment, start: index });
      }
    }
    return pieces
      .filter((piece) => /[\p{L}\p{N}]/u.test(piece.text))
      .map((piece) => {
        const start =
          piece.start + piece.text.length - piece.text.trimStart().length;
        const text = piece.text.trim();
        return {
          block,
          start,
          end: start + text.length,
          text,
          isHeading: HEADING.test(block.element.tagName),
        };
      });
  };

  const pageLanguage = () => {
    const language = document.documentElement.lang || navigator.language;
    try {
      return new Intl.Locale(language).toString();
    } catch {
      return "en";
    }
  };

  const extractSentences = () => {
    const blocks = collectBlocks(document.body);
    const article = findArticle(blocks);
    const readable = blocks.filter(
      (block) => article.contains(block.element) && isReadable(block),
    );
    // The title often sits just outside the article's body.
    const title = blocks.find((block) => block.element.tagName === "H1");
    if (title && readable.length > 0 && !readable.includes(title)) {
      const isBefore =
        title.element.compareDocumentPosition(readable[0].element) &
        Node.DOCUMENT_POSITION_FOLLOWING;
      if (isBefore) readable.unshift(title);
    }
    return readable.flatMap(splitSentences);
  };

  // --- rewording formulas -------------------------------------------------
  // A paragraph as a language model should see it. Formulas the rules already
  // say well are written out; the others are numbered for it to answer.
  const describeBlock = (block) => {
    const formulas = [];
    let text = "";
    let plain = "";
    let end = 0;
    for (const { at, length, piece } of block.parts) {
      const gap = block.text.slice(end, at);
      const said = block.text.slice(at, at + length);
      end = at + length;
      const isAsked = piece && !isPlain(piece.latex);
      if (isAsked) formulas.push(piece.latex);
      text += gap + (isAsked ? `[${formulas.length}]` : (piece?.latex ?? said));
      plain += gap + (piece ? `$${piece.latex}$` : said);
    }
    return { formulas, text: text.trim(), plain: plain.trim() };
  };

  // Puts new words in a block's numbered formulas, or the rules' words back when
  // there are none, and returns its sentences. Everything before the offset
  // `from` is left alone, because it is being spoken.
  const rewordBlock = (block, words, from = 0) => {
    const asked = block.parts.filter(({ piece }) => piece && !isPlain(piece.latex));
    asked.forEach(({ at, piece }, index) => {
      if (at < from) return;
      const said = respell(words?.[index]);
      const pause = /[,.]$/.exec(piece.builtIn)?.[0] ?? "";
      piece.words = said ? said.replace(/[,.;]$/, "") + pause : piece.builtIn;
    });
    layOut(block);
    return splitSentences(block);
  };

  // A live range over part of a block, or null once the page has replaced it.
  const rangeFor = (block, start, end) => {
    const parts = block.parts.filter(
      (part) => part.at < end && part.at + part.length > start,
    );
    if (parts.length === 0) return null;
    const first = parts[0];
    const last = parts.at(-1);
    if (!first.node.isConnected || !last.node.isConnected) return null;
    const range = new Range();
    try {
      if (first.isMath) range.setStartBefore(first.node);
      else range.setStart(first.node, Math.max(0, start - first.at));
      if (last.isMath) range.setEndAfter(last.node);
      else range.setEnd(last.node, Math.min(last.length, end - last.at));
    } catch {
      return null;
    }
    return range;
  };

  const contains = (range, x, y) =>
    [...range.getClientRects()].some(
      (box) =>
        x >= box.left && x <= box.right && y >= box.top && y <= box.bottom,
    );

  // Index of the sentence drawn under a point in the viewport, or -1.
  const sentenceAt = (sentences, x, y) => {
    const caret = document.caretPositionFromPoint?.(x, y);
    const node = caret?.offsetNode;
    if (!node) return -1;
    return sentences.findIndex((sentence) => {
      const part = sentence.block.parts.find((candidate) =>
        candidate.isMath
          ? candidate.node.contains(node)
          : candidate.node === node,
      );
      if (!part) return false;
      const position = part.at + (part.isMath ? 0 : caret.offset);
      if (position < sentence.start || position > sentence.end) return false;
      const range = rangeFor(sentence.block, sentence.start, sentence.end);
      return !!range && contains(range, x, y);
    });
  };

  globalThis.readingListText = {
    describeBlock,
    extractSentences,
    pageLanguage,
    rangeFor,
    rewordBlock,
    sentenceAt,
  };
})();
