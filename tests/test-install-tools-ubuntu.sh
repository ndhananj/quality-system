#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER="$ROOT/tools/install-tools-ubuntu.sh"
TEST_TMP="$(mktemp -d)"
trap 'rm -rf "$TEST_TMP"' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_contains() {
  local file=$1 text=$2
  grep -Fq -- "$text" "$file" || fail "expected '$text' in $file"
}

assert_not_contains() {
  local file=$1 text=$2
  ! grep -Fq -- "$text" "$file" || fail "did not expect '$text' in $file"
}

run_case() {
  local name=$1 docker_state=$2 compose_state=$3 failed_package=${4:-}
  local case_dir="$TEST_TMP/$name"
  local bin="$case_dir/bin"
  mkdir -p "$bin" "$case_dir/home"

  cat >"$bin/apt-get" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$APT_LOG"
if [[ $1 == install && -n ${FAILED_PACKAGE:-} && " $* " == *" $FAILED_PACKAGE "* ]]; then
  exit 1
fi
EOF
  chmod +x "$bin/apt-get"
  cat >"$bin/sudo" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF
  chmod +x "$bin/sudo"

  for tool in git make curl python3; do
    ln -s /bin/true "$bin/$tool"
  done

  if [[ $docker_state == present ]]; then
    cat >"$bin/docker" <<EOF
#!/usr/bin/env bash
[[ \$1 == compose && \$2 == version && "$compose_state" == present ]]
EOF
    chmod +x "$bin/docker"
  fi

  APT_LOG="$case_dir/apt.log" FAILED_PACKAGE="$failed_package" \
    QUALITY_INSTALL_SYSTEM_PACKAGES_ONLY=1 \
    MOCK_DOCKER_STATE="$docker_state" \
    HOME="$case_dir/home" PATH="$bin:/usr/bin:/bin" \
    bash -c '
      command() {
        if [[ $1 == -v && $2 == docker && $MOCK_DOCKER_STATE == absent ]]; then
          return 1
        fi
        builtin command "$@"
      }
      source "$1"
    ' _ "$INSTALLER" >"$case_dir/output" 2>&1
}

run_case docker_ce present present
assert_not_contains "$TEST_TMP/docker_ce/apt.log" "docker.io"
assert_not_contains "$TEST_TMP/docker_ce/apt.log" "docker-compose-plugin"

run_case docker_absent absent absent
assert_contains "$TEST_TMP/docker_absent/apt.log" "install -y docker.io"
assert_contains "$TEST_TMP/docker_absent/apt.log" "install -y docker-compose-plugin"

run_case compose_absent present absent
assert_not_contains "$TEST_TMP/compose_absent/apt.log" "docker.io"
assert_contains "$TEST_TMP/compose_absent/apt.log" "install -y docker-compose-plugin"

run_case optional_failure present present clang
assert_contains "$TEST_TMP/optional_failure/output" "failed=native-analysis"
assert_not_contains "$TEST_TMP/optional_failure/apt.log" "install -y frama-c"
assert_contains "$TEST_TMP/optional_failure/apt.log" "install -y opam build-essential m4 pkg-config libgmp-dev bubblewrap"
assert_contains "$TEST_TMP/optional_failure/output" "core_failure=0"

run_case core_failure present present git
assert_contains "$TEST_TMP/core_failure/output" "failed=core"
assert_contains "$TEST_TMP/core_failure/output" "core_failure=1"
assert_not_contains "$TEST_TMP/core_failure/apt.log" "install -y frama-c"

run_opam_case() {
  local name=$1 opam_state=$2 switch_state=$3 install_state=$4
  local frama_state=${5:-absent} update_state=${6:-success} verify_state=${7:-success}
  local case_dir="$TEST_TMP/$name"
  local bin="$case_dir/bin"
  mkdir -p "$bin" "$case_dir/home/.local/bin" "$case_dir/opam-bin"

  for tool in apt-get git make curl python3 uv pipx go npm docker getent find; do
    ln -s /bin/true "$bin/$tool"
  done
  if [[ $frama_state == present ]]; then
    ln -s /bin/true "$bin/frama-c"
  fi
  cat >"$bin/opam" <<'EOF'
#!/usr/bin/env bash
printf '%s|PATH=%s\n' "$*" "$PATH" >>"$OPAM_LOG"
case "$1 $2" in
  "init --disable-sandboxing")
    [[ $OPAM_STATE != init-failure ]]
    ;;
  "update --yes")
    [[ $UPDATE_STATE != failure ]]
    ;;
  "switch list")
    [[ $SWITCH_STATE == present ]] && echo default
    ;;
  "switch create")
    [[ $SWITCH_STATE != create-failure ]]
    ;;
  "install --switch=default")
    [[ $INSTALL_STATE != failure ]]
    ;;
  "var --switch=default")
    echo "$OPAM_BIN"
    ;;
