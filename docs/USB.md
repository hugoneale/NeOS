# NeOS USB and input drivers (0.2.x)

All of it is P-Type, built by the self-hosted `pc` with no C, assembler or linker. It sits on the kernel core (K1-K3):
`kernel/pci.p`, `xhci.p`, `hid.p`, `usb.p`, `usbms.p`, `ktest4.p`, plus two generators (`gen_usb.py` for the HID usage
to scan code table and the sample descriptors, and `strings_usb.txt`, which `gen.py` merges into the string table).

In the desktop's image these drivers do not run in the kernel: the same sources are built as a process of their own,
`svc/usb.p`, which the kernel loads as a module when there is an xHCI controller and starts again when it ends
([SERVICES.md](SERVICES.md), section USB). The kernel keeps the input rings (`kernel/input.p`) and the table of drives
(`kernel/usbcli.p`). In the kernel of the tests and in the installer they run inside, as described here.

| file | what |
|---|---|
| `kernel/pci.p` | PCI configuration space (ports 0xcf8/0xcfc), bus 0-7 scan with multifunction devices, table of found functions, BAR size and 64-bit base, `pci_find class`, `pci_enable` |
| `kernel/xhci.p` | xHCI host controllers (up to four): firmware handoff, reset, device context array (with scratchpad buffers), command ring, event ring, TRB rings with link TRBs and cycle bits, control transfers, doorbells, polled events |
| `kernel/usb.p` | hubs, plugging in and out, port reset, Enable Slot, Address Device, endpoint 0 packet size fix (Evaluate Context), descriptor walk, Configure Endpoint, HID interrupt endpoints kept armed |
| `kernel/hid.p` | report descriptor parser and report decoding (below) |
| `kernel/usbms.p` | USB drives (below): Bulk-Only Transport, the SCSI commands a disk needs, logical units, the table of drives and their rows in the block table |
| `kernel/ktest4.p` | boot tests: parser on synthetic descriptors and reports (no hardware needed), xHCI bring-up, enumeration, storage read/write |

## What the services see

- **Keyboards** (boot protocol, behind SET_PROTOCOL 0) become PS/2 scan code set 2 bytes in the same ring the PS/2
  driver fills, so `kbd_read` is the one keyboard API and the shell's existing decoding keeps working. Modifiers,
  extended (E0) keys, and break codes (F0) are produced.
- **Mice** (boot protocol, or any descriptor with relative X and Y) become PS/2 style 3-byte packets in the mouse ring
  (`mouse_read`, y up like PS/2) and a pointer event.
