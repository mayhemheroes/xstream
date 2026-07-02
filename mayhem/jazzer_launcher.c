/* jazzer_launcher.c — ELF wrapper around the Jazzer native driver (XmlFuzzer). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#ifndef JAZZER_BIN
#define JAZZER_BIN "/opt/toolchains/jazzer/jazzer"
#endif

#ifndef FUZZ_CP
#define FUZZ_CP "/mayhem/mayhem-out/xstream.jar:/mayhem/mayhem-out:/opt/toolchains/jazzer/jazzer_standalone.jar"
#endif

#ifndef FUZZ_TARGET
#define FUZZ_TARGET "XmlFuzzer"
#endif

#ifndef JVM_LIB_PATH
#define JVM_LIB_PATH "/usr/lib/jvm/java-21-openjdk-amd64/lib/server"
#endif

#ifndef STANDALONE_MODE
#define STANDALONE_MODE 0
#endif

static void set_ld_library_path(void) {
    const char *cur = getenv("LD_LIBRARY_PATH");
    char buf[4096];
    if (cur && *cur) {
        snprintf(buf, sizeof(buf), "%s:%s", JVM_LIB_PATH, cur);
    } else {
        snprintf(buf, sizeof(buf), "%s", JVM_LIB_PATH);
    }
    setenv("LD_LIBRARY_PATH", buf, 1);
}

int main(int argc, char **argv) {
    set_ld_library_path();

    char **a = (char **)calloc((size_t)argc + 8, sizeof(char *));
    if (!a) {
        perror("calloc");
        return 1;
    }
    int n = 0;
    a[n++] = (char *)JAZZER_BIN;
    a[n++] = (char *)"--cp=" FUZZ_CP;
    a[n++] = (char *)"--target_class=" FUZZ_TARGET;
    a[n++] = (char *)"--jvm_args=-Xmx2048m:-Xss1024k";
#if STANDALONE_MODE
    a[n++] = (char *)"-runs=1";
#endif
    for (int i = 1; i < argc; i++) {
        a[n++] = argv[i];
    }
    a[n] = NULL;
    execv(JAZZER_BIN, a);
    perror("execv " JAZZER_BIN);
    return 127;
}
