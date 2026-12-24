// Runs the Kokoro speech model. Takes one request at a time and answers with the
// audio and when each word starts.
import { env, KokoroTTS } from "../vendor/kokoro.web.js";

// This export of the model also reports how long it spent on each sound.
const MODEL = "onnx-community/Kokoro-82M-v1.0-ONNX-timestamped";
const SAMPLE_RATE = 24_000;
// The model takes about 500 sounds at a time and reads best well below that.
const MAX_CHARACTERS = 300;
// The token between words in the model's vocabulary.
const SPACE_TOKEN = 16n;

// The runtime ships with the extension; Chrome won't run code from a CDN.
env.wasmPaths = new URL("../vendor/", import.meta.url).href;

let loading = null;
let lastRun = null;

const load = async () => {
  const tts = await KokoroTTS.from_pretrained(MODEL, {
    device: "webgpu",
    // Half precision is half the download, but comes out quiet and distorted.
    dtype: "fp32",
    progress_callback: ({ status, file, progress }) => {
      if (status === "progress" && file.endsWith(".onnx")) {
        postMessage({ type: "progress", percent: Math.floor(progress) });
      }
    },
  });
  // generate() drops the timings, so keep them on their way past.
  const { model } = tts;
  tts.model = async (inputs) => {
    const outputs = await model(inputs);
    lastRun = {
      tokens: [...inputs.input_ids.data],
      durations: [...outputs.durations.data].map(Number),
    };
    return outputs;
  };
  return tts;
};

const getModel = () => {
  loading ??= load().catch((error) => {
    loading = null; // so the next request tries again
    throw error;
  });
  return loading;
};

// Split at a pause if there is one, or else between words.
const splitLong = (text) => {
  const pieces = [];
  let start = 0;
  while (text.length - start > MAX_CHARACTERS) {
    const part = text.slice(start, start + MAX_CHARACTERS);
    const pause = Math.max(
      ...[", ", "; ", ": ", "– ", "— "].map((mark) => part.lastIndexOf(mark)),
    );
    const space = part.lastIndexOf(" ");
    let length = MAX_CHARACTERS;
    if (pause > MAX_CHARACTERS / 3) length = pause + 2;
    else if (space > 0) length = space + 1;
    pieces.push({ start, text: text.slice(start, start + length) });
    start += length;
  }
  pieces.push({ start, text: text.slice(start) });
  return pieces.filter((piece) => /[\p{L}\p{N}]/u.test(piece.text));
};

// Start time of each word: [offset in the text, seconds].
const timeWords = (text, seconds) => {
  const { tokens, durations } = lastRun;
  const total = durations.reduce((sum, duration) => sum + duration, 0);
  const starts = [];
  let elapsed = 0;
  let isBetween = true;
  tokens.forEach((token, index) => {
    if (token === SPACE_TOKEN) isBetween = true;
    else if (isBetween && token !== 0n) {
      starts.push((elapsed / total) * seconds);
      isBetween = false;
    }
    elapsed += durations[index];
  });
  // "1944" is one word on the page and several when spoken, so when the counts
  // differ, spread the words evenly over the ones that were said.
  const words = [...text.matchAll(/\S+/g)];
  return words.map((word, index) => [
    word.index,
    starts[Math.floor((index * starts.length) / words.length)] ?? 0,
  ]);
};

const generate = async ({ text, voice }) => {
  const tts = await getModel();
  const chunks = [];
  const words = [];
  let length = 0;
  for (const piece of splitLong(text)) {
    const { audio } = await tts.generate(piece.text, { voice });
    const offset = length / SAMPLE_RATE;
    for (const [at, time] of timeWords(piece.text, audio.length / SAMPLE_RATE)) {
      words.push([piece.start + at, offset + time]);
    }
    chunks.push(audio);
    length += audio.length;
  }
  const samples = new Float32Array(length);
  let position = 0;
  for (const chunk of chunks) {
    samples.set(chunk, position);
    position += chunk.length;
  }
  return { samples, words, duration: length / SAMPLE_RATE };
};

let queue = Promise.resolve();
addEventListener("message", ({ data }) => {
  queue = queue.then(async () => {
    try {
      const result = await generate(data);
      postMessage({ type: "audio", key: data.key, ...result }, [
        result.samples.buffer,
      ]);
    } catch (error) {
      postMessage({ type: "error", key: data.key, message: String(error) });
    }
  });
});
