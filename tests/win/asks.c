/* What a program asks about its computer, mathematics, and single keys, as the box answers them (box/win_env.p, box/win_math.s). The keys
   are those tests/test_box.py presses: q, an arrow up, Enter. Leaves with 8, or says the first that was wrong. */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <conio.h>
#define NEED(x) do { if (!(x)) { printf("line %d: %s\n", __LINE__, #x); exit(1); } } while (0)
static volatile double two = 2, ten = 10, half = 0.5;
static int near_(double a, double b) { return fabs(a - b) <= 1e-15 * fabs(b); }
int main(int argc, char **argv, char **envp) {
    char s[300]; WCHAR w[300]; int n = 0, e; double d; STARTUPINFOA si; OSVERSIONINFOA v = {sizeof v};
    /* the environment: the same everywhere, and nobody's name in it */
    NEED(getenv("OS") && !strcmp(getenv("os"), "Windows_NT")); NEED(!strcmp(getenv("USERNAME"), "user")); NEED(!getenv("HUGO") && !getenv("O") && !getenv(""));
    for (char **p = envp; *p; p++) { NEED(strchr(*p, '=')); n++; } NEED(n == 15);
    NEED(_putenv("COLOUR=blue") == 0 && !strcmp(getenv("COLOUR"), "blue")); NEED(_putenv("COLOUR=deep red") == 0 && !strcmp(getenv("Colour"), "deep red"));
    NEED(GetEnvironmentVariableA("COLOUR", s, 300) == 8 && !strcmp(s, "deep red")); NEED(GetEnvironmentVariableA("COLOUR", s, 8) == 9);
    NEED(GetEnvironmentVariableW(L"COLOUR", w, 300) == 8 && w[7] == 'd' && !w[8]); NEED(_putenv("COLOUR=") == 0 && !getenv("COLOUR"));
    NEED(GetEnvironmentVariableA("COLOUR", s, 300) == 0 && GetLastError() == ERROR_ENVVAR_NOT_FOUND);
    NEED(SetEnvironmentVariableW(L"A1", L"b2") && !strcmp(getenv("A1"), "b2")); NEED(SetEnvironmentVariableA("A1", 0) && !getenv("A1"));
    for (int i = 0; i < 100; i++) { sprintf(s, "V%d=%d", i, i); if (_putenv(s)) break; n++; } NEED(n == 63); NEED(!strcmp(getenv("V47"), "47")); NEED(!strcmp(getenv("windir"), "C:\\Windows"));
    LPWCH all = GetEnvironmentStringsW(); n = 0; for (LPWCH p = all; *p; p += wcslen(p) + 1) n++; NEED(n == 63); NEED(FreeEnvironmentStringsW(all));
    NEED(GetModuleFileNameA(0, s, 300) == 22 && !strcmp(s, "C:\\Program\\program.exe")); NEED(GetModuleFileNameW(0, w, 300) == 22 && w[21] == 'e');
    si.cb = 0; GetStartupInfoA(&si); NEED(si.cb == sizeof si && !si.lpTitle); NEED(GetVersionExA(&v) && v.dwMajorVersion == 10 && !IsDebuggerPresent());
    char *l = LocalAlloc(LPTR, 100); NEED(l && !l[99] && !LocalFree(l));

    NEED(near_(sin(half), 0.479425538604203) && near_(cos(two), -0.4161468365471424) && near_(tan(two), -2.185039863261519)); NEED(near_(atan2(-1, two), -0.4636476090008061));
    NEED(pow(two, ten) == 1024 && pow(ten, 15) == 1e15 && near_(pow(two, half), 1.4142135623730951)); NEED(near_(exp(two), 7.38905609893065) && near_(log(ten), 2.302585092994046) && log10(ten) == 1);
    NEED(floor(-half) == -1 && ceil(-2.5 * two) == -5 && fmod(ten, 3 * two) == 4 && sqrt(two * two * 4) == 4); NEED(isinf(exp(1000 * two)) && isnan(pow(-two, half)));
    NEED(modf(ten / 4, &d) == 0.5 && d == 2); NEED(frexp(ten, &e) == 0.625 && e == 4 && ldexp(half, 5) == 16); NEED(near_(sinh(two), 3.626860407847019) && near_(tanh(half), 0.46211715726000973));
    d = 0; for (int i = 1; i <= 1000000; i++) d += sin(i * half) * sin(i * half); NEED(fabs(d - 500000) < 2);      /* a million calls, no question */
    puts("mathematics and environment are right");

    printf("q to go on: "); NEED(_getch() == 'q'); NEED(!_kbhit()); printf("an arrow: ");
    DWORD t = GetTickCount(); while (!_kbhit()) { Sleep(20); if (GetTickCount() - t > 60000) return 3; }
    NEED(_getch() == 224 && _getch() == 72); puts("up");
    NEED(system(0) == 0 && system("del /q *") == 1); NEED(system("pause") == 0); puts("done"); return 8;
}
