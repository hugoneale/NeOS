/* tests/win/teb.c: a Windows program that looks at what Windows hands every program without being asked
   (docs/WINAPPS.md, W.5): the thread block behind GS, which names itself, the ends of the stack and the process block,
   and the process block, which says where the program stands. The C library of every real program starts with these.
   Exit status 7 when all is as on Windows, else the number of what was wrong. Built by tests/win/build.sh. */
#include <windows.h>
void start(void) {
    unsigned long long *teb = (unsigned long long *)__readgsqword(0x30);
    unsigned long long here = (unsigned long long)&teb;
    int r = 7;
    if (__readgsqword(0x30) != (unsigned long long)teb || teb[6] != (unsigned long long)teb) r = 1;
    else if (!(teb[2] < here && here < teb[1])) r = 2;                 /* stack limit < here < stack base */
    else {
        unsigned long long *peb = (unsigned long long *)teb[12];
        unsigned char *image = (unsigned char *)peb[2];
        if (image[0] != 'M' || image[1] != 'Z') r = 3;
        else if ((unsigned long long)start < (unsigned long long)image) r = 4;
    }
    ExitProcess(r);
}
