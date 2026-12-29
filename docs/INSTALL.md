# Installing NeOS on a disk

The NeOS ISO has two entries in its boot menu: **NeOS (run from this disc)** and **Install NeOS to a disk**. The installer is
a program of its own, written in P-Type like the rest of NeOS (`install/`), built on the kernel's drivers (`tools/build-installer.sh`
makes `build/installer.bin`). It is also the last row of the Getting Started guide (`docs/img/getting-started-install.png`).

```sh
tools/build-iso.sh                        # build/neos.iso: live NeOS, installer and the payload it writes
qemu-system-x86_64 -machine q35 -m 1024 -cdrom build/neos.iso -boot d -drive file=disk.img,format=raw,if=virtio   # truncate -s 2G disk.img
tests/test_install.py all                 # installs onto virtio, AHCI, NVMe and IDE disks and boots each result on BIOS and UEFI
tests/test_install.py nvme --uefi         # installs from the disc on UEFI firmware
tests/test_install.py usb --stick         # started from a USB stick, installs onto a second USB drive and starts NeOS from it
```

## What you do

1. Choose **Install NeOS to a disk** in the boot menu (on BIOS and on UEFI firmware; Secure Boot has to be off while installing, and can be
   turned on afterwards with NeOS's own certificate: [SECURITY.md](SECURITY.md)).
2. Pick a disk. The installer lists SATA (AHCI), NVMe, IDE and virtio disks and USB drives (sticks, disks in a USB case, cards in a
   USB reader) of at least 64 MiB. The disc or stick you started from is not listed, and neither is a card that cannot be written.
3. Type `ERASE` to confirm. Anything else changes nothing. Nothing has been written up to this point.
   On a disk that already holds NeOS you can type `REPAIR` instead: the system is written again and your files, password and account are
   kept ([SECURITY.md](SECURITY.md)). The next two questions are then not asked.
4. Choose the NeSecure password (8 to 63 characters, typed twice).
5. Choose what NeSecure does after wrong passwords. **Never wipe is the default** (press Enter). After N wrong passwords in a row the
   drive's key is destroyed; or only when you say so in Settings, Privacy and security. You can change the choice there at any time.
6. The installer writes and then reads everything back (see below), and says `INSTALL-OK`. Remove the disc and restart: NeSecure
   asks for the password, then the NeBoot menu appears.

![the installer: disk list, wrong-password policy, progress](img/installer.png)

The mouse works too, and so do the arrow keys on the lists; **Escape** or **Back** goes one question back. The screens are drawn by the shell's
own code (`install/pic.p` on top of `shell/welcome.p`), on UEFI and BIOS alike, into the 32-bit picture GRUB sets up. Without one (or on a screen
smaller than 960 x 584) the installer shows 80 x 25 characters instead. `tools/build-instsim.sh` builds the screens as a Linux program to look at.

Keys: PS/2 and USB keyboards, and the serial port (115200 8N1), where it prints every screen as text: that is how `tests/test_install.py` drives it.

## What ends up on the disk

| sectors | what |
|---|---|
| 0 | protective MBR with GRUB's `boot.img` (written last, so an interrupted install leaves no half-bootable disk) |
| 1 .. 33 | the partition table (GPT) |
| 34 .. 2047 | p3 "BIOS boot": GRUB core image, with its configuration and NeOS's public key inside it; rest zeroed |
| 2048 .. 34815 | p1 "NeOS start", an EFI system partition, FAT16, 16 MiB: `/EFI/BOOT/BOOTX64.EFI` (GRUB, signed for Secure Boot), `/boot/neos.bin` and `/boot/neos-b.bin` (the two system slots, 6 MB each) with their `.sig`, `/boot/neos.env`, `/NEOS.CER` |
| 34816 .. end - 34 | p2 the NeOS drive (type `4e654f53-6472-6976-a5e1-7d1c0b9f2a36`), laid out as in [NEBOOT.md](NEBOOT.md): NeSecure header, asset pack at 16, Bedrock at 32784, the 4096-sector encrypted volume at 32912 |

The last 33 sectors hold the second copy of the partition table. The rest of the disk is not scrubbed.

The same drive starts on both kinds of firmware: BIOS runs sector 0, UEFI runs `BOOTX64.EFI`, which is where it looks on a drive it does not
know. No entry is written to the firmware's own boot list.

At boot GRUB loads `neos.bin` (NeBoot on the kernel core), and only when `neos.bin.sig` is NeOS's signature of it: a changed system file is
refused with a plain message ([SECURITY.md](SECURITY.md)). GRUB reads no configuration file from the drive. NeBoot takes the NeOS partition as its drive (from the GPT, or the one of type 0xda in the MBR of drives installed earlier) and
reads and writes sector numbers relative to it (`boot/hw.p`, `dsk_find`). It uses ATA PIO when a legacy IDE disk answers and the
kernel block drivers otherwise (`boot/blkglue.p`), so the same disk boots on virtio, AHCI, NVMe and IDE.

## NeSecure at install time

The installer calls the kernel's own volume code (`kernel/vol.p`, with `vol_base` set to the partition start): fresh salt and master key,
the password stretched with the same Argon2id as NeBoot (3 passes over 64 MiB), master key stored wrapped by it, then every volume sector
encrypted with ChaCha20. The password lives in the installer's memory only and is cleared afterwards. The wipe policy is recorded in the
header sector at byte 128: `NEPOLV01`, policy (0 never, 1 after N, 2 when the owner says so), N, wrong passwords so far.

Entropy for the salt and the master key is the processor's random source (RDRAND, `kernel/hwrng.p`) mixed with the cycle counter at every step and at every
key press while you type. On a processor without RDRAND only the timing is left, and that is then the weakest part of the install.

## Checked

Before it says it is done the installer reads back and compares: the GRUB core, the kernel image and its signature, GRUB for UEFI, the certificate, the asset pack, Bedrock,
the partition tables, then unlocks the new volume with the password you typed and decrypts three blocks against their expected content.
`tests/test_install.py` repeats this from outside with the independent Python NeSecure reference (`tests/nesecure_ref.py`), reads the FAT16
with mtools, and then boots the installed disk in QEMU: GRUB, NeBoot, a refused wrong password, the right password reaching the menu.

## What is not done

- Secure Boot works only after the owner has enrolled NeOS's certificate in the firmware by hand; the installer does not do it, and the disc itself
  starts only with Secure Boot off.
- On UEFI firmware whose picture is smaller than 800 x 600 the installer stays dark (the serial port still works).
- Whole-disk install only: no dual boot, no resize, no choosing partition sizes. The installer seals NeBoot's 4096-sector volume; NeOS extends it to the
  end of the partition at its first start.
- Disks only if the kernel has a driver: IDE up to 2^48 sectors, virtio/AHCI/NVMe as in [STORAGE.md](STORAGE.md), USB drives as in
  [USB.md](USB.md). An SD card works in a USB reader; the card slot built into a laptop is usually not one and has no driver yet.
- A PC only starts from a USB drive when its firmware is told to (the boot menu key, or the boot order). When the PC's own disk
  holds NeOS as well, NeOS uses that one.
- GRUB is the boot loader on disk (as on the ISO); a P-Type loader is future work.
- Wipe-after-N and owner-armed are recorded, not enforced (see above).
- Real hardware is untested; everything here is QEMU.
