#!/bin/sh
# Build the NeOS kernel for AArch64 (the QEMU "virt" machine) with its self tests, from the same source as the x86 kernel.
#   tools/build_a64.sh         -> build/neos-a64.img  (+ .map with every function's address)
# The parts are those of the x86 kernel (kernel/PARTS) with kernel/a64 in front: what is defined there replaces the function,
# constant or static of the same name (tools/a64cat.py). The compiler is P-Language's compiler/pca64.py, which reads the
# dialect of `pc`. PCA=path overrides it.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PCA=${PCA:-$PL/compiler/pca64.py}
mkdir -p build/user-a64
python3 kernel/gen.py a64 > build/kgenx.p
python3 kernel/a64/gen.py > build/kgen_a64.p
for f in user/*.p; do n=$(basename $f .p); [ -f user/a64/$n.p ] && f=user/a64/$n.p; python3 "$PCA" $f -o build/user-a64/$n.bin; done
python3 kernel/gen_user.py user-a64 > build/usergen_a64x.p
python3 tools/genupd.py pkg > build/pkgkey.p
python3 kernel/gen_pkgtest.py user-a64 > build/pkgvec_a64x.p
K=kernel/a64
PARTS=$(sed "s#^build/kgen.p#build/kgenx.p#; t; s#^build/usergen.p#build/usergen_a64x.p#; t; s#^build/pkgvec.p#build/pkgvec_a64x.p#; t; s#^build/#build/#; t; s#^boot/#boot/#; t; s#^#kernel/#" kernel/PARTS | grep -v '^kernel/boot.p$')
python3 tools/a64cat.py $K/plat.p $K/hw.p $K/smp.p $K/fdt.p $K/exc.p $K/vm.p $K/sched.p $K/proc.p $K/pci.p build/kgen_a64.p $K/main.p $PARTS > build/neos-a64-all.p
python3 tools/shake.py build/neos-a64-all.p build/neos-a64.p --keep exc_handler --keep port_in --keep port_out --keep tsc_now --keep ap_main
python3 "$PCA" build/neos-a64.p -o build/neos-a64.img --map build/neos-a64.map "$@"
echo "built build/neos-a64.img ($(wc -c < build/neos-a64.img) bytes)"
