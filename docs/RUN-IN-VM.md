# Running NeOS in a virtual machine

You need two files: `neos.iso` (boots NeBoot through GRUB) and `neos-disk.img` (the NeOS drive: NeSecure header,
asset pack, Bedrock, encrypted volume). NeBoot reads the drive over legacy IDE, so it must be the **primary IDE master**.

| VM | Settings |
|---|---|
| QEMU | `qemu-system-x86_64 -cdrom neos.iso -boot d -m 512 -vga std -drive file=neos-disk.img,format=raw,if=ide,index=0` |
| VirtualBox | Type Other/Unknown (64-bit), 512 MB RAM, graphics VBoxVGA, EFI **off**. Storage: IDE controller with `neos-disk.img` converted by `VBoxManage convertfromraw neos-disk.img neos-disk.vdi` as primary master, `neos.iso` as the optical drive. Boot order: optical first. |
| VMware | Legacy BIOS (not UEFI), IDE disk using the converted image (`qemu-img convert -O vmdk`), ISO in the CD drive. |

Known limits: the display is the Bochs/QEMU VBE adapter at 1920x1080 (VirtualBox "VBoxVGA" and VMware may not expose it; QEMU does);
no mouse yet (keyboard only: Super opens Start, Super+Arrows snap, Super+T new tiled terminal); no network.
