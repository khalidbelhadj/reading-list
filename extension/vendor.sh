#!/usr/bin/env bash
# Fetch the speech runtime into extension/vendor/ (gitignored, about 24 MB).
# Chrome only runs code that ships with the extension, so these can't come from
# a CDN. The model itself is data, and downloads the first time you listen.
# Usage: extension/vendor.sh
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/vendor"
sums="6067712fe4c43cdb36c762f860a5ab8d96ea1d9c8882466438eb9f3d0d20be8f  kokoro.web.js
08fb86ec433c78bfb032c5d84a68b8e8e5a8d81268fa39e24314179a5767a5b9  ort-wasm-simd-threaded.jsep.mjs
c46655e8a94afc45338d4cb2b840475f88e5012d524509916e505079c00bfa39  ort-wasm-simd-threaded.jsep.wasm"
if [ -d "$dir" ] && (cd "$dir" && shasum -a 256 -c --status <<< "$sums" 2>/dev/null); then
  exit
fi

temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT
registry="https://registry.npmjs.org"

curl -fsSL "$registry/kokoro-js/-/kokoro-js-1.2.1.tgz" |
  tar -xz -C "$temporary" package/dist/kokoro.web.js
curl -fsSL "$registry/@huggingface/transformers/-/transformers-3.8.1.tgz" |
  tar -xz -C "$temporary" \
    package/dist/ort-wasm-simd-threaded.jsep.mjs \
    package/dist/ort-wasm-simd-threaded.jsep.wasm

(cd "$temporary/package/dist" && shasum -a 256 -c --quiet <<< "$sums")

mkdir -p "$dir"
mv "$temporary"/package/dist/* "$dir/"
