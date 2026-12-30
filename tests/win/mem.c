/* tests/win/mem.c: a Windows program that asks for memory and gives it back, the way a C library does underneath
   (docs/WINAPPS.md, W.5), and asks who it is and what time it is. Exit status 7 when every answer was as on Windows,
   else the number of the first that was not. Built by tests/win/build.sh. */
#include <windows.h>
void start(void) {
    HANDLE h = GetProcessHeap();
    unsigned char *p = HeapAlloc(h, HEAP_ZERO_MEMORY, 1000), *q = HeapAlloc(h, 0, 5000);
    if (!p || !q || ((ULONG_PTR)p & 15) || ((ULONG_PTR)q & 15)) ExitProcess(10);
    if (q < p + 1000 && p < q + 5000) ExitProcess(11);
    for (int i = 0; i < 1000; i++) { if (p[i]) ExitProcess(12); p[i] = (unsigned char)(i * 7); }
    if (HeapSize(h, 0, p) != 1000) ExitProcess(13);
    p = HeapReAlloc(h, HEAP_ZERO_MEMORY, p, 3000);
    if (!p) ExitProcess(14);
    for (int i = 0; i < 3000; i++) if (p[i] != (i < 1000 ? (unsigned char)(i * 7) : 0)) ExitProcess(15);
    /* what is given back is used again: 2,000 blocks of 64 KiB one after the other need no more than one */
    for (int i = 0; i < 2000; i++) {
        unsigned char *t = HeapAlloc(h, 0, 65536);
        if (!t) ExitProcess(16);
        t[0] = 1; t[65535] = 2;
        if (!HeapFree(h, 0, t)) ExitProcess(17);
    }
    if (HeapAlloc(h, 0, (SIZE_T)1 << 40)) ExitProcess(18);
    if (HeapFree(h, 0, p + 16)) ExitProcess(19);            /* not the start of a block */
    unsigned char *v = VirtualAlloc(0, 3 << 20, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
    if (!v || ((ULONG_PTR)v & 4095)) ExitProcess(20);
    if (v[0] || v[(3 << 20) - 1]) ExitProcess(21);
    v[(3 << 20) - 1] = 9;
    if (!VirtualFree(v, 0, MEM_RELEASE)) ExitProcess(22);
    if (!HeapFree(h, 0, p) || !HeapFree(h, 0, q)) ExitProcess(23);
    SetLastError(1234);
    if (GetLastError() != 1234) ExitProcess(24);
    if (GetCommandLineA()[0] != 'p' || GetCommandLineW()[10] != 'e') ExitProcess(25);
    unsigned char *me = (unsigned char *)GetModuleHandleA(0);
    if (!me || me[0] != 'M' || me[1] != 'Z') ExitProcess(26);
    if (GetModuleHandleA("user32.dll") || GetLastError() != 126) ExitProcess(27);
    if (GetCurrentProcessId() == 0 || GetCurrentThreadId() == 0) ExitProcess(28);
    DWORD t0 = GetTickCount();
    Sleep(50);
    DWORD t1 = GetTickCount();
    if (t1 - t0 < 40 || t1 - t0 > 2000) ExitProcess(29);
    LARGE_INTEGER f, c;
    if (!QueryPerformanceFrequency(&f) || !QueryPerformanceCounter(&c) || f.QuadPart <= 0) ExitProcess(30);
    ExitProcess(7);
}
