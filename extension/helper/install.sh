#!/usr/bin/env bash
# Let the extension ask the Claude Code on this Mac how to say formulas. Tells
# Chrome where the helper is and that only this extension may start it.
# Run it again if this folder, bun or claude moves.
# Usage: extension/helper/install.sh [extension id]
#        extension/helper/install.sh --remove
set -euo pipefail

helper="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
name="com.readinglist.math"
chrome="${CHROME_USER_DATA:-$HOME/Library/Application Support/Google/Chrome}"
hosts="$chrome/NativeMessagingHosts"

if [ "${1:-}" = "--remove" ]; then
  rm -f "$hosts/$name.json" "$hosts/$name.sh"
  echo "Removed"
  exit
fi

bun="$(command -v bun)" || { echo "bun isn't installed" >&2; exit 1; }
claude="$(command -v claude)" || { echo "Claude Code isn't installed" >&2; exit 1; }

# Chrome derives an unpacked extension's id from its folder.
id="${1:-$(printf %s "$(dirname "$helper")" | shasum -a 256 | head -c 32 | tr '0-9a-f' 'a-p')}"

mkdir -p "$hosts"
# Chrome starts programs without the shell's PATH.
cat > "$hosts/$name.sh" <<HOST
#!/bin/bash
export PATH="$(dirname "$claude"):$(dirname "$bun"):/usr/bin:/bin"
exec "$bun" "$helper/host.js"
HOST
chmod +x "$hosts/$name.sh"
cat > "$hosts/$name.json" <<MANIFEST
{
  "name": "$name",
  "description": "Says formulas in words with Claude Code",
  "path": "$hosts/$name.sh",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://$id/"]
}
MANIFEST
echo "Installed for extension $id"
