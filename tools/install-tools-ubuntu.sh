#!/usr/bin/env bash
set -uo pipefail
export PATH="$HOME/.local/bin:$HOME/.local/npm/bin:$HOME/go/bin:$PATH"
mkdir -p "$HOME/.local/bin" "$HOME/.local/npm/bin" "$HOME/.local/share"
say() { echo "tools: $*"; }
if command -v apt-get >/dev/null 2>&1; then
  APT=(apt-get)
  [[ $EUID -ne 0 ]] && APT=(sudo apt-get)
  if "${APT[@]}" update; then
    packages=(git make curl wget unzip jq ca-certificates gnupg python3 python3-pip python3-venv pipx nodejs npm openjdk-17-jre maven golang-go docker.io clang clang-tidy cppcheck cloc shellcheck ripgrep graphviz z3)
    "${APT[@]}" install -y "${packages[@]}" || say "some optional apt packages were unavailable"
    "${APT[@]}" install -y docker-compose-plugin || say "docker compose plugin unavailable"
    "${APT[@]}" install -y frama-c || say "Frama-C unavailable; install via opam if needed"
  else
    say "apt update failed; continuing with existing tools"
  fi
else
  say "apt unavailable; system packages were not installed"
fi
for core in git make python3 curl; do command -v "$core" >/dev/null || { echo "Missing core tool: $core"; exit 1; }; done
if ! command -v uv >/dev/null; then
  say "installing uv"
  curl -LsSf https://astral.sh/uv/install.sh | sh >/dev/null 2>&1 || pipx install uv || true
fi
pytools=(pre-commit detect-secrets semgrep bandit ruff mypy pytest radon lizard xenon cohesion pydeps import-linter coverage)
for tool in "${pytools[@]}"; do
  command_name="${tool/import-linter/lint-imports}"
  if ! command -v "$command_name" >/dev/null; then
    say "installing $tool"
    if command -v uv >/dev/null; then uv tool install "$tool" >/dev/null 2>&1 || true
    elif command -v pipx >/dev/null; then pipx install "$tool" >/dev/null 2>&1 || true; fi
  fi
done
if command -v go >/dev/null; then
  declare -A gotools=(
    [gitleaks]=github.com/gitleaks/gitleaks/v8@latest
    [trufflehog]=github.com/trufflesecurity/trufflehog/v3@latest
    [scc]=github.com/boyter/scc/v3@latest
  )
  for tool in "${!gotools[@]}"; do
    command -v "$tool" >/dev/null || { say "installing $tool"; GOBIN="$HOME/.local/bin" go install "${gotools[$tool]}" >/dev/null 2>&1 || true; }
  done
  command -v tokei >/dev/null || say "tokei: install from your distribution or cargo"
fi
if command -v npm >/dev/null; then
  npm config set prefix "$HOME/.local/npm"
  for pkg in eslint prettier jshint jscpd dependency-cruiser eslint-plugin-sonarjs eslint-plugin-security; do
    npm list -g "$pkg" >/dev/null 2>&1 || { say "installing npm $pkg"; npm install -g "$pkg" >/dev/null 2>&1 || true; }
  done
fi
if ! command -v pmd >/dev/null && command -v curl >/dev/null; then
  say "installing PMD"
  version=7.15.0
  archive="/tmp/pmd-dist-${version}-bin.zip"
  curl -fL "https://github.com/pmd/pmd/releases/download/pmd_releases%2F${version}/pmd-dist-${version}-bin.zip" -o "$archive" >/dev/null 2>&1 &&
    unzip -qo "$archive" -d "$HOME/.local/share" &&
    ln -sf "$HOME/.local/share/pmd-bin-${version}/bin/pmd" "$HOME/.local/bin/pmd" || say "PMD unavailable"
fi
command -v ck >/dev/null || say "CK Java metrics: manual install may be required"
command -v dafny >/dev/null || say "Dafny: optional manual install"
find "$HOME/.local/share" -name tla2tools.jar -print -quit 2>/dev/null | grep -q . || say "TLA+ tools: optional manual install"
find "$HOME/.local/share" -iname '*alloy*.jar' -print -quit 2>/dev/null | grep -q . || say "Alloy: optional manual install"
if getent group docker >/dev/null 2>&1 && command -v docker >/dev/null; then
  if [[ $EUID -eq 0 ]]; then usermod -aG docker "${SUDO_USER:-$USER}" || true
  elif command -v sudo >/dev/null; then sudo usermod -aG docker "$USER" || true; fi
  say "Docker group changes may require logout/login"
fi
say "complete"
