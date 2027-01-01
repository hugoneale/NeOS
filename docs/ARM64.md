# NeOS on AArch64

The second machine. NeOS for ARM64 is **the same source** as NeOS for the PC: the kernel, NeBoot, the desktop, the apps,
the programs and the services are compiled twice, once by `pc` for x86-64 and once by `pca64` for AArch64. It runs in
QEMU's `virt` machine, from the drive password to the desktop. It has not run on a real board yet (see Raspberry Pi 5 below).

```sh
ARCH=a64 tools/build-os.sh         # -> build/neos-os-a64.img, the whole system (about 2 minutes)
python3 tests/test_os_a64.py       # first start on an NVMe drive, the desktop, a second start (about 8 minutes)

tools/build_a64.sh                 # -> build/neos-a64.img, the kernel alone with its self tests
tools/run_a64.sh                   # run them: serial line on the terminal
python3 tests/test_kernel_a64.py   # the self tests on six machine variants, forced panics
```

Needs a P-Language checkout next to this repository (`PTYPE=` names another place) and `qemu-system-aarch64`
(`tools/setup.sh` installs it). The x86 and the ARM build both write to `build/`: build one after the other.

To look at it:

```sh
python3 tools/mkdisk.py build/disk.img
qemu-system-aarch64 -M virt -cpu cortex-a72 -m 1G -kernel build/neos-os-a64.img \
  -device bochs-display -device qemu-xhci -device usb-kbd -device usb-tablet \
  -drive file=build/disk.img,format=raw,if=none,id=d0 -device nvme,drive=d0,serial=neos \
  -device e1000,netdev=n0 -netdev user,id=n0 -serial stdio
```

## How one source serves two machines

- **The compiler.** `pc`, the self-hosted P-Type compiler, writes x86-64 only. `compiler/pca64.py` in P-Language reads
  exactly the dialect `pc` reads and writes AArch64: a kernel image for the Linux arm64 boot protocol (`target bare`)
  or a NeOS program (`target user`). It is tested against `pc` on thousands of random programs that must give the same
  results on both machines (P-Language `tests/test_pca64.py`). It is written in Python, as the first P-Type compiler was.
- **What differs is in folders named `a64`.** `kernel/a64`, `boot/a64`, `svc/a64`, `user/a64`. A function, constant, static
  or register block defined there takes the place of the one with the same name in the shared files, wherever that is
  (`tools/a64cat.py`). So an ARM file holds only what differs and the x86 files stay as they are. About 2,200 lines are
  ARM's own; everything else, about 220,000 lines, is shared.
- **The saved registers have the same numbers.** When the kernel is entered, the compiler's entry code saves 38 words
  laid out so that shared code finds what it reads where the x86 frame has it: word 14 is a system call's number and
  result, words 8, 9, 12, 5, 7, 6 its arguments, 15 the error word, 16 the address, 17 whether it came from a program,
  18 the flags, 19 the stack pointer. So the system calls, the scheduler, messages, capabilities and the program loader
  are the x86 files, unchanged.
- **PC ports.** `inb`, `outb` and their kin in shared code become calls to `port_in` and `port_out` (`kernel/a64/hw.p`):
  port 0xe9 is the debug channel, 0xf4 the exit, 0x3f8 the serial line, 0x1000 and up the board's window of PCI ports.
  Any other port reads as one with nothing behind it, so a driver for a chip only PCs have finds no device.
- **The clock.** `rdtsc` in shared code becomes a call to `tsc_now`: the processor's counter in nanoseconds, whatever
  rate the board's counter has. Waits, animation and entropy keep their meaning.

## What is ARM's own

