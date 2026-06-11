#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
"$QS_ROOT/tools/detect.sh" | grep -qw js || exit 0
failed=0
if [[ -f package.json ]]; then
  [[ -f package-lock.json && ! -d node_modules ]] && npm ci --ignore-scripts || failed=1
  node -e 'let p=require("./package.json");process.exit(p.scripts?.test?0:1)' 2>/dev/null && npm test || true
  node -e 'let p=require("./package.json");process.exit(p.scripts?.lint?0:1)' 2>/dev/null && npm run lint || true
fi
find . -maxdepth 2 \( -name 'eslint.config.*' -o -name '.eslintrc*' \) -print -quit | grep -q . && { eslint . -f json -o "$REPORT_DIR/eslint.json" || failed=1; }
find . -maxdepth 2 \( -name '.prettierrc*' -o -name 'prettier.config.*' \) -print -quit | grep -q . && { prettier --check . >"$REPORT_DIR/prettier.txt" 2>&1 || failed=1; }
[[ -f .dependency-cruiser.js || -f .dependency-cruiser.cjs ]] && { depcruise . --output-type json >"$REPORT_DIR/dependency-cruiser.json" || failed=1; }
has jscpd && jscpd . --reporters json --output "$REPORT_DIR/jscpd-js" --silent >/dev/null 2>&1 || true
record js "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
