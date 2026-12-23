#!/bin/sh
# Build the NeOS ISO (GRUB menu: NeBoot from RAM, or the disk installer) and its disk image. Starts on BIOS and UEFI PCs. Needs grub-mkrescue with its i386-pc and x86_64-efi parts, xorriso, mtools.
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
# in front goes a multiboot2 header: a PC that starts through UEFI needs it for the picture and the ACPI tables (the first header still works)
python3 tools/mb2wrap.py build/iso/boot/neboot.bin build/iso/boot/neboot.tmp && mv build/iso/boot/neboot.tmp build/iso/boot/neboot.bin
# the installer: its own multiboot kernel plus the payload it writes to a disk, loaded by GRUB as modules (order matters)
tools/build-installer.sh
python3 tools/mkgrub.py build/inst
python3 tools/mb2wrap.py build/neos-os.bin build/inst/neos.bin
mkdir -p build/iso/install
python3 tools/mb2wrap.py build/installer.bin build/iso/install/installer.bin
cp build/inst/grub-mbr.bin build/inst/grub-core.bin build/inst/grub.cfg build/inst/bootx64.efi build/inst/neos.bin build/assets.bin build/bedrock.img build/iso/install/
cat > build/iso/boot/grub/grub.cfg <<'EOF'
set timeout=3
set default=0
if [ "$grub_platform" = "efi" ]; then insmod all_video; set gfxpayload=1920x1080x32,auto; fi
menuentry "NeOS (run from this disc)" {
  if [ "$grub_platform" = "efi" ]; then multiboot2 /boot/neboot.bin; else multiboot /boot/neboot.bin; fi
  boot
}
menuentry "Install NeOS to a disk" {
  if [ "$grub_platform" = "efi" ]; then
    multiboot2 /install/installer.bin
    module2 /install/grub-mbr.bin
    module2 /install/grub-core.bin
    module2 /install/grub.cfg
    module2 /install/neos.bin
    module2 /install/assets.bin
    module2 /install/bedrock.img
    module2 /install/bootx64.efi
  else
    multiboot /install/installer.bin
    module /install/grub-mbr.bin
    module /install/grub-core.bin
    module /install/grub.cfg
    module /install/neos.bin
    module /install/assets.bin
    module /install/bedrock.img
    module /install/bootx64.efi
  fi
  boot
}
EOF
grub-mkrescue -o build/neos.iso build/iso
echo "built build/neos.iso and build/disk.img"
