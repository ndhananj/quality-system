#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
"$QS_ROOT/tools/detect.sh" | grep -qw python || exit 0
failed=0
run_tool() {
  local tool="$1"; shift
  if [[ -f uv.lock || -f pyproject.toml ]] && has uv && uv run "$tool" --version >/dev/null 2>&1; then uv run "$tool" "$@"
  elif has "$tool"; then "$tool" "$@"; else echo "python: $tool missing"; return 127; fi
}
run_tool ruff check . >"$REPORT_DIR/ruff.txt" 2>&1 || failed=1
if grep -Eq '(\[tool\.mypy\]|mypy\.ini|setup\.cfg)' pyproject.toml mypy.ini setup.cfg 2>/dev/null || find . -name py.typed -print -quit | grep -q .; then
  run_tool mypy . >"$REPORT_DIR/mypy.txt" 2>&1 || failed=1
fi
run_tool bandit -r . -x './.git,./quality/reports,./.venv,./node_modules' -f json -o "$REPORT_DIR/bandit.json" >/dev/null 2>&1 || {
  python3 - "$REPORT_DIR/bandit.json" <<'PY' || failed=1
import json,sys
d=json.load(open(sys.argv[1])); raise SystemExit(any(x.get("issue_severity")=="HIGH" for x in d.get("results",[])))
PY
}
run_tool radon cc . -j >"$REPORT_DIR/radon-cc.json" 2>/dev/null || failed=1
run_tool radon hal . -j >"$REPORT_DIR/radon-halstead.json" 2>/dev/null || true
run_tool radon mi . -j >"$REPORT_DIR/radon-maintainability.json" 2>/dev/null || true
run_tool xenon --max-absolute B --max-modules B --max-average A . >"$REPORT_DIR/xenon.txt" 2>&1 || failed=1
run_tool lizard . --xml >"$REPORT_DIR/lizard.xml" 2>/dev/null || failed=1
run_tool cohesion . >"$REPORT_DIR/cohesion.txt" 2>&1 || true
run_tool pydeps . --max-bacon=2 --show-deps --noshow --output "$REPORT_DIR/pydeps.svg" >/dev/null 2>&1 || true
[[ -f importlinter.ini ]] && { run_tool lint-imports >"$REPORT_DIR/import-linter.txt" 2>&1 || failed=1; }
if [[ -d tests ]]; then
  if run_tool coverage run -m pytest >"$REPORT_DIR/pytest.txt" 2>&1; then
    run_tool coverage json -o "$REPORT_DIR/coverage.json" >/dev/null 2>&1 || true
    record tests pass
  else failed=1; record tests fail; fi
else record tests not_found; fi
record python "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
