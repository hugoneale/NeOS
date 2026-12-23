#!/usr/bin/env python3
"""Make the GRUB pieces the installer writes to a disk, for both kinds of firmware.
usage: mkgrub.py outdir      -> outdir/grub-mbr.bin (512 bytes, boot.img), grub-core.bin (patched), grub.cfg, bootx64.efi
Needs grub-mkimage and the i386-pc and x86_64-efi modules (grub-pc-bin, grub-efi-amd64-bin).
BIOS: this is what grub-bios-setup does on a GPT disk. boot.img gets the sector of core.img, the start of the BIOS boot partition; the
block list in the last 12 bytes of core.img's first sector gets (the sector after that, length = the other core sectors, load segment 0x820).
UEFI: one file with every module inside; it finds grub.cfg on the partition it was started from."""
import os, struct, subprocess, sys
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
AT, ROOM = 34, 2014          # CORE_AT and CORE_ROOM in install/inst.p
# on UEFI the kernel needs multiboot2, which hands over the firmware's picture and ACPI tables (tools/mb2wrap.py)
# multiboot2 sets gfxpayload itself, to the one size in the kernel's header or else the firmware's own, so the list of sizes comes after it
CFG = b'''set timeout=0
set default=0
if [ "$grub_platform" = "efi" ]; then insmod all_video; fi
menuentry "NeOS" {
  if [ "$grub_platform" = "efi" ]; then multiboot2 /boot/neos.bin; set gfxpayload=1920x1080x32,3840x2160x32,2560x1440x32,2560x1600x32,1920x1200x32,1600x900x32,1366x768x32,1280x1024x32,1280x800x32,1280x720x32,1024x768x32,auto; else multiboot /boot/neos.bin; fi
  boot
}
'''
core = os.path.join(out, 'core.tmp'); efi = os.path.join(out, 'bootx64.efi')
COMMON = ['part_gpt', 'fat', 'normal', 'configfile', 'boot', 'test']
subprocess.check_call(['grub-mkimage', '-O', 'i386-pc', '-o', core, '-p', '(,gpt1)/boot/grub', 'biosdisk', 'multiboot', *COMMON])
subprocess.check_call(['grub-mkimage', '-O', 'x86_64-efi', '-o', efi, '-p', '/boot/grub', 'multiboot2', 'all_video', *COMMON])
c = bytearray(open(core, 'rb').read()); os.remove(core)
n = (len(c) + 511) // 512
assert n <= ROOM, 'core image does not fit in the BIOS boot partition'
c += b'\0' * (n * 512 - len(c))
struct.pack_into('<QHH', c, 512 - 12, AT + 1, n - 1, 0x820)
boot = bytearray(open('/usr/lib/grub/i386-pc/boot.img', 'rb').read())
assert len(boot) == 512 and struct.unpack_from('<Q', boot, 0x5c)[0] == 1
struct.pack_into('<Q', boot, 0x5c, AT)
open(os.path.join(out, 'grub-mbr.bin'), 'wb').write(boot)
open(os.path.join(out, 'grub-core.bin'), 'wb').write(bytes(c))
open(os.path.join(out, 'grub.cfg'), 'wb').write(CFG)
print('grub-core.bin: %d sectors, bootx64.efi: %d bytes' % (n, os.path.getsize(efi)))