- **Tablets** (absolute X and Y, the pointer GNOME Boxes, QEMU's `usb-tablet`, and VM viewers use) become absolute
  pointer events scaled to 0..32767 on both axes whatever the device's logical range is.
- **Precision touchpads** (digitizer page, finger collections with tip switch, contact id, X, Y and contact count)
  become relative motion (a swipe across the whole pad is about 1800 pixels), tap-to-click (a touch under 300 ms that
  barely moved) and two-finger scrolling (wheel), plus the physical button.

`ptr_read` returns pointer events as one word: bits 0-3 kind (0 relative, 1 absolute), 4-11 buttons, 16-31 x, 32-47 y
(relative: signed 16-bit deltas, y down; absolute: 0..32767), 48-55 wheel (signed, positive up). It returns -1 when
empty. A poller thread (`usb_poll_thread`, high priority class) reads the event ring every tick.

## USB drives

A stick, a disk in a USB case and a card in a USB reader are **drives like any other**: each one is a row of kind 7 in the block
table (`kernel/blk.p`), so everything that works on a disk works on them. NeOS can be **installed on one** ([INSTALL.md](INSTALL.md)),
**started from one** on BIOS and UEFI, keeps its sealed volume and files there, and takes a signed update package from one.

* **What is a drive.** One logical unit of a device that holds a medium of 512-byte blocks. A stick has one; a card reader has one
  for each slot (`Get Max LUN`). A slot without a card is asked again once a second, so a card put in later becomes a drive then.
  CD drives and blocks of another size are passed over.
* **Commands.** INQUIRY, TEST UNIT READY, REQUEST SENSE, READ CAPACITY (10), MODE SENSE (6), READ (10), WRITE (10), SYNCHRONIZE
  CACHE (10); eight blocks a command, which is one block of NeFS. `blk_flush` reaches the stick's own memory.
* **Slow and stubborn devices.** At start a drive gets three seconds to say it is ready. A command may take ten seconds. A refused
  command is followed by REQUEST SENSE, as many sticks will not go on without it. A transport that went wrong gets the reset the
  standard asks for (the class request, then both endpoints cleared), and a read or write is tried three times.
* **Read-only.** A card with its switch at "lock" says so (MODE SENSE, or the refusal of a write): writes come back as -30.
* **Pulled out.** The drive keeps its row. Whoever is in the middle of a read or write waits there, for up to 15 seconds. Nobody waits for a
  stick whose files are being copied (request 7 of `svc/usb.p`): that read ends within a second, and the half copied file goes. A drive
  that comes back, in any socket, is taken for the same one only when it has the same size and the same first sector; the caller
  then goes on and has only seen a pause. Another stick is another drive, and the old row answers -19 from then on. The same
  holds for a card taken out of its reader.
* **In the installer** a drive that cannot be written is not offered, and neither is the stick the installer was started from (a
  drive that holds a disc image).

`usb_blk_sectors`, `usb_blk_read lba n pa` and `usb_blk_write lba n pa` still reach the first drive at physical addresses; the
kernel's own tests use them.

**Where it runs.** In the kernel, with the rest of USB: the controllers are not a service yet ([SERVICES.md](SERVICES.md)). What is on
a NeOS drive is sealed before it gets here, as with the disk service.

## Tests

`python3 tests/test_usb.py` boots QEMU with `qemu-xhci` plus `usb-kbd`, `usb-mouse`, `usb-tablet`, `usb-storage`, and
checks: enumeration of each device, the parser and decoders for keyboard, mouse, tablet and touchpad
(swipe, tap, scroll) on synthetic reports, a read of a known sector and a write that reaches the disk image, a boot
with no USB controller, and real key, mouse and tablet events injected over QMP arriving through the xHCI interrupt
endpoints, more than 255 reports from one device, so that a transfer ring wraps, and a keyboard behind two hubs: typed on, pulled out with a key held, another plugged in. QEMU has no touchpad model, so the touchpad is tested with a Precision Touchpad-style descriptor and
reports built in `ktest4.p`.

`python3 tests/test_usbdrive.py` is for drives while NeOS runs. The kernel writes and reads back every USB drive round after
round, and the test pulls a stick out and puts it back in another socket (no round fails), puts a different stick of the same
size in its place (a second drive; the first answers "gone"), plugs in a second stick and a third behind a hub, uses a reader
with two slots of which one cannot be written, and takes a card out of its slot and puts it back.
`python3 tests/test_install.py usb --stick` starts the installer from a USB stick made from the ISO, installs on a second USB
drive, and starts NeOS from that drive on BIOS and on UEFI. `python3 tests/test_update.py --usb` takes the update package from a
USB stick.

## Hubs, several controllers, plugging in and out

- **Units.** What the kernel holds is a unit: one function of one device. A device with several functions has one unit for each, and the first
  owns the xHCI slot, the contexts and the rings. `XD` is per unit, `XS` per controller (up to four), `UG` for all of USB.
- **Hubs** (`usb_hub_setup`, `usb_hub_check`): the controller is told about the hub and its ports, the ports are powered, and each is looked
  at when the hub's own endpoint reports a change. A device behind a hub gets its route string, and a slow device behind a fast hub the
  hub's translator. Hubs behind hubs work (tested two deep).
- **Plugging in and out** (`usb_service`, called by the USB thread after `xhci_poll`): a port of a controller is looked at when the controller
  reports a change, and all of them every two seconds. A device that went gives its slot back, its frames are freed, and a key that was
  held is let go. Everything behind a pulled hub goes with it.
- **Errors**: a transfer that stalls or never ends has its endpoint reset or stopped and its ring started again (`xhci_ep_recover`), so
  a refused request no longer leaves a device dead. A keyboard or mouse endpoint with an error is listened to again, four times at most.
- **Firmware**: `xhci_handoff` takes the controller from the firmware (xHCI legacy support) and switches its interrupts off;
  `xhci_intel_route` moves the sockets of Intel's 7 and 8 series chipsets to xHCI.

## The files on a stick

The app **USB drive** (`pkg/usbdrive`) shows what is on a stick and copies what you choose into Documents, Pictures, Music, Videos or
Downloads. It reads FAT12, FAT16, FAT32 and exFAT, on the whole drive, in an old-style partition or in a GUID partition.

What is on a stick was written by a stranger, so the work is split:

* **The app reads the format** (`pkg/usbdrive/a_fat.p`), in ring 3 and with no right beyond its own: read and change files in the home
  folder, open another app, and `rd`, a stick's sectors. A stick made to break a reader breaks that one window.
* **The desktop hands out sectors** (`shell/stick.p`) and never looks at what they say, apart from five bytes that tell a start-up disc
  from an ordinary stick. It gives sectors only of a USB drive that is plugged in, is not the one NeOS runs from and is not a
  start-up disc, only whole sectors inside the drive's size, and only to the program with `rd`. No call writes to a stick.
* **A copy goes from the stick to the file directly.** The app says "these sectors, to the end of that file", half a megabyte at a time;
  a thread reads them, so the desktop waits for no stick, also not for one that is pulled out.

No file in the home folder is replaced: when a name is taken the new file is called `name 2.ext`, and a file with the same name and size
counts as copied before. A file that could not be read to its end is taken away again and counted in the window. Nothing on a stick is
started, and `.exe` files are copied like any other.

`python3 tests/test_stick.py` holds the reader against images made by other people's tools (mkfs.fat, mtools, mkfs.exfat), against
damaged ones and against several hundred with bytes changed at random, then copies whole sticks with the app in the simulator.
`python3 tests/test_os_stick.py` does it in the booted system: plug in, copy, compare every byte on the sealed drive, pull a stick out in
the middle of a film, and start NeOS from a USB drive, which is not offered. It needs `dosfstools exfatprogs sleuthkit gdisk`.

## A drive for backups

Backup ([BACKUP.md](BACKUP.md)) is the one part of NeOS that writes to a USB drive: only to a drive the user agreed to erase for it, after a
question that names the drive by its maker and size, and never to the drive NeOS runs from or to a start-up disc. For that question a drive's
maker and product, as it answers them to INQUIRY, are kept by `kernel/usbms.p` and handed on by the USB service (request 6, `ucd_name`).

## Not done yet (honest list)

- Interrupts: the controllers are polled (every tick). MSI/MSI-X and a real IRQ path come with the IOAPIC work.
- EHCI, OHCI and UHCI controllers (PCs from before about 2012) have no driver.
- Keyboards other than boot protocol (report protocol keyboards, consumer keys, Pause) are not decoded. Print Screen is: it opens the screenshot tool.
  LED output reports (caps lock light) are not sent.
- USB drives: no drive of 2 TiB or more beyond its first 2 TiB (READ CAPACITY 16 and READ 16 are not sent), no blocks other than
  512 bytes, no UAS (such a device is used through its Bulk-Only setting), eight drives at most, and no TRIM. When the same PC
  holds NeOS on its own disk and on a USB drive, the disk wins. A stopped kernel leaves no record on a USB drive
  ([REPORTS.md](REPORTS.md)).
- A stick's files (below) are copied into the home folder; they cannot be opened where they are, and nothing can be written to a
  stick. NTFS and Mac formats are not read. A name is kept to 31 plain letters, a file of 1 GiB or more is left out, a folder shows
  its first 4096 entries, and one copy takes 4096 files and folders. A PC knows eight different drives from one start to the next.
- An SD card slot that is built into a laptop is usually not a USB reader (it is its own PCI device, SDHCI, or a Realtek or
  similar chip) and has no driver. A card in a USB reader works.
- At most 63 units, four controllers, 15 ports a hub. USB 3 hubs follow the same code but QEMU has none to test with.
- xHCI controllers that need 64-bit context (CSZ = 1) are handled by `ctx_at`; this is untested (QEMU uses 32 bytes).
- Nothing here is tested on real hardware yet. What a first start on a real PC needs: [REAL-PC.md](REAL-PC.md).

## P-Type notes for the language track

- A `static` size is in bytes while indexes are in elements; two of the bugs found here were exactly that (a `static PCS 16`
  indexed at word 8 traps with `ud2` and no message). A compile-time check for constant indexes would catch it (PTYPE-NEEDS 21).
- There is no `continue`, no infix address arithmetic (`a + 4` inside a call), and at most 6 arguments; the code works round all three.
- A function that is only called through an indirect `call` would remove the report-kind dispatch chains (PTYPE-NEEDS 22).

## Game controllers

`kernel/pad.p`, part of the USB service. Up to four at once, each with a place (0 to 3) it keeps until it is pulled out.

| Controller, on a cable | How it is read |
|---|---|
| Xbox 360, and the many pads that speak its protocol | its own protocol (interface class 255, subclass 93) |
| Xbox One, Xbox Series | Microsoft's game input protocol (class 255, subclass 71): it is told to switch on, and the Xbox button's message is answered |
| PlayStation DualShock 4, DualSense | HID, from the report descriptor |
| other USB game pads and joysticks | HID, with the buttons in the order most of them use |

Whatever the controller, the kernel keeps one word in one layout (Xbox names: A is the lower button), described at the top of
`kernel/pad.p`. The service hands it over with system call 38, kinds 16 to 27; `pad_get` in `kernel/input.p` reads it. When the service
ends, every button is let go and the controllers are found again by the next one.

`python3 tests/test_pads.py` plugs made-up controllers into QEMU (`tests/usb_fake.py`, over QEMU's `usb-redir`): each kind, all buttons,
sticks and triggers, pulling out and putting back, and behind a hub. The made-up controllers were written from Linux's `xpad` driver and from
the devices' descriptors as remembered, so they prove that the driver does what was meant. **No real controller has been tried.**

Not read: Bluetooth, the Xbox wireless dongle, wireless Xbox 360 receivers, vibration, motion sensors, touchpads as pointers, and
pads whose buttons are in an order of their own (they work, with buttons in the wrong places).
