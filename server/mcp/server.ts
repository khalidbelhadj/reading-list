import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import {
  CallToolRequestSchema,
  ErrorCode,
  GetPromptRequestSchema,
  ListPromptsRequestSchema,
  ListResourcesRequestSchema,
  ListToolsRequestSchema,
  McpError,
  ReadResourceRequestSchema,
} from "@modelcontextprotocol/sdk/types.js";

import { getCurrentUserIdFromRequest, UnauthorizedError } from "@/lib/auth";
import { ActionError } from "@/lib/safe-action";

import { makeFlashcardsPrompt, PROMPTS, RESOURCES } from "./guidance";
import { errorText, type McpTool, type ToolResult } from "./tool";
import { CARD_TOOLS } from "./tools-cards";
import { ITEM_TOOLS } from "./tools-items";
import { LIST_TOOLS } from "./tools-lists";

// The reading list's MCP server (docs/agents.md): items, notes and
// flashcards for agents, through the same server code the apps use.
const TOOLS: Record<string, McpTool> = {
  ...ITEM_TOOLS,
  ...LIST_TOOLS,
  ...CARD_TOOLS,
};

async function handleTool(
  name: string,
  args: unknown,
  userId: string,
): Promise<ToolResult> {
  const tool = TOOLS[name];
  if (!tool) return errorText(`Unknown tool: ${name}`);
  try {
    return await tool.handle(args, userId);
  } catch (error) {
    // Surface deliberate, client-safe errors (input validation via parseInput,
    // notes edits that don't apply, auth) verbatim; genericize everything
    // else so raw Postgres detail (constraint names, SQL fragments) never
    // reaches MCP clients — the way safeAction does for server actions.
    if (error instanceof ActionError || error instanceof UnauthorizedError) {
      return errorText(error.message);
    }
    console.error("[mcp:handleTool]", name, error);
    return errorText("Something went wrong. Please try again.");
  }
}

function createServer(userId: string) {
  const server = new Server(
    { name: "reading-list", version: "1.0.0" },
    { capabilities: { tools: {}, resources: {}, prompts: {} } },
  );

  server.setRequestHandler(ListToolsRequestSchema, async () => ({
    tools: Object.entries(TOOLS).map(([name, tool]) => ({
      name,
      description: tool.description,
      inputSchema: tool.inputSchema,
    })),
  }));

  server.setRequestHandler(CallToolRequestSchema, async (request) =>
    handleTool(request.params.name, request.params.arguments ?? {}, userId),
  );

  server.setRequestHandler(ListResourcesRequestSchema, async () => ({
    resources: RESOURCES.map(({ uri, name, description, mimeType }) => ({
      uri,
      name,
      description,
      mimeType,
    })),
  }));

  server.setRequestHandler(ReadResourceRequestSchema, async (request) => {
    const resource = RESOURCES.find(
      (candidate) => candidate.uri === request.params.uri,
    );
    if (!resource) {
      throw new McpError(
        ErrorCode.InvalidParams,
        `Unknown resource: ${request.params.uri}`,
      );
    }
    return {
      contents: [
        { uri: resource.uri, mimeType: resource.mimeType, text: resource.text },
      ],
    };
  });

  server.setRequestHandler(ListPromptsRequestSchema, async () => ({
    prompts: PROMPTS,
  }));

  server.setRequestHandler(GetPromptRequestSchema, async (request) => {
    const itemId = request.params.arguments?.item_id;
    if (request.params.name !== "make_flashcards" || !itemId) {
      throw new McpError(
        ErrorCode.InvalidParams,
        request.params.name === "make_flashcards"
          ? "make_flashcards needs item_id."
          : `Unknown prompt: ${request.params.name}`,
      );
    }
    return {
      description:
        "Propose flashcards for an item, then add the accepted ones.",
      messages: [
        {
          role: "user" as const,
          content: {
            type: "text" as const,
            text: makeFlashcardsPrompt(itemId),
          },
        },
      ],
    };
  });

  return server;
}

// Served by the /api/mcp server route (app/routes/api.mcp.ts) for GET, POST,
// and DELETE. Auth (Bearer or cookie) and CORS are handled by the global
// request middleware before this runs.
export async function handleMcpRequest(request: Request): Promise<Response> {
  const userId = await getCurrentUserIdFromRequest(request);
  const server = createServer(userId);
  const transport = new WebStandardStreamableHTTPServerTransport();
  await server.connect(transport);
  return transport.handleRequest(request);
}
