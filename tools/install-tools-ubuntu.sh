#!/usr/bin/env bash
set -uo pipefail
export PATH="$HOME/.local/bin:$HOME/.local/npm/bin:$HOME/go/bin:$PATH"
mkdir -p "$HOME/.local/bin" "$HOME/.local/npm/bin" "$HOME/.local/share"
say() { echo "tools: $*"; }
FAILED_PACKAGE_GROUPS=()
CORE_PACKAGE_FAILURE=0

install_apt_group() {
  local name=$1 requirement=$2
  shift 2
  if ! "${APT[@]}" install -y "$@"; then
    FAILED_PACKAGE_GROUPS+=("$name")
    [[ $requirement == core ]] && CORE_PACKAGE_FAILURE=1
    say "$name packages unavailable: $*"
  fi
}

docker_compose_available() {
  command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1
}

install_frama_c() {
  local opam_bin

  command -v frama-c >/dev/null 2>&1 && return
  if ! command -v opam >/dev/null 2>&1; then
    say "Frama-C unavailable; install OPAM, then run: opam install --switch=default frama-c"
    return
  fi

  say "installing Frama-C through OPAM"
  if [[ ! -d $HOME/.opam ]] &&
    ! opam init --disable-sandboxing --yes --no-setup >/dev/null 2>&1; then
    say "Frama-C unavailable; initialize OPAM and run: opam install --switch=default frama-c"
    return
  fi
  if ! opam switch list --short 2>/dev/null | grep -Fxq default &&
    ! opam switch create default --yes >/dev/null 2>&1; then
    say "Frama-C unavailable; create an OPAM default switch and install frama-c"
    return
  fi
  if ! opam install --switch=default --yes frama-c >/dev/null 2>&1; then
    say "Frama-C unavailable; run: opam install --switch=default frama-c"
    return
  fi
  opam_bin=$(opam var --switch=default bin 2>/dev/null) || {
    say "Frama-C installed, but its OPAM bin directory could not be found"
    return
  }
  ln -sf "$opam_bin/frama-c" "$HOME/.local/bin/frama-c" ||
    say "Frama-C installed; add $opam_bin to PATH"
}

install_system_packages() {
  if ! command -v apt-get >/dev/null 2>&1; then
    say "apt unavailable; system packages were not installed"
    return
  fi

  APT=(apt-get)
  [[ $EUID -ne 0 ]] && APT=(sudo apt-get)
  if ! "${APT[@]}" update; then
    say "apt update failed; continuing with existing tools"
    return
  fi

  install_apt_group core core \
    git make curl wget unzip jq ca-certificates gnupg \
    python3 python3-pip python3-venv pipx
  install_apt_group language-runtimes optional nodejs npm openjdk-17-jre maven golang-go
  install_apt_group native-analysis optional \
    clang clang-tidy cppcheck cloc shellcheck ripgrep graphviz z3
  install_apt_group formal-analysis-build optional \
    opam build-essential m4 pkg-config libgmp-dev bubblewrap

  if command -v docker >/dev/null 2>&1; then
    say "Docker already available; preserving the installed runtime"
  else
    install_apt_group docker-runtime optional docker.io
  fi

  if docker_compose_available; then
    say "Docker Compose already available"
  else
    install_apt_group docker-compose optional docker-compose-plugin
  fi

}

install_system_packages
if [[ ${QUALITY_INSTALL_SYSTEM_PACKAGES_ONLY:-0} == 1 ]]; then
  printf 'core_failure=%s\n' "$CORE_PACKAGE_FAILURE"
  printf 'failed=%s\n' "${FAILED_PACKAGE_GROUPS[*]}"
  return 0 2>/dev/null || exit 0
fi
for core in git make python3 curl; do command -v "$core" >/dev/null || { echo "Missing core tool: $core"; exit 1; }; done
if (( CORE_PACKAGE_FAILURE )); then
  say "required package group failed: core"
  say "all failed package groups: ${FAILED_PACKAGE_GROUPS[*]}"
  exit 1
fi
install_frama_c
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
if ((${#FAILED_PACKAGE_GROUPS[@]})); then
  say "completed with failed optional package groups: ${FAILED_PACKAGE_GROUPS[*]}"
else
  say "complete"
fi
