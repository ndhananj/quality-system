#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
is_git || { echo "Run from a git repository."; exit 2; }
failed=0
if has gitleaks; then
  gitleaks git . --report-format json --report-path "$REPORT_DIR/gitleaks.json" --no-banner >/dev/null 2>&1 || failed=1
else echo '[]' > "$REPORT_DIR/gitleaks.json"; echo "secrets: gitleaks missing"; failed=1; fi
if has trufflehog; then
  trufflehog git "file://$PWD" --json --no-update > "$REPORT_DIR/trufflehog.json" 2>/dev/null || failed=1
else : > "$REPORT_DIR/trufflehog.json"; echo "secrets: trufflehog missing"; failed=1; fi
if has detect-secrets; then
  detect-secrets scan --all-files --exclude-files '(^|/)(.git|node_modules|quality/reports)/' > "$REPORT_DIR/detect-secrets.json" || failed=1
else echo '{"results":{}}' > "$REPORT_DIR/detect-secrets.json"; echo "secrets: detect-secrets missing"; failed=1; fi
if has semgrep; then
  rules="$QS_ROOT/templates/generic/semgrep"
  [[ -d semgrep ]] && rules=semgrep
  semgrep scan --config "$rules" --json --output "$REPORT_DIR/semgrep-hardcoding.json" . >/dev/null 2>&1 || failed=1
else echo '{"results":[]}' > "$REPORT_DIR/semgrep-hardcoding.json"; echo "secrets: semgrep missing"; failed=1; fi
history_count="$(grep -c . "$REPORT_DIR/trufflehog.json" 2>/dev/null || true)"
(( history_count > 0 )) && echo "History leaks require manual review, revocation, rotation, and explicit history rewrite approval."
record secrets "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
