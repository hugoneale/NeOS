# NeOS on a real PC

NeOS has only ever run in virtual machines. This page says what stands between it and a first start on a real PC, what was built for that,
and how to try it. Nothing here has run on real hardware yet, and each part says so.

## The first PC

Read from Hugo's PC on 27 December 2026, with his yes (a read-only list, nothing was changed).

| Part | What it is | NeOS today |
|---|---|---|
| Board, firmware | ASUS TUF GAMING B650M-PLUS WIFI, AMI UEFI 3602 | UEFI start through GRUB works in QEMU with OVMF. **Secure Boot has to be off**: nothing of NeOS is signed yet (roadmap 4.6) |
| Processor | AMD Ryzen 7 9700X, 8 cores, 16 threads | starts on one; the kernel knows at most 8 (`MAXCPU`), and the desktop uses one |
| Memory | 64 GB | the first 64 GiB of addresses are used (`kernel/pmm.p`); what the firmware moved above that is left alone |
| Graphics | NVIDIA GeForce RTX 5060 Ti (10de:2d04), screen 2560 x 1440 | no driver, and none planned soon: the firmware's own picture is used, drawn by the processor and stretched ([GPU.md](GPU.md)) |
| USB | four xHCI controllers: 1022:15b6, 15b7, 15b8 (in the processor) and 1022:43f7 (chipset, behind a PCI switch) | all four are started; three of them were out of reach before this change (see below) |
| Keyboard, mouse | USB: a keyboard with several functions (3142:a010), a Logitech G203 mouse (046d:c092, also several functions) | devices with several functions are now read function by function |
| Drives | two Samsung NVMe (144d:a808, a809), one SATA disk on AHCI (1022:43f6) | drivers exist, tested in QEMU only. **Running from the stick does not write to them** (below) |
| Network | Realtek RTL8125 2.5 Gbit (10ec:8125, revision 05: an RTL8125B) | driver written (`kernel/rtl8125.p`), **never run on the chip**: QEMU has no model of it, only a stand-in made for the test ([NETWORK.md](NETWORK.md)) |
| Wi-Fi | Realtek RTL8852BE Wi-Fi 6 (10ec:b852), Bluetooth on USB (13d3:3571) | **no driver yet**; needs the chip's firmware file and a much larger driver |
| Sound | AMD HD Audio (1022:15e3), NVIDIA HDMI audio | the HDA driver exists, tested in QEMU only |

## What was in the way of a first start, and what was done

Found by starting the disc in QEMU as an ordinary PC would: UEFI, the ISO on a USB stick, no PS/2 port, the keyboard behind a hub
(`tests/test_realpc.py`). The picture came up; the keyboard was dead.

| In the way | Done |
|---|---|
| A USB device behind a hub was not seen. On most PCs some sockets, and every dock and monitor, are hubs | hub driver, any depth, slow devices behind fast hubs included (`kernel/usb.p`) |
| Only the first USB controller was used, and only on PCI buses 0 to 7 | up to four controllers; the PCI scan follows every bridge (`kernel/pci.p`) |
| What was plugged in after the start was never seen | ports are looked at when they report a change and every two seconds; pulled devices are forgotten, held keys let go |
| A device with several functions gave only its first | each function that is a keyboard, pointer, stick or hub gets its own unit |
| The firmware kept driving the USB controller for its own keyboard support | NeOS asks for the controller and switches the firmware's part off (xHCI legacy support) |
| One refused request left a device dead (many mice refuse SET_IDLE) | the endpoint is put back in order and the start goes on |
| The timer was measured against the old PC timer and waited for it for ever; some newer Intel laptops switch it off | measured with the ACPI timer or the battery clock instead (`boot/clock.p`, [KERNEL.md](KERNEL.md), "Time") |
| Printing waited for ever for a serial port to get ready | a missing port is detected, and the wait has an end (`kernel/hw.p`) |
| A PC has no serial port: a stop of the kernel showed nothing | the log is drawn on the screen at any kernel stop, and from the start with the boot menu's third entry (`kernel/scrlog.p`) |

## A first try

1. Write `neos.iso` to a USB stick as it is (Rufus in "DD image" mode, balenaEtcher, or `dd`). **Everything on the stick is replaced.**
2. In the firmware set-up (Del at power-on on this board) turn **Secure Boot** off. Windows may then ask for its BitLocker recovery key at its
   next start if the Windows drive is encrypted: have that key at hand first, or turn Secure Boot on again before starting Windows.
3. Start from the stick (F8 at power-on shows the boot menu on ASUS boards) and pick **NeOS with the start-up log**, the last line of
   the menu. The line above it is the installer: do not pick that one on this PC.
4. Photograph the list. Under the network line the log waits a few seconds for the RTL8125 driver and says how far it got: the chip
   version and address, whether the cable has a link, and the address the router gave. "did not start, step N" names where it stopped
   (1 the registers do not answer, 2 or 4 the reset does not finish, 3 no usable address, 5 no memory, 6 not an RTL8125B, 7 the reset
   of the cable side does not finish). Plug the cable in before starting. The list stays for 30 seconds, then NeOS goes on by itself.
5. Press a key: "key received" means the keyboard works. Then NeOS goes on to its first screen.

Running from the stick keeps the NeOS drive in memory: it reads the PC's NVMe and SATA controllers to see what is there and writes nothing
to them. `tests/test_realpc.py` checks this on every run with an NVMe and a SATA drive laid out as Windows leaves them: not one byte
may differ afterwards, also after an account was made and the desktop used (`--desktop`). Only **Install NeOS to a disk** writes to a drive, and it should not be picked on this PC until the installer can keep another
system's partitions (roadmap 6.3).

If the screen stays black after GRUB's menu, the kernel stopped before it could draw: say so, with what the menu looked like. If it stops
later, the screen shows the log up to that point.

## What is not known until it runs

- Whether GRUB can load the image at the address it is built for (1 MiB and up, about 60 MiB) on this firmware.
- xHCI on AMD's controllers: the driver was only ever run against QEMU's two models.
- The RTL8125 driver against the real chip: registers at BAR 2, leaving the firmware's mode, the link without Realtek's microcode, frames.
- NVMe and AHCI against real drives, the HDA driver against a real codec, ACPI power-off on this board.
- How fast the desktop is at 2560 x 1440 when the processor draws every dot.

## Not built yet

EHCI, OHCI and UHCI (PCs from before about 2012), USB interrupts (the controllers are asked a hundred times a second, which costs little),
keyboards that only speak report protocol, keyboard lights, Bluetooth, the RTL8852BE Wi-Fi driver, more than 8 processors.
