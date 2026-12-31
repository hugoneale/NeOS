/* Threads, locks, events and time as the box answers them (box/win_thr.p). Leaves with 9, or says the first that was wrong. */
#include <windows.h>
#include <process.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#define NEED(x) do { if (!(x)) { printf("line %d: %s (error %lu)\n", __LINE__, #x, GetLastError()); exit(1); } } while (0)
static volatile LONG plain, done; static CRITICAL_SECTION cs; static HANDLE ev, sem, mx, go;
static SRWLOCK srw = SRWLOCK_INIT; static CONDITION_VARIABLE cv = CONDITION_VARIABLE_INIT; static int queue, eaten, over;
static DWORD tls; static volatile int stop;

/* data each thread has a copy of, found as Microsoft's compiler finds it: through the list GS:0x58 names */
extern ULONG _tls_index; extern char _tls_start[]; static __attribute__((section(".tls$M"), used)) int each = 1234;
static int *mine_(void) { char **l; __asm__("movq %%gs:0x58, %0" : "=r"(l)); return (int *)(l[_tls_index] + ((char *)&each - _tls_start)); }
static DWORD WINAPI copy(void *p) { int *q = mine_(); if (*q != 1234) return 0; *q = (int)(size_t)p; Sleep(20); return *mine_() == (int)(size_t)p; }

static DWORD WINAPI count(void *p) { for (int i = 0; i < 20000; i++) { EnterCriticalSection(&cs); EnterCriticalSection(&cs); int v = plain; plain = v + 1; LeaveCriticalSection(&cs); LeaveCriticalSection(&cs); } return 100 + (DWORD)(size_t)p; }
/* a sum with a point: each thread its own, mixed up when the registers are not kept apart */
static double leib(int n, double k) { double s = 0; for (int i = 0; i < n; i++) s += (i & 1 ? -k : k) / (2 * i + 1); return s; }
static double want[3], got[3];
static DWORD WINAPI sum(void *p) { int k = (int)(size_t)p; got[k] = leib(30000000, k + 1.5); return 0; }
static unsigned __stdcall own(void *p) { TlsSetValue(tls, p); SetLastError((DWORD)(size_t)p); Sleep(20); return TlsGetValue(tls) == p; }
static DWORD WINAPI err(void *p) { SetLastError(77); SetEvent(ev); WaitForSingleObject(go, INFINITE); return GetLastError(); }
static DWORD WINAPI eat(void *p) { for (;;) { AcquireSRWLockExclusive(&srw); while (!queue && !over) SleepConditionVariableSRW(&cv, &srw, INFINITE, 0); if (!queue) { ReleaseSRWLockExclusive(&srw); return 0; } queue--; eaten++; ReleaseSRWLockExclusive(&srw); } }
static DWORD WINAPI hold(void *p) { WaitForSingleObject(mx, INFINITE); return 5; }
static DWORD WINAPI once(void *p) { WaitForSingleObject(ev, INFINITE); InterlockedIncrement(&done); return 0; }
static DWORD WINAPI busy(void *p) { while (!stop) GetTickCount(); ExitThread(33); }
static void __cdecl old(void *p) { InterlockedIncrement(&done); }
static int cmp(const void *a, const void *b) { Sleep(1); return *(const int *)a - *(const int *)b; }
static DWORD WINAPI sort(void *p) { int *v = p; qsort(v, 12, sizeof *v, cmp); return 0; }
static int sorted(int *v) { for (int i = 1; i < 12; i++) if (v[i] < v[i - 1]) return 0; return 1; }

