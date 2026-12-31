/* The printf family, reading numbers and the string functions of the C library, as the box answers them (box/win_text.p), each against
   what Windows' msvcrt.dll gives. Numbers with a point are also compared with the compiler's own printf, which runs as part of this
   program, over some thousand values and formats. Leaves with 7, or says the first that was wrong. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <errno.h>
#include <stdarg.h>
extern int __cdecl __mingw_sprintf(char *, const char *, ...);
static char b[1500], w[1500];
static int n, bad;
#define IS(want, ...) do { n = sprintf(b, __VA_ARGS__); if (strcmp(b, want) || n != (int)strlen(want)) { printf("line %d: [%s] not [%s]\n", __LINE__, b, want); return 1; } } while (0)
#define NEED(x) do { if (!(x)) { printf("line %d: %s\n", __LINE__, #x); return 1; } } while (0)
static int va(char *t, size_t z, const char *f, ...) { va_list a; va_start(a, f); int r = _vsnprintf(t, z, f, a); va_end(a); return r; }
static int cmp(const void *a, const void *b_) { return *(const int *)a - *(const int *)b_; }

/* the box has three digits in an exponent, as msvcrt.dll: take the first away when it is 0 and there are three */
static void two(char *s) { char *e = strchr(s, 'e'); if (e && strlen(e) == 5 && e[2] == '0') memmove(e + 2, e + 3, 3); }
static void one(double v) {
    static const char *f[] = {"%f", "%.0f", "%.3f", "%.15f", "%e", "%.0e", "%.16e", "%g", "%.1g", "%.17g", "%#g", "%+.10g", "%.40f"};
    for (int i = 0; i < 13 && !bad; i++) {
        sprintf(b, f[i], v); __mingw_sprintf(w, f[i], v); two(b);
        if (strcmp(b, w)) { bad = 1; printf("%s of %s: [%s] not [%s]\n", f[i], (__mingw_sprintf(w + 700, "%.17g", v), w + 700), b, w); }
    }
}