| part | file | what it does |
|---|---|---|
| start | the compiler's entry code | from EL2 down to EL1 when started there, stacks, vectors, statics zeroed, the device tree's address kept |
| the board | `kernel/a64/plat.p` | the addresses of QEMU's `virt` board: serial port, interrupt controller, clock, PCI windows |
| console, ports, ways out | `kernel/a64/hw.p` | PL011 serial; the debug channel and the exit status through ARM semihosting; power off through PSCI; all of it harmless where the firmware has neither |
| device tree | `kernel/a64/fdt.p` | memory, command line, a loaded module, where PCI is; handed on in the tables the x86 kernel fills from multiboot |
| exceptions | `kernel/a64/exc.p` | exception classes handed on under the x86 numbers shared code knows (6, 13, 14); GICv2; the 100 Hz timer; the panic bundle with x0 to x30 |
| memory | `kernel/a64/vm.p` | 4 KiB pages, 48 bits, the same address layout and the same page flags as x86 (converted in one place); a program's translations are tagged with its number, so a switch forgets nothing |
| threads | `kernel/a64/sched.p` | the frame is 38 words instead of 21; everything else is `kernel/sched.p` |
| processors | `kernel/a64/smp.p` | which processor this is (TPIDR_EL1), starting the others through PSCI, each with an exception stack of its own |
| PCI | `kernel/a64/pci.p` | configuration space in memory (ECAM); the kernel gives the devices their addresses, which a PC's firmware does |
| the desktop's hardware | `boot/a64/hw.p` | the display (a plain PCI display set to 1920 x 1080, then used like a picture the firmware left on), the PL031 clock answered like the PC's clock chip, power |
| a service's runtime | `svc/a64/rt.p` | the clock and the (absent) ports for programs |

Kernel threads run on their own stacks; every interrupt, system call and fault arrives on a separate stack. A fault
caused by a bad stack is therefore still reported: `panic=so` ends in a panic bundle that names the guard page.

## What is tested

