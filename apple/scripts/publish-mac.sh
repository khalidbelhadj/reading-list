#!/bin/zsh
# Publishes the Mac app as a GitHub release from this Mac, for when GitHub has no
# macOS runner to do it (.github/workflows/release-mac.yml). Builds origin/main in
# a clean worktree, so nothing unfinished here gets in, and checks it first.
# Does nothing when that version, or a newer one, is already out.
set -euo pipefail
cd "${0:A:h}/../.."
git fetch --quiet --tags origin main
commit=$(git rev-parse origin/main)
build=$(git rev-list --count $commit)
last=$(git tag --list 'mac-v*' --sort=-version:refname | head -1)
if [[ -n $last ]] && (( build <= ${last##*.} )); then
  print "publish: $last is already out"
  exit 0
fi

worktree=$(mktemp -d)/reading-list
trap 'git worktree remove --force "$worktree" 2>/dev/null || true; rmdir "${worktree:h}" 2>/dev/null || true' EXIT
git worktree add --quiet --detach "$worktree" $commit
apple="$worktree/apple"
"$apple/scripts/lint.sh"
"$apple/scripts/test.sh" >"$worktree/test.log" 2>&1 || { tail -40 "$worktree/test.log" >&2; print -u2 "publish: tests FAILED"; exit 1; }
"$apple/scripts/release-mac.sh"

zip=("$apple"/build/release/Reading-List-mac-*.zip)
version=${${zip[1]:t:r}##*-}
gh release create "mac-v$version" "${zip[1]}" --target $commit \
  --title "Reading List for Mac $version" --generate-notes --latest
print "publish: mac-v$version ($(git log -1 --format=%h $commit))"
