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
