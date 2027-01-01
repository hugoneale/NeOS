/* A Windows program that tries to fill the drive: with bytes, then with files. The test gives it a folder that is nearly full already:
   7.5 MB in the file 0, and 190 files in the folder s (tests/test_box.py), because the test's machine is slow. It leaves with 7 when it
   was stopped at 8 MB and at 200 files and folders. */
#include <stdio.h>
#include <string.h>
#include <windows.h>
static char b[32768];
int main(void) {
    char name[32]; DWORD got; int i, kb = 0, n = 0, full = 0;
    memset(b, 'x', sizeof b);
    HANDLE h = CreateFileA("1", GENERIC_WRITE, 0, 0, CREATE_ALWAYS, 0, 0);
    if (h == INVALID_HANDLE_VALUE) return 1;
    for (i = 0; i < 200 && !full; i++) if (WriteFile(h, b, sizeof b, &got, 0)) kb += sizeof b / 1024; else full = GetLastError();
    CloseHandle(h); DeleteFileA("1");
    printf("stopped after %d KB more, error %d\n", kb, full);
    if (full != ERROR_DISK_FULL || kb != 512) return 2;
    for (; n < 300; n++) {
        name[0] = 'a' + n / 26; name[1] = 'a' + n % 26; name[2] = 0;
        h = CreateFileA(name, GENERIC_WRITE, 0, 0, CREATE_NEW, 0, 0);
        if (h == INVALID_HANDLE_VALUE) break;
        CloseHandle(h);
    }
    full = GetLastError();
    printf("stopped after %d files more, error %d\n", n, full);
    for (i = 0; i < n; i++) { name[0] = 'a' + i / 26; name[1] = 'a' + i % 26; if (!DeleteFileA(name)) return 3; }
    return n == 8 && full == ERROR_DISK_FULL ? 7 : 4;
}