int main(void) {
    IS("42 -7 4294967289 ff FF 0xff 017", "%d %i %u %x %X %#x %#o", 42, -7, -7, 255, 255, 255, 15);
    IS("[   42][42   ][00042][  042][+42][ 42]", "[%5d][%-5d][%05d][%5.3d][%+d][% d]", 42, 42, 42, 42, 42, 42);
    IS("[-0042][    7][7    ][]", "[%05d][%*d][%-*d][%.0d]", -42, 5, 7, 5, 7, 0);
    IS("-9223372036854775808 18446744073709551615 123456789012 1", "%I64d %llu %I64u %I32d", -9223372036854775807LL - 1, ~0ULL, 123456789012ULL, 0x100000001LL);
    IS("-1 65535 -1 255 5", "%hd %hu %hhd %hhu %ld", 65535, 65535, 255, 255, 0x700000005LL);
    IS("[abc][  abc][abc  ][ab][(null)][wide]", "[%s][%5s][%-5s][%.2s][%s][%ls]", "abc", "abc", "abc", "abc", (char *)0, L"wide");
    IS("x% 00000000DEADBEEF [  c]", "%c%% %p [%3c]", 'x', (void *)0xdeadbeefULL, 'c');
    IS("3.141590 3.1 3 1.234568e+004 1.5E-007 0.0001 1e-005 100000 1e+006", "%f %.1f %.0f %e %.1E %g %g %g %g", 3.14159, 3.14159, 3.14159, 12345.678, 1.5e-7, 0.0001, 0.00001, 100000.0, 1e6);
    IS("[   -1.50][-1.50   ][-0001.50][0][-0.0][2 4 4]", "[%8.2f][%-8.2f][%08.2f][%g][%.1f][%.0f %.0f %.0f]", -1.5, -1.5, -1.5, 0.0, -0.0, 2.5, 3.5, 4.5);
    double inf = 1e308 * 10; IS("1.#INF00 -1.#INF", "%f %g", inf, -inf);

    /* all kinds of numbers with a point */
    double v = 1; unsigned long long bits = 0x9e3779b97f4a7c15ULL;
    static const double edge[] = {0, 0.5, 1.5, 0.1, 9.5, 99.5, 999999.5, 0.00001, 0.00009999995, 123456789, 4503599627370497.5, 1e15, 1e22, 1e23, 1.7976931348623157e308, 2.2250738585072014e-308, 4.9406564584124654e-324};
    for (int i = 0; i < (int)(sizeof edge / sizeof *edge) && !bad; i++) { one(edge[i]); one(-edge[i]); }
    for (int i = 0; i < 60 && !bad; i++) { bits = bits * 6364136223846793005ULL + 1442695040888963407ULL; memcpy(&v, &bits, 8); if (v == v && v - v == 0) one(v); one((double)(long long)bits / 1048576.0); one((bits >> 40) / 1000.0); }
    if (bad) return 2;

    NEED(_snprintf(b, 4, "%s", "abc") == 3 && !strcmp(b, "abc")); memset(b, '#', 9); NEED(_snprintf(b, 3, "%s", "abc") == 3 && b[3] == '#'); NEED(_snprintf(b, 2, "abc") == -1 && b[1] == 'b' && b[2] == 'c');
    NEED(va(b, sizeof b, "%d %s %.2f", 1, "two", 3.0) == 10 && !strcmp(b, "1 two 3.00"));
    NEED(atoi("  -123x") == -123 && atoi("") == 0 && _atoi64("9000000000") == 9000000000LL && atol("+5") == 5);
    char *e; NEED(strtol("0x1fz", &e, 0) == 31 && *e == 'z'); NEED(strtol("077", 0, 0) == 63 && strtol("zz", 0, 36) == 1295); NEED(strtoul("4294967295", 0, 10) == 4294967295UL);
    errno = 0; NEED(strtol("2147483648", 0, 10) == 2147483647 && errno == ERANGE); NEED(strtol("-99999999999", 0, 10) == -2147483647 - 1); NEED(strtol("none", &e, 10) == 0 && *e == 'n');

    strcpy(b, "one"); strcat(b, " two"); strncat(b, " three", 3); NEED(!strcmp(b, "one two th")); memset(w, 1, 9); strncpy(w, "ab", 5); NEED(!memcmp(w, "ab\0\0\0\1", 6));
    NEED(strchr(b, 't') == b + 4 && strrchr(b, 't') == b + 8 && !strchr(b, 'x') && strchr(b, 0) == b + 10 && strstr(b, "two") == b + 4 && !strstr(b, "twx") && memchr(b, 'w', 6) == b + 5);
    e = _strdup(b); NEED(e && e != b && !strcmp(e, b)); free(e); NEED(!_stricmp("HeLLo", "hEllO") && _stricmp("a", "B") < 0 && !_strnicmp("ABc", "abd", 2));
    int s[200]; srand(5); for (n = 0; n < 200; n++) s[n] = rand() % 1000; qsort(s, 200, sizeof *s, cmp); for (n = 1; n < 200; n++) NEED(s[n - 1] <= s[n]); srand(1); NEED(rand() == 41 && rand() == 18467 && rand() == 6334);
    int (*volatile f[])(int) = {isalpha, isdigit, isspace, isupper, islower, isxdigit, ispunct, isalnum}; int k[8] = {0}; for (n = 0; n < 128; n++) for (int i = 0; i < 8; i++) k[i] += !!f[i](n);
    NEED(k[0] == 52 && k[1] == 10 && k[2] == 6 && k[3] == 26 && k[4] == 26 && k[5] == 22 && k[6] == 32 && k[7] == 62); NEED(toupper('q') == 'Q' && tolower('Q') == 'q' && toupper('1') == '1');
    fprintf(stdout, "text and numbers: %s, %c%d\n", "all as on Windows", 35, 8);
    return 7;
}