int main(void) {
    HANDLE t[8]; DWORD c, id; LARGE_INTEGER f, a, b;
    InitializeCriticalSection(&cs); tls = TlsAlloc(); NEED(tls < 64);
    for (int i = 0; i < 4; i++) NEED(t[i] = CreateThread(0, 0, count, (void *)(size_t)i, 0, &id));
    NEED(id != GetCurrentThreadId());
    NEED(WaitForMultipleObjects(4, t, TRUE, INFINITE) == 0); NEED(plain == 80000);
    for (int i = 0; i < 4; i++) { NEED(GetExitCodeThread(t[i], &c) && c == 100 + i); NEED(CloseHandle(t[i])); }
    NEED(!CloseHandle(t[0]) && GetLastError() == ERROR_INVALID_HANDLE);
    puts("four threads counted to 80000 under one lock");

    for (int i = 0; i < 3; i++) want[i] = leib(30000000, i + 1.5);
    for (int i = 0; i < 3; i++) t[i] = CreateThread(0, 1 << 20, sum, (void *)(size_t)i, 0, 0);
    double mine = leib(30000000, 1.5);
    WaitForMultipleObjects(3, t, TRUE, INFINITE); NEED(mine == want[0]);
    for (int i = 0; i < 3; i++) { NEED(got[i] == want[i]); CloseHandle(t[i]); }
    puts("sums with a point stay apart");

    for (int i = 0; i < 3; i++) t[i] = (HANDLE)_beginthreadex(0, 0, own, (void *)(size_t)(i + 5), 0, 0);
    NEED(TlsGetValue(tls) == 0);
    for (int i = 0; i < 3; i++) { WaitForSingleObject(t[i], INFINITE); NEED(GetExitCodeThread(t[i], &c) && c == 1); CloseHandle(t[i]); }

    NEED(*mine_() == 1234); *mine_() = 5; for (int i = 0; i < 3; i++) t[i] = CreateThread(0, 0, copy, (void *)(size_t)(i + 50), 0, 0);
    for (int i = 0; i < 3; i++) { WaitForSingleObject(t[i], INFINITE); NEED(GetExitCodeThread(t[i], &c) && c == 1); CloseHandle(t[i]); } NEED(*mine_() == 5);

    ev = CreateEventA(0, FALSE, FALSE, 0); go = CreateEventW(0, TRUE, FALSE, 0);
    NEED(WaitForSingleObject(ev, 0) == WAIT_TIMEOUT);
    t[0] = CreateThread(0, 0, err, 0, 0, 0); NEED(WaitForSingleObject(ev, 5000) == 0); SetLastError(3); SetEvent(go);
    NEED(GetLastError() == 3); WaitForSingleObject(t[0], INFINITE); GetExitCodeThread(t[0], &c); NEED(c == 77); CloseHandle(t[0]);
    /* two signals one after the other let two go, not one */
    for (int i = 0; i < 3; i++) t[i] = CreateThread(0, 0, once, 0, 0, 0);
    Sleep(50); SetEvent(ev); SetEvent(ev); Sleep(50); NEED(done == 2);
    NEED(WaitForMultipleObjects(3, t, TRUE, 20) == WAIT_TIMEOUT); c = WaitForMultipleObjects(3, t, FALSE, 0); NEED(c < 3);
    SetEvent(ev); NEED(WaitForMultipleObjects(3, t, TRUE, 5000) == 0); NEED(done == 3); for (int i = 0; i < 3; i++) CloseHandle(t[i]);

    LONG prev; sem = CreateSemaphoreA(0, 1, 3, 0); NEED(WaitForSingleObject(sem, 0) == 0); NEED(WaitForSingleObject(sem, 0) == WAIT_TIMEOUT);
    NEED(ReleaseSemaphore(sem, 3, &prev) && prev == 0); NEED(!ReleaseSemaphore(sem, 1, 0) && GetLastError() == ERROR_TOO_MANY_POSTS);
    mx = CreateMutexA(0, FALSE, 0); NEED(!ReleaseMutex(mx) && GetLastError() == ERROR_NOT_OWNER);
    t[0] = CreateThread(0, 0, hold, 0, CREATE_SUSPENDED, 0); Sleep(30); NEED(GetExitCodeThread(t[0], &c) && c == STILL_ACTIVE); NEED(ResumeThread(t[0]) == 1);
    WaitForSingleObject(t[0], INFINITE); NEED(WaitForSingleObject(mx, 0) == WAIT_ABANDONED); NEED(WaitForSingleObject(mx, 0) == 0 && ReleaseMutex(mx) && ReleaseMutex(mx));
    CloseHandle(t[0]);
    puts("events, semaphores and mutexes");

    for (int i = 0; i < 3; i++) t[i] = CreateThread(0, 0, eat, 0, 0, 0);
    for (int i = 0; i < 300; i++) { AcquireSRWLockExclusive(&srw); queue++; ReleaseSRWLockExclusive(&srw); WakeConditionVariable(&cv); if (i % 50 == 0) Sleep(1); }
    AcquireSRWLockExclusive(&srw); over = 1; ReleaseSRWLockExclusive(&srw); WakeAllConditionVariable(&cv);
    NEED(WaitForMultipleObjects(3, t, TRUE, 10000) == 0); NEED(eaten == 300 && queue == 0); for (int i = 0; i < 3; i++) CloseHandle(t[i]);
    EnterCriticalSection(&cs); NEED(!SleepConditionVariableCS(&cv, &cs, 30) && GetLastError() == ERROR_TIMEOUT); LeaveCriticalSection(&cs);
    AcquireSRWLockShared(&srw); NEED(TryAcquireSRWLockShared(&srw)); NEED(!TryAcquireSRWLockExclusive(&srw)); ReleaseSRWLockShared(&srw); ReleaseSRWLockShared(&srw);
    NEED(TryAcquireSRWLockExclusive(&srw)); ReleaseSRWLockExclusive(&srw);

    /* the C library calls the program's own function in several threads at once */
    int v[3][12]; for (int i = 0; i < 36; i++) v[i / 12][i % 12] = i * 7919 % 101;
    for (int i = 0; i < 2; i++) t[i] = CreateThread(0, 0, sort, v[i], 0, 0);
    sort(v[2]); NEED(WaitForMultipleObjects(2, t, TRUE, 20000) == 0); for (int i = 0; i < 3; i++) NEED(sorted(v[i]));
    puts("condition variables, and three sorts at once");

    done = 0; for (int i = 0; i < 100; i++) { NEED(_beginthread(old, 0, 0) != (uintptr_t)-1); Sleep(0); } Sleep(100); NEED(done == 100);
    t[0] = CreateThread(0, 0, busy, 0, 0, 0); Sleep(100); stop = 1; NEED(WaitForSingleObject(t[0], 5000) == 0); GetExitCodeThread(t[0], &c); NEED(c == 33);

    NEED(QueryPerformanceFrequency(&f) && f.QuadPart >= 1000000); QueryPerformanceCounter(&a);
    int steps = 0; for (b = a; b.QuadPart - a.QuadPart < f.QuadPart / 100;) { LARGE_INTEGER n; QueryPerformanceCounter(&n); NEED(n.QuadPart >= b.QuadPart); if (n.QuadPart > b.QuadPart) steps++; b = n; }
    NEED(steps > 20); QueryPerformanceCounter(&a); Sleep(500); QueryPerformanceCounter(&b);
    double ms = (b.QuadPart - a.QuadPart) * 1000.0 / f.QuadPart; NEED(ms > 400 && ms < 900);
    time_t now = time(0); FILETIME ft; GetSystemTimeAsFileTime(&ft); long long s = (((long long)ft.dwHighDateTime << 32 | ft.dwLowDateTime) - 116444736000000000LL) / 10000000;
    NEED(s - now >= 0 && s - now < 2); NEED(now > 1700000000);
    printf("a clock with %d steps in a hundredth of a second\n", steps);
    return 9;
}
