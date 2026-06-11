#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
failed=0
[[ -f importlinter.ini ]] && { lint-imports >"$REPORT_DIR/import-linter.txt" 2>&1 || failed=1; }
has pydeps && find . -name '*.py' -print -quit | grep -q . && pydeps . --show-deps --noshow --output "$REPORT_DIR/coupling-pydeps.svg" >/dev/null 2>&1 || true
has cohesion && find . -name '*.py' -print -quit | grep -q . && cohesion . >"$REPORT_DIR/coupling-cohesion.txt" 2>&1 || true
if [[ -f .dependency-cruiser.js || -f .dependency-cruiser.cjs ]]; then
  depcruise . --output-type json >"$REPORT_DIR/dependency-cruiser.json" || failed=1
fi
has ck && find . -name '*.java' -print -quit | grep -q . && ck . false 0 false "$REPORT_DIR/ck" >/dev/null 2>&1 || true
record coupling "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
