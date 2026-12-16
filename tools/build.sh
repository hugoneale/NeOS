#!/bin/sh
# Build the NeOS kernel with the self-hosted P-Type compiler (no C, no assembler, no linker).
#   tools/build.sh            -> build/neos.bin
# PC=path/to/pc-x86_64 overrides the compiler; default is the P-Language checkout next to this repo.
set -e
cd "$(dirname "$0")/.."
PC=${PC:-../P-Language/bootstrap/pc-x86_64}
[ -x "$PC" ] || PC=${PTYPE:-$HOME/p-type}/bootstrap/pc-x86_64
mkdir -p build
python3 kernel/gen.py > build/kgen.p
PARTS="kernel/boot.p kernel/hw.p build/kgen.p kernel/idt.p kernel/pic.p kernel/apic.p kernel/ps2.p kernel/mbi.p kernel/sched.p kernel/main.p"
cat $PARTS | "$PC" > build/neos.bin
echo "built build/neos.bin ($(wc -c < build/neos.bin) bytes)"
