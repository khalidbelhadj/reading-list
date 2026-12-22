// The shape every MCP tool takes: metadata, a zod schema for its input and a
// handler that receives the parsed input. ListTools and CallTool both derive
// from the tool tables (tools-items.ts, tools-cards.ts).
import type { z } from "zod";

import { parseInput } from "@/lib/schemas";

export type ToolResult = {
  content: Array<{ type: "text"; text: string }>;
  isError?: boolean;
};

export const text = (content: string): ToolResult => ({
  content: [{ type: "text" as const, text: content }],
});

export const errorText = (content: string): ToolResult => ({
  ...text(content),
  isError: true,
});

export const jsonText = <T>(value: T): ToolResult =>
  text(JSON.stringify(value, null, 2));

// Maps known search-query failures (bad regex, statement timeout) to a
// user-facing message; returns null for anything else so callers rethrow.
export const searchErrorText = (error: unknown): string | null => {
  const message = error instanceof Error ? error.message : String(error);
  if (/invalid regular expression/i.test(message)) {
    return `Invalid regex: ${message}`;
  }
  if (/statement timeout|canceling statement/i.test(message)) {
    return "Search timed out after 10s — pattern is too expensive. Try anchoring it (e.g. ^foo) or making it more specific.";
  }
  return null;
};

export type JsonSchema = {
  type: "object";
  properties: Record<string, unknown>;
  required?: string[];
};

export type McpTool = {
  description: string;
  inputSchema: JsonSchema;
  handle: (args: unknown, userId: string) => Promise<ToolResult>;
};

// Binds a zod schema to its handler so `handle` receives parsed, typed args.
export const defineTool = <S extends z.ZodTypeAny>(definition: {
  description: string;
  inputSchema: JsonSchema;
  schema: S;
  handle: (args: z.output<S>, userId: string) => Promise<ToolResult>;
}): McpTool => ({
  description: definition.description,
  inputSchema: definition.inputSchema,
  handle: (args, userId) =>
    definition.handle(
      parseInput(definition.schema, args) as z.output<S>,
      userId,
    ),
});
