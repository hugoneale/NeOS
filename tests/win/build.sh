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
for n in cprog files fill; do x86_64-w64-mingw32-gcc -O1 -s -Wl,--dynamicbase,--no-insert-timestamp -o $n.exe $n.c; done
