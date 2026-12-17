#!/usr/bin/env python3
"""Make the GRUB pieces the installer writes to a disk (BIOS, MBR, core image embedded after the MBR).
usage: mkgrub.py outdir      -> outdir/grub-mbr.bin (512 bytes, boot.img), grub-core.bin (patched), grub.cfg
Needs grub-mkimage and the i386-pc modules (grub-pc-bin). This is what grub-bios-setup does for an embedded core image:
boot.img already points at sector 1; the block list in the last 12 bytes of core.img's first sector gets (start sector 2,
length = the other core sectors, load segment 0x820)."""
import os, struct, subprocess, sys
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
CFG = b'set timeout=0\nset default=0\nmenuentry "NeOS" {\n  multiboot /boot/neos.bin\n  boot\n}\n'
core = os.path.join(out, 'core.tmp')
subprocess.check_call(['grub-mkimage', '-O', 'i386-pc', '-o', core, '-p', '(,msdos1)/boot/grub',
                       'biosdisk', 'part_msdos', 'fat', 'multiboot', 'normal', 'configfile', 'boot'])
c = bytearray(open(core, 'rb').read()); os.remove(core)
n = (len(c) + 511) // 512
assert n <= 2046, 'core image does not fit before the first partition'
c += b'\0' * (n * 512 - len(c))
struct.pack_into('<QHH', c, 512 - 12, 2, n - 1, 0x820)
boot = open('/usr/lib/grub/i386-pc/boot.img', 'rb').read()
assert len(boot) == 512 and struct.unpack_from('<Q', boot, 0x5c)[0] == 1
open(os.path.join(out, 'grub-mbr.bin'), 'wb').write(boot)
open(os.path.join(out, 'grub-core.bin'), 'wb').write(bytes(c))
open(os.path.join(out, 'grub.cfg'), 'wb').write(CFG)
print('grub-core.bin: %d sectors' % n)
