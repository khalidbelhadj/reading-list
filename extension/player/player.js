// Reads the page aloud. The voice lives elsewhere in the extension and is reached
// over a port: voice/ for the natural one, background.js for the Mac's own. This
// script owns the position, the highlights and the capsule.
//
// Positions are seconds at 1x speed, estimated from text length until a sentence
// is spoken. The natural voice then says how long it really is and when each
// word starts; the Mac's voices only announce each word as they reach it.
(() => {
  const { extractSentences, pageLanguage, rangeFor, rewordBlock, sentenceAt } =
    globalThis.readingListText;
  const { DEFAULT_MODEL, MODELS, createExplainer } = globalThis.readingListExplain;
  const { clamp, createView } = globalThis.readingListView;

  const NATURAL_VOICES = globalThis.readingListVoices;
  const DEFAULT_NATURAL_VOICE = "af_heart";
  // Sentences the natural voice prepares ahead, so there is no gap between them.
  const SENTENCES_AHEAD = 3;
  const CHARACTERS_PER_SECOND = 15;
  const SENTENCE_PAUSE = 0.25;
  const DEFAULT_RATE = 1.25;
  const NOTICE_MS = 8000;
  // The service worker sleeps after 30s without a message.
  const KEEP_ALIVE_MS = 20_000;
  // Voices macOS ships as jokes, or as robotic ones for screen readers.
  const UNPLEASANT_VOICES =
    /^(albert|bad news|bahh|bells|boing|bubbles|cellos|eddy|flo|fred|good news|grandma|grandpa|jester|junior|kathy|organ|ralph|reed|rocko|sandy|shelley|superstar|trinoids|whisper|wobble|zarvox)\b/i;
  const INTERACTIVE =
    "a, button, input, select, textarea, label, summary, video, audio, [contenteditable], [role=button], [role=link]";

  const setHighlight = (name, range) => {
    if (range) CSS.highlights.set(name, new Highlight(range));
    else CSS.highlights.delete(name);
  };

  const languageOf = (code) => code?.toLowerCase().split(/[-_]/)[0];

  const usableVoices = (voices) => {
    const local = voices.filter(
      (voice) => !voice.remote && !UNPLEASANT_VOICES.test(voice.voiceName),
    );
    const matching = local.filter(
      (voice) => languageOf(voice.lang) === languageOf(pageLanguage()),
    );
    // Naming no voice would let Chrome pick an online one, so when the page's
    // language has none, offer every voice on the Mac.
    const offered = matching.length > 0 ? matching : local;
    return [...new Set(offered.map((voice) => voice.voiceName))].map((name) => ({
      id: name,
      label: name.replace(/\s*\(.*\)\s*$/, ""),
    }));
  };

  const pickMacVoice = (voices, saved) => {
    const names = voices.map((voice) => voice.id);
    return (
      names.find((name) => name === saved) ??
      names.find((name) => /premium/i.test(name)) ??
      names.find((name) => /enhanced/i.test(name)) ??
      names.find((name) => /^samantha\b/i.test(name)) ??
      names[0]
    );
  };

  const findScroller = (element) => {
    for (let node = element; node; node = node.parentElement) {
      if (node === document.body || node === document.documentElement) break;
      const { overflowY } = getComputedStyle(node);
      if (/auto|scroll/.test(overflowY) && node.scrollHeight > node.clientHeight) {
        return node;
      }
    }
    return document.scrollingElement;
  };

  const createPlayer = (extracted, { onClose }) => {
    const estimate = (sentence) => ({
      ...sentence,
      startTime: 0,
      duration: sentence.text.length / CHARACTERS_PER_SECOND + SENTENCE_PAUSE,
    });
    const sentences = extracted.map(estimate);
    let total = 0;
    const layOutTimes = () => {
      total = 0;
      for (const sentence of sentences) {
        sentence.startTime = total;
        total += sentence.duration;
      }
    };
    layOutTimes();

    let position = 0;
    let rate = DEFAULT_RATE;
    let voices = [];
    let voice;
    // Which voice the page gets: the natural one speaks English only.
    let isNatural = languageOf(pageLanguage()) === "en";
    let isPlaying = false;
    let isFollowing = true;
    let isScrubbing = false;
    let isClosed = false;
    let paintedIndex = -1;
    let paintedWord = -1;
    let port = null;
    // Each utterance gets an id, so events from one we replaced are ignored.
    let utterance = 0;
    let isSpeaking = false;
    let watchdog;
    let retries = 0;

    const indexAt = (time) => {
      const index = sentences.findLastIndex(
        (sentence) => sentence.startTime <= time + 1e-6,
      );
      return Math.max(0, index);
    };
    // Offset, within the sentence, of the word being spoken.
    const wordStart = (sentence) => {
      const elapsed = position - sentence.startTime;
      if (sentence.words) {
        const word = sentence.words.findLast(([, time]) => time <= elapsed + 0.01);
        return word?.[0] ?? 0;
      }
      const fraction = (position - sentence.startTime) / sentence.duration;
      const last = sentence.text.length - 1;
      const at = clamp(Math.floor(fraction * sentence.text.length + 0.001), 0, last);
      return sentence.text.lastIndexOf(" ", at) + 1;
    };

    // Swap a sentence's estimated length for its real one, keeping the place.
    const retime = (index, duration) => {
      const changed = sentences[index];
      if (Math.abs(changed.duration - duration) < 0.001) return;
      const now = sentences[indexAt(position)];
      const fraction = (position - now.startTime) / now.duration;
      changed.duration = duration;
      layOutTimes();
      position = now.startTime + fraction * now.duration;
      showTicks();
    };

    // --- formulas -------------------------------------------------------
    let mathModel = DEFAULT_MODEL;
    // Better words for a paragraph, until all of them are in place.
    const newWords = new Map();

    const nextTexts = () => {
      const index = indexAt(position);
      return sentences
        .slice(index + 1, index + 1 + SENTENCES_AHEAD)
        .map((sentence) => sentence.text);
    };

    // The sentence being spoken stays as it is; the rest of its paragraph can
    // change, and the start follows once the voice has moved on.
    const reword = (block) => {
      const first = sentences.findIndex((sentence) => sentence.block === block);
      const count = sentences.filter((sentence) => sentence.block === block).length;
      const current = sentences[indexAt(position)];
      const elapsed = position - current.startTime;
      const isInside = current.block === block;
      const from = isInside ? current.end : 0;
      const kept = isInside
        ? sentences.slice(first, sentences.indexOf(current) + 1)
        : [];
      const changed = rewordBlock(block, newWords.get(block), from)
        .filter((sentence) => sentence.start >= from)
        .map(estimate);
      if (!isInside) newWords.delete(block);
      sentences.splice(first, count, ...kept, ...changed);
      layOutTimes();
      position = current.startTime + elapsed;
      if (paintedIndex >= 0) paintedIndex = sentences.indexOf(current);
      showTicks();
    };

    const explainer = createExplainer(
      [...new Set(sentences.map((sentence) => sentence.block))],
      {
        onWords: (block, words) => {
          if (isClosed) return;
          newWords.set(block, words);
          reword(block);
          if (isPlaying && isNatural) {
            port?.postMessage({ type: "prepare", next: nextTexts() });
          }
        },
        onProblem: (code) => {
          if (isClosed) return;
          refresh();
          void explainProblem(code);
        },
      },
    );

    const prepareFormulas = () => {
      const { block: current } = sentences[indexAt(position)];
      for (const block of [...newWords.keys()]) {
        if (block !== current) reword(block);
      }
      const upcoming = new Map();
      for (const sentence of sentences.slice(indexAt(position))) {
        if (upcoming.has(sentence.block)) continue;
        const seconds = (sentence.startTime - position) / rate;
        upcoming.set(sentence.block, { block: sentence.block, seconds });
      }
      explainer.prepare([...upcoming.values()]);
    };

    // --- messages above the capsule ---------------------------------------
    let notice = "";
    let noticeTimer = null;
    const showNotice = (text) => {
      notice = text;
      clearTimeout(noticeTimer);
      noticeTimer = setTimeout(() => {
        notice = "";
        noticeTimer = null;
        view.setStatus("");
      }, NOTICE_MS);
      view.setStatus(text);
    };
    // The voice's own status covers a notice, which then gets its full time after.
    const showStatus = (text) => {
      if (text) {
        clearTimeout(noticeTimer);
        noticeTimer = null;
        view.setStatus(text);
      } else if (!notice) {
        view.setStatus("");
      } else if (!noticeTimer) {
        showNotice(notice);
      }
    };

    // Mention the missing helper once; after that only when a model is picked.
    let hasPickedModel = false;
    const explainProblem = async (code) => {
      if (code !== "not-installed") {
        showNotice("Claude isn’t answering, so math uses the built-in wording");
        return;
      }
      const { hasSeenMathSetup } =
        await chrome.storage.local.get("hasSeenMathSetup");
      if (hasSeenMathSetup && !hasPickedModel) return;
      void chrome.storage.local.set({ hasSeenMathSetup: true });
      showNotice("To have Claude read the math, run extension/setup.sh once");
    };

    // --- speech ---------------------------------------------------------
    const connect = async () => {
      if (isNatural && !(await chrome.runtime.sendMessage({ type: "voice-open" }))) {
        throw new Error("The natural voice is unavailable");
      }
      if (port || isClosed) return;
      port = chrome.runtime.connect({
        name: isNatural ? "natural-voice" : "mac-voice",
      });
      port.onMessage.addListener(receive);
      port.onDisconnect.addListener(() => {
        port = null;
      });
    };

    const stopVoice = () => port?.postMessage({ type: "stop" });

    const armWatchdog = (seconds) => {
      clearTimeout(watchdog);
      watchdog = setTimeout(() => {
        // The voice went quiet without finishing. Ask once more, then stop.
        retries += 1;
        if (retries > 1) pause();
        else void speak();
      }, seconds * 1000);
    };

    const silence = () => {
      utterance += 1;
      isSpeaking = false;
      clearTimeout(watchdog);
    };

    const speak = async () => {
      silence();
      const id = utterance;
      try {
        if (!port) await connect();
        // Paused, moved or closed while the voice was opening.
        if (id !== utterance || isClosed) return;
        prepareFormulas();
        const index = indexAt(position);
        const { text } = sentences[index];
        const from = wordStart(sentences[index]);
        port.postMessage({
          type: "speak",
          id,
          text,
          from,
          rate,
          voice,
          lang: pageLanguage(),
          next: nextTexts(),
        });
        // The natural voice reports its own failures, and may be downloading.
        if (!isNatural) {
          const seconds = (text.length - from) / CHARACTERS_PER_SECOND / rate;
          armWatchdog(seconds * 2.5 + 5);
        }
      } catch {
        // The extension was reloaded or removed; this copy can't speak again.
        close();
      }
    };

    const receive = (message) => {
      if (message.type !== "speech" || message.id !== utterance || !isPlaying) {
        return;
      }
      const index = indexAt(position);
      const sentence = sentences[index];
      if (message.event === "start") {
        isSpeaking = true;
        showStatus("");
        if (message.words) {
          retime(index, message.duration);
          sentence.words = message.words;
          position = sentence.startTime + message.at;
        }
      } else if (message.event === "loading") {
        showStatus(
          message.isDownload
            ? `Downloading the voice, ${message.percent}%. This only happens once.`
            : "Loading the voice",
        );
      } else if (message.event === "word") {
        isSpeaking = true;
        position =
          sentence.startTime +
          clamp(message.charIndex / sentence.text.length, 0, 0.999) *
            sentence.duration;
      } else if (message.event === "end") {
        retries = 0;
        if (index + 1 < sentences.length) {
          position = sentences[index + 1].startTime;
          void speak();
        } else {
          position = total;
          pause();
        }
      } else if (/^(interrupted|cancelled|error)$/.test(message.event)) {
        // Something else took the voice, such as listening in another tab.
        pause();
        if (message.event === "error") {
          showStatus("Couldn’t load the voice. Press play to try again.");
        }
      }
    };

    // --- drawing --------------------------------------------------------
    const currentRange = () => {
      const sentence = sentences[indexAt(position)];
      return rangeFor(sentence.block, sentence.start, sentence.end);
    };

    const isOffscreen = () => {
      const box = currentRange()?.getBoundingClientRect();
      return !!box && (box.bottom < 0 || box.top > innerHeight - 80);
    };

    const updateAway = () => view.setAway(!isFollowing && isOffscreen());

    const revealCurrent = () => {
      const range = currentRange();
      if (!range) return;
      const box = range.getBoundingClientRect();
      const isComfortable =
        box.top > innerHeight * 0.12 && box.bottom < innerHeight * 0.72;
      if (isComfortable) return;
      const isReduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
      findScroller(range.startContainer.parentElement).scrollBy({
        top: box.top - innerHeight * 0.35,
        behavior: isReduced ? "instant" : "smooth",
      });
    };

    const paint = () => {
      const index = indexAt(position);
      const sentence = sentences[index];
      view.setProgress(position / total, (total - position) / rate);
      const word = wordStart(sentence);
      if (index === paintedIndex && word === paintedWord) return;
      const isNewSentence = index !== paintedIndex;
      paintedIndex = index;
      paintedWord = word;
      const space = sentence.text.indexOf(" ", word);
      const wordEnd = space < 0 ? sentence.text.length : space;
      setHighlight(
        "reading-list-word",
        rangeFor(sentence.block, sentence.start + word, sentence.start + wordEnd),
      );
      if (!isNewSentence) return;
      setHighlight("reading-list-sentence", currentRange());
      if (isFollowing) revealCurrent();
      updateAway();
    };

    const refresh = () => {
      const inUse = explainer.isWorking() ? mathModel : "off";
      view.setState({
        isPlaying,
        rate,
        voices,
        voice,
        mathModels: explainer.hasFormulas ? MODELS : [],
        mathModel,
        mathLabel: MODELS.find((model) => model.id === inUse).label,
      });
    };

    // Between word events the position glides at the estimated pace.
    let lastFrame = 0;
    const tick = (now) => {
      if (isClosed) return;
      const elapsed = Math.min(0.1, (now - lastFrame) / 1000);
      lastFrame = now;
      if (isPlaying && isSpeaking && !isScrubbing) {
        const sentence = sentences[indexAt(position)];
        const end = sentence.startTime + sentence.duration;
        position = Math.min(position + elapsed * rate, end - 0.02);
        paint();
      }
      requestAnimationFrame(tick);
    };

    // --- actions --------------------------------------------------------
    const pause = () => {
      isPlaying = false;
      silence();
      stopVoice();
      showStatus("");
      refresh();
      paint();
    };

    const play = () => {
      if (position >= total) position = 0;
      isPlaying = true;
      isFollowing = true;
      retries = 0;
      refresh();
      void speak();
      paint();
      revealCurrent();
      updateAway();
    };

    const toggle = () => (isPlaying ? pause() : play());

    const seek = (time, { shouldPlay = isPlaying } = {}) => {
      position = clamp(time, 0, total - 0.01);
      if (shouldPlay) {
        play();
        return;
      }
      isFollowing = true;
      paint();
      revealCurrent();
      updateAway();
    };

    const previous = () => {
      const index = indexAt(position);
      const isWellInto = position - sentences[index].startTime > 1.2 * rate;
      seek(sentences[isWellInto ? index : Math.max(0, index - 1)].startTime);
    };
    const next = () => {
      const index = Math.min(sentences.length - 1, indexAt(position) + 1);
      seek(sentences[index].startTime);
    };

    const setRate = (value) => {
      rate = value;
      void chrome.storage.local.set({ playerRate: value });
      refresh();
      paint();
      if (isPlaying) void speak();
    };
    const setVoice = (id) => {
      const from = wordStart(sentences[indexAt(position)]);
      voice = id;
      void chrome.storage.local.set(
        isNatural ? { playerNaturalVoice: id } : { playerVoice: id },
      );
      // Another voice has its own timings; keep the word, not the second.
      for (const sentence of sentences) delete sentence.words;
      const sentence = sentences[indexAt(position)];
      position =
        sentence.startTime + (from / sentence.text.length) * sentence.duration;
      refresh();
      if (isPlaying) void speak();
    };

    const setMathModel = (id) => {
      mathModel = id;
      hasPickedModel = true;
      void chrome.storage.local.set({ playerMathModel: id });
      explainer.setModel(id);
      // Say so now if it can't work, not when the next formula comes along.
      void explainer.check();
      prepareFormulas();
      refresh();
    };

    const scrub = (fraction) => {
      if (!isScrubbing) {
        isScrubbing = true;
        silence();
        stopVoice();
      }
      position = clamp(fraction * total, 0, total - 0.01);
      paint();
    };
    const endScrub = () => {
      isScrubbing = false;
      seek(position);
    };

    const describe = (fraction) => {
      const time = fraction * total;
      const heading = sentences
        .slice(0, indexAt(time) + 1)
        .findLast((sentence) => sentence.isHeading);
      return { label: heading?.text, seconds: time / rate };
    };

    // --- the page -------------------------------------------------------
    const listeners = new AbortController();
    const { signal } = listeners;

    const sentenceUnder = (event) => {
      const target = event.target;
      if (!(target instanceof Element) || target === view.host) return -1;
      if (target.closest(INTERACTIVE)) return -1;
      return sentenceAt(sentences, event.clientX, event.clientY);
    };
    const onClick = (event) => {
      if (event.target !== view.host) view.closeMenu();
      if (event.button !== 0 || event.defaultPrevented) return;
      if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
      if (!getSelection().isCollapsed) return;
      const index = sentenceUnder(event);
      if (index >= 0) seek(sentences[index].startTime, { shouldPlay: true });
    };
    let hoverFrame = 0;
    const onPointerMove = (event) => {
      cancelAnimationFrame(hoverFrame);
      hoverFrame = requestAnimationFrame(() => {
        if (isClosed) return;
        const index = event.buttons ? -1 : sentenceUnder(event);
        const sentence = index === paintedIndex ? undefined : sentences[index];
        setHighlight(
          "reading-list-hover",
          sentence && rangeFor(sentence.block, sentence.start, sentence.end),
        );
      });
    };
    const stopFollowing = () => {
      isFollowing = false;
    };
    const follow = () => {
      isFollowing = true;
      revealCurrent();
      updateAway();
    };

    const path = location.pathname + location.search;
    const onNavigated = () => {
      // Single-page sites swap the article without unloading this script.
      if (location.pathname + location.search !== path) close();
    };

    const keepAlive = setInterval(() => {
      if (isPlaying) port?.postMessage({ type: "ping" });
    }, KEEP_ALIVE_MS);

    const close = () => {
      if (isClosed) return;
      isClosed = true;
      isPlaying = false;
      silence();
      clearInterval(keepAlive);
      listeners.abort();
      // Dropping the port also stops the voice.
      port?.disconnect();
      port = null;
      setHighlight("reading-list-sentence", null);
      setHighlight("reading-list-word", null);
      setHighlight("reading-list-hover", null);
      view.remove();
      onClose();
    };

    const view = createView({
      toggle,
      previous,
      next,
      close,
      follow,
      setRate,
      setVoice,
      setMathModel,
      scrub,
      endScrub,
      describe,
    });
    const showTicks = () =>
      view.setTicks(
        sentences
          .filter((sentence) => sentence.isHeading && sentence.startTime > 0)
          .map((sentence) => sentence.startTime / total),
      );
    showTicks();

    document.addEventListener("click", onClick, { signal });
    document.addEventListener("pointermove", onPointerMove, {
      signal,
      passive: true,
    });
    addEventListener("wheel", stopFollowing, { signal, passive: true });
    addEventListener("touchmove", stopFollowing, { signal, passive: true });
    addEventListener(
      "keydown",
      (event) => {
        if (/^(Page(Up|Down)|Home|End|Arrow(Up|Down)| )$/.test(event.key)) {
          stopFollowing();
        }
      },
      { signal },
    );
    document.addEventListener("scroll", updateAway, {
      signal,
      passive: true,
      capture: true,
    });
    addEventListener("pagehide", close, { signal });
    globalThis.navigation?.addEventListener("navigatesuccess", onNavigated, {
      signal,
    });

    const start = async () => {
      refresh();
      paint();
      const saved = await chrome.storage.local.get([
        "playerRate",
        "playerVoice",
        "playerNaturalVoice",
        "playerMathModel",
      ]);
      rate = saved.playerRate ?? DEFAULT_RATE;
      mathModel = saved.playerMathModel ?? DEFAULT_MODEL;
      explainer.setModel(mathModel);
      isNatural &&= await chrome.runtime.sendMessage({ type: "voice-open" });
      if (isNatural) {
        voices = NATURAL_VOICES;
        voice = saved.playerNaturalVoice ?? DEFAULT_NATURAL_VOICE;
      } else {
        const available = await chrome.runtime.sendMessage({ type: "voices" });
        voices = usableVoices(available ?? []);
        voice = pickMacVoice(voices, saved.playerVoice);
      }
      if (isClosed) return;
      play();
      requestAnimationFrame(tick);
    };

    return { start, toggle, isPlaying: () => isPlaying };
  };

  // --- messages from the popup --------------------------------------------
  let player = null;

  const listen = () => {
    const sentences = extractSentences();
    if (sentences.length === 0) return { ok: false };
    player = createPlayer(sentences, {
      onClose: () => {
        player = null;
      },
    });
    void player.start();
    return { ok: true };
  };

  const status = () => ({
    isOpen: player !== null,
    isPlaying: player?.isPlaying() ?? false,
  });

  // A copy left behind by an earlier version of the extension can't be reached.
  document.querySelector("reading-list-player")?.remove();

  chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
    if (message?.type === "player-status") {
      sendResponse(status());
    } else if (message?.type === "player-listen") {
      sendResponse(player ? { ok: true } : listen());
    } else if (message?.type === "player-toggle") {
      player?.toggle();
      sendResponse(status());
    }
  });
})();
