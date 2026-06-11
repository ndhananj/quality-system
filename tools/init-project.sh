#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
types="$("$ROOT/tools/detect.sh")"
mkdir -p quality/reports quality/baselines quality/formal semgrep
copy_one() {
  local src="$1" dst="$2" target="$2"
  mkdir -p "$(dirname "$dst")"
  [[ -e "$dst" ]] && target="$dst.new"
  cp "$src" "$target"
  echo "created $target"
}
for rel in quality/quality_policy.yaml quality/allowed_literals.yaml quality/formal_targets.yaml .gitleaks.toml .pre-commit-config.yaml semgrep/no-hardcoded-config.yaml semgrep/no-hardcoded-secrets.yaml semgrep/no-unsafe-literals.yaml sonar-project.properties.example; do
  copy_one "$ROOT/templates/generic/$rel" "$rel"
done
if [[ " $types " == *" python "* ]]; then
  for rel in pyproject.toml .env.example importlinter.ini; do copy_one "$ROOT/templates/python/$rel" "$rel"; done
fi
[[ " $types " == *" js "* ]] && copy_one "$ROOT/templates/js/eslint.config.js" eslint.config.js
if [[ " $types " == *" java "* ]]; then
  copy_one "$ROOT/templates/java/pmd-ruleset.xml" pmd-ruleset.xml
  copy_one "$ROOT/templates/java/checkstyle.xml" checkstyle.xml
fi
[[ " $types " == *" cpp "* ]] && copy_one "$ROOT/templates/cpp/.clang-tidy" .clang-tidy
echo "quality-init complete"
exit 0
