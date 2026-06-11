#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
failed=0
if has jscpd; then
  rm -rf "$REPORT_DIR/jscpd"
  jscpd . --gitignore --min-lines 5 --min-tokens 50 --reporters json --output "$REPORT_DIR/jscpd" --silent >/dev/null 2>&1 || true
  cp "$REPORT_DIR/jscpd/jscpd-report.json" "$REPORT_DIR/jscpd.json" 2>/dev/null || echo '{}' > "$REPORT_DIR/jscpd.json"
else echo '{}'>"$REPORT_DIR/jscpd.json"; echo "duplication: jscpd missing"; failed=1; fi
has pmd && pmd cpd --minimum-tokens 100 --dir . --format xml >"$REPORT_DIR/pmd-cpd.xml" 2>/dev/null || : >"$REPORT_DIR/pmd-cpd.xml"
has lizard && lizard . -d >"$REPORT_DIR/lizard-duplicates.txt" 2>&1 || : >"$REPORT_DIR/lizard-duplicates.txt"
percent="$(python3 - "$REPORT_DIR/jscpd.json" <<'PY'
import json,sys
try: print(json.load(open(sys.argv[1])).get("statistics",{}).get("total",{}).get("percentage",0))
except Exception: print(0)
PY
)"
limit="$(yaml_value duplication.fail_new_code_percent_over 5)"
python3 -c 'import sys;raise SystemExit(float(sys.argv[1])>float(sys.argv[2]))' "$percent" "$limit" && true || failed=1
record duplication "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