esac
EOF
  chmod +x "$bin/opam"
  cat >"$case_dir/opam-bin/frama-c" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FRAMA_LOG"
[[ $VERIFY_STATE != failure ]]
EOF
  chmod +x "$case_dir/opam-bin/frama-c"
  [[ $verify_state == missing ]] && rm "$case_dir/opam-bin/frama-c"

  [[ $opam_state == initialized ]] && mkdir -p "$case_dir/home/.opam"
  OPAM_LOG="$case_dir/opam.log" OPAM_STATE="$opam_state" \
    SWITCH_STATE="$switch_state" INSTALL_STATE="$install_state" UPDATE_STATE="$update_state" \
    VERIFY_STATE="$verify_state" FRAMA_LOG="$case_dir/frama.log" \
    OPAM_BIN="$case_dir/opam-bin" HOME="$case_dir/home" \
    PATH="$case_dir/conda/bin:$bin:/usr/bin:/bin" \
    bash "$INSTALLER" >"$case_dir/output" 2>&1
}

run_opam_case opam_initialize absent absent success
assert_contains "$TEST_TMP/opam_initialize/opam.log" "init --disable-sandboxing --yes --no-setup"
assert_contains "$TEST_TMP/opam_initialize/opam.log" "switch create default --yes"
assert_contains "$TEST_TMP/opam_initialize/opam.log" "install --switch=default --yes frama-c"
assert_contains "$TEST_TMP/opam_initialize/opam.log" "update --yes"
assert_not_contains "$TEST_TMP/opam_initialize/opam.log" "$TEST_TMP/opam_initialize/conda/bin"
assert_contains "$TEST_TMP/opam_initialize/frama.log" "-version"
[[ -L "$TEST_TMP/opam_initialize/home/.local/bin/frama-c" ]] ||
  fail "expected Frama-C link"
update_line=$(grep -n '^update --yes|' "$TEST_TMP/opam_initialize/opam.log" | cut -d: -f1)
install_line=$(grep -n '^install --switch=default --yes frama-c|' "$TEST_TMP/opam_initialize/opam.log" | cut -d: -f1)
(( update_line < install_line )) || fail "expected OPAM update before install"

run_opam_case opam_existing initialized present success
assert_not_contains "$TEST_TMP/opam_existing/opam.log" "init "
assert_not_contains "$TEST_TMP/opam_existing/opam.log" "switch create"
assert_contains "$TEST_TMP/opam_existing/opam.log" "update --yes"
assert_contains "$TEST_TMP/opam_existing/opam.log" "install --switch=default --yes frama-c"

run_opam_case frama_existing initialized present success present
[[ ! -e "$TEST_TMP/frama_existing/opam.log" ]] ||
  fail "did not expect OPAM calls when Frama-C is already installed"

if run_opam_case opam_failure initialized present failure; then
  fail "expected OPAM installation failure"
fi
assert_contains "$TEST_TMP/opam_failure/output" "Frama-C installation failed: OPAM could not install frama-c"

if run_opam_case update_failure initialized present success absent failure; then
  fail "expected OPAM update failure"
fi
assert_contains "$TEST_TMP/update_failure/output" "Frama-C installation failed: OPAM repository update failed"

if run_opam_case verification_failure initialized present success absent success failure; then
  fail "expected Frama-C verification failure"
fi
assert_contains "$TEST_TMP/verification_failure/output" "installed binary did not pass 'frama-c -version'"
[[ ! -L "$TEST_TMP/verification_failure/home/.local/bin/frama-c" ]] ||
  fail "did not expect a link after failed verification"

if run_opam_case missing_binary initialized present success absent success missing; then
  fail "expected missing Frama-C binary failure"
fi
assert_contains "$TEST_TMP/missing_binary/output" "frama-c is missing or not executable"

assert_contains "$TEST_TMP/optional_failure/apt.log" "libgtksourceview-3.0-dev"
assert_not_contains "$TEST_TMP/optional_failure/apt.log" "libgtksourceview2"

DOCTOR_HOME="$TEST_TMP/doctor/home"
mkdir -p "$DOCTOR_HOME/.local/bin" "$TEST_TMP/doctor/bin"
ln -s /bin/true "$DOCTOR_HOME/.local/bin/frama-c"
HOME="$DOCTOR_HOME" PATH="$DOCTOR_HOME/.local/bin:$TEST_TMP/doctor/bin:/usr/bin:/bin" \
  "$ROOT/tools/doctor.sh" >"$TEST_TMP/doctor/output"
assert_contains "$TEST_TMP/doctor/output" "OK      frama-c"

echo "installer tests: passed"
