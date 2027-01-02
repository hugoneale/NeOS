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
python3 kernel/gen_usb.py > build/usbgen.p
python3 kernel/gen_tls.py > build/tlsgen.p
python3 kernel/gen_roots.py > build/rootsgen.p 2>/dev/null
python3 kernel/gen_tlstest.py > build/tlsvec.p
python3 tools/mkchime.py > build/chimegen.p
python3 kernel/gen_smp.py > build/smpgen.p
python3 kernel/gen_hv.py > build/hvgen.p          # the hypervisor's world-switch stub and its test guests
mkdir -p build/user
for f in user/*.p; do n=$(basename $f .p); "$PC" < $f > build/user/$n.bin; done
PC="$PC" tools/build_box.sh
python3 kernel/gen_user.py > build/usergen.p
python3 tools/genupd.py pkg > build/pkgkey.p      # the key a package must be signed with (kernel/pkg.p)
python3 kernel/gen_pkgtest.py > build/pkgvec.p    # packages for the self tests
# the ACPI interpreter, the battery and the power thread are written in compact P-Type
for f in aml battery i2crow i2cdev hotkey acpi; do python3 "${PTYPE:-../P-Language}/bin/p" op kernel/$f.p -o build/$f.p; done
tools/build_svcs.sh
PARTS=$(sed "s#^build/#build/#; t; s#^boot/#boot/#; t; s#^#kernel/#" kernel/PARTS)
# the whole source in one file: what the compiler is given, here and inside NeOS (tests/test_pc_inside.py)
cat $PARTS > build/kernel.p
"$PC" < build/kernel.p > build/neos.bin
echo "built build/neos.bin ($(wc -c < build/neos.bin) bytes)"
