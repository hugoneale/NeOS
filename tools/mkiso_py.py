#!/usr/bin/env python3
"""Build a BIOS-bootable ISO without xorriso: grub-mkimage makes the El Torito image, pycdlib (Rock Ridge) writes the ISO.
usage: mkiso_py.py kernel.bin out.iso       (needs grub-mkimage with the i386-pc modules, and `pip install pycdlib`)"""
import sys, os, subprocess, tempfile, pycdlib
kern, out = sys.argv[1:3]
CFG = b'set timeout=0\nset default=0\nmenuentry "NeOS" {\n  multiboot /boot/neboot.bin\n  boot\n}\n'
with tempfile.TemporaryDirectory() as t:
    et = os.path.join(t, 'eltorito.img'); cfg = os.path.join(t, 'grub.cfg'); open(cfg, 'wb').write(CFG)
    subprocess.check_call(['grub-mkimage', '-O', 'i386-pc-eltorito', '-o', et, '-p', '/boot/grub', '--compression=xz',
                           'iso9660', 'biosdisk', 'multiboot', 'boot', 'normal', 'configfile'])
    iso = pycdlib.PyCdlib(); iso.new(interchange_level=3, rock_ridge='1.09', vol_ident='NEOS')
    iso.add_directory('/BOOT', rr_name='boot'); iso.add_directory('/BOOT/GRUB', rr_name='grub')
    iso.add_file(et, '/BOOT/GRUB/ELTORITO.IMG;1', rr_name='eltorito.img')
    iso.add_file(cfg, '/BOOT/GRUB/GRUB.CFG;1', rr_name='grub.cfg')
    with open(kern, 'rb') as f:
        iso.add_fp(f, os.path.getsize(kern), '/BOOT/NEBOOT.BIN;1', rr_name='neboot.bin')
        iso.add_eltorito('/BOOT/GRUB/ELTORITO.IMG;1', boot_load_size=4, boot_info_table=True)
        iso.write(out); iso.close()
print(out, os.path.getsize(out), 'bytes')
