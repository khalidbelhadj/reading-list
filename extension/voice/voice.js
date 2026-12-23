// The natural voice. This page is never seen: it is an offscreen document that
// keeps the speech model loaded and plays what it says. The player in the page
// talks to it over a port, in the same messages background.js uses for the
// Mac's own voices.
const MODEL_FILE =
  "https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX-timestamped/resolve/main/onnx/model.onnx";
const SAMPLE_RATE = 24_000;
const KEPT_CLIPS = 24;
// The loaded model holds several hundred megabytes, so let it go when unused.
const IDLE_MS = 5 * 60 * 1000;

const audio = new Audio();

// What is being said: { port, id, text, from, rate, voice }, or null.
let current = null;

const report = (message) => {
  if (!current) return;
  try {
    current.port.postMessage({ type: "speech", id: current.id, ...message });
  } catch {
    // The page went away; onDisconnect follows.
  }
};

let idleTimer;
const waitForIdle = () => {
  clearTimeout(idleTimer);
  idleTimer = setTimeout(
    () => void chrome.runtime.sendMessage({ type: "voice-idle" }),
    IDLE_MS,
  );
};

const silence = () => {
  current = null;
  audio.pause();
  waitForIdle();
};

// --- clips -----------------------------------------------------------------
// Finished sentences, oldest first: key -> { url, words, duration }.
const clips = new Map();
// Sentences to make next, most urgent first. The worker gets one at a time, so
// a jump elsewhere on the page doesn't wait behind sentences nobody needs.
let wanted = [];
let isWorking = false;

const keyOf = ({ voice, text }) => `${voice} ${text}`;

const worker = new Worker("worker.js", { type: "module" });

const makeNext = () => {
  if (isWorking) return;
  const next = wanted.find((clip) => !clips.has(keyOf(clip)));
  if (!next) return;
  isWorking = true;
  worker.postMessage({ key: keyOf(next), ...next });
};

const toWav = (samples) => {
  const buffer = new ArrayBuffer(44 + samples.length * 2);
  const view = new DataView(buffer);
  const writeText = (at, text) =>
    [...text].forEach((letter, index) =>
      view.setUint8(at + index, letter.charCodeAt(0)),
    );
  writeText(0, "RIFF");
  view.setUint32(4, 36 + samples.length * 2, true);
  writeText(8, "WAVEfmt ");
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true); // PCM
  view.setUint16(22, 1, true); // mono
  view.setUint32(24, SAMPLE_RATE, true);
  view.setUint32(28, SAMPLE_RATE * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  writeText(36, "data");
  view.setUint32(40, samples.length * 2, true);
  samples.forEach((sample, index) => {
    const level = Math.max(-1, Math.min(1, sample));
    view.setInt16(44 + index * 2, level * 0x7fff, true);
  });
  return new Blob([buffer], { type: "audio/wav" });
};

const keepClip = (key, { samples, words, duration }) => {
  clips.set(key, {
    url: URL.createObjectURL(toWav(samples)),
    words,
    duration,
  });
  const [oldest] = clips.keys();
  if (clips.size > KEPT_CLIPS && oldest !== (current && keyOf(current))) {
    URL.revokeObjectURL(clips.get(oldest).url);
    clips.delete(oldest);
  }
};

// --- playing ---------------------------------------------------------------
const playCurrent = () => {
  const clip = clips.get(keyOf(current));
  if (!clip) return;
  const { id, from, rate } = current;
  const word = clip.words.findLast(([offset]) => offset <= from);
  const at = from > 0 && word ? word[1] : 0;
  audio.src = clip.url;
  // Loading a clip resets the speed to the default one.
  audio.defaultPlaybackRate = rate;
  audio.playbackRate = rate;
  audio.currentTime = at;
  audio.play().then(
    () => {
      if (current?.id !== id) return;
      report({ event: "start", at, words: clip.words, duration: clip.duration });
    },
    (error) => {
      // Being replaced by the next clip also rejects, and isn't a failure.
      if (error.name !== "AbortError") report({ event: "error" });
    },
  );
};

audio.addEventListener("ended", () => report({ event: "end" }));

const isDownloaded = async () => {
  try {
    return !!(await caches.match(MODEL_FILE));
  } catch {
    return false;
  }
};
const wasDownloaded = isDownloaded();

worker.addEventListener("message", async ({ data }) => {
  if (data.type === "progress") {
    const isDownload = !(await wasDownloaded);
    report({ event: "loading", percent: data.percent, isDownload });
    return;
  }
  isWorking = false;
  const isCurrent = current !== null && data.key === keyOf(current);
  if (data.type === "audio") {
    keepClip(data.key, data);
    if (isCurrent) playCurrent();
  } else {
    console.error(data.message);
    // Don't ask for the same sentence again until the player does.
    wanted = wanted.filter((clip) => keyOf(clip) !== data.key);
    if (isCurrent) report({ event: "error" });
  }
  makeNext();
});

const speak = (port, { id, text, from, rate, voice, next }) => {
  if (current && current.port !== port) report({ event: "interrupted" });
  clearTimeout(idleTimer);
  audio.pause();
  current = { port, id, text, from, rate, voice };
  wanted = [text, ...next].map((sentence) => ({ voice, text: sentence }));
  playCurrent();
  makeNext();
};

// The sentences after the current one changed.
const prepare = (port, { next }) => {
  if (current?.port !== port) return;
  const { voice, text } = current;
  wanted = [text, ...next].map((sentence) => ({ voice, text: sentence }));
  makeNext();
};

chrome.runtime.onConnect.addListener((port) => {
  if (port.name !== "natural-voice") return;
  port.onMessage.addListener((message) => {
    if (message.type === "speak") speak(port, message);
    if (message.type === "prepare") prepare(port, message);
    if (message.type === "stop" && current?.port === port) silence();
  });
  port.onDisconnect.addListener(() => {
    if (current?.port === port) silence();
  });
});

waitForIdle();
