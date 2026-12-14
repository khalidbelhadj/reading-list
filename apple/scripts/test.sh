#!/bin/zsh
# Unit tests for the package. RL_INTEGRATION=1 also runs the tests that need
# the local backend (Docker Supabase + `bun run dev`).
set -euo pipefail
cd "${0:A:h}/.."
swift test "$@"
