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
# with the C library and the compiler's own start-up code
x86_64-w64-mingw32-gcc -O1 -s -Wl,--dynamicbase,--no-insert-timestamp -o cprog.exe cprog.c
# these leave printf to the C library, which is the box; text compares it with the compiler's own, which cprog uses
for n in files fill text; do x86_64-w64-mingw32-gcc -D__USE_MINGW_ANSI_STDIO=0 -O1 -s -Wl,--dynamicbase,--no-insert-timestamp -o $n.exe $n.c; done
# net asks for part of Winsock by number, as programs built with Microsoft's tools do
printf 'LIBRARY WS2_32.dll\nEXPORTS\nconnect @4 NONAME\nsocket @23 NONAME\nhtons @9 NONAME\nWSAGetLastError @111 NONAME\n' > ord.def
x86_64-w64-mingw32-dlltool -d ord.def -l libord.a
x86_64-w64-mingw32-gcc -D__USE_MINGW_ANSI_STDIO=0 -O1 -s -Wl,--dynamicbase,--no-insert-timestamp -o net.exe net.c libord.a -lws2_32 -lwininet -lwinhttp -lurlmon
rm ord.def libord.a
