#!/bin/sh
# Build the NeOS-AI ISO: the standard image plus a language model (a NEM1 file from P-Language tools/aplm/mkmodel.py).
#   AI_MODEL=models/qwen2.5-coder-1.5b-q4.nem tools/build-iso-ai.sh   -> build/neos-ai.iso
# Boot it with at least 2 GB of RAM (BIOS, not UEFI): the whole model is loaded into RAM by GRUB and sits in the kernel file.
set -e
cd "$(dirname "$0")/.."
: "${AI_MODEL:?set AI_MODEL to a .nem file}"
export AI_MODEL
tools/build-boot.sh
python3 tools/mkdisk.py build/disk.img 2   # only the sealed start of the volume travels in the ISO: it grows in RAM (DISK, boot/hw.p)
python3 tools/mkiso_ai.py build/neboot.bin build/disk.img "$AI_MODEL" build/neos-ai.bin
if command -v grub-mkrescue >/dev/null && command -v xorriso >/dev/null; then
  rm -rf build/iso-ai && mkdir -p build/iso-ai/boot/grub && mv build/neos-ai.bin build/iso-ai/boot/neboot.bin
  printf 'set timeout=0\nset default=0\nmenuentry "NeOS" {\n  multiboot /boot/neboot.bin\n  boot\n}\n' > build/iso-ai/boot/grub/grub.cfg
  grub-mkrescue -o build/neos-ai.iso build/iso-ai
else
  python3 tools/mkiso_py.py build/neos-ai.bin build/neos-ai.iso    # grub-mkimage + pycdlib, no xorriso
fi
ls -l build/neos-ai.iso
