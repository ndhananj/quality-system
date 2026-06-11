#!/usr/bin/env bash
set -u
missing=0
check() { if command -v "$1" >/dev/null 2>&1; then printf 'OK      %s\n' "$2"; else printf 'MISSING %s\n' "$2"; [[ "$3" == important ]] && missing=1; fi; }
for spec in "git:git:important" "make:make:important" "curl:curl:important" "jq:jq:important" "python3:python3:important" "uv:uv:optional" "pipx:pipx:optional" "gitleaks:gitleaks:important" "trufflehog:trufflehog:important" "detect-secrets:detect-secrets:important" "ruff:ruff:important" "mypy:mypy:optional" "bandit:bandit:important" "pytest:pytest:important" "radon:radon:important" "xenon:xenon:important" "lizard:lizard:important" "cohesion:cohesion:optional" "pydeps:pydeps:optional" "lint-imports:lint-imports:optional" "coverage:coverage:optional" "node:node:optional" "npm:npm:optional" "eslint:eslint:optional" "prettier:prettier:optional" "jscpd:jscpd:important" "depcruise:depcruise:optional" "java:java:optional" "mvn:mvn:optional" "pmd:pmd:optional" "clang-tidy:clang-tidy:optional" "cppcheck:cppcheck:optional" "cloc:cloc:important" "scc:scc:optional" "tokei:tokei:optional" "dafny:dafny:optional" "z3:z3:optional" "frama-c:frama-c:optional" "docker:docker:optional" "shellcheck:shellcheck:optional" "rg:rg:optional"; do
  IFS=: read -r cmd label importance <<<"$spec"; check "$cmd" "$label" "$importance"
done
if docker compose version >/dev/null 2>&1; then echo "OK      docker compose"; else echo "MISSING docker compose"; fi
if command -v tla2tools >/dev/null || find "$HOME/.local/share" -name tla2tools.jar -print -quit 2>/dev/null | grep -q .; then echo "OK      tla2tools"; else echo "MISSING tla2tools"; fi
if command -v alloy >/dev/null || find "$HOME/.local/share" -iname '*alloy*.jar' -print -quit 2>/dev/null | grep -q .; then echo "OK      alloy"; else echo "MISSING alloy"; fi
(( missing )) && echo "Run: make quality-install-tools"
exit 0
