// The capsule: draws the player in a shadow root so the page's styles can't reach
// it, and reports what the user does through the handlers it is given.
(() => {
  const RATES = [0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3];
  const FONT = "Reading List DM Sans";

  const CSS_TEXT = `
:host {
  all: initial;
  color-scheme: light dark;
  --surface: light-dark(oklch(0.995 0.0015 80), oklch(0.24 0.004 70));
  --foreground: light-dark(oklch(0.22 0.004 70), oklch(0.96 0.003 80));
  --muted-foreground: light-dark(oklch(0.5 0.005 70), oklch(0.7 0.006 75));
  --border: light-dark(oklch(0.9 0.003 80), oklch(0.31 0.004 70));
  --primary: light-dark(oklch(0.575 0.195 258), oklch(0.76 0.11 260));
  --primary-foreground: light-dark(oklch(0.985 0.002 80), oklch(0.2 0.04 260));
  --hover: color-mix(in oklab, var(--foreground) 7%, transparent);
  --track: color-mix(in oklab, var(--foreground) 14%, transparent);
  --ease: cubic-bezier(0.22, 1, 0.36, 1);
}
* { box-sizing: border-box; }
[hidden] { display: none !important; }
.dock {
  position: fixed;
  inset: auto 12px 20px;
  z-index: 2147483647;
  display: grid;
  justify-items: center;
  gap: 8px;
  pointer-events: none;
  font: 13px/1.4 "${FONT}", system-ui, sans-serif;
  color: var(--foreground);
  -webkit-font-smoothing: antialiased;
  user-select: none;
}
.dock > * { pointer-events: auto; }
.capsule {
  position: relative;
  display: flex;
  align-items: center;
  gap: 4px;
  max-width: 100%;
  height: 52px;
  padding: 0 12px 0 8px;
  border: 1px solid var(--border);
  border-radius: 26px;
  background: color-mix(in oklab, var(--surface) 82%, transparent);
  backdrop-filter: blur(24px) saturate(1.5);
  outline: 0;
  animation: rise 0.2s var(--ease);
}
@keyframes rise { from { opacity: 0; transform: translateY(8px); } }
button {
  font: inherit;
  color: inherit;
  border: 0;
  padding: 0;
  background: none;
  cursor: pointer;
}
svg { display: block; width: 16px; height: 16px; flex: none; }
:focus-visible { outline: 2px solid var(--primary); outline-offset: 2px; }
.capsule:focus-visible { outline: 0; }
.play {
  display: grid;
  place-items: center;
  flex: none;
  width: 36px;
  height: 36px;
  border-radius: 50%;
  background: var(--primary);
  color: var(--primary-foreground);
}
.play:hover, .back:hover { opacity: 0.9; }
.capsule:not(.playing) .pause-icon, .capsule.playing .play-icon { display: none; }
.icon, .text {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  flex: none;
  height: 28px;
  border-radius: 8px;
  white-space: nowrap;
}
.icon { width: 28px; }
.text { padding: 0 8px; font-variant-numeric: tabular-nums; }
.icon:hover, .text:hover { background: var(--hover); }
.math-name, .voice-name { max-width: 110px; overflow: hidden; text-overflow: ellipsis; }
.left {
  min-width: 54px;
  text-align: right;
  font-size: 12px;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
  color: var(--muted-foreground);
}
.timeline {
  position: relative;
  flex: 1 1 230px;
  width: 230px;
  min-width: 60px;
  height: 20px;
  margin: 0 8px;
  border-radius: 4px;
  cursor: pointer;
  touch-action: none;
}
.track, .fill {
  position: absolute;
  left: 0;
  top: 8px;
  width: 100%;
  height: 4px;
  border-radius: 2px;
  background: var(--track);
}
.fill { width: calc(var(--progress, 0) * 100%); background: var(--primary); }
.tick {
  position: absolute;
  top: 6px;
  width: 2px;
  height: 8px;
  background: var(--surface);
}
.knob {
  position: absolute;
  left: calc(var(--progress, 0) * 100%);
  top: 4px;
  width: 12px;
  height: 12px;
  margin-left: -6px;
  border-radius: 50%;
  background: var(--primary);
  scale: 0;
  transition: scale 0.15s;
}
.timeline:hover .knob, .timeline:focus-visible .knob, .timeline.dragging .knob { scale: 1; }
.tip {
  position: absolute;
  bottom: 24px;
  translate: -50%;
  max-width: 260px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  padding: 2px 7px;
  border-radius: 6px;
  font-size: 12px;
  background: var(--foreground);
  color: var(--surface);
  pointer-events: none;
}
.menu {
  position: absolute;
  bottom: 58px;
  min-width: 110px;
  max-height: min(320px, 60vh);
  overflow: hidden auto;
  scrollbar-width: thin;
  padding: 4px;
  border: 1px solid var(--border);
  border-radius: 10px;
  background: var(--surface);
}
.menu button {
  display: grid;
  grid-template-columns: 1fr auto;
  align-content: center;
  column-gap: 20px;
  width: 100%;
  height: 24px;
  padding: 0 8px;
  border-radius: 6px;
  text-align: left;
  white-space: nowrap;
}
.menu button:hover, .menu button:focus-visible { background: var(--hover); outline: 0; }
.menu button[aria-checked="true"] { color: var(--primary); font-weight: 500; }
.menu button.detailed { height: 40px; min-width: 150px; line-height: 1.3; }
.menu .grade { font-weight: 400; font-variant-numeric: tabular-nums; color: var(--muted-foreground); }
.menu small { grid-column: 1 / -1; font-size: 11px; font-weight: 400; color: var(--muted-foreground); }
.status {
  margin: 0;
  padding: 4px 12px;
  border-radius: 14px;
  font-size: 12px;
  font-variant-numeric: tabular-nums;
  background: var(--foreground);
  color: var(--surface);
}
.menu p { margin: 0; padding: 3px 8px; white-space: nowrap; color: var(--muted-foreground); }
.back {
  height: 28px;
  padding: 0 12px;
  border-radius: 14px;
  font-weight: 500;
  background: var(--primary);
  color: var(--primary-foreground);
}
@media (max-width: 680px) { .math-name, .voice-name { display: none; } }
@media (max-width: 480px) { .left { display: none; } }
@media (prefers-reduced-motion: reduce) { * { animation: none !important; transition: none !important; } }
`;

  const filled = (path, className = "") =>
    `<svg class="${className}" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">${path}</svg>`;
  const stroked = (path) =>
    `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${path}"/></svg>`;

  const MARKUP = `
<div class="dock">
  <button class="back" type="button" hidden>Back to current</button>
  <p class="status" role="status" hidden></p>
  <div class="capsule" role="region" aria-label="Reading List player" tabindex="-1">
    <button class="play" type="button" aria-label="Play">
      ${filled('<path d="M7 4.6v14.8a1 1 0 0 0 1.5.86l12-7.4a1 1 0 0 0 0-1.72l-12-7.4A1 1 0 0 0 7 4.6z"/>', "play-icon")}
      ${filled('<rect x="5.5" y="4" width="4.6" height="16" rx="1.4"/><rect x="13.9" y="4" width="4.6" height="16" rx="1.4"/>', "pause-icon")}
    </button>
    <button class="icon previous" type="button" title="Previous sentence" aria-label="Previous sentence">
      ${filled('<path d="M19 5.5v13a1 1 0 0 1-1.6.8L9 13v5a1.2 1.2 0 0 1-2.4 0V6A1.2 1.2 0 0 1 9 6v5l8.4-6.3a1 1 0 0 1 1.6.8z"/>')}
    </button>
    <button class="icon next" type="button" title="Next sentence" aria-label="Next sentence">
      ${filled('<path d="M5 5.5v13a1 1 0 0 0 1.6.8L15 13v5a1.2 1.2 0 0 0 2.4 0V6A1.2 1.2 0 0 0 15 6v5L6.6 4.7A1 1 0 0 0 5 5.5z"/>')}
    </button>
    <div class="timeline" role="slider" tabindex="0" aria-label="Position" aria-valuemin="0" aria-valuemax="100">
      <div class="track"></div><div class="fill"></div><div class="knob"></div>
      <div class="tip" hidden></div>
    </div>
    <span class="left"></span>
    <button class="text rate" type="button" title="Speed" aria-haspopup="menu"></button>
    <button class="text voice" type="button" title="Voice" aria-label="Voice" aria-haspopup="menu">
      ${stroked("M5 9v6M9 5v14M13 8v8M17 4v16M21 10v4")}<span class="voice-name"></span>
    </button>
    <button class="text math" type="button" title="How math is read" aria-haspopup="menu" hidden>
      ${stroked("M17 7V4H6l6.5 8L6 20h11v-3")}<span class="math-name"></span>
    </button>
    <button class="icon close" type="button" title="Close player" aria-label="Close player">
      ${stroked("M18 6L6 18M6 6l12 12")}
    </button>
  </div>
</div>`;

  // Loaded from bytes, because a url() font is subject to the page's CSP.
  const loadFont = async () => {
    if ([...document.fonts].some((font) => font.family.includes(FONT))) return;
    try {
      const response = await fetch(chrome.runtime.getURL("fonts/dm-sans.woff2"));
      const font = new FontFace(FONT, await response.arrayBuffer(), {
        weight: "100 1000",
      });
      document.fonts.add(await font.load());
    } catch {
      // The system font stands in.
    }
  };

  const clamp = (value, low, high) => Math.max(low, Math.min(high, value));

  const formatTime = (seconds) => {
    const whole = Math.max(0, Math.round(seconds));
    const pad = (value) => String(value).padStart(2, "0");
    const minutes = Math.floor(whole / 60);
    return minutes < 60
      ? `${minutes}:${pad(whole % 60)}`
      : `${Math.floor(minutes / 60)}:${pad(minutes % 60)}:${pad(whole % 60)}`;
  };

  // handlers: toggle, previous, next, close, follow, setRate, setVoice,
  // setMathModel,
  // scrub(fraction), endScrub, describe(fraction) for the timeline's tooltip.
  const createView = (handlers) => {
    void loadFont();
    const host = document.createElement("reading-list-player");
    const shadow = host.attachShadow({ mode: "open" });
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(CSS_TEXT);
    shadow.adoptedStyleSheets = [sheet];
    shadow.innerHTML = MARKUP;
    const find = (selector) => shadow.querySelector(selector);
    const capsule = find(".capsule");
    const timeline = find(".timeline");
    const tip = find(".tip");
    const rateButton = find(".rate");
    const voiceButton = find(".voice");
    const mathButton = find(".math");
    let menu = null;
    let menuButton = null;

    const closeMenu = () => {
      menu?.remove();
      menu = null;
    };

    const openMenu = (button, choices, emptyText) => {
      const isSame = menu && menuButton === button;
      closeMenu();
      if (isSame) return;
      menuButton = button;
      menu = document.createElement("div");
      menu.className = "menu";
      menu.setAttribute("role", "menu");
      for (const choice of choices) {
        const item = document.createElement("button");
        item.type = "button";
        item.textContent = choice.label;
        if (choice.grade) {
          const grade = document.createElement("span");
          grade.className = "grade";
          grade.textContent = choice.grade;
          grade.setAttribute("aria-label", `Grade ${choice.grade}`);
          item.append(grade);
        }
        if (choice.detail) {
          item.classList.add("detailed");
          const detail = document.createElement("small");
          detail.textContent = choice.detail;
          item.append(detail);
        }
        item.setAttribute("role", "menuitemradio");
        item.setAttribute("aria-checked", String(choice.isChecked));
        item.addEventListener("click", () => {
          closeMenu();
          choice.choose();
          button.focus();
        });
        menu.append(item);
      }
      if (choices.length === 0) {
        const empty = document.createElement("p");
        empty.textContent = emptyText;
        menu.append(empty);
      }
      capsule.append(menu);
      const center = button.offsetLeft + button.offsetWidth / 2;
      const limit = capsule.offsetWidth - menu.offsetWidth - 8;
      menu.style.left = `${clamp(center - menu.offsetWidth / 2, 8, Math.max(8, limit))}px`;
      menu.querySelector("[aria-checked=true]")?.scrollIntoView({ block: "nearest" });
    };

    // voices: { id, label, grade?, detail? }; voice is the chosen one's id.
    // mathModels is the same for who words the formulas, and empty when there are
    // none. mathModel is the chosen one, mathLabel what is really in use.
    let state = { rate: 1, voices: [], voice: undefined, mathModels: [] };

    const setState = (next) => {
      state = next;
      capsule.classList.toggle("playing", next.isPlaying);
      find(".play").setAttribute("aria-label", next.isPlaying ? "Pause" : "Play");
      rateButton.textContent = `${next.rate}x`;
      find(".voice-name").textContent =
        next.voices.find((voice) => voice.id === next.voice)?.label ?? "Voice";
      mathButton.hidden = next.mathModels.length === 0;
      find(".math-name").textContent = next.mathLabel;
      mathButton.setAttribute("aria-label", `How math is read: ${next.mathLabel}`);
    };

    const setProgress = (fraction, secondsLeft) => {
      timeline.style.setProperty("--progress", fraction);
      timeline.setAttribute("aria-valuenow", String(Math.round(fraction * 100)));
      const left = `${formatTime(secondsLeft)} left`;
      if (find(".left").textContent !== left) {
        find(".left").textContent = left;
        timeline.setAttribute("aria-valuetext", left);
      }
    };

    const setTicks = (fractions) => {
      shadow.querySelectorAll(".tick").forEach((tick) => tick.remove());
      for (const fraction of fractions) {
        const tick = document.createElement("div");
        tick.className = "tick";
        tick.style.left = `${fraction * 100}%`;
        find(".knob").before(tick);
      }
    };

    const fractionAt = (event) => {
      const box = timeline.getBoundingClientRect();
      return clamp((event.clientX - box.left) / box.width, 0, 1);
    };
    const showTip = (fraction) => {
      const { label, seconds } = handlers.describe(fraction);
      tip.textContent = [label, formatTime(seconds)].filter(Boolean).join("  ");
      tip.hidden = false;
      const half = tip.offsetWidth / 2;
      const width = timeline.clientWidth;
      tip.style.left = `${width > half * 2 ? clamp(fraction * width, half, width - half) : width / 2}px`;
    };
    let isDragging = false;
    timeline.addEventListener("pointerdown", (event) => {
      if (event.button !== 0) return;
      isDragging = true;
      timeline.setPointerCapture(event.pointerId);
      timeline.classList.add("dragging");
      handlers.scrub(fractionAt(event));
    });
    timeline.addEventListener("pointermove", (event) => {
      showTip(fractionAt(event));
      if (isDragging) handlers.scrub(fractionAt(event));
    });
    const endDrag = () => {
      if (!isDragging) return;
      isDragging = false;
      timeline.classList.remove("dragging");
      handlers.endScrub();
    };
    timeline.addEventListener("pointerup", endDrag);
    timeline.addEventListener("pointercancel", endDrag);
    timeline.addEventListener("pointerleave", () => {
      if (!isDragging) tip.hidden = true;
    });

    find(".play").addEventListener("click", handlers.toggle);
    find(".previous").addEventListener("click", handlers.previous);
    find(".next").addEventListener("click", handlers.next);
    find(".close").addEventListener("click", handlers.close);
    find(".back").addEventListener("click", handlers.follow);
    rateButton.addEventListener("click", () =>
      openMenu(
        rateButton,
        RATES.map((rate) => ({
          label: `${rate}x`,
          isChecked: rate === state.rate,
          choose: () => handlers.setRate(rate),
        })),
      ),
    );
    voiceButton.addEventListener("click", () =>
      openMenu(
        voiceButton,
        state.voices.map(({ id, label, grade, detail }) => ({
          label,
          grade,
          detail,
          isChecked: id === state.voice,
          choose: () => handlers.setVoice(id),
        })),
        "No voices for this language",
      ),
    );

    mathButton.addEventListener("click", () =>
      openMenu(
        mathButton,
        state.mathModels.map(({ id, label, detail }) => ({
          label,
          detail,
          isChecked: id === state.mathModel,
          choose: () => handlers.setMathModel(id),
        })),
      ),
    );

    // Keys work while the player has focus, and never leak to the page.
    shadow.addEventListener("keydown", (event) => {
      event.stopPropagation();
      if (event.metaKey || event.ctrlKey || event.altKey) return;
      const isOnButton = event.target.closest("button");
      if (event.key === "Escape" && menu) {
        closeMenu();
        menuButton.focus();
      } else if (menu && /^Arrow(Up|Down)$/.test(event.key)) {
        const items = [...menu.querySelectorAll("button")];
        const step = event.key === "ArrowDown" ? 1 : -1;
        const current = items.indexOf(shadow.activeElement);
        const start = current < 0 && step < 0 ? 0 : current;
        items.at((start + step) % items.length)?.focus();
      } else if (event.key === "ArrowLeft") {
        handlers.previous();
      } else if (event.key === "ArrowRight") {
        handlers.next();
      } else if (event.key === " " && !isOnButton) {
        handlers.toggle();
      } else {
        return;
      }
      event.preventDefault();
    });
    shadow.addEventListener("keyup", (event) => event.stopPropagation());
    shadow.addEventListener("pointerdown", (event) => {
      if (menu && !menu.contains(event.target) && !menuButton.contains(event.target)) {
        closeMenu();
      }
    });

    document.documentElement.append(host);
    capsule.focus({ preventScroll: true });

    return {
      host,
      closeMenu,
      setState,
      setProgress,
      setTicks,
      setAway: (isAway) => {
        find(".back").hidden = !isAway;
      },
      setStatus: (text) => {
        const status = find(".status");
        status.hidden = !text;
        if (status.textContent !== text) status.textContent = text;
      },
      remove: () => host.remove(),
    };
  };

  globalThis.readingListView = { clamp, createView };
})();
