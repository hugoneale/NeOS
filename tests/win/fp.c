/* tests/win/fp.c: a Windows program that counts in the floating-point registers for a few million steps and then
   checks its own answer (docs/WINAPPS.md, W.5). Two of these at once only both come out right if NeOS keeps each program's
   registers apart from the other's. The expected bits were worked out in Python with the same IEEE arithmetic.
   Built by tests/win/build.sh, with SSE2 as every 64-bit Windows program has it. */
#include <windows.h>
static volatile double seed = 1.0;
void start(void) {
    double a = seed, b = 0.5 * seed;
    for (long long i = 0; i < 4000000; i++) { a = a * 1.0000001 + b; b = b * 0.9999999 + 0.25; }
    union { double d; unsigned long long u; } r;
    r.d = a;
    ExitProcess(r.u == 0x427d7e7569c92d5full ? 7 : 1);
}
