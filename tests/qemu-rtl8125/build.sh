#!/bin/sh
# Builds a QEMU that has the RTL8125 stand-in (rtl8125.c in this folder) next to its own devices.
#   tests/qemu-rtl8125/build.sh <unpacked QEMU 8.2 source> -> <source>/build/qemu-system-x86_64
# Needs what a QEMU build needs (ninja, meson, glib, pixman, libslirp, their -dev packages). About ten minutes on 4 cores.
# Run the result with -L /usr/share/qemu -L /usr/share/seabios (the PC firmware of an installed QEMU), or let
# tests/test_net.py do it: NEOS_QEMU_8125=<source>/build/qemu-system-x86_64 python3 tests/test_net.py rtl8125
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=${1:?the QEMU source folder}
cp "$HERE/rtl8125.c" "$SRC/hw/net/rtl8125.c"
grep -q "rtl8125.c" "$SRC/hw/net/meson.build" || \
  echo "system_ss.add(when: 'CONFIG_RTL8139_PCI', if_true: files('rtl8125.c'))" >> "$SRC/hw/net/meson.build"
# a distribution's source package may come without the firmware files this folder lists
[ -f "$SRC/pc-bios/edk2-aarch64-code.fd.bz2" ] || echo "roms = []" > "$SRC/pc-bios/meson.build"
mkdir -p "$SRC/build"
cd "$SRC/build"
[ -f build.ninja ] || ../configure --target-list=x86_64-softmmu --without-default-features --enable-slirp --enable-tcg --enable-pixman --enable-kvm \
  --disable-werror --disable-docs --disable-install-blobs
ninja qemu-system-x86_64
./qemu-system-x86_64 -device help | grep rtl8125
