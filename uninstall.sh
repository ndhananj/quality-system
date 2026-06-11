#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILE="$HOME/.bashrc"
if [[ -f "$FILE" ]]; then
  escaped="${ROOT//\//\\/}"
  sed -i "\\|^export MAKEFILES=\"$escaped/quality.mk\"$|d" "$FILE"
fi
echo "Removed this quality-system MAKEFILES entry."
