// Vite's `?raw` suffix: the file's text as a string, inlined at build time.
declare module "*.md?raw" {
  const content: string;
  export default content;
}
