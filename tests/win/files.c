/* A Windows program that uses files the way ordinary programs do, and then tries to get out of its folder. It says what it did and
   leaves with 7 when everything was as on Windows; else with the line that was not. Without permission it leaves with 5. */
#define __USE_MINGW_ANSI_STDIO 1   /* printf from the compiler, so that this is about files alone */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <errno.h>
#include <direct.h>
#include <windows.h>
#define NEED(x) do { if (!(x)) { printf("line %d: %s, error %lu, errno %d\n", __LINE__, #x, GetLastError(), errno); return 1000 + __LINE__; } } while (0)

static int out_of_reach(const char *p) { FILE *f = fopen(p, "r"); if (f) { fclose(f); printf("got out: %s\n", p); return 0; } return 1; }

int main(void) {
    char b[300]; int n, runs = 0; DWORD got; LARGE_INTEGER at;
    FILE *f = fopen("runs.txt", "r");
    if (!f && GetLastError() == ERROR_ACCESS_DENIED) { printf("no files for me: errno %d\n", errno); return errno == EACCES ? 5 : 6; }
    if (f) { NEED(fgets(b, sizeof b, f)); runs = b[0] - 48; NEED(!fgets(b, sizeof b, f) && feof(f)); NEED(fclose(f) == 0); }
    f = fopen("RUNS.TXT", "w"); NEED(f); NEED(fprintf(f, "%d runs\n", runs + 1) > 0); NEED(fclose(f) == 0);

    /* the C library: text, bytes, places */
    f = fopen("text.txt", "w"); NEED(f); NEED(fputs("one\ntwo\n", f) >= 0); NEED(fputc('3', f) == '3'); NEED(fclose(f) == 0);
    f = fopen("text.txt", "rb"); NEED(f); n = fread(b, 1, sizeof b, f); NEED(n == 11 && !memcmp(b, "one\r\ntwo\r\n3", 11)); NEED(fclose(f) == 0);
    f = fopen("text.txt", "a+"); NEED(f); NEED(fputs(" end\n", f) >= 0); rewind(f); NEED(fgets(b, sizeof b, f) && !strcmp(b, "one\n"));
    NEED(fgetc(f) == 't' && ungetc('T', f) == 'T' && fgetc(f) == 'T'); NEED(fseek(f, -6, SEEK_END) == 0 && fgetc(f) == ' '); NEED(fclose(f) == 0);
    f = fopen("nums.bin", "wb+"); NEED(f);
    for (n = 0; n < 5000; n++) NEED(fwrite(&n, 4, 1, f) == 1);
    NEED(ftell(f) == 20000); NEED(fseek(f, 4321 * 4, SEEK_SET) == 0); NEED(fread(&n, 4, 1, f) == 1 && n == 4321);
    NEED(fseek(f, 100 * 4, SEEK_SET) == 0); n = -1; NEED(fwrite(&n, 4, 1, f) == 1); NEED(fread(&n, 4, 1, f) == 1 && n == 101); NEED(fclose(f) == 0);

    /* Windows' own functions */
    HANDLE h = CreateFileA("nums.bin", GENERIC_READ, FILE_SHARE_READ, 0, OPEN_EXISTING, 0, 0); NEED(h != INVALID_HANDLE_VALUE);
    NEED(GetFileSize(h, 0) == 20000); NEED(SetFilePointer(h, 400, 0, FILE_BEGIN) == 400);
    NEED(ReadFile(h, &n, 4, &got, 0) && got == 4 && n == -1); NEED(!WriteFile(h, &n, 4, &got, 0) && GetLastError() == 5); NEED(!DeleteFileA("nums.bin")); NEED(CloseHandle(h) && !CloseHandle(h));
    h = CreateFileW(L"C:\\Program\\hole.bin", GENERIC_READ | GENERIC_WRITE, 0, 0, CREATE_NEW, 0, 0); NEED(h != INVALID_HANDLE_VALUE);
    at.QuadPart = 9000; NEED(SetFilePointerEx(h, at, 0, FILE_BEGIN)); NEED(WriteFile(h, "x", 1, &got, 0) && got == 1);
    NEED(SetFilePointer(h, 0, 0, FILE_BEGIN) == 0); NEED(ReadFile(h, b, 300, &got, 0) && got == 300); for (n = 0; n < 300; n++) NEED(b[n] == 0);
    NEED(SetFilePointer(h, 5, 0, FILE_BEGIN) == 5 && SetEndOfFile(h) && GetFileSize(h, 0) == 5); NEED(CloseHandle(h));
    NEED(CreateFileA("hole.bin", GENERIC_WRITE, 0, 0, CREATE_NEW, 0, 0) == INVALID_HANDLE_VALUE && GetLastError() == ERROR_FILE_EXISTS);

    /* folders and names */
    NEED(CreateDirectoryA("Saves", 0)); NEED(!CreateDirectoryA("saves", 0) && GetLastError() == ERROR_ALREADY_EXISTS);
    NEED(rename("hole.bin", "Saves/slot 1.sav") == 0); NEED(GetFileAttributesA("saves\\SLOT 1.SAV") == FILE_ATTRIBUTE_ARCHIVE); NEED(GetFileAttributesA("Saves") == FILE_ATTRIBUTE_DIRECTORY);
    WIN32_FIND_DATAA d; int files = 0, dirs = 0; h = FindFirstFileA("*.*", &d); NEED(h != INVALID_HANDLE_VALUE);
    do { if (d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) dirs++; else files++; } while (FindNextFileA(h, &d)); NEED(GetLastError() == ERROR_NO_MORE_FILES && FindClose(h)); NEED(files == 3 && dirs == 1);
    h = FindFirstFileA("Saves\\s*.sav", &d); NEED(h != INVALID_HANDLE_VALUE && !strcmp(d.cFileName, "slot 1.sav") && d.nFileSizeLow == 5); NEED(FindClose(h));
    NEED(!RemoveDirectoryA("Saves") && GetLastError() == ERROR_DIR_NOT_EMPTY); NEED(remove("Saves\\..\\Saves\\slot 1.sav") == 0); NEED(_rmdir("Saves") == 0);
    NEED(remove("nums.bin") == 0 && remove("text.txt") == 0 && remove("text.txt") == -1 && errno == ENOENT);
    NEED(GetCurrentDirectoryA(sizeof b, b) == 10 && !strcmp(b, "C:\\Program"));

    /* nothing else of the drive can be reached, whatever the path */
    NEED(out_of_reach("..\\permissions.txt") && out_of_reach("../../Documents/Welcome.txt") && out_of_reach("C:\\Windows\\win.ini") && out_of_reach("C:\\permissions.txt"));
    NEED(out_of_reach("\\home\\neo\\Programs\\permissions.txt") && out_of_reach("D:\\x") && out_of_reach("\\\\?\\C:\\Program\\..\\permissions.txt") && out_of_reach("C:\\Program\\x\\..\\..\\permissions.txt"));
    NEED(!fopen("..\\left.txt", "w") && !fopen("a*b", "w") && !fopen("this name is longer than thirty-one letters.txt", "w"));

    /* and it cannot fill the drive: 8 MB is all it gets */
    h = CreateFileA("big.bin", GENERIC_WRITE, 0, 0, CREATE_ALWAYS, 0, 0); NEED(h != INVALID_HANDLE_VALUE); at.QuadPart = 9 << 20;
    NEED(SetFilePointerEx(h, at, 0, FILE_BEGIN)); NEED(!WriteFile(h, "x", 1, &got, 0) && GetLastError() == ERROR_DISK_FULL); CloseHandle(h); NEED(DeleteFileA("big.bin"));
    printf("files: all as on Windows. Run %d\n", runs + 1);
    return 7;
}
