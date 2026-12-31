/* tests/win/lost.c: a Windows program that calls a part of Windows the box does not have yet (docs/WINAPPS.md, W.4).
   The box says which one and closes the program; it does not guess an answer. Built by tests/win/build.sh. */
#include <windows.h>
void start(void) {
    Beep(440, 100);
    ExitProcess(5);
}
