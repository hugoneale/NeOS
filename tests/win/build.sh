#!/bin/sh
# tests/win/build.sh: build the small Windows programs the box tests run. Needs x86_64-w64-mingw32-gcc (apt: gcc-mingw-w64-x86-64).
# The .exe files are kept in the repository, so this is only run when a .c file changes.
set -e
cd "$(dirname "$0")"
for n in hello wild lost spin; do
  x86_64-w64-mingw32-gcc -O1 -nostdlib -ffreestanding -mno-sse -s -e start -Wl,--dynamicbase,--no-insert-timestamp -o $n.exe $n.c -lkernel32
done
