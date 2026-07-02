/* test_launcher.c — ELF shim that exec()s the Maven test runner script.
 * Used so verify-repo's sabotage LD_PRELOAD can neuter /mayhem/xstream-tests
 * without sparing the test oracle (system bash is spared, this ELF is not).
 */
#include <stdlib.h>
#include <unistd.h>

#ifndef TEST_SCRIPT
#define TEST_SCRIPT "/mayhem/mayhem/run_tests.sh"
#endif

int main(int argc, char **argv) {
  char **nv = (char **)malloc((size_t)(argc + 3) * sizeof(char *));
  if (!nv) return 1;
  nv[0] = (char *)"bash";
  nv[1] = (char *)TEST_SCRIPT;
  for (int i = 1; i < argc; i++) nv[i + 1] = argv[i];
  nv[argc + 1] = NULL;
  execvp("bash", nv);
  return 127;
}
