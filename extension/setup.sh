#!/usr/bin/env bash
# Everything the extension needs on a new Mac. Safe to run again, and worth it if
# this folder moves.
# Usage: extension/setup.sh
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

"$dir/vendor.sh"
echo "Voice: ready (it downloads the first time you listen)"

if command -v claude >/dev/null && command -v bun >/dev/null; then
  "$dir/helper/install.sh" >/dev/null
  echo "Math: read by Claude, through the Claude Code on this Mac"
else
  echo "Math: built-in wording. For Claude's, install Claude Code and bun, then run this again"
fi

cat <<NEXT

In Chrome:
  1. Open chrome://extensions and turn on Developer mode
  2. Press "Load unpacked" and choose $dir
     (already there? press its reload button)
  3. Sign in at https://reading-list.khalidbelhadj.com/login
NEXT
