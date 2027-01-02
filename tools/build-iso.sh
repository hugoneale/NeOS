#!/bin/sh
# Build the NeOS ISO (GRUB menu: NeBoot from RAM, or the disk installer) and its disk image. Starts on BIOS and UEFI PCs. Needs grub-mkrescue with its i386-pc and x86_64-efi parts, xorriso, mtools.
#   AI_MODEL=model.nem tools/build-iso.sh adds a language model to VEGA (see docs/AI.md)
#   tools/build-iso.sh   -> build/neos.iso (self-contained) and build/disk.img (only for IDE-attached use)
set -e
cd "$(dirname "$0")/.."
tools/build-boot.sh
tools/build-os.sh
python3 tools/mkdisk.py build/disk.img 2   # only the sealed start of the volume travels in the ISO: it grows in RAM (DISK, boot/hw.p)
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
mkdir -p build/inst
python3 tools/mb2wrap.py build/neos-os.bin build/inst/neos.bin
# GRUB for the installed drive, with NeOS's public key inside, and the signature it asks of neos.bin (docs/SECURITY.md)
python3 tools/mkgrub.py build/inst
mkdir -p build/iso/install
python3 tools/mb2wrap.py build/installer.bin build/iso/install/installer.bin
cp build/inst/grub-mbr.bin build/inst/grub-core.bin build/inst/neos.bin.sig build/inst/bootx64.efi build/inst/neos.bin build/inst/secureboot.cer build/inst/neos.env build/assets.pak build/bedrock.img build/iso/install/
mkdir -p build/iso/licences && cp assets/firmware/amdgpu/LICENSE.amdgpu gpu/amd/NOTICE build/iso/licences/      # AMD's firmware is in the asset pack
# the firmware's own choice can be as small as 800 x 600, so the sizes are asked for one after the other, 1920 x 1080 first.
# They come after multiboot2, which sets gfxpayload itself: to the one size in the kernel's header, or else what the firmware has
cat > build/iso/boot/grub/grub.cfg <<'EOF'
set timeout=3
set default=0
if [ "$grub_platform" = "efi" ]; then insmod all_video; fi
menuentry "NeOS (run from this disc)" {
  if [ "$grub_platform" = "efi" ]; then multiboot2 /boot/neboot.bin; set gfxpayload=1920x1080x32,3840x2160x32,2560x1440x32,2560x1600x32,1920x1200x32,1600x900x32,1366x768x32,1280x1024x32,1280x800x32,1280x720x32,1024x768x32,auto; else multiboot /boot/neboot.bin; fi
  boot
}
# multiboot2 on BIOS too: it is what hands the picture over. The installer needs 32 bits a pixel; with none of these sizes it shows text
menuentry "Install NeOS to a disk" {
  insmod all_video
  multiboot2 /install/installer.bin
  if [ "$grub_platform" = "efi" ]; then set gfxpayload=1920x1080x32,3840x2160x32,2560x1440x32,2560x1600x32,1920x1200x32,1600x900x32,1366x768x32,1280x1024x32,1280x800x32,1280x720x32,1024x768x32,auto; else set gfxpayload=1920x1080x32,3840x2160x32,2560x1440x32,2560x1600x32,1920x1200x32,1600x900x32,1366x768x32,1280x1024x32,1280x800x32,1280x720x32,1024x768x32,text; fi
  module2 /install/grub-mbr.bin
  module2 /install/grub-core.bin
  module2 /install/neos.bin.sig
  module2 /install/neos.bin
  module2 /install/assets.pak
  module2 /install/bedrock.img
  module2 /install/bootx64.efi
  module2 /install/secureboot.cer
  module2 /install/neos.env
  boot
}
# for a PC where something does not work: the kernel's log and a list of the hardware on the screen, to photograph
menuentry "NeOS with the start-up log (for a first try on a PC)" {
  if [ "$grub_platform" = "efi" ]; then multiboot2 /boot/neboot.bin bootlog; set gfxpayload=1920x1080x32,3840x2160x32,2560x1440x32,2560x1600x32,1920x1200x32,1600x900x32,1366x768x32,1280x1024x32,1280x800x32,1280x720x32,1024x768x32,auto; else multiboot /boot/neboot.bin bootlog; fi
  boot
}
EOF
grub-mkrescue -o build/neos.iso build/iso
echo "built build/neos.iso and build/disk.img"
