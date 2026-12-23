# NeOS USB and input drivers (0.2.x)

All of it is P-Type, built by the self-hosted `pc` with no C, assembler or linker. It sits on the kernel core (K1-K3):
`kernel/pci.p`, `xhci.p`, `hid.p`, `usb.p`, `usbms.p`, `ktest4.p`, plus two generators (`gen_usb.py` for the HID usage
to scan code table and the sample descriptors, and `strings_usb.txt`, which `gen.py` merges into the string table).

| file | what |
|---|---|
| `kernel/pci.p` | PCI configuration space (ports 0xcf8/0xcfc), bus 0-7 scan with multifunction devices, table of found functions, BAR size and 64-bit base, `pci_find class`, `pci_enable` |
| `kernel/xhci.p` | xHCI host controller: reset, device context array (with scratchpad buffers), command ring, event ring, TRB rings with link TRBs and cycle bits, control transfers, doorbells, polled events |
| `kernel/usb.p` | port reset, Enable Slot, Address Device, endpoint 0 packet size fix (Evaluate Context), descriptor walk, Configure Endpoint, HID interrupt endpoints kept armed |
| `kernel/hid.p` | report descriptor parser and report decoding (below) |
| `kernel/usbms.p` | Bulk-Only Transport mass storage: TEST UNIT READY, READ CAPACITY (10), READ (10), WRITE (10) |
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

Mass storage for the rest of the kernel: `usb_blk_sectors`, `usb_blk_read lba n pa`, `usb_blk_write lba n pa`
(n up to 8 sectors, `pa` a physical address). The file system thread can wrap these as a block device.

## Tests

`python3 tests/test_usb.py` boots QEMU with `qemu-xhci` plus `usb-kbd`, `usb-mouse`, `usb-tablet`, `usb-storage`, and
checks: enumeration of each device, the parser and decoders for keyboard, mouse, tablet and touchpad
(swipe, tap, scroll) on synthetic reports, a read of a known sector and a write that reaches the disk image, a boot
with no USB controller, and real key, mouse and tablet events injected over QMP arriving through the xHCI interrupt
endpoints, and more than 255 reports from one device, so that a transfer ring wraps. QEMU has no touchpad model, so the touchpad is tested with a Precision Touchpad-style descriptor and
reports built in `ktest4.p`.

## Not done yet (honest list)

- Interrupts: the controller is polled (every tick). MSI/MSI-X and a real IRQ path come with the IOAPIC work.
- Hubs: devices behind a hub (QEMU adds one when a controller has too few ports) are not enumerated; give
  `qemu-xhci` `p2=8`. Hub class support (and so most real keyboards behind docks) is the next USB step.
- Hot plug: ports are scanned once at start. Port Status Change events are ignored.
- BIOS/OS handoff (xHCI legacy support capability) and warm reset of USB 3 ports are not implemented; QEMU does not
  need them, real hardware may.
- Keyboards other than boot protocol (report protocol keyboards, consumer keys, Pause/PrintScreen) are not decoded.
  LED output reports (caps lock light) are not sent.
- Stall and error recovery on bulk endpoints (Reset Recovery, Clear Halt) is not implemented; a failed command returns a code.
- Mass storage is one device, 512-byte-class blocks, 8 blocks per command, no LUN selection, no write-protect check.
- xHCI controllers that need 64-bit context (CSZ = 1) are handled by `ctx_at`; this is untested (QEMU uses 32 bytes).
- BARs placed above 4 GiB are not mapped (firmware places them below on QEMU).
- Nothing here is tested on real hardware yet.

## P-Type notes for the language track

- A `static` size is in bytes while indexes are in elements; two of the bugs found here were exactly that (a `static PCS 16`
  indexed at word 8 traps with `ud2` and no message). A compile-time check for constant indexes would catch it (PTYPE-NEEDS 21).
- There is no `continue`, no infix address arithmetic (`a + 4` inside a call), and at most 6 arguments; the code works round all three.
- A function that is only called through an indirect `call` would remove the report-kind dispatch chains (PTYPE-NEEDS 22).
