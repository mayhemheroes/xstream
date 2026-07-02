#!/usr/bin/env bash
#
# xstream/mayhem/build.sh — build the shaded xstream.jar, compile the Jazzer harness, and link
# ELF launcher shims for the libFuzzer target and the standalone reproducer.
#
# Runs inside the commit image (mayhem/Dockerfile) as `mayhem` in /mayhem. Java/Maven deps and
# Jazzer are installed under /opt/toolchains by the Dockerfile (networked, root). This script only
# uses the offline Maven repo cache and local toolchains — idempotent and air-gapped at PATCH tier.
set -euo pipefail

[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${CC:=clang}"
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-gdwarf-3}"
: "${MAYHEM_JOBS:=$(nproc)}"
export CC SANITIZER_FLAGS DEBUG_FLAGS MAYHEM_JOBS

SRC="${SRC:-/mayhem}"
OUT="${SRC}/mayhem-out"
JAZZER_HOME="/opt/toolchains/jazzer"
MVN="/opt/toolchains/maven/bin/mvn"
MAVEN_REPO="/opt/toolchains/maven-repo"
JAZZER_JAR="${JAZZER_HOME}/jazzer_standalone.jar"

cd "$SRC"
mkdir -p "$OUT"

echo "SANITIZER_FLAGS=${SANITIZER_FLAGS} (JVM fuzzing via Jazzer agent; not applied to Java bytecode)"
echo "DEBUG_FLAGS=$DEBUG_FLAGS"

echo "=== building shaded xstream.jar (offline Maven) ==="
MAVEN_ARGS="-o -B -DskipTests -Dmaven.javadoc.skip=true"
"$MVN" -Dmaven.repo.local="$MAVEN_REPO" -pl xstream package \
  org.apache.maven.plugins:maven-shade-plugin:3.2.4:shade $MAVEN_ARGS
CURRENT_VERSION=$("$MVN" -Dmaven.repo.local="$MAVEN_REPO" \
  org.apache.maven.plugins:maven-help-plugin:3.2.0:evaluate \
  -Dexpression=project.version -q -DforceStdout)
cp "xstream/target/xstream-${CURRENT_VERSION}.jar" "$OUT/xstream.jar"

echo "=== compiling XmlFuzzer harness ==="
javac -d "$OUT" -cp "${JAZZER_JAR}:${OUT}/xstream.jar" mayhem/XmlFuzzer.java
cp "${JAZZER_JAR}" "$OUT/jazzer_standalone.jar"

echo "=== mvn test-compile (oracle inputs for test.sh) ==="
"$MVN" -Dmaven.repo.local="$MAVEN_REPO" -pl xstream -am test-compile \
  -B -DskipTests -Dmaven.javadoc.skip=true $MAVEN_ARGS

build_launcher() {
  local out="$1" standalone="$2"
  local fuzz_cp="${OUT}/xstream.jar:${OUT}:${JAZZER_JAR}"
  echo "--- linking /mayhem/$out (standalone=$standalone) ---"
  "$CC" $DEBUG_FLAGS -O1 \
    -DJAZZER_BIN="\"${JAZZER_HOME}/jazzer\"" \
    -DFUZZ_CP="\"${fuzz_cp}\"" \
    -DFUZZ_TARGET="\"XmlFuzzer\"" \
    -DJVM_LIB_PATH="\"/usr/lib/jvm/java-21-openjdk-amd64/lib/server\"" \
    -DSTANDALONE_MODE="$standalone" \
    -o "/mayhem/$out" mayhem/jazzer_launcher.c
  chmod +x "/mayhem/$out"
}

build_launcher XmlFuzzer 0
build_launcher XmlFuzzer-standalone 1

# OSS-Fuzz / archive parity aliases (same harness, alternate $OUT names from the old integration).
cp /mayhem/XmlFuzzer /mayhem/jazzer_driver
cp /mayhem/XmlFuzzer /mayhem/xstream.jar

echo "--- linking /mayhem/xstream-tests (Maven test oracle launcher) ---"
"$CC" $DEBUG_FLAGS -O1 -o /mayhem/xstream-tests mayhem/run_tests.c
chmod +x /mayhem/xstream-tests

echo "build.sh complete:"
ls -la /mayhem/XmlFuzzer /mayhem/XmlFuzzer-standalone /mayhem/xstream-tests "$OUT/xstream.jar"
