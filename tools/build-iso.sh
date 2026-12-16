#!/bin/sh
# Build the NeOS ISO (GRUB multiboot -> NeBoot) and its disk image. Needs grub-mkrescue, xorriso, mtools.
#   tools/build-iso.sh   -> build/neos.iso and build/disk.img
set -e
cd "$(dirname "$0")/.."
tools/build-boot.sh
python3 tools/mkdisk.py build/disk.img
rm -rf build/iso && mkdir -p build/iso/boot/grub
cp build/neboot.bin build/iso/boot/neboot.bin
printf 'set timeout=0\nset default=0\nmenuentry "NeOS" {\n  multiboot /boot/neboot.bin\n  boot\n}\n' > build/iso/boot/grub/grub.cfg
grub-mkrescue -o build/neos.iso build/iso
echo "built build/neos.iso and build/disk.img"
