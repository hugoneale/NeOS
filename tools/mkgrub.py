#!/usr/bin/env python3
"""Make the GRUB pieces the installer writes to a disk, for both kinds of firmware, and sign the system file they load.
usage: mkgrub.py outdir      -> outdir/grub-mbr.bin (512 bytes, boot.img), grub-core.bin (patched), bootx64.efi, neos.bin.sig, secureboot.cer
       outdir/neos.bin must be there already: it is what gets signed
Needs grub-mkimage and the i386-pc and x86_64-efi modules (grub-pc-bin, grub-efi-amd64-bin), gpg, openssl and sbsign.

The signed start (docs/SECURITY.md). Both GRUB images carry NeOS's public key and their whole configuration inside them, so nothing GRUB
obeys is a file on the drive. They load one file, /boot/neos.bin, and only when /boot/neos.bin.sig is that key's signature of it.
They have no menu, no editor and no way to load another module. The UEFI image is signed for Secure Boot as well.

BIOS: this is what grub-bios-setup does on a GPT disk. boot.img gets the sector of core.img, the start of the BIOS boot partition; the
block list in the last 12 bytes of core.img's first sector gets (the sector after that, length = the other core sectors, load segment 0x820).
UEFI: one file with every module inside; it loads from the partition it was started from."""
import os, shutil, struct, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
AT, ROOM = 34, 2014          # CORE_AT and CORE_ROOM in install/inst.p
def keys(*a): subprocess.check_call([sys.executable, os.path.join(HERE, 'bootkeys.py'), *a])
SIZES = '1920x1080x32,3840x2160x32,2560x1440x32,2560x1600x32,1920x1200x32,1600x900x32,1366x768x32,1280x1024x32,1280x800x32,1280x720x32,1024x768x32,auto'
# These lines are read by GRUB's small first reader: one plain command a line, no "if". A command that fails says so and the next one runs,
# which is how the words below come to be shown: "boot" only returns when nothing was loaded. The last lines never hand over a prompt.
REFUSED = '''echo
echo "NeOS did not start."
echo
echo "The NeOS system file on this drive is missing, or it does not carry"
echo "NeOS's signature: it was changed or damaged."
echo "Nothing from it was run, and your files were not touched."
echo
echo "Start this PC from the NeOS disc to put the system back."
echo
echo "Press Enter to switch off."
read
halt
reboot
'''
# on UEFI the kernel needs multiboot2, which hands over the firmware's picture and ACPI tables (tools/mb2wrap.py)
# multiboot2 sets gfxpayload itself, to the one size in the kernel's header or else the firmware's own, so the list of sizes comes after it
CFG = {'bios': 'set check_signatures=enforce\nmultiboot /boot/neos.bin\nboot\n' + REFUSED,
       'efi': 'set check_signatures=enforce\nmultiboot2 /boot/neos.bin\nset gfxpayload=%s\nboot\n' % SIZES + REFUSED}
# no "normal", "configfile" or "insmod" path to anything on the drive: what is listed here is all the GRUB there is
COMMON = ['part_gpt', 'fat', 'boot', 'pgp', 'gcry_rsa', 'gcry_sha512', 'echo', 'read', 'halt', 'reboot']
SBAT = ('sbat,1,SBAT Version,sbat,1,https://github.com/rhboot/shim/blob/main/SBAT.md\n'
        'grub,4,Free Software Foundation,grub,2.12,https://www.gnu.org/software/grub/\n')
with tempfile.TemporaryDirectory() as t:
    def tmp(name, text=None):
        p = os.path.join(t, name)
        if text is not None: open(p, 'w').write(text)
        return p
    pub = tmp('pub.gpg'); keys('pub', pub)
    core = tmp('core.img'); raw = tmp('grub.efi'); efi = os.path.join(out, 'bootx64.efi')
    subprocess.check_call(['grub-mkimage', '-O', 'i386-pc', '-o', core, '-p', '(,gpt1)/boot/grub', '-k', pub, '-c', tmp('bios.cfg', CFG['bios']),
                           'biosdisk', 'multiboot', *COMMON])
    # no shim in front: the owner enrols NeOS's certificate in the firmware, and the firmware checks this file itself
    subprocess.check_call(['grub-mkimage', '-O', 'x86_64-efi', '-o', raw, '-p', '/boot/grub', '-k', pub, '-c', tmp('efi.cfg', CFG['efi']),
                           '--disable-shim-lock', '-s', tmp('sbat.csv', SBAT), 'multiboot2', 'all_video', *COMMON])
    keys('efisign', raw, efi)
    c = bytearray(open(core, 'rb').read())
n = (len(c) + 511) // 512
assert n <= ROOM, 'core image does not fit in the BIOS boot partition'
c += b'\0' * (n * 512 - len(c))
struct.pack_into('<QHH', c, 512 - 12, AT + 1, n - 1, 0x820)
boot = bytearray(open('/usr/lib/grub/i386-pc/boot.img', 'rb').read())
assert len(boot) == 512 and struct.unpack_from('<Q', boot, 0x5c)[0] == 1
struct.pack_into('<Q', boot, 0x5c, AT)
open(os.path.join(out, 'grub-mbr.bin'), 'wb').write(boot)
open(os.path.join(out, 'grub-core.bin'), 'wb').write(bytes(c))
keys('sign', os.path.join(out, 'neos.bin'))
keys('cert', os.path.join(out, 'secureboot.cer'))
old = os.path.join(out, 'grub.cfg')
if os.path.exists(old): os.remove(old)       # from a build before the signed start
print('grub-core.bin: %d sectors, bootx64.efi: %d bytes, neos.bin.sig: %d bytes' % (n, os.path.getsize(efi), os.path.getsize(os.path.join(out, 'neos.bin.sig'))))
