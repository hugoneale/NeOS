# Power: battery, mains, lid, power button, sleep

Shut down and restart are in `kernel/power.p` (see the roadmap, 4.8). This page is about the rest of 4.8.

## Why an interpreter

A PC does not say how full its battery is in a table. Its firmware ships small programs in a byte code (AML, in the ACPI tables
DSDT and SSDT) and the system has to run `_BST` of the battery device to get an answer; that program usually talks to the laptop's
embedded controller. So NeOS has its own interpreter for that language, written in P-Type like everything else.

| File | What it does |
|---|---|
| `kernel/aml.p` | The interpreter: loads the tables into a tree of names, runs methods. Touches no hardware itself; every read and write of memory, ports, PCI, the embedded controller and the clock goes through a handful of functions the host gives it. Bounded: 40 levels of nesting, 4 million steps and 10 seconds of waiting per call, fixed memory. A method that goes wrong returns an error; it cannot stop the kernel |
| `kernel/battery.p` | Finds the battery (`PNP0C0A`), mains (`ACPI0003`) and lid (`PNP0C0D`) devices and turns `_BIX`/`_BIF`, `_BST`, `_PSR`, `_LID` into percent, state, rate, minutes |
| `kernel/acpi.p` | The host side in the kernel: hands the tables over, does the hardware accesses, drives the embedded controller (ports from the ECDT or the controller's `_CRS`), reads the power button, and runs the power thread |

The power thread asks the button ten times a second and the battery and lid every two seconds. A PC whose tables name no battery
and no lid gets none of its firmware methods run. `noacpi` on the kernel command line switches the whole part off.

What the desktop gets (`shell/pstbump.p`): `SYS_BATT` percent or -1, `SYS_BATST` (bit 0 discharging, 1 charging, 2 nearly empty,
3 on mains, 4 a battery is in, 5 lid closed), `SYS_BATMIN` minutes left or to full, or -1. The tray shows the battery filled to
its charge, red at 15 % or less when not on mains, with a bolt on mains, and a mains sign alone when there is no battery. The
resources panel has a battery row; `battery` in the Terminal prints the same.

## Sleep

Sleep in the power menu, `sleep` in the Terminal, the power button, or closing the lid: the screen goes black, the desktop stops
drawing and the session is locked. A key, a pointer button, the power button or opening the lid wakes it, at the sign-in screen.

This is a light sleep: the processor idles, but memory, drives and network stay powered, and on a real laptop the backlight stays
on behind the black picture, because switching it off needs a driver for that PC's graphics chip. The deeper kind (ACPI S3,
everything off but memory) is not built. It needs every device put back exactly as it was after waking, which NeOS can only do for
devices it drives itself; a real PC's screen is still the firmware's. Most laptops since about 2020 no longer offer S3 at all.

## How it is tested

- `tests/test_aml.py suite`: 24 methods of `tests/aml/suite.asl` covering the language, each answer first checked with ACPICA's own
  interpreter (`acpiexec`), then the same on NeOS's; nothing grows over repeated runs.
- `tests/test_aml.py tables`: the firmware tables of 26 real laptops (19 HP, also Lenovo, Dell, ASUS, Acer, Huawei; listed in
  `tests/aml/real.txt`, fetched from the linuxhw/ACPI collection at a fixed commit, not kept in this repository). All load, the
  battery devices are found, and on an HP Laptop 15-dy2 the battery methods run against a pretend controller: discharging,
  charging, removed.
- `tests/test_battery.py`: QEMU has no battery, so the test gives it one more table (`tests/aml/qemu_battery.asl`) whose methods
  read the second serial port, and plays the controller there. Kernel alone, then the booted desktop: tray, low and charging,
  battery removed, and sleep and wake by key, by power button and by lid.

## Not yet known

- No real laptop has run this yet. The embedded-controller port driver follows the specification but QEMU has no such controller,
  so it has only been run against the pretend one in the Linux bench.
- The firmware of the 26 laptops has names NeOS's tables do not define (about a dozen across all of them); the methods that use them fail and are skipped.
- A PC without the classic power-button register ("hardware reduced") does not have its button read.
- Events are asked for, not delivered: a battery change shows within two seconds, not at once.
