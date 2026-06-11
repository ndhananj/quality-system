#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
has cloc && cloc . --exclude-dir=.git,node_modules,.venv,quality/reports --json --out="$REPORT_DIR/cloc.json" >/dev/null 2>&1 || true
has scc && scc . --exclude-dir .git,node_modules,.venv,quality/reports --format json >"$REPORT_DIR/scc.json" 2>/dev/null || true
has tokei && tokei . --exclude .git --exclude node_modules --exclude quality/reports --output json >"$REPORT_DIR/tokei.json" 2>/dev/null || true
echo "LOC is size/cost/risk context, not productivity."
record loc pass
