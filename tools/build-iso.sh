#!/bin/sh
# Build the NeOS ISO (GRUB multiboot -> NeBoot) and its disk image. Needs grub-mkrescue, xorriso, mtools.
#   tools/build-iso.sh   -> build/neos.iso (self-contained) and build/disk.img (only for IDE-attached use)
set -e
cd "$(dirname "$0")/.."
tools/build-boot.sh
tools/build-os.sh
python3 tools/mkdisk.py build/disk.img
rm -rf build/iso && mkdir -p build/iso/boot/grub
# the drive travels inside the kernel file (RAM disk), so the ISO boots alone in any VM, with no IDE disk
python3 tools/mkiso_image.py build/neos-os.bin build/disk.img build/iso/boot/neboot.bin
printf 'set timeout=0\nset default=0\nmenuentry "NeOS" {\n  multiboot /boot/neboot.bin\n  boot\n}\n' > build/iso/boot/grub/grub.cfg
grub-mkrescue -o build/neos.iso build/iso
echo "built build/neos.iso and build/disk.img"
