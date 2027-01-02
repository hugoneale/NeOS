#!/bin/sh
# Builds a QEMU that has the laptop's trackpad and touch screen (i2chid.c in this folder) next to its own devices.
#   tests/qemu-i2chid/build.sh <unpacked QEMU 8.2 source> -> <source>/build/qemu-system-x86_64
# Needs what a QEMU build needs (ninja, meson, glib, pixman, their -dev packages). tests/test_laptop.py uses it:
#   NEOS_QEMU_I2C=<source>/build/qemu-system-x86_64 python3 tests/test_laptop.py
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=${1:?the QEMU source folder}
cp "$HERE/i2chid.c" "$SRC/hw/misc/i2chid.c"
grep -q "i2chid.c" "$SRC/hw/misc/meson.build" || echo "system_ss.add(when: 'CONFIG_PCI', if_true: files('i2chid.c'))" >> "$SRC/hw/misc/meson.build"
[ -f "$SRC/pc-bios/edk2-aarch64-code.fd.bz2" ] || echo "roms = []" > "$SRC/pc-bios/meson.build"
mkdir -p "$SRC/build"
cd "$SRC/build"
[ -f build.ninja ] || ../configure --target-list=x86_64-softmmu --without-default-features --enable-tcg --enable-pixman --enable-kvm \
  --disable-werror --disable-docs --disable-install-blobs
ninja qemu-system-x86_64
./qemu-system-x86_64 -device help | grep neos-i2chid
