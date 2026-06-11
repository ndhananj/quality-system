#!/usr/bin/env bash
QS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT_DIR="${QUALITY_REPORT_DIR:-$PWD/quality/reports}"
mkdir -p "$REPORT_DIR"
has() { command -v "$1" >/dev/null 2>&1; }
status() { printf '%-18s %s\n' "$1" "$2"; }
record() { printf '%s\n' "$2" > "$REPORT_DIR/status-$1"; }
is_git() { git rev-parse --is-inside-work-tree >/dev/null 2>&1; }
policy_file() {
  if [[ -f quality/quality_policy.yaml ]]; then printf '%s\n' "$PWD/quality/quality_policy.yaml"
  else printf '%s\n' "$QS_ROOT/config/default-quality-thresholds.yaml"; fi
}
yaml_value() {
  python3 "$QS_ROOT/tools/policy_value.py" "$(policy_file)" "$1" "$2"
}
new_files() {
  local base
  base="$(git merge-base HEAD "${QUALITY_BASE_REF:-origin/main}" 2>/dev/null || git rev-list --max-parents=0 HEAD | tail -1)"
  git diff --name-only --diff-filter=ACMR "$base"...HEAD 2>/dev/null || git ls-files
}
