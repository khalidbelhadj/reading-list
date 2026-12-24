// The natural voices, best first within each accent. The grades are the ones
// Kokoro's authors give them, for the quality and amount of training audio:
// https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md
(() => {
  const voices = (detail, prefix, grades) =>
    Object.entries(grades).map(([name, grade]) => ({
      id: `${prefix}_${name.toLowerCase()}`,
      label: name,
      grade,
      detail,
    }));

  globalThis.readingListVoices = [
    ...voices("American, female", "af", {
      Heart: "A",
      Bella: "A-",
      Nicole: "B-",
      Aoede: "C+",
      Kore: "C+",
      Sarah: "C+",
      Alloy: "C",
      Nova: "C",
      Sky: "C-",
      Jessica: "D",
      River: "D",
    }),
    ...voices("American, male", "am", {
      Fenrir: "C+",
      Michael: "C+",
      Puck: "C+",
      Echo: "D",
      Eric: "D",
      Liam: "D",
      Onyx: "D",
      Santa: "D-",
      Adam: "F+",
    }),
    ...voices("British, female", "bf", {
      Emma: "B-",
      Isabella: "C",
      Alice: "D",
      Lily: "D",
    }),
    ...voices("British, male", "bm", {
      Fable: "C",
      George: "C",
      Lewis: "D+",
      Daniel: "D",
    }),
  ];
})();
