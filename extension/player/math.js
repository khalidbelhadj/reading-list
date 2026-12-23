// Says a formula in words, the way someone would read it out in a lecture:
// "E of the quantity X minus mu, squared". Works from the structure of the
// formula, which pages carry as MathML or as MathJax's own elements.
(() => {
  // Every wrapper a formula can come in. The outermost match is the formula.
  const SELECTOR = [
    ".katex-display, .katex, math, mjx-container, .mwe-math-element",
    ".MathJax_Display, .MathJax, .MathJax_SVG, .MathJax_CHTML",
    // Wikipedia shows a picture and hides the formula beside it.
    ".mwe-math-mathml-a11y",
  ].join(", ");

  // The voice reads a lone "a" as the article and "xi" as a Roman numeral, so
  // some names are spelled the way they sound.
  const NAMES = {
    a: "eigh", A: "eigh", α: "alpha", β: "beta", γ: "gamma", δ: "delta",
    ϵ: "epsilon", ε: "epsilon", ζ: "zeta", η: "eta", θ: "theta", ϑ: "theta",
    ι: "iota", κ: "kappa", λ: "lambda", μ: "mew", ν: "new", ξ: "zye",
    π: "pie", ρ: "row", ϱ: "row", σ: "sigma", ς: "sigma", τ: "tau",
    υ: "upsilon", ϕ: "fie", φ: "fie", χ: "kai", ψ: "sigh", ω: "omega",
    Γ: "gamma", Δ: "delta", Θ: "theta", Λ: "lambda", Ξ: "zye", Π: "pie",
    Σ: "sigma", Υ: "upsilon", Φ: "fie", Ψ: "sigh", Ω: "omega",
    ħ: "h bar", "∞": "infinity", "∂": "partial", "∇": "del",
    "∅": "the empty set", ln: "natural log", sin: "sine", cos: "cosine",
    tan: "tangent", sinh: "hyperbolic sine", cosh: "hyperbolic cosine",
    tanh: "tanch", det: "determinant", tr: "trace", Tr: "trace",
    lim: "limit", Var: "variance", var: "variance", Cov: "covariance",
    cov: "covariance", Pr: "probability", argmax: "arg max", argmin: "arg min",
    sup: "supreemum", inf: "infimum", "%": "percent",
  };
  // How each letter sounds, for "k" followed by "th".
  const LETTER_SOUNDS = {
    i: "eye", j: "jay", k: "kay", l: "ell", m: "em", n: "en", p: "pee",
    q: "queue", r: "ar", s: "ess", t: "tee", d: "dee", N: "en", K: "kay",
  };
  const RELATIONS = {
    "=": "equals", "≠": "does not equal", "<": "is less than",
    ">": "is greater than", "≤": "is at most", "≥": "is at least",
    "⩽": "is at most", "⩾": "is at least", "≪": "is much less than",
    "≫": "is much greater than", "≈": "is approximately", "≃": "is roughly",
    "≅": "is congruent to", "≡": "is equivalent to", "≜": "is defined as",
    "≔": "is defined as", ":=": "is defined as", "∼": "is distributed as",
    "~": "is distributed as", "∝": "is proportional to", "∈": "in",
    "∉": "not in", "∋": "contains", "⊂": "is a subset of",
    "⊆": "is a subset of", "⊃": "contains", "⊇": "contains",
    "→": "goes to", "⟶": "goes to", "↦": "maps to", "⇒": "implies",
    "⟹": "implies", "⇔": "if and only if", "⟺": "if and only if",
    "←": "gets", "⊥": "is independent of", "⟂": "is perpendicular to",
  };
  const OPERATORS = {
    "+": "plus", "-": "minus", "−": "minus", "±": "plus or minus",
    "∓": "minus or plus", "×": "times", "⋅": "times", "·": "times",
    "∗": "times", "*": "times", "÷": "divided by", "/": "over",
    "∕": "over", "∘": "composed with", "∪": "union", "∩": "intersect",
    "∧": "and", "∨": "or", "∖": "minus", "⊕": "plus", "⊗": "tensor",
    "⊙": "times",
  };
  const PREFIXES = { "∀": "for all", "∃": "there exists", "¬": "not" };
  const LARGE = {
    "∑": "sum", "∏": "product", "∫": "integral", "∬": "double integral",
    "∭": "triple integral", "∮": "contour integral", "⋃": "union",
    "⋂": "intersection",
  };
  const LIMIT_NAMES = /^(lim|limsup|liminf|max|min|sup|inf|argmax|argmin)$/;
  const ACCENTS = {
    "^": "hat", "ˆ": "hat", "¯": "bar", "ˉ": "bar", "‾": "bar", "―": "bar",
    "−": "bar", "–": "bar", "_": "bar", "~": "tilde", "˜": "tilde",
    "∼": "tilde", "˙": "dot", ".": "dot", "¨": "double dot", "→": "vector",
    "⃗": "vector", "̂": "hat", "̄": "bar", "̃": "tilde", "̇": "dot",
  };
  const OPENING = /^[([{⟨⌊⌈]$/;
  const CLOSING = /^[)\]}⟩⌋⌉]$/;
  const BAR = /^[|∣]$/;
  const NORM = /^[‖∥]$/;
  const DOTS = /^(…|⋯|⋮|⋱|\.\.\.)$/;
  const PRIME = /^[′'’]$/;
  // Invisible marks for "applied to" and "multiplied by".
  const IGNORED = /^[\u{2061}-\u{2064}\u{200b}\s]*$/u;
  // Letters that name a function even in front of a longer argument. Others,
  // like the p in p(1 - p), are being multiplied by it.
  const FUNCTION_LETTER = /^[fghEFGHPVOΓΦφϕψL]$/;
  const SCRIPTS = /^(msub|msup|msubsup|munder|mover|munderover)$/;

  // --- reading the page ----------------------------------------------------
  // Both sources become the same tree: { tag, text } or { tag, children }.
  // Scripts become { tag, base, sub, sup }.
  const row = (children) => ({ tag: "mrow", children });
  const isLeaf = (tag) => /^(mi|mo|mn|mtext|ms)$/.test(tag);
  // Mathematical letters come in bold, script and blackboard copies.
  const plain = (text) =>
    text.replace(/[\u{2100}-\u{214f}\u{1d400}-\u{1d7ff}]/gu, (letter) =>
      letter.normalize("NFKC"),
    );

  const withScripts = (tag, [base, first, second]) => {
    if (/^(msubsup|munderover)$/.test(tag)) {
      return { tag, base, sub: first, sup: second };
    }
    return /^(msub|munder)$/.test(tag)
      ? { tag, base, sub: first }
      : { tag, base, sup: first };
  };

  const fromMathml = (element) => {
    const tag = element.localName;
    if (isLeaf(tag)) return { tag, text: plain(element.textContent).trim() };
    if (/^(annotation|annotation-xml|mspace|mphantom|none)$/.test(tag)) {
      return row([]);
    }
    const children = [...element.children].map(fromMathml);
    if (tag === "semantics") return children[0] ?? row([]);
    if (SCRIPTS.test(tag)) return withScripts(tag, children);
    if (tag === "mlabeledtr") return { tag: "mtr", children: children.slice(1) };
    if (tag === "mfenced") {
      const mark = (name, usual) => ({
        tag: "mo",
        text: element.getAttribute(name) ?? usual,
      });
      const inner = children.flatMap((child, index) =>
        index > 0 ? [{ tag: "mo", text: "," }, child] : [child],
      );
      return row([mark("open", "("), ...inner, mark("close", ")")]);
    }
    // A fraction without its line is a binomial coefficient.
    const isChoice = /^0/.test(element.getAttribute("linethickness") ?? "");
    return { tag, children, isChoice };
  };

  // MathJax draws each character with CSS and names it in a class: mjx-c3BC.
  const drawnText = (element) =>
    [...element.querySelectorAll("mjx-c, mjx-stretchy-v, mjx-stretchy-h")]
      .map((glyph) => {
        const code = [...glyph.classList].find((name) =>
          /^mjx-c[0-9A-F]+$/.test(name),
        );
        return code ? String.fromCodePoint(parseInt(code.slice(5), 16)) : "";
      })
      .join("");

  const fromMathJax = (element) => {
    const tag = element.localName.replace(/^mjx-/, "");
    if (isLeaf(tag)) return { tag, text: plain(drawnText(element)).trim() };
    const rowOf = (part) => row([...(part?.children ?? [])].map(fromMathJax));
    // The first part with this name in document order.
    const part = (name) => element.querySelector("mjx-" + name);
    if (tag === "mfrac") {
      // The denominator comes last, after any fraction inside the numerator.
      const bottom = [...element.querySelectorAll("mjx-den")].find(
        (den) => den.parentElement.closest("mjx-mfrac") === element,
      );
      return { tag, children: [rowOf(part("num")), rowOf(bottom)] };
    }
    if (tag === "msqrt") return { tag, children: [rowOf(part("box"))] };
    if (tag === "mroot") {
      return { tag, children: [rowOf(part("box")), rowOf(part("root"))] };
    }
    if (SCRIPTS.test(tag)) {
      const children = [...element.children];
      const script = children.find((child) => child.localName === "mjx-script");
      if (script) {
        const scripts = [...script.children]
          .filter((child) => child.localName !== "mjx-spacer")
          .map(fromMathJax);
        // Drawn from the top down, so the superscript comes first.
        return withScripts(tag, [fromMathJax(children[0]), ...scripts.reverse()]);
      }
      const names =
        { munder: ["under"], mover: ["over"] }[tag] ?? ["under", "over"];
      return withScripts(tag, [
        rowOf(part("base")),
        ...names.map((name) => rowOf(part(name))),
      ]);
    }
    if (tag === "mtable") {
      const rows = [...element.querySelectorAll("mjx-mtr, mjx-mlabeledtr")];
      const own = rows.filter(
        (child) => child.parentElement.closest("mjx-mtable") === element,
      );
      return { tag, children: own.map(fromMathJax) };
    }
    if (tag === "mlabeledtr") {
      return { tag: "mtr", children: rowOf(element).children.slice(1) };
    }
    if (/^(mtr|mtd)$/.test(tag)) return { tag, children: rowOf(element).children };
    return rowOf(element);
  };

  const readTree = (element) => {
    const mathml = element.matches("math") ? element : element.querySelector("math");
    if (mathml) return fromMathml(mathml);
    const drawn = element.querySelector("mjx-math");
    if (drawn) return fromMathJax(drawn);
    const source = (
      element.closest("[data-mathml]") ?? element.querySelector("[data-mathml]")
    )?.getAttribute("data-mathml");
    if (!source) return null;
    const parsed = new DOMParser().parseFromString(source, "text/html");
    const math = parsed.querySelector("math");
    return math && fromMathml(math);
  };

  // The formula as LaTeX, for a language model to read: what the page was written
  // with if it kept that, otherwise rebuilt from the tree.
  const toLatex = (node) => {
    if (!node) return "";
    if (node.base) {
      const over = /^(mover|munderover)$/.test(node.tag) ? "\\overset" : "";
      if (over && node.tag === "mover") {
        return over + "{" + toLatex(node.sup) + "}{" + toLatex(node.base) + "}";
      }
      return (
        toLatex(node.base) +
        (node.sub ? "_{" + toLatex(node.sub) + "}" : "") +
        (node.sup ? "^{" + toLatex(node.sup) + "}" : "")
      );
    }
    if (node.text !== undefined) return node.text;
    const parts = node.children.map(toLatex);
    if (node.tag === "mfrac") {
      const command = node.isChoice ? "\\binom" : "\\frac";
      return command + "{" + parts[0] + "}{" + parts[1] + "}";
    }
    if (node.tag === "msqrt") return "\\sqrt{" + parts.join(" ") + "}";
    if (node.tag === "mroot") return "\\sqrt[" + parts[1] + "]{" + parts[0] + "}";
    if (node.tag === "mtable") return parts.join(" \\\\ ");
    if (node.tag === "mtr") return parts.filter(Boolean).join(" & ");
    return parts.filter(Boolean).join(" ");
  };

  const latexOf = (element) => {
    const written = element.querySelector('annotation[encoding="application/x-tex"]');
    if (written) return written.textContent.trim();
    const tree = readTree(element);
    return tree ? toLatex(tree) : "";
  };

  // --- saying it -----------------------------------------------------------
  // Rows inside rows mean nothing by themselves; a flat list lets a bracket
  // find its partner.
  const flatten = (node) => {
    if (!node) return [];
    if (node.children && !/^(mfrac|msqrt|mroot|mtable|mtr|mtd)$/.test(node.tag)) {
      return node.children.flatMap(flatten);
    }
    if (node.text !== undefined && IGNORED.test(node.text)) return [];
    if (node.base) {
      // A power on a whole bracketed group belongs to its closing bracket.
      const inner = flatten(node.base);
      const last = inner.at(-1);
      if (inner.length > 1 && OPENING.test(inner[0].text) && CLOSING.test(last.text)) {
        return [...inner.slice(0, -1), { ...node, base: last }];
      }
    }
    return [node];
  };

  const textOf = (node) => {
    const nodes = flatten(node);
    return nodes.every((child) => child.text !== undefined)
      ? nodes.map((child) => child.text).join("")
      : "";
  };
  // The symbol a script hangs on, or the symbol itself.
  const symbolOf = (node) =>
    node.base ? textOf(node.base) : (node.text ?? "");

  // Turns "( ... )" into one { tag: "fence" }, with any power on the closing
  // bracket moved to the whole group.
  const groupFences = (nodes) => {
    const stack = [{ items: [] }];
    const closeWith = (node) => {
      const { open, items } = stack.pop();
      stack
        .at(-1)
        .items.push({ tag: "fence", open, items, sub: node.sub, sup: node.sup });
    };
    // An opening mark that never closed is only a symbol.
    const abandon = () => {
      const { open, items } = stack.pop();
      stack.at(-1).items.push({ tag: "mo", text: open }, ...items);
    };
    nodes.forEach((node, index) => {
      const symbol = symbolOf(node);
      const isBar = BAR.test(symbol) || NORM.test(symbol);
      const top = stack.at(-1);
      if (OPENING.test(symbol) && !node.base) {
        stack.push({ open: symbol, items: [] });
      } else if (CLOSING.test(symbol) && stack.length > 1) {
        while (stack.length > 2 && !OPENING.test(stack.at(-1).open)) abandon();
        closeWith(node);
      } else if (isBar && top.open === symbol) {
        closeWith(node);
      } else if (
        isBar &&
        !node.base &&
        nodes.slice(index + 1).some((other) => symbolOf(other) === symbol)
      ) {
        stack.push({ open: symbol, items: [] });
      } else {
        top.items.push(node);
      }
    });
    while (stack.length > 1) abandon();
    return stack[0].items;
  };

  const isRelation = (node) => Object.hasOwn(RELATIONS, symbolOf(node));
  const isOperator = (node) =>
    isRelation(node) || Object.hasOwn(OPERATORS, symbolOf(node));
  // Long enough that the listener needs to hear where it starts and ends.
  const isLong = (items) =>
    items.length > 1
      ? items.some((item) => isOperator(item) || item.tag === "mfrac")
      : items[0]?.tag === "mfrac";
  const isSimple = (items) => items.length === 1 && items[0].tag !== "mfrac";
  const sayNode = (node) => say(groupFences(flatten(node)));

  const sayName = (text) => {
    if (Object.hasOwn(NAMES, text)) return NAMES[text];
    // Letters run together without a vowel are initials.
    const isInitials = /^([A-Z]{2,}|[^aeiouy\d\s]{2,4})$/.test(text);
    return isInitials && text !== "log" ? [...text].join(" ") : text;
  };

  // "k" as it sounds in "kth", so the voice doesn't say "k t h".
  const ordinalStem = (words) =>
    words
      .replace(/(^|\s)([a-zA-Z])$/, (all, space, letter) =>
        Object.hasOwn(LETTER_SOUNDS, letter) ? space + LETTER_SOUNDS[letter] : all,
      )
      .replace(/(^|\s)1$/, "$1one");

  const ORDINALS = { 1: "st", 2: "nd", 3: "rd" };
  const sayPower = (sup, symbol) => {
    const text = textOf(sup);
    if (text === "2") return "squared";
    if (text === "3") return "cubed";
    if (/^[′'’]+$/.test(text)) return "prime ".repeat(text.length).trim();
    if (text === "″") return "double prime";
    if (/^[*∗⋆]$/.test(text)) return "star";
    if (/^[⊤⊺]$/.test(text) || (text === "T" && symbol !== "e")) {
      return "transpose";
    }
    if (text === "†") return "dagger";
    if (/^[∘°]$/.test(text)) return "degrees";
    if (/^[-−+]$/.test(text)) return OPERATORS[text];
    if (/^[-−]1$/.test(text) && /^\p{L}$/u.test(symbol)) return "inverse";
    if (/^\d+$/.test(text)) {
      const isTeen = /1\d$/.test(text);
      return "to the " + text + ((!isTeen && ORDINALS[text.at(-1)]) || "th");
    }
    return "to the " + sayNode(sup);
  };

  const sayFraction = ({ children: [top, bottom], isChoice }) => {
    if (isChoice) return sayNode(top) + " choose " + sayNode(bottom);
    const half = { 2: "one half", 3: "one third", 4: "one quarter" };
    if (textOf(top) === "1" && Object.hasOwn(half, textOf(bottom))) {
      return half[textOf(bottom)];
    }
    const [above, below] = [top, bottom].map((node) => groupFences(flatten(node)));
    return (
      say(above) +
      (isLong(above) ? ", all over " : " over ") +
      (isLong(below) ? "the quantity " : "") +
      say(below)
    );
  };

  const sayTable = (table) =>
    table.children
      .map((line) =>
        line.children
          // An equation's number sits in a cell of its own.
          .filter((cell) => !/^\s*\([\w.*′']+\)\s*$/.test(textOf(row(cell.children))))
          .flatMap((cell) => cell.children.flatMap(flatten)),
      )
      .filter((nodes) => nodes.length > 0)
      .map((nodes) => say(groupFences(nodes)))
      .join(", ");

  const sayFence = ({ open, items }) => {
    if (isSimple(items) && items[0].tag === "mtable" && open !== "{") {
      const rows = items[0].children;
      return "a " + rows.length + " by " + rows[0].children.length + " matrix";
    }
    const inner = say(items, open);
    if (BAR.test(open)) return "the absolute value of " + inner;
    if (NORM.test(open)) return "the norm of " + inner;
    if (open === "⌊") return "the floor of " + inner;
    if (open === "⌈") return "the ceiling of " + inner;
    if (open === "{") return "the set " + inner;
    return isLong(items) ? "the quantity " + inner : inner;
  };

  const isFunction = (node, fence) => {
    if (!node || !/^[([{]$/.test(fence.open)) return false;
    if (node.tag === "fence" || node.tag === "mn") return false;
    const symbol = symbolOf(node);
    if (!/^\p{L}+$/u.test(symbol)) return false;
    if (symbol.length > 1 || FUNCTION_LETTER.test(symbol)) return true;
    const { items } = fence;
    return (
      (isSimple(items) && items[0].tag !== "mn") ||
      items.some((item) => isRelation(item) || /^[,;|∣‖∥⋅·]$/.test(symbolOf(item)))
    );
  };

  const sayScripted = (node) => {
    const symbol = symbolOf(node);
    const { base, sub, sup } = node;
    if (Object.hasOwn(LARGE, symbol)) {
      const from = sub ? (sup ? " from " : " over ") + sayNode(sub) : "";
      return "the " + LARGE[symbol] + from + (sup ? " to " + sayNode(sup) : "") + " of";
    }
    const name = symbol.replace(/\s/g, "");
    if (LIMIT_NAMES.test(name) && sub) {
      const link = name.startsWith("lim") ? " as " : " over ";
      return "the " + sayName(name) + link + sayNode(sub) + " of";
    }
    if (BAR.test(symbol) && sub) return "evaluated at " + sayNode(sub);
    const said = sayNode(base);
    if (/^(munder|mover)$/.test(node.tag)) {
      const accent = ACCENTS[textOf(sup ?? sub)];
      if (accent) return said + " " + accent;
      // MathJax stretches a bar without saying which character it is.
      if (textOf(sup ?? sub) === "") return said + " bar";
    }
    // Spaces like R to the n are named without the "to the".
    if (symbol === "R" && sup && !sub) return "R " + sayNode(sup);
    if (sup && textOf(sup) === "th") return ordinalStem(said) + "th";
    return (
      said +
      (sub ? " sub " + sayNode(sub) : "") +
      (sup ? " " + sayPower(sup, symbol) : "")
    );
  };

  const sayOne = (node) => {
    if (node.tag === "mfrac") return sayFraction(node);
    if (node.tag === "msqrt") {
      return "the square root of " + sayNode(row(node.children));
    }
    if (node.tag === "mroot") {
      const [inside, degree] = node.children;
      const name =
        textOf(degree) === "3" ? "cube" : ordinalStem(sayNode(degree)) + "th";
      return "the " + name + " root of " + sayNode(inside);
    }
    if (node.tag === "mtable") return sayTable(node);
    if (node.base) return sayScripted(node);
    if (node.children) return sayNode(row(node.children));
    if (node.text.length > 1 && Object.hasOwn(NAMES, node.text)) {
      return NAMES[node.text];
    }
    if (Object.hasOwn(LARGE, node.text)) return "the " + LARGE[node.text] + " of";
    return /^(mtext|mn)$/.test(node.tag) ? node.text : sayName(node.text);
  };

  // Marks that join or follow terms rather than being one. Returns the words,
  // and whether a new term starts after them.
  const sayMark = (items, index, open) => {
    const node = items[index];
    const symbol = symbolOf(node);
    if (node.tag === "fence") return null;
    // f(·), where the dot stands for any argument.
    if (items.length === 1 && /^[⋅·]$/.test(symbol)) return { words: "dot" };
    if (isRelation(node)) return { words: RELATIONS[symbol], isBreak: true };
    if (isOperator(node)) return { words: OPERATORS[symbol], isBreak: true };
    if (node.base) return null;
    if (/^[,;.]$/.test(symbol)) {
      return { words: symbol === "." ? "." : ",", isBreak: true, isPunctuation: true };
    }
    if (symbol === ":") {
      return { words: open === "{" ? "such that" : "to", isBreak: true };
    }
    if (NORM.test(symbol)) return { words: "relative to", isBreak: true };
    if (BAR.test(symbol)) {
      return { words: open === "{" ? "such that" : "given", isBreak: true };
    }
    if (DOTS.test(symbol)) return { words: "dot dot dot", isBreak: true };
    if (Object.hasOwn(PREFIXES, symbol)) {
      return { words: PREFIXES[symbol], isBreak: true };
    }
    if (PRIME.test(symbol)) return { words: "prime" };
    if (symbol === "!") {
      if (symbolOf(items[index - 1] ?? {}) === "!") return { words: "" };
      const isDouble = symbolOf(items[index + 1] ?? {}) === "!";
      return { words: isDouble ? "double factorial" : "factorial" };
    }
    return null;
  };

  // Says a list of nodes. A comma marks where a group ends, because brackets
  // are heard as pauses.
  const say = (items, open) => {
    let spoken = "";
    // The term just said, or null when a new one is starting.
    let previous = null;
    // "always" pauses before whatever follows, "term" only before a term.
    let pause = "";
    const add = (words, separator = " ") => {
      if (words) spoken += (spoken ? separator : "") + words;
    };
    items.forEach((node, index) => {
      const mark = sayMark(items, index, open);
      if (mark) {
        const separator = pause === "always" ? ", " : " ";
        add(mark.words, mark.isPunctuation ? "" : separator);
        if (mark.isBreak) {
          previous = null;
          pause = "";
        }
        return;
      }
      const separator = pause ? ", " : " ";
      if (node.tag === "fence") {
        const isGroup = isLong(node.items);
        const isArgument = isFunction(previous, node);
        if (isArgument) add("of " + sayFence(node));
        else add((previous ? "times " : "") + sayFence(node), separator);
        if (node.sub) add("sub " + sayNode(node.sub));
        if (node.sup) {
          // "E of X, all squared" is not "E of X squared".
          const isWhole = isArgument && !isGroup;
          add(
            (isWhole ? "all " : "") + sayPower(node.sup, ""),
            isGroup || isWhole ? ", " : " ",
          );
        }
        pause = isGroup ? "always" : "term";
      } else {
        add(sayOne(node), separator);
        if (/^(mfrac|msqrt|mroot)$/.test(node.tag)) pause = "always";
        else pause = node.sup ? "term" : "";
      }
      // "The sum of" is waiting for its term, not multiplied by it.
      const isWaiting = / of$/.test(spoken);
      previous = isWaiting ? null : node;
      const following = items[index + 1];
      if (isWaiting || (following?.tag === "fence" && isFunction(node, following))) {
        pause = "";
      }
    });
    return spoken;
  };

  const DISPLAY =
    ".katex-display, .MathJax_Display, [display=true], [display=block]";
  const isDisplay = (element) =>
    element.matches(DISPLAY) || !!element.querySelector(DISPLAY);

  // The words for a formula element, or "" when it can't be read.
  const sayFormula = (element) => {
    try {
      const tree = readTree(element);
      if (!tree) return "";
      const words = sayNode(tree)
        .replace(/\s+/g, " ")
        .replace(/\s+([,.])/g, "$1")
        .replace(/\b[a-zA-Z] th\b/g, (ordinal) => ordinalStem(ordinal[0]) + "th")
        .replace(/,(\s*,)+/g, ",")
        .trim();
      const needsPause = words && isDisplay(element) && !/[,.]$/.test(words);
      return needsPause ? words + "," : words;
    } catch {
      return "";
    }
  };

  // Whether the rules above are enough: a lone letter, Greek name or number.
  const isPlain = (latex) =>
    /^(\\[a-zA-Z]+|\p{L}|[\d.,]+)$/u.test(latex.replace(/[\s{}]/g, ""));

  const SOUNDS = { mu: "mew", nu: "new", xi: "zye", supremum: "supreemum" };
  // Words from a language model, spelled for the voice. Null if they aren't words.
  const respell = (words) => {
    if (typeof words !== "string" || !words.trim() || /[\\$_^{}]/.test(words)) {
      return null;
    }
    return (
      words
        .replace(/\s+/g, " ")
        .trim()
        .replace(/\b([a-zA-Z])-?th\b/g, (_, letter) => ordinalStem(letter) + "th")
        .replace(/\b(mu|nu|xi|supremum)\b/gi, (word) => SOUNDS[word.toLowerCase()])
        // "a" the variable, told from the article by what comes after it.
        .replace(
          /\b[aA]\b(?=$|[,.;]| (?:[a-zA-Z]|equals?|is|plus|minus|times|over|sub|to|and|or|in|given|squared|cubed|transpose|inverse|prime|star|hat|bar|tilde|dot|divided|raised|inclusive)\b)/g,
          "eigh",
        )
    );
  };

  globalThis.readingListMath = {
    SELECTOR,
    isPlain,
    latexOf,
    ordinalStem,
    respell,
    sayFormula,
  };
})();
