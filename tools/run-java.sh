#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
"$QS_ROOT/tools/detect.sh" | grep -qw java || exit 0
failed=0
if [[ -f pom.xml ]]; then
  mvn test >"$REPORT_DIR/maven-test.txt" 2>&1 || failed=1
  grep -q 'maven-checkstyle-plugin' pom.xml && mvn checkstyle:check >"$REPORT_DIR/checkstyle.txt" 2>&1 || true
  grep -q 'maven-pmd-plugin' pom.xml && mvn pmd:check >"$REPORT_DIR/maven-pmd.txt" 2>&1 || true
  grep -q 'spotbugs-maven-plugin' pom.xml && mvn spotbugs:check >"$REPORT_DIR/spotbugs.txt" 2>&1 || true
fi
has pmd && pmd cpd --minimum-tokens 100 --dir . --format xml >"$REPORT_DIR/java-pmd-cpd.xml" 2>/dev/null || true
has ck && ck . false 0 false "$REPORT_DIR/ck" >/dev/null 2>&1 || true
record java "$([[ $failed == 0 ]] && echo pass || echo fail)"
(( failed == 0 ))
