#!/usr/bin/env bash
#
# run_tests.sh — RUN xstream's Maven Surefire suite and print a parseable summary.
# Invoked via /mayhem/xstream-tests (ELF launcher), not directly.
set -euo pipefail

SRC="${SRC:-/mayhem}"
MVN="/opt/toolchains/maven/bin/mvn"
MAVEN_REPO="/opt/toolchains/maven-repo"

cd "$SRC"
echo "=== mvn surefire (xstream acceptance tests) ==="
out=$("$MVN" -o -B -Dmaven.repo.local="$MAVEN_REPO" -pl xstream test \
  -Dmaven.javadoc.skip=true 2>&1) || true
echo "$out"

line=$(printf '%s\n' "$out" | sed -n 's/.*Tests run: \([0-9][0-9]*\), Failures: \([0-9][0-9]*\), Errors: \([0-9][0-9]*\), Skipped: \([0-9][0-9]*\).*/\1 failures=\2 errors=\3 skipped=\4/p' | tail -1)

if [ -z "$line" ]; then
  echo "no Surefire summary line found" >&2
  exit 1
fi

TESTS=$(echo "$line" | awk '{print $1}')
FAILURES=$(echo "$line" | sed -n 's/.*failures=\([0-9][0-9]*\).*/\1/p')
ERRORS=$(echo "$line" | sed -n 's/.*errors=\([0-9][0-9]*\).*/\1/p')
SKIPPED=$(echo "$line" | sed -n 's/.*skipped=\([0-9][0-9]*\).*/\1/p')
: "${TESTS:=0}" "${FAILURES:=0}" "${ERRORS:=0}" "${SKIPPED:=0}"

FAILED=$(( FAILURES + ERRORS ))
PASSED=$(( TESTS - FAILED - SKIPPED ))
[ "$PASSED" -lt 0 ] && PASSED=0

echo "RUNTESTS tests=$TESTS passed=$PASSED failed=$FAILED skipped=$SKIPPED"
[ "$FAILED" -eq 0 ] && [ "$TESTS" -gt 0 ]
