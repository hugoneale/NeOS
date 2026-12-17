#!/bin/sh
# Build the NeOS ISO (GRUB multiboot -> NeBoot) and its disk image. Needs grub-mkrescue, xorriso, mtools.
#   tools/build-iso.sh   -> build/neos.iso     (AI_MODEL=model.nem adds a language model to VEGA: see docs/AI.md)
#   tools/build-iso.sh   -> build/neos.iso (self-contained) and build/disk.img (only for IDE-attached use)
set -e
cd "$(dirname "$0")/.."
tools/build-boot.sh   # also writes the drive pieces (asset pack, Bedrock image)
tools/build-os.sh
python3 tools/mkdisk.py build/disk.img
rm -rf build/iso && mkdir -p build/iso/boot/grub
# the drive travels inside the kernel file (RAM disk), so the ISO boots alone in any VM, with no IDE disk
if [ -n "$AI_MODEL" ]; then
  # NeOS-AI: the language model rides in the kernel file too (needs at least 2 GB of RAM in the VM)
  python3 tools/mkiso_ai.py build/neos-os.bin build/disk.img "$AI_MODEL" build/iso/boot/neboot.bin
else
  python3 tools/mkiso_image.py build/neos-os.bin build/disk.img build/iso/boot/neboot.bin
fi
printf 'set timeout=0\nset default=0\nmenuentry "NeOS" {\n  multiboot /boot/neboot.bin\n  boot\n}\n' > build/iso/boot/grub/grub.cfg
grub-mkrescue -o build/neos.iso build/iso
echo "built build/neos.iso and build/disk.img"
