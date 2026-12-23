#!/bin/sh
# Build the NeOS ISO (GRUB menu: NeBoot from RAM, or the disk installer) and its disk image. Needs grub-mkrescue, xorriso, mtools.
#   AI_MODEL=model.nem tools/build-iso.sh adds a language model to VEGA (see docs/AI.md)
#   tools/build-iso.sh   -> build/neos.iso (self-contained) and build/disk.img (only for IDE-attached use)
set -e
cd "$(dirname "$0")/.."
tools/build-boot.sh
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
# the installer: its own multiboot kernel plus the payload it writes to a disk, loaded by GRUB as modules (order matters)
tools/build-installer.sh
python3 tools/mkgrub.py build/inst
mkdir -p build/iso/install
cp build/installer.bin build/inst/grub-mbr.bin build/inst/grub-core.bin build/inst/grub.cfg build/neos-os.bin build/assets.pak build/bedrock.img build/iso/install/
cat > build/iso/boot/grub/grub.cfg <<'EOF'
set timeout=3
set default=0
menuentry "NeOS (run from this disc)" {
  multiboot /boot/neboot.bin
  boot
}
menuentry "Install NeOS to a disk" {
  multiboot /install/installer.bin
  module /install/grub-mbr.bin
  module /install/grub-core.bin
  module /install/grub.cfg
  module /install/neos-os.bin
  module /install/assets.pak
  module /install/bedrock.img
  boot
}
EOF
grub-mkrescue -o build/neos.iso build/iso
echo "built build/neos.iso and build/disk.img"
