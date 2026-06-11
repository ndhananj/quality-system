#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
is_git || { echo "Run from a git repository."; exit 2; }
rm -f "$REPORT_DIR"/status-*
types="$("$QS_ROOT/tools/detect.sh")"
printf '%s\n' "$types" > "$REPORT_DIR/project-types.txt"
echo "Detected: $types"
failed=0
run() { echo "quality: $1"; "$2" || failed=1; }
run secrets "$QS_ROOT/tools/run-secrets.sh"
run loc "$QS_ROOT/tools/run-loc.sh"
run duplication "$QS_ROOT/tools/run-duplication.sh"
run coupling "$QS_ROOT/tools/run-coupling.sh"
[[ " $types " == *" python "* ]] && run python "$QS_ROOT/tools/run-python.sh"
[[ " $types " == *" js "* ]] && run js "$QS_ROOT/tools/run-js.sh"
[[ " $types " == *" java "* ]] && run java "$QS_ROOT/tools/run-java.sh"
[[ " $types " == *" cpp "* ]] && run cpp "$QS_ROOT/tools/run-cpp.sh"
[[ " $types " == *" formal "* ]] && run formal "$QS_ROOT/tools/run-formal.sh"
[[ -f sonar-project.properties ]] && run sonarqube "$QS_ROOT/tools/run-sonarqube.sh"
python3 "$QS_ROOT/tools/summarize-quality.py" --reports "$REPORT_DIR" --policy "$(policy_file)"
[[ "$(python3 -c 'import json; print(json.load(open("quality/reports/quality_summary.json"))["status"])')" == pass ]] || failed=1
(( failed == 0 ))
