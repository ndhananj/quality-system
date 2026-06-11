#!/usr/bin/env bash
set -euo pipefail
types=()
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && types+=(git)
find . -path './.git' -prune -o -type f \( -name '*.py' -o -name pyproject.toml -o -name requirements.txt -o -name setup.py \) -print -quit | grep -q . && types+=(python)
find . -path './.git' -prune -o -path './node_modules' -prune -o -type f \( -name package.json -o -name '*.js' -o -name '*.ts' \) -print -quit | grep -q . && types+=(js)
find . -path './.git' -prune -o -type f \( -name pom.xml -o -name build.gradle -o -name '*.java' \) -print -quit | grep -q . && types+=(java)
find . -path './.git' -prune -o -type f \( -name CMakeLists.txt -o -name Makefile -o -name '*.c' -o -name '*.cc' -o -name '*.cpp' -o -name '*.h' -o -name '*.hpp' \) -print -quit | grep -q . && types+=(cpp)
[[ -f quality/formal_targets.yaml ]] && types+=(formal)
printf '%s\n' "${types[*]:-none}"
