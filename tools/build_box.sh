#!/bin/sh
# Build the kernel's test of the Windows side of the sealed box: build/user/wintest.bin, from box/win.p and the small Windows
# programs kept in tests/win (tools/genbox.py). Run by the image builds after user/*.p, before kernel/gen_user.py.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/boxsrc build/user
python3 tools/genbox.py > build/boxsrc/wintest.c.p
{ echo "target user"; python3 "$PL/bin/p" op build/boxsrc/wintest.c.p; } > build/boxsrc/wintest.p
"$PC" < build/boxsrc/wintest.p > build/user/wintest.bin
