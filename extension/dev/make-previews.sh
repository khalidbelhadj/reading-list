#!/usr/bin/env bash
# DEV ONLY. Writes dev/popup.html and dev/options.html: copies of the real
# pages with <base href="../"> and the chrome.* mock injected first.
set -euo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for page in popup options; do
  sed -e 's#<head>#<head><base href="../" /><script src="dev/mock-chrome.js"></script>#' \
    "$dir/../$page.html" > "$dir/$page.html"
done
