/* tests/win/hello.c: the first Windows program NeOS runs in its sealed box (docs/WINAPPS.md, W.4). No C library: it asks
   Windows itself for the console, writes a line, counts with a loop the compiler cannot remove, and leaves with status 7.
   The line is reached through a table of addresses, so the program has to be moved properly (relocations) to work at all,
   and it names one function (Beep) that it never calls and the box does not have: naming is not calling.
   Built by tests/win/build.sh; hello.exe is kept beside it, so the tests need no Windows compiler. */
#include <windows.h>
static volatile int seed = 3;
static const char *volatile words[2] = { "Hello from a Windows program. ", "fib(20) = " };
static int fib(int n) { return n < 2 ? n : fib(n - 1) + fib(n - 2); }
void start(void) {
    char line[80];
    int n = 0, v = fib(17 + seed);
    for (int w = 0; w < 2; w++) {
        const char *s = words[w];
        int m = lstrlenA(s);
        for (int i = 0; i < m; i++) line[n++] = s[i];
    }
    char d[12]; int k = 0;
    do { d[k++] = '0' + v % 10; v /= 10; } while (v);
    while (k) line[n++] = d[--k];
    line[n++] = '\r'; line[n++] = '\n';
    DWORD wrote = 0;
    WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), line, n, &wrote, 0);
    if (seed == 99) Beep(440, 100);
    ExitProcess(wrote == (DWORD)n ? 7 : 1);
}
