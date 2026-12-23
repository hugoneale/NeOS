#!/bin/sh
# Build the programs that run outside the kernel (prog/PROGS): sources in compact P-Type -> build/prog/<name>.bin, and build/proggen.p, which
# carries them in the NeOS image; the shell writes them to /apps on the drive (shell/usrwin.p).
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/prog
grep -v '^#' prog/PROGS | while read name srcs; do
  o=build/prog/$name
  python3 prog/gentexts.py prog/$name.txt apps/strings.txt $o.texts.p $srcs
  # the calls that ask the kernel something carry !os, and so does everything above them: the build marks them (tools/mark_os.py)
  { echo "target user"; cat $o.texts.p "$PL/lib/uw.p"; for f in prog/sdk.p $srcs; do python3 "$PL/bin/p" op $f; done; cat prog/rt.p; } > $o.all.p
  python3 tools/mark_os.py $o.all.p $o.os.p
  python3 tools/shake.py $o.os.p $o.p
  "$PC" < $o.p > $o.bin
done
python3 prog/gen.py > build/proggen.p
