# Running NeOS in a virtual machine

`neos.iso` is self-contained: the NeOS drive (NeSecure header, asset pack, Bedrock, encrypted volume) is inside the boot
file and runs from RAM, so no disk has to be attached. Give the VM at least 512 MB of memory. Changes (such as your password) last until the VM is shut down.

| VM | Settings |
|---|---|
| GNOME Boxes / virt-manager (q35) | Create a VM from the ISO. Display: any (QXL, virtio or VGA all work). 2 GB RAM is plenty. BIOS firmware, not UEFI. |
| QEMU | `qemu-system-x86_64 -machine q35 -cdrom neos.iso -boot d -m 1024 -device virtio-vga` (or `-vga std`) |
| VirtualBox | Type Other/Unknown 64-bit, 1 GB RAM, EFI off, graphics VBoxVGA, ISO in the optical drive. |

Keys: Enter continues; NeSecure wants a password of 8+ characters. In NeOS, Super opens Start, Super+Arrows snap windows,
Super+T opens a tiled terminal. There is no mouse or network yet. Tested: QEMU q35 with virtio-vga and with std VGA, and
the old pc machine with an IDE disk (`neos-disk.img`, still built by `tools/build-iso.sh`). QXL (the Boxes default) works too.

To install NeOS on a virtual disk, pick **Install NeOS to a disk** in the boot menu (BIOS boot, disk of at least 64 MiB, virtio, SATA, NVMe or IDE); see [INSTALL.md](INSTALL.md).
