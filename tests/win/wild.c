/* tests/win/wild.c: a Windows program that goes wrong on purpose (docs/WINAPPS.md, W.4). It writes a line, then writes
   through an address that holds nothing. Only the program may end: the box reports it, and NeOS carries on.
   Built by tests/win/build.sh. */
#include <windows.h>
static volatile long long where = 8;
void start(void) {
    DWORD wrote;
    WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), "about to go wrong\r\n", 19, &wrote, 0);
    *(volatile int *)where = 1;
    ExitProcess(5);
}
