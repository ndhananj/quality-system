#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ "$(uname -s)" == Linux ]] || { echo "Linux is required."; exit 1; }
. /etc/os-release 2>/dev/null || true
case "${ID:-}:${ID_LIKE:-}" in
  ubuntu:*|debian:*|linuxmint:*|*:debian*) echo "OS: ${PRETTY_NAME:-Linux}" ;;
  *) echo "Warning: best supported on Ubuntu, Linux Mint, or Debian." ;;
esac
mkdir -p "$HOME/.local/bin" "$HOME/.local/npm/bin"
touch "$HOME/.bashrc"
add_line() { grep -Fqx "$1" "$HOME/.bashrc" || printf '\n%s\n' "$1" >> "$HOME/.bashrc"; }
add_line 'export PATH="$HOME/.local/bin:$HOME/.local/npm/bin:$PATH"'
add_line "export MAKEFILES=\"$ROOT/quality.mk\""
PATH="$HOME/.local/bin:$HOME/.local/npm/bin:$PATH" "$ROOT/tools/install-tools-ubuntu.sh"
printf '\nsource ~/.bashrc\nmake quality-doctor\n'
