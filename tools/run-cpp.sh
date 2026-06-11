#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
"$QS_ROOT/tools/detect.sh" | grep -qw cpp || exit 0
failed=0
mapfile -t files < <(find . -path './.git' -prune -o -type f \( -name '*.c' -o -name '*.cc' -o -name '*.cpp' -o -name '*.h' -o -name '*.hpp' \) -print)
((${#files[@]})) || exit 0
cppcheck --enable=warning,style,performance,portability --xml "${files[@]}" 2>"$REPORT_DIR/cppcheck.xml" || failed=1
[[ -f compile_commands.json ]] && clang-tidy -p . "${files[@]}" --checks='bugprone-*,readability-function-cognitive-complexity' >"$REPORT_DIR/clang-tidy.txt" 2>&1 || true
lizard "${files[@]}" --xml >"$REPORT_DIR/lizard-cpp.xml" 2>/dev/null || failed=1
record cpp "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
