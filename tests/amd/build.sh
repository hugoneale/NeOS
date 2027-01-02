#!/bin/sh
# Builds a QEMU that has the stand-in for AMD's Lucienne graphics (lucienne.c, gcn.h) next to its own devices.
#   tests/amd/build.sh <unpacked QEMU 8.2 source> -> <source>/build/qemu-system-x86_64
# About ten minutes on 4 cores the first time, seconds after that. Then: NEOS_QEMU_AMD=<source>/build/qemu-system-x86_64 python3 tests/test_amd.py
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=${1:?the QEMU source folder}
cp "$HERE/lucienne.c" "$SRC/hw/display/lucienne.c"
cp "$HERE/gcn.h" "$SRC/hw/display/lucienne_gcn.h"
awk '$1 == "const" && $2 ~ /^RA_/ { print "#define " $2 " " $3 }' "$HERE/../../gpu/amd/renoir-start.txt" > "$SRC/hw/display/lucienne_regs.h"
grep -q "lucienne.c" "$SRC/hw/display/meson.build" || \
  echo "system_ss.add(when: 'CONFIG_VGA_PCI', if_true: files('lucienne.c'))" >> "$SRC/hw/display/meson.build"
[ -f "$SRC/pc-bios/edk2-aarch64-code.fd.bz2" ] || echo "roms = []" > "$SRC/pc-bios/meson.build"
mkdir -p "$SRC/build"
cd "$SRC/build"
[ -f build.ninja ] || ../configure --target-list=x86_64-softmmu --without-default-features --enable-slirp --enable-tcg --enable-pixman --enable-kvm \
  --disable-werror --disable-docs --disable-install-blobs
ninja qemu-system-x86_64
./qemu-system-x86_64 -device help | grep neos-lucienne
