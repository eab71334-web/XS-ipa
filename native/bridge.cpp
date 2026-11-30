// Thin C-linkage wrapper around zsign's main() (renamed to zsign_main via -Dmain=zsign_main).
#include <unistd.h>
#include <getopt.h>

extern int zsign_main(int argc, char **argv);

extern "C" int zsign_run(int argc, char **argv) {
    // getopt keeps global state; reset it so the function can be called repeatedly.
    optreset = 1;
    optind = 1;
    return zsign_main(argc, argv);
}
