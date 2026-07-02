#!/usr/bin/env bash
#
# xstream/mayhem/test.sh — RUN xstream's Maven Surefire suite and emit a CTRF summary.
# exit 0 iff no test failed.
#
# PATCH-grade behavioral oracle: xstream's acceptance tests assert exact XML
# serialization/deserialization behaviour. A no-op / exit(0) patch cannot pass.
#
# The suite runs through /mayhem/xstream-tests (ELF launcher exec()s run_tests.sh)
# so verify-repo's sabotage LD_PRELOAD can neuter the launcher without sparing bash.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

SRC="${SRC:-/mayhem}"
cd "$SRC"

emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

if [ ! -x /mayhem/xstream-tests ]; then
  echo "FATAL: /mayhem/xstream-tests launcher missing — run mayhem/build.sh first" >&2
  emit_ctrf "maven-surefire" 0 1 0
  exit 2
fi

echo "=== running Maven Surefire via /mayhem/xstream-tests ==="
out="$(/mayhem/xstream-tests 2>&1)"; rc=$?
echo "$out"

line="$(printf '%s\n' "$out" | sed -n 's/^RUNTESTS //p' | head -1)"
if [ -z "$line" ]; then
  echo "no RUNTESTS summary line from the test runner (rc=$rc)" >&2
  emit_ctrf "maven-surefire" 0 1 0
  exit 1
fi

TESTS=$(echo "$line"   | sed -n 's/.*tests=\([0-9][0-9]*\).*/\1/p')
PASSED=$(echo "$line"  | sed -n 's/.*passed=\([0-9][0-9]*\).*/\1/p')
FAILED=$(echo "$line"  | sed -n 's/.*failed=\([0-9][0-9]*\).*/\1/p')
SKIPPED=$(echo "$line" | sed -n 's/.*skipped=\([0-9][0-9]*\).*/\1/p')
: "${TESTS:=0}" "${PASSED:=0}" "${FAILED:=0}" "${SKIPPED:=0}"

if [ "$TESTS" -eq 0 ]; then
  echo "test runner reported 0 tests collected" >&2
  emit_ctrf "maven-surefire" 0 1 0
  exit 1
fi

emit_ctrf "maven-surefire" "$PASSED" "$FAILED" "$SKIPPED"