`tests/test_kernel_a64.py`, 67 checks: the 47 self tests (the memory, scheduler, message, capability, program and
package tests are the x86 ones, same source) with 256 MiB and 6 GiB, on a Cortex-A72, a Cortex-A76 (the Raspberry
Pi 5's processor), QEMU's newest model, started at EL2 and with EL3 present; the multi-processor tests (every processor reports in, a barrier, a spin lock,
atomic adds, threads spreading, four programs at once) with 2, 4 and 8 processors; seven forced faults and their bundles.

`tests/test_os_a64.py`, 23 checks: NeBoot seals a fresh NVMe drive through the disk service; the first-time guide and
sign-in with a USB keyboard; the Terminal; a file saved and read back after a restart; the Calculator as a program
outside the kernel, made to fault, its report; the network service leases an address through an e1000 adapter; the
sound card plays the chime; the three services run outside the kernel; the image with its drive packed behind it
(`tools/mkimage_a64.py`) starts with no drive attached.

## Limits

- **QEMU only.** No real board has started it.
- **The desktop uses one processor**, as the x86 desktop does today. The kernel starts up to eight (named in the device
  tree, started through the firmware by PSCI) and its multi-processor tests pass with 2, 4 and 8; nothing in the desktop
  image starts them yet on either machine. A kernel started at EL2 has no firmware to ask and stays on one.
- **GICv2 only**, which is what QEMU's default and the Raspberry Pi have. A machine with GICv3 stops with a panic.
- **No installer and no disc.** The image is started by something that knows the Linux arm64 protocol (`-kernel`, or a
  board's firmware). The ISO, GRUB and the installer are x86. "One image for both machines" is not done.
- **Not ported or not tried:** graphics acceleration (the 3D paths talk to PC graphics cards), USB drives and USB Wi-Fi,
  Bedrock's repair screens, updates, loadable driver modules, VEGA with a language model, sleep. Power management has
  nothing to read: there are no ACPI tables, so no battery, lid or power button.
- **Only three of the test scripts run on ARM** (the two above and the compiler's). The other 65 or so drive the x86 image.
  `tests/qemu_driver.py` starts either machine (`arch='a64'`), so they can be moved over one by one.
- **The processor's random source is not used** (RNDR, ARMv8.5); neither the A72 nor the A76 has it.
- **The ARM compiler is Python**, not yet P-Type compiling itself. A panic's backtrace is the fault address and the
  return address only: `pca64` keeps no chain of frame pointers.
- Crash reports show the first 15 saved registers under ARM names, but the layout of a report is the x86 one.

## What a Raspberry Pi 5 needs

Nothing here has run on a Pi, and it cannot be finished without one on the desk with a serial cable: the emulator has
no Raspberry Pi 5 model. What the port would take, in the order to do it:

1. **Hardware to test on.** A Pi 5, a USB serial adapter for its 3-pin debug connector, an SD card. Without the serial
   line the first failures cannot be seen.
2. **Start.** The Pi's firmware loads `kernel_2712.img` and passes a device tree, the same protocol QEMU uses, so the
   image format fits. The image is built for address 0x40080000 (`--base`); the Pi loads low in memory, so the base
   becomes a build setting, or the entry code learns to run wherever it was put.
3. **The board's addresses** (`kernel/a64/plat.p`, today constants of QEMU's board): the serial port is a PL011 at
   0x107d001000, the interrupt controller a GIC-400 (GICv2, the kind already driven) at 0x107fff9000 and 0x107fffa000.
   Both should come from the device tree, which `fdt.p` already walks. Memory starts at 0 there, not at 1 GiB.
4. **Power and further processors** go through the firmware by `smc`, where QEMU uses `hvc` (two instructions in `hw.p`).
5. **The picture.** The firmware leaves a framebuffer on and says where it is. NeOS already draws into such a picture
   (`boot/fwfb.p`, written for PCs that start through UEFI): what is new is asking the Pi's firmware for it.
6. **The RP1 chip.** USB, Ethernet and the pins hang behind a PCI Express bridge of the Pi's own. Its USB controllers
   are xHCI, which NeOS drives, but the bridge needs a driver before they can be reached. This is the largest piece.
   Until it works there is no keyboard.
7. **The SD card** has a controller of its own (SDHCI), a new driver for the disk service. Until then NeOS runs from
   the RAM disk packed behind the image, as in the third start of the test.
8. Later: Ethernet (the chip in RP1 is not one NeOS drives), Wi-Fi, sound over HDMI, the fan.

Steps 2 to 5 are days with a board at hand. Steps 6 and 7 are new drivers and take weeks.

## An idea for later: Apple's M-series Macs

A plan only. Nothing is built, no release is set, and it comes after the normal ARM version. It was written on
1 January 2027 from public pages (listed at the end); none of it has been tried on a Mac.

**What this is, and is not.** It is NeOS starting on the Mac itself, in place of macOS for that session. No translator is
needed: an M-series chip runs the same ARM64 code NeOS is already built for. What differs is everything around the
processor. It is not a way to run Mac programs on NeOS.

**Which Mac first: a Mac mini with the M1 (2020).** The M1 is the best documented, and a mini can be set aside for
testing more easily than somebody's laptop. It needs a monitor. A MacBook Air with the M1 is the second choice: the
screen is built in, but its keyboard is Apple's own design and needs its own driver. M2 would follow. M3 works in Asahi
Linux with gaps (no sleep, slow 3D). **Not M4 or later:** Apple's page table monitor (SPTM) stopped the Asahi team's
tools there. By August 2026 they had found a way to study those chips again and had the SSD answering, but their
installer does not offer M4 or M5.

**The smallest first goal: a picture, then a keyboard.** No SSD, network, sound or graphics acceleration; NeOS runs from
the RAM disk packed behind its image, so it never writes to the Mac's own drive.

| Step | What it takes | Size, as a guess |
|---|---|---|
| 1. Text over the cable | A loader hands over an ARM64 image and a device tree, as QEMU does. NeOS must run from another address, learn its serial port, and map devices with the strict memory type the M1 insists on | 1 to 2 weeks |
| 2. A picture | Apple's firmware leaves a framebuffer on, and the loader passes on its address. NeOS already draws into one (`boot/fwfb.p`); the pixel format may be new | Days |
| 3. Interrupts and the clock | Apple has its own interrupt controller (AIC) in place of the GIC, and the timer arrives as an FIQ, which NeOS does not handle today | 1 to 2 weeks |
| 4. A USB keyboard | NeOS drives xHCI, but on a Mac the controller sits behind Apple's USB start-up and its memory guard (DART), which works in 16 KB pages where NeOS uses 4 KB | 3 to 6 weeks |
| 5. The desktop | Mostly what is already there, on one processor. The M1 has no firmware to start the others through PSCI | 1 to 2 weeks |

That is about two to three months, and the tester's turnaround sets the pace as much as the code does. Until step 4
works, keys can be sent over the cable from the second computer. A system to use every day (SSD, Wi-Fi, sound, sleep,
graphics) is a different size: Asahi Linux has worked on that since 2021 and is not finished.

**What a tester does.** They need the Mac, a second computer, a USB-C data cable and a full backup. The second computer
should be a Mac, because that is also what repairs the first one if it will not start.

1. Update macOS, back up, and check that the backup opens.
2. Make a small separate partition with its own copy of macOS, and from the recovery screen allow that one to start other
   systems. Apple keeps this setting per system, so the normal macOS keeps its full protection.
3. Put the loader there once. After that, each test build comes over the cable and lives in memory only.
4. Start a build, then send back the text from the cable and a photo of the screen.

**Getting back to macOS.** Shut down, hold the power button until the start-up choices appear, and pick macOS. To end the
testing, remove the extra partition; exact steps must be written and tried before anyone is asked to do this. If the Mac
does not start at all, Apple's "revive" from a second Mac (macOS 14 or later) keeps the files, and "restore" erases them.
Two rules for our builds: no driver for the internal SSD, and never touch the small flash chip that holds the Mac's
identity, because only Apple can put that back. The risk is low, not zero, and a tester must be told so.

**Asahi Linux, its licence, and what we may use.** Nearly all public knowledge of this hardware comes from the
[Asahi Linux](https://asahilinux.org) project, and NeOS would say so wherever it uses it. In November 2026 the project
said it is moving all its repositories from MIT to the GPL, version 2 or later, because its work was being taken without
credit, some of it reworded with AI. So:

- **We do not copy, translate or reword its code**, and do not feed it to an AI to write ours from. Drivers are written
  from its documentation, Arm's manuals and our own measurements. This section was written without opening its code.
  The documentation has terms of its own, to be checked before any of its text is quoted at length.
- **If its code ever went into NeOS,** the NeOS that contains it would have to be given out under the GPL, with source.
  That is a decision about all of NeOS and is Hugo's. The NeOS repository states no licence today.
- **The loader is the open question.** The easy road is the project's own, m1n1, unchanged and as a separate program.
  Passing it on brings its licence duties, and whether joining it to a NeOS image counts as one work needs proper
  advice. A tester can fetch it from the project instead. Older copies were MIT; that does not change what was asked.
- **Ask first.** A short message to the project saying what we plan costs nothing.

**Before starting:** the ARM version released, a tester with an M1 mini, and a yes from Hugo.

Sources: Asahi Linux on [M4 and SPTM](https://asahilinux.org/2026/08/progress-report-7-2/),
[the licence](https://asahilinux.org/2026/11/progress-report-7-3/) (read as [quoted by LWN](https://lwn.net/Articles/1105936/)),
[how the M1 starts, its timer and interrupts](https://asahilinux.org/2021/03/progress-report-january-february-2021/),
[the loader](https://asahilinux.org/docs/sw/m1n1-user-guide/), [starting over a cable](https://asahilinux.org/docs/sw/tethered-boot/)
and [setting a Mac up, with its warnings](https://asahilinux.org/docs/platform/dev-quickstart/) (marked as largely obsolete);
Phoronix on [M3](https://www.phoronix.com/news/asahi-linux-official-m3); Apple on
[security per system](https://support.apple.com/guide/security/sec7d92dc49f) and
[revive and restore](https://support.apple.com/en-ug/108900). The 16 KB limit of DART and the keyboard of the Air are from
general knowledge and still to be confirmed.
