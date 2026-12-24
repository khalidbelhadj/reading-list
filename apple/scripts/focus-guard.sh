#!/bin/zsh
# Claude Code hook (.claude/settings.json): asks the user before a shell command
# that takes their keyboard, mouse or window focus.
command=$(jq -r '.tool_input.command // empty' | tr '\n' ' ')
patterns=(
  'osascript[[:space:]]+[-<].*(keystroke|key code|click|activate|frontmost)'
  'tools/activate"?[[:space:]]+["$0-9]'
  'ACTIVATE=[^[:space:]]+[[:space:]].*shot\.sh'
  'cliclick[[:space:]].*[a-z]+:'
  'swift[[:space:]]+-e?.*CGEvent'
)
for pattern in $patterns; do
  if grep -qE -- "$pattern" <<<"$command"; then
    jq -n '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask",
      permissionDecisionReason: "This takes over your keyboard, mouse or window focus."}}'
    exit 0
  fi
done
exit 0
