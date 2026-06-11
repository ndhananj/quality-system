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
  local opam_command opam_switch_bin
  local opam_path="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

  command -v frama-c >/dev/null 2>&1 && return
  if ! command -v opam >/dev/null 2>&1; then
    say "Frama-C installation failed: OPAM is unavailable"
    return 1
  fi
  opam_command=$(command -v opam)

  say "installing Frama-C through OPAM"
  if [[ ! -d $HOME/.opam ]] &&
    ! env PATH="$opam_path" "$opam_command" init --disable-sandboxing --yes --no-setup; then
    say "Frama-C installation failed: OPAM initialization failed"
    return 1
  fi
  say "updating OPAM repositories"
  if ! env PATH="$opam_path" "$opam_command" update --yes; then
    say "Frama-C installation failed: OPAM repository update failed"
    return 1
  fi
  if ! env PATH="$opam_path" "$opam_command" switch list --short | grep -Fxq default &&
    ! env PATH="$opam_path" "$opam_command" switch create default --yes; then
    say "Frama-C installation failed: could not create the default OPAM switch"
    return 1
  fi
  say "installing the Frama-C OPAM package"
  if ! env PATH="$opam_path" "$opam_command" install --switch=default --yes frama-c; then
    say "Frama-C installation failed: OPAM could not install frama-c"
    return 1
  fi
  opam_switch_bin=$(env PATH="$opam_path" "$opam_command" var --switch=default bin) || {
    say "Frama-C installation failed: OPAM switch bin directory is unavailable"
    return 1
  }
  if [[ ! -x $opam_switch_bin/frama-c ]]; then
    say "Frama-C installation failed: $opam_switch_bin/frama-c is missing or not executable"
    return 1
  fi
  if ! "$opam_switch_bin/frama-c" -version; then
    say "Frama-C installation failed: installed binary did not pass 'frama-c -version'"
    return 1
  fi
  if ! ln -sf "$opam_switch_bin/frama-c" "$HOME/.local/bin/frama-c"; then
    say "Frama-C installation failed: could not link $HOME/.local/bin/frama-c"
    return 1
  fi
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
    opam build-essential m4 pkg-config libgmp-dev bubblewrap \
    libgtk-3-dev libgtksourceview-3.0-dev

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
install_frama_c || exit 1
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
