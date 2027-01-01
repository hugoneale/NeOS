#!/bin/sh
# tests/win/build.sh: build the small Windows programs the box tests run. Needs x86_64-w64-mingw32-gcc (apt: gcc-mingw-w64-x86-64).
# The .exe files are kept in the repository, so this is only run when a .c file changes.
set -e
cd "$(dirname "$0")"
for n in hello wild lost spin fp teb mem; do
  # fp counts in the SSE registers; the others are built without them, so that they run before those registers are there
  f=-mno-sse; [ $n = fp ] && f=-mfpmath=sse
  x86_64-w64-mingw32-gcc -O1 -nostdlib -ffreestanding $f -s -e start -Wl,--dynamicbase,--no-insert-timestamp -o $n.exe $n.c -lkernel32
done
# with the C library and the compiler's own start-up code. They leave printf to the C library, which is the box; text also carries the
# compiler's own and compares the two
for n in cprog files fill text threads typed; do x86_64-w64-mingw32-gcc -D__USE_MINGW_ANSI_STDIO=0 -O1 -s -Wl,--dynamicbase,--no-insert-timestamp -o $n.exe $n.c; done
# asks takes its mathematics from the C library (the box) and not from the compiler
{ echo 'LIBRARY msvcrt.dll'; echo EXPORTS; for f in sin cos tan atan2 pow exp log log10 floor ceil fmod sqrt modf frexp ldexp sinh tanh; do echo $f; done; } > m.def
x86_64-w64-mingw32-dlltool -d m.def -l libm0.a
x86_64-w64-mingw32-gcc -D__USE_MINGW_ANSI_STDIO=0 -O1 -fno-builtin -s -Wl,--dynamicbase,--no-insert-timestamp -o asks.exe asks.c libm0.a
rm m.def libm0.a
# net asks for part of Winsock by number, as programs built with Microsoft's tools do
printf 'LIBRARY WS2_32.dll\nEXPORTS\nconnect @4 NONAME\nsocket @23 NONAME\nhtons @9 NONAME\nWSAGetLastError @111 NONAME\n' > ord.def
x86_64-w64-mingw32-dlltool -d ord.def -l libord.a
x86_64-w64-mingw32-gcc -D__USE_MINGW_ANSI_STDIO=0 -O1 -s -Wl,--dynamicbase,--no-insert-timestamp -o net.exe net.c libord.a -lws2_32 -lwininet -lwinhttp -lurlmon
rm ord.def libord.a
