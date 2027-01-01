/* What is typed and how it is read, as the box answers it (box/win_in.p). The arguments and lines are those tests/test_box.py types.
   Leaves with 6, or says the first that was wrong. */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <io.h>
#include <stdint.h>
#define NEED(x) do { if (!(x)) { printf("line %d: %s\n", __LINE__, #x); exit(1); } } while (0)
static uint64_t bits(double d) { uint64_t u; memcpy(&u, &d, 8); return u; }
static uint32_t bitf(float d) { uint32_t u; memcpy(&u, &d, 4); return u; }
static DWORD WINAPI tick(void *p) { for (;;) { Sleep(20); InterlockedIncrement((LONG *)p); } }
int main(int argc, char **argv) {
    char s[200], u[40], w[40]; int a, b, c; long long l; double d; float f; short h; volatile LONG n = 0; DWORD r;
    /* arguments: one  "two words"  a\"b  c:\d\  */
    NEED(argc == 5); NEED(!strcmp(argv[1], "one")); NEED(!strcmp(argv[2], "two words")); NEED(!strcmp(argv[3], "a\"b")); NEED(!strcmp(argv[4], "c:\\d\\"));
    NEED(strstr(GetCommandLineA(), " one \"two words\" "));

    NEED(sscanf("12 -7 0x1f 017 ff", "%d %d %i %i %x", &a, &b, &c, (int *)s, (int *)u) == 5 && a == 12 && b == -7 && c == 31 && *(int *)s == 15 && *(int *)u == 255);
    NEED(sscanf("9000000000,77", "%I64d,%hd", &l, &h) == 2 && l == 9000000000LL && h == 77);
    NEED(sscanf("key = some value", "%39[a-z] = %39[^\n]", u, w) == 2 && !strcmp(u, "key") && !strcmp(w, "some value"));
    NEED(sscanf("abc123", "%3s%*1d%d%n", u, &a, &b) == 2 && !strcmp(u, "abc") && a == 23 && b == 6);
    NEED(sscanf("x", "%d", &a) == 0); NEED(sscanf("", "%d", &a) == EOF); NEED(sscanf("5%", "%d%%%n", &a, &b) == 1 && b == 2);
    NEED(sscanf("3.25 -1e3 .5", "%lf %f %lf", &d, &f, (double *)s) == 3 && d == 3.25 && f == -1000 && *(double *)s == 0.5);
    NEED(atof("  2.5abc") == 2.5 && atof("nothing") == 0); NEED(bits(atof("-0")) == bits(-0.0));
    /* numbers with a point, to the last bit: hard ones, then random ones written out and read back */
    static const char *hard[] = {"0.1", "1e23", "8.5e22", "9007199254740993", "9007199254740992.99999", "2.2250738585072011e-308", "2.2250738585072014e-308", "4.9e-324", "2.4703282292062327e-324",
        "2.4703282292062328e-324", "1.7976931348623157e308", "1.7976931348623159e308", "1e-400", "123456789012345678901234567890e-30", "0.000000000000000000000000000001", "1.00000005960464477539062500000001"};
    static const uint64_t want[] = {0x3fb999999999999a, 0x44b52d02c7e14af6, 0x44b1ffdbf6b2b2eb, 0x4340000000000000, 0x4340000000000000, 0xfffffffffffff, 0x10000000000000, 1, 0, 1, 0x7fefffffffffffff, 0x7ff0000000000000, 0,
        0x3fbf9add3746f65f, 0x39b4484bfeebc2a0, 0x3ff0000010000000};
    for (int i = 0; i < 16; i++) { d = atof(hard[i]); if (bits(d) != want[i]) { printf("%s: %llx not %llx\n", hard[i], bits(d), want[i]); return 2; } }
    sscanf(hard[15], "%f", &f); NEED(bitf(f) == 0x3f800001); sscanf("1.000000059604644775390625", "%f", &f); NEED(bitf(f) == 0x3f800000); sscanf("1e-45", "%f", &f); NEED(bitf(f) == 1);
    uint64_t x = 88172645463325252ull;
    for (int i = 0; i < 400; i++) {
        x ^= x << 13; x ^= x >> 7; x ^= x << 17; uint64_t y = x; if ((y >> 52 & 2047) == 2047) continue; memcpy(&d, &y, 8);
        sprintf(s, "%.17g", d); if (bits(atof(s)) != y) { printf("%s: %llx not %llx\n", s, bits(atof(s)), y); return 3; }
        uint32_t z = (uint32_t)(x >> 32); if ((z >> 23 & 255) == 255) continue; memcpy(&f, &z, 4); float g; sprintf(s, "%.9g", f); sscanf(s, "%f", &g); if (bitf(g) != z) { printf("%s: %x not %x\n", s, bitf(g), z); return 4; }
    }
    puts("numbers are right");

    NEED(_isatty(0) && _fileno(stdin) == 0 && _fileno(stdout) == 1); NEED(GetConsoleMode(GetStdHandle(STD_INPUT_HANDLE), &r) && r == 7);
    CreateThread(0, 0, tick, (void *)&n, 0, 0);
    printf("Two numbers? "); NEED(scanf("%d %lf", &a, &d) == 2); NEED(a == 6 && d == 7.5);
    NEED(n > 3);        /* another thread goes on while this one waits for the person */
    printf("%d times %g is %g\n", a, d, a * d);
    NEED(getchar() == '\n'); printf("Your name? "); NEED(fgets(s, sizeof s, stdin)); NEED(!strcmp(s, "Ada Lovelace\n"));
    printf("Hello, %s", s); c = getchar(); NEED(c == 'x'); ungetc(c, stdin); NEED(getchar() == 'x' && getchar() == '\n');
    NEED(ReadFile(GetStdHandle(STD_INPUT_HANDLE), s, 100, &r, 0) && r == 5 && !memcmp(s, "raw\r\n", 5));
    WCHAR wt[40]; NEED(ReadConsoleW(GetStdHandle(STD_INPUT_HANDLE), wt, 40, &r, 0) && r == 6 && wt[3] == 'e');
    NEED(WriteConsoleW(GetStdHandle(STD_OUTPUT_HANDLE), L"wide letters\n", 13, &r, 0) && r == 13);
    NEED(!feof(stdin)); NEED(fgets(s, sizeof s, stdin) == 0); NEED(feof(stdin)); NEED(scanf("%d", &a) == EOF);
    puts("and the input is over"); return 6;
}
