// Empty paragraphs have no representation in standard markdown. The old web
// editor kept intentional blank lines alive by writing each empty paragraph
// as a literal "&nbsp;" line; notes it wrote still hold them. The sentinel is
// a storage device, not text, so card parsing strips it via
// `stripBlankLineSentinel`.

// The sentinel is written as the literal "&nbsp;" entity, but it round-trips
// through the editor as an actual non-breaking space (U+00A0): markdown-it
// decodes the entity on load, and re-serializing that paragraph emits the raw
// character rather than the entity. Match a line that is only the sentinel in
// either form so both generations are stripped wherever stored markdown leaks
// to plain text (clipboard, Chat with Claude, card parsing).
const SENTINEL_LINE = new RegExp("^[ \\t]*(?:&nbsp;|\\u00a0)[ \\t]*$", "gm");

export const stripBlankLineSentinel = (markdown: string): string =>
  markdown.replace(SENTINEL_LINE, "");
