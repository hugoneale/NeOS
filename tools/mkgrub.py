#!/usr/bin/env python3
"""Make the GRUB pieces the installer writes to a disk, for both kinds of firmware, and sign the system file they load.
usage: mkgrub.py outdir      -> outdir/grub-mbr.bin (512 bytes, boot.img), grub-core.bin (patched), bootx64.efi, neos.bin.sig, secureboot.cer, neos.env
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
# The configuration. It travels inside GRUB (a small disk in memory, signed like everything GRUB reads), so no file on the drive can change it.
# Two system slots: a is /boot/neos.bin, b is /boot/neos-b.bin, each with its .sig. /boot/neos.env (GRUB's 1024-byte environment block)
# says which one is the system ("slot") and whether the other is to be tried once ("trial"). That file is not signed and need not be:
# all it can do is choose between systems that carry NeOS's signature.
#   trial: wiped from the file before the trial system is loaded, so a system that hangs or is switched off gets exactly one try. NeOS
#          makes the new slot the system only once it is up and well (kernel/upd.p). If the wipe cannot be written, there is no trial.
#   a slot that is missing or fails its signature is passed over for the other one; with neither, the words below and off.
#   tries: the watchdog of the start. It counts the starts of the system slot, 1 then 2, and NeOS takes the count off when its first
#          screen is up (upd_alive in boot/upd.p). With two starts behind it that never got there, the other slot is started
#          instead, with the word "watchdog", and the count begins again. A trial start is not counted. If the file cannot be
#          written, nothing is counted and the start goes on as before.
# superusers is set to nobody: no prompt, no editing, whatever key is pressed.
SCRIPT = '''set check_signatures=enforce
set superusers=""
export superusers
set pager=0
set slot=a
set trial=
set tries=
load_env --skip-sig -f /boot/neos.env slot trial tries
function start {
  set f=/boot/neos.bin
  if [ "$1" = b ]; then set f=/boot/neos-b.bin; fi
  if LOAD $f slot=$1 $2; then
    GFX
    boot
  fi
}
if [ "$trial" = a -o "$trial" = b ]; then
  set t=$trial
  set trial=
  if save_env -f /boot/neos.env slot trial; then start $t trial; fi
fi
set trial=
set other=b
if [ "$slot" = b ]; then set other=a; else set slot=a; fi
if [ "$tries" = 2 ]; then
  set tries=
  if save_env -f /boot/neos.env slot trial tries; then start $other watchdog; fi
fi
if [ "$tries" = 1 ]; then set tries=2; else set tries=1; fi
if save_env -f /boot/neos.env slot trial tries; then set other=$other; fi
start $slot
start $other fallback
echo
echo "NeOS did not start."
echo
echo "No NeOS system file on this drive carries NeOS's signature:"
echo "they are missing, or were changed or damaged."
echo "Nothing from them was run, and your files were not touched."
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
CFG = {'bios': SCRIPT.replace('LOAD', 'multiboot').replace('    GFX\n', ''),
       'efi': SCRIPT.replace('LOAD', 'multiboot2').replace('GFX', 'set gfxpayload=' + SIZES)}
# GRUB's first reader runs this one line; when the configuration ends, which it should not, the PC is switched off and no prompt is given
EARLY = 'normal (memdisk)/grub.cfg\nhalt\nreboot\n'
# no "configfile" or "insmod" path to anything on the drive: what is listed here is all the GRUB there is
COMMON = ['part_gpt', 'fat', 'boot', 'pgp', 'gcry_rsa', 'gcry_sha512', 'echo', 'read', 'halt', 'reboot', 'normal', 'test', 'loadenv', 'memdisk', 'tar']
SBAT = ('sbat,1,SBAT Version,sbat,1,https://github.com/rhboot/shim/blob/main/SBAT.md\n'
        'grub,4,Free Software Foundation,grub,2.12,https://www.gnu.org/software/grub/\n')
with tempfile.TemporaryDirectory() as t:
    def tmp(name, text=None):
        p = os.path.join(t, name)
        if text is not None: open(p, 'w').write(text)
        return p
    pub = tmp('pub.gpg'); keys('pub', pub)
    core = tmp('core.img'); raw = tmp('grub.efi'); efi = os.path.join(out, 'bootx64.efi')
    def disk(kind):
        """the small disk GRUB carries: its configuration and that file's signature"""
        d = tmp(kind); os.makedirs(d); c = os.path.join(d, 'grub.cfg'); open(c, 'w').write(CFG[kind]); keys('sign', c)
        subprocess.check_call(['tar', '--format=ustar', '--owner=0', '--group=0', '--mtime=2026-01-01', '-C', d, '-cf', d + '.tar', 'grub.cfg', 'grub.cfg.sig'])
        return d + '.tar'
    early = tmp('early.cfg', EARLY)
    subprocess.check_call(['grub-mkimage', '-O', 'i386-pc', '-o', core, '-m', disk('bios'), '-p', '(,gpt1)/boot/grub', '-k', pub, '-c', early,
                           'biosdisk', 'multiboot', *COMMON])
    # no shim in front: the owner enrols NeOS's certificate in the firmware, and the firmware checks this file itself
    subprocess.check_call(['grub-mkimage', '-O', 'x86_64-efi', '-o', raw, '-m', disk('efi'), '-p', '/boot/grub', '-k', pub, '-c', early,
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
# GRUB's state file: which slot is the system. 1024 bytes that GRUB rewrites in place when it takes a trial off the list
env = os.path.join(out, 'neos.env')
if os.path.exists(env): os.remove(env)
subprocess.check_call(['grub-editenv', env, 'create']); subprocess.check_call(['grub-editenv', env, 'set', 'slot=a'])
old = os.path.join(out, 'grub.cfg')
if os.path.exists(old): os.remove(old)       # from a build before the signed start
print('grub-core.bin: %d sectors, bootx64.efi: %d bytes, neos.bin.sig: %d bytes' % (n, os.path.getsize(efi), os.path.getsize(os.path.join(out, 'neos.bin.sig'))))
