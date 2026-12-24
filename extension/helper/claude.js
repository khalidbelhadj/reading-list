// One question to the Claude Code on this Mac, under its own login.
import { tmpdir } from "node:os";

export const askClaude = async (model, system, prompt, { timeout } = {}) => {
  const child = Bun.spawn(
    [
      "claude",
      "-p",
      ...["--model", model],
      ...["--system-prompt", system],
      // The prompt holds text from web pages, so Claude gets nothing to act with.
      ...["--tools", ""],
      "--strict-mcp-config",
      ...["--setting-sources", ""],
      "--no-session-persistence",
      ...["--output-format", "json"],
    ],
    {
      // Outside any project, so no CLAUDE.md is read.
      cwd: tmpdir(),
      stdin: new Blob([prompt]),
      stdout: "pipe",
      stderr: "ignore",
      timeout,
    },
  );
  const printed = await new Response(child.stdout).text();
  if (!printed) throw new Error("Claude Code gave no answer");
  const reply = JSON.parse(printed);
  if (reply.is_error) throw new Error(model + ": " + reply.result);
  return reply;
};

// The JSON object in a reply, with or without a code fence around it.
export const readJson = (reply) => JSON.parse(/\{[\s\S]*\}/.exec(reply.result)[0]);
