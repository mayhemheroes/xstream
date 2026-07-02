# syntax=docker/dockerfile:1.7
#
# Commit-image Dockerfile — JVM/Jazzer target (Maven + Jazzer). Builds ON TOP of the org
# C/C++ base (ghcr.io/mayhemheroes/base) — clang is needed for the ELF launcher shims —
# adding a pinned JDK + Maven + Jazzer + offline Maven repo under /opt/toolchains, then
# runs the per-repo mayhem/build.sh.

FROM ghcr.io/mayhemheroes/base:20260621

ARG COMMIT
ARG REPO_URL
ARG SOURCE_DATE_EPOCH
ARG SANITIZER_FLAGS

ARG MAVEN_VERSION=3.9.9
ARG JAZZER_VERSION=0.30.0

ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64 \
    PATH=/opt/toolchains/maven/bin:${PATH} \
    MVN=/opt/toolchains/maven/bin/mvn \
    MAVEN_OPTS=-Dmaven.repo.local=/opt/toolchains/maven-repo

USER root
RUN apt-get update && apt-get install -yq --no-install-recommends \
      openjdk-21-jdk-headless fontconfig libharfbuzz0b ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

RUN install -d /opt/toolchains/maven /opt/toolchains/maven-repo /opt/toolchains/jazzer \
 && curl -fsSL "https://archive.apache.org/dist/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz" \
    -o /tmp/maven.tgz \
 && tar -xzf /tmp/maven.tgz -C /opt/toolchains/maven --strip-components=1 \
 && rm -f /tmp/maven.tgz \
 && curl -fsSL "https://github.com/CodeIntelligenceTesting/jazzer/releases/download/v${JAZZER_VERSION}/jazzer-linux-x86-64.tar.gz" \
    -o /tmp/jazzer.tgz \
 && tar -xzf /tmp/jazzer.tgz -C /opt/toolchains/jazzer \
 && rm -f /tmp/jazzer.tgz \
 && chmod -R a+rX /opt/toolchains \
 && chown -R 2000:2000 /opt/toolchains/maven-repo

WORKDIR /mayhem
COPY --chown=2000:2000 . /mayhem

# Prefetch Maven dependencies (networked install step; build.sh stays offline).
RUN cd /mayhem \
 && /opt/toolchains/maven/bin/mvn -B -Dmaven.repo.local=/opt/toolchains/maven-repo \
      -pl xstream -am dependency:go-offline -DskipTests -Dmaven.javadoc.skip=true \
 && /opt/toolchains/maven/bin/mvn -B -Dmaven.repo.local=/opt/toolchains/maven-repo \
      -pl xstream package -DskipTests -Dmaven.javadoc.skip=true \
      org.apache.maven.plugins:maven-shade-plugin:3.2.4:shade \
 && /opt/toolchains/maven/bin/mvn -B -Dmaven.repo.local=/opt/toolchains/maven-repo \
      -pl xstream -am test-compile -DskipTests -Dmaven.javadoc.skip=true \
 && /opt/toolchains/maven/bin/mvn -B -Dmaven.repo.local=/opt/toolchains/maven-repo \
      -pl xstream -am dependency:resolve-plugins \
 && /opt/toolchains/maven/bin/mvn -B -Dmaven.repo.local=/opt/toolchains/maven-repo \
      dependency:get -Dartifact=org.apache.maven.surefire:surefire-junit3:3.5.5 \
 && chown -R 2000:2000 /opt/toolchains/maven-repo /mayhem

USER mayhem

RUN bash mayhem/build.sh

RUN bash mayhem/test.sh

LABEL org.opencontainers.image.source="${REPO_URL}" \
      org.opencontainers.image.revision="${COMMIT}" \
      rlenv.tier="commit" \
      rlenv.source_date_epoch="${SOURCE_DATE_EPOCH}" \
      rlenv.user="mayhem"

USER mayhem
WORKDIR /mayhem
