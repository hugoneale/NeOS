#!/bin/sh
# Build the NeOS AArch64 kernel with P-Type's AArch64 bare-metal target (no C, no assembler, no linker).
#   tools/build_a64.sh         -> build/neos-a64.img  (+ .map with every function's address)
# P=path/to/p overrides the P-Type driver; default is the P-Language checkout next to this repo.
set -e
cd "$(dirname "$0")/.."
P=${P:-../P-Language/bin/p}
mkdir -p build
python3 kernel/a64/gen.py > build/kgen_a64.p
K=kernel/a64
cat $K/boot.p $K/hw.p build/kgen_a64.p kernel/panic.p $K/exc.p $K/gic.p $K/fdt.p $K/pmm.p $K/vm.p $K/heap.p \
    $K/sched.p kernel/cap.p kernel/ipc.p $K/ktest.p kernel/ktest3.p $K/main.p \
  | sed 's/^\( *\)int 0x81$/\1svc/' > build/neos-a64.p
python3 "$P" build build/neos-a64.p -o build/neos-a64.img --target aarch64-bare
