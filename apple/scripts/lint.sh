#!/bin/zsh
# Enforces AGENTS.md: formatting, module boundaries, size budgets and the
# banned patterns. Exits non-zero on any failure.
set -u
cd "${0:A:h}/.."
failures=0
fail() { print -u2 "lint: $1"; failures=$((failures + 1)); }

swift_files=(${(f)"$(find Sources Apps Tests -name '*.swift' -not -path '*/.build/*' 2>/dev/null)"})

# Formatting.
if ! swift format lint --strict --configuration .swift-format --recursive Sources Apps Tests; then
  fail "swift format lint failed (run: swift format --in-place --recursive Sources Apps Tests)"
fi

# Module boundaries.
check_import() { # module, forbidden import
  local hits
  hits=$(grep -rlE "^import $2\b" "Sources/$1" 2>/dev/null)
  [[ -n "$hits" ]] && fail "Sources/$1 must not import $2:\n$hits"
}
for forbidden in SwiftUI AppKit UIKit DesignKit NoteEditor Features; do check_import ReadingCore $forbidden; done
for forbidden in ReadingCore ReadingAPI NoteEditor Features Supabase GRDB; do check_import DesignKit $forbidden; done
for forbidden in Features; do check_import NoteEditor $forbidden; done
for forbidden in ReadingAPI Supabase GRDB; do check_import Features $forbidden; done
for forbidden in SwiftUI DesignKit NoteEditor Features ReadingAPI Supabase GRDB; do check_import ReadingIntents $forbidden; done
for forbidden in NoteEditor Features ReadingAPI Supabase GRDB; do check_import ReadingWidgets $forbidden; done

# Size budget: 400 lines per file (generated files exempt).
for file in $swift_files; do
  [[ "$file" == *.generated.swift ]] && continue
  lines=$(wc -l < "$file")
  (( lines > 400 )) && fail "$file has $lines lines (budget 400): split it"
done

# Banned patterns outside tests.
source_files=(${(f)"$(find Sources Apps -name '*.swift' 2>/dev/null)"})
for file in $source_files; do
  grep -nE '(^|[^A-Za-z_.])print\(' "$file" | sed "s|^|$file:|" | grep . && fail "no print(): use Logger ($file)"
  grep -nE 'try!' "$file" | sed "s|^|$file:|" | grep . && fail "no try! ($file)"
done

# No loading states except where the network is the only source.
allowed_progress=(Sources/Features/Setup Sources/DesignKit/Base/Loading.swift Sources/DesignKit/Demos)
for file in $(grep -rlE 'ProgressView' Sources Apps 2>/dev/null); do
  allowed=0
  for prefix in $allowed_progress; do [[ "$file" == $prefix* ]] && allowed=1; done
  (( allowed == 0 )) && fail "$file uses ProgressView: only setup and uploads may show loading states"
done

# Tokens, not literals, in screens and shells.
for file in $(find Sources/Features Apps -name '*.swift' 2>/dev/null); do
  grep -nE 'Color\((red|hue|white):|\.font\(\.system\(size:|Font\.system\(size:' "$file" | sed "s|^|$file:|" | grep . \
    && fail "use DesignKit tokens, not literal colours or font sizes ($file)"
done

# Copy rules in user-facing strings.
for file in $(find Sources/Features Sources/DesignKit Apps -name '*.swift' 2>/dev/null); do
  grep -nE '"[^"]*(·|—)[^"]*"' "$file" | sed "s|^|$file:|" | grep . && fail "no · or em dash in UI copy ($file)"
done

if (( failures > 0 )); then
  print -u2 "lint: $failures problem(s)"
  exit 1
fi
print "lint: ok"
