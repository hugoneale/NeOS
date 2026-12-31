# Twin Core: other systems' machines beside NeOS

Design document 2.7 ("Twin kernels") and stage 9 of the [build plan](ROADMAP.md). A **guest** is a whole second machine that
runs beside NeOS on the same processor: its own processor mode, registers and memory. Linux, and later Windows with the user's own
licensed copy, run as guests, and their programs are shown in NeOS. NeOS stays the only system that touches the real hardware.

Code: `kernel/hv.p`, `kernel/hvdev.p`, `kernel/hvpci.p`, `kernel/hvnet.p`, `kernel/hvlinux.p`, `kernel/gen_hv.py`. Checked by `python3 tests/test_hv.py`,
`python3 tests/test_twin_linux.py` and by the kernel's own start-up tests (`kernel/ktesthv.p`).

## What is built: steps T1 to T4, and of T5 the drive and a network card to NeOS

A hypervisor for **AMD processors** (AMD-V, also called SVM) with nested paging. Hugo's PC has a Ryzen 7 9700X, and QEMU can
emulate AMD-V without help from the build machine, so every push tests it. Intel's VT-x is step T7.

| A guest | How NeOS holds it | Check |
|---|---|---|
| runs its own code in its own processor mode | the processor's guest mode; NeOS loads and saves all its registers | a guest prints a line, adds 1 to 100 and halts |
| has only the memory NeOS gave it | a second set of page tables, from the guest's addresses to frames picked by NeOS | a read one byte outside is stopped, with the address |
| cannot keep the processor | every interrupt of the PC ends the guest's turn, even with the guest's interrupts off | `cli; jmp $` is stopped after its 10 ticks, and NeOS's clock ran on |
| sees no port and no special register of the PC | all 65,536 ports and every special register of the host come to NeOS first | reading the register that says where the host keeps its state gives the guest a fault |
| has special registers of its own (T2) | FS and GS base and the system-call registers are kept per guest by the processor, EFER by NeOS | a 64-bit guest sets its GS base and reads its EFER; the host's are unchanged afterwards |
| has floating-point and vector registers of its own (T2) | saved after every turn; the thread that runs the guest then gets its own back | two guests take turns and each finds its own value |
| cannot become a hypervisor | every AMD-V instruction comes to NeOS | `vmrun` in a guest stops it |
| is told who runs it | `cpuid` leaf 0x40000000 answers `NeOSTwinCore` | read from inside the guest |
| leaves nothing behind | frames are zeroed when given and returned when the guest ends | free memory before and after is equal |
| has a small PC around it (T3) | two interrupt controllers, the timer chip, the first serial port and the clock chip's ports, all worked out by NeOS on the guest's own record (`kernel/hvdev.p`) | a guest sets its timer to 10 ms, sleeps, and is woken five times at that pace; its serial text arrives |
| takes interrupts only from its own PC (T3) | NeOS hands an interrupt in when the guest can take one, and is told by the processor the moment a guest that had them off lets them in | one arrives exactly at the guest's `sti` |

Four guests at most, 1 GiB each, for now. A guest that waits for an interrupt costs no processor time. A guest runs in the thread that calls `hv_run`, on any CPU, and the scheduler treats that
thread like any other. Only ring 0 can start one: the two interrupt gates of the hypervisor are closed to programs.

### The calls

| Call | |
|---|---|
| `hv_ready -> 0/1` | can this PC run a guest. `hv_whynot` says why not: no AMD-V, switched off in the firmware, no nested paging |
| `hv_guest_new pages -> g` | a guest with that many zeroed pages from address 0; -1 when refused |
| `hv_guest_long g ip sp`, `hv_guest_prot g ip sp`, `hv_guest_real g ip sp` | start state: 64-bit mode as a 64-bit system expects to be started, 32-bit protected mode with paging, or real mode as at power-on |
| `hv_gpa g addr`, `hv_ld32`, `hv_st32` | reach the guest's memory from NeOS |
| `hv_run g ticks -> why` | run until it halts (1), says done (2), its time is up (3), touches memory it was not given (4), uses a forbidden instruction (5), triple-faults (6), is in a state the processor refuses (7), or does something NeOS does not know (8) or does not handle yet (9). 10: the guest gave up its turn, and `hv_run` again goes on |
| `hv_guest_free g` | end it and return its memory |

The install pipeline of design 2.8 gets its gate in front of `hv_guest_new` (agreed with the Windows programs work): a guest is
given no drive and no network until that gate says so. Today a guest has neither, because no such device exists yet.

### Found on the way: QEMU does not keep an unpaged guest apart

QEMU 8's emulation of AMD-V skips the second set of page tables while the guest has no paging of its own, so such a guest reads
the PC's memory (`target/i386/tcg/sysemu/excp_helper.c`, the `CR0_PG_MASK` test). A real AMD processor does not do this. NeOS does
not assume either: the first time the hypervisor is used, one real-mode guest tries to read one byte it was not given
(`hv_probe`). Stopped at that address: guests may start unpaged, as a PC does at power-on. Not stopped: from then on a guest must
have paging on, and any write to CR0, the only way to switch it off, stops the guest. The start-up log says which of the two
this processor is. Under this QEMU, Linux will therefore be started in 64-bit mode directly, which its boot protocol allows.

### Linux starts (T4)

An **unchanged Linux kernel**, the one Ubuntu ships (6.8, `linux-image-virtual`), starts as a guest of NeOS, unpacks a RAM disk,
runs a program from it and asks for a restart, where NeOS ends the guest. `kernel/hvlinux.p` is the loader: it reads the kernel
image's own header, puts the kernel at the address it prefers, writes the table Linux expects from a boot loader (memory map,
command line, where the RAM disk is) and starts it in 64-bit mode by Linux's 64-bit boot protocol. No firmware runs in the guest.

| | |
|---|---|
| `hv_linux_new kern klen rd rdlen pages -> g` | a guest with that much memory, holding that kernel image and RAM disk, ready for `hv_run`; -1 with `hv_linux_whynot` |
| what Linux sees | a 64-bit processor without the wide vector registers, the memory NeOS gave it, two interrupt controllers, the timer chip, one serial port, a PCI bus with a drive and a network card on it when NeOS gave them. No ACPI |
| its console | the guest's serial port, kept by NeOS (`hv_serial_count`, `hv_serial_byte`) and echoed to NeOS's own log when asked. `hv_serial_type g ch` types a byte to the guest; the test types a line that the Linux shell reads and carries out |
| its end | a restart asked through the keyboard controller's port, the way a PC does it, ends the guest with reason 2 |

To try it: `qemu-system-x86_64 -kernel build/neos.bin -initrd "vmlinuz,initrd.cpio" -append twinlinux -cpu max -m 1G -serial stdio`.
NeOS runs its own tests, then starts the first file as a Linux kernel with the second as its RAM disk and 256 MiB. A third file,
if given, is the guest's drive. With `twinnet` as well and an adapter for NeOS, the guest gets a network card.
`tools/mkinitrd_twin.py` builds the RAM disk from a static busybox. The test downloads the kernel and busybox with `apt`; neither
is kept in this repository and neither is in any NeOS image.

Measured under QEMU's emulation: about 108,000 returns to NeOS for one start to a program, 17,931 bytes of console; with the
drive test about 123,000.

Three things NeOS does for Linux that the test guests did not need: it answers the processor-description leaves a 64-bit kernel
reads (`cpuid` 0x80000000 and up, with the features NeOS does not carry for a guest hidden); it accepts, and ignores, writes to a
short list of special registers a kernel sets at start-up (`hv_msr_quiet`), while any other still gives the guest a fault; and
where the processor does not keep an unpaged guest apart (below), it takes every write to CR0 itself and carries it out for the
guest unless it would switch paging off (`hv_x_cr0`).

**The hypervisor is in the desktop image** (about 74 KB of it), reached only through the system calls below. The installer carries `kernel/hv_none.p` in its place.

### A drive for the guest (T5, first half)

`kernel/hvpci.p`. The guest finds a PCI bus with a host bridge and, **only when NeOS gave this guest a drive**, one virtio block
device of the port-driven kind (virtio 0.9), which Linux and the virtio drivers for Windows both carry. Its 64 ports and the two
PCI configuration ports come to NeOS like every other port. The guest puts requests in a queue in its own memory; NeOS carries
each out and asks for the device's interrupt.

| | |
|---|---|
| `hv_disk_give g base bytes ro` | **the gate.** This guest's drive is that run of the PC's memory; `ro` 1: it may only be read. Never called: no drive on the bus |
| `hv_disk_stat g 0/1/2` | sectors read, sectors written, requests refused |
| what a guest can reach | sectors inside the drive, nothing else: every request is checked against the drive's length, and every address the guest names is looked up in the guest's own memory |
| what is refused, with an error to the guest | a request past the end, one that is not whole sectors, a write to a read-only drive, a request NeOS does not know |

Checks: three in the kernel's start-up tests, where NeOS plays the guest's driver through the ports (a read, a write, the
interrupt; past the end and read-only refused and the drive unchanged; no drive given, none found). And Linux itself in
`tests/test_twin_linux.py`: it finds the drive, opens the ext4 file system on it, reads a line and 3 MB of random bytes whose
checksum matches, writes a file and closes the file system cleanly; NeOS then finds Linux's line on the drive.

**In the tests the drive is memory**, handed over by the boot loader. `hv_disk_src` takes a file on the sealed drive instead, so
that what the guest writes is kept; the calls below use it. The install pipeline's
question to Hugo goes in front of both.

### A network card for the guest, to NeOS only (T5, second part)

`kernel/hvnet.p`. Only after `hv_net_give g mac` does the guest find a second PCI device, a virtio network card of the same
port-driven kind. **Its cable goes to one place: NeOS's own network stack.**

| A frame | goes |
|---|---|
| from the guest, to NeOS's address or to everyone | to NeOS's stack, as if it had come from the adapter |
| from the guest, to any other address | nowhere. Counted and thrown away |
| from NeOS, to the guest's address | to the guest only, not to the adapter |
| from NeOS, to everyone | to the adapter as before, and to the guest |
| from the PC's real network | never to the guest |

So NeOS and the guest can talk, the guest cannot reach the house's network or the internet, and nothing out there can reach the
guest. That switch, per guest and off until Hugo turns it on (rule 7), is not built. The two hooks are in the adapter layer
(`nic_send`, `nic_recv` in `kernel/nic.p`); images without the hypervisor carry `kernel/hvn_none.p` there. Frames cross between
the thread that runs the guest and the thread that owns the stack through two rings of 16 frames.

Checks: three in the start-up tests (a frame to everyone reaches NeOS and one for another address is thrown away; a frame from
NeOS lands in the guest's memory and does not go to the adapter; no card unless given, and the rings' memory comes back). And
the roadmap's check, in `tests/test_twin_linux.py`: Linux brings the card up, pings NeOS, gets no answer from the address of
the emulator's router, and starts a web server (busybox `httpd`); **NeOS fetches a page from it**, pings the guest, and sends
a line to a second Linux program.

Limits: the guest's address is picked by hand, one above NeOS's own (10.0.2.16 in the test); NeOS hands out no addresses yet.
The link needs NeOS's own network to be up, because NeOS's stack knows one adapter. And the stack that talks to the guest
is the one built into the test kernel: on the desktop the stack is a service outside the kernel and the hypervisor is not in
that image yet.

### What a program may ask (T6, the kernel's half)

`kernel/hvcall.p`: system calls 48 to 52 for a program started with the new right `tw`, "may run a guest" (bit 65536 in
`prog/PROGS`, `tools/mkpkg.py`, `kernel/pkg.p`). No program has that right yet, so nothing on the desktop can start a guest.

| Call | |
|---|---|
| 48 `twin_open(megabytes)` | start Linux from `/home/neo/Linux/vmlinuz`, with `initrd` as its RAM disk and `disk.img` as its drive when those files are there. What Linux writes to the drive is kept in that file |
| 49 `twin_read(ptr, len)` | what the guest wrote on its console since the last call |
| 50 `twin_write(ptr, len)` | type to the guest |
| 51 `twin_stat(what)` | starting, running, ended and how, or why it could not start |
| 52 `twin_close()` | end the guest |

One guest of a program at a time, 64 MiB to 1 GiB. It runs in a kernel thread and ends when the program that asked for it is
gone. It gets no network card. For that, the loader and the drive read from **sources** (`kernel/hvsrc.p`): a run of memory, as
in the tests, or an open file.

Checks, in `tests/test_twin_linux.py`: the three files are put on NeOS's sealed drive; a program in ring 3 (`user/twin.p`) starts
Linux from them, is refused a wrong size, a second guest and an address that is not its own, reads the console, types a line the
shell carries out, and sees the guest end; a program that is ended takes its guest with it; after a restart of NeOS the line Linux
wrote is still in `disk.img`, and it cannot be read on the PC's drive from outside. A program without the right is refused all
five calls (`user/deny.p`). **Not checked:** the same calls in the desktop image, where the file system is a service of its own.
The window (T6) brings that test.

## What is not built

Honest list, in the order it will be built. A step is done when its check passes.

| # | Step | Check |
|---|---|---|
| T5 | The rest of it: the switch that lets one guest out to the network, off unless Hugo turns it on; an address handed to the guest by NeOS | the roadmap's check: a Linux server program runs, and is reached from NeOS |
| T6 | Linux programs in NeOS windows, files shared through one folder, the guest started and ended with the program | a Linux program opens from the app drawer and saves a file NeOS can read |
| T7 | Intel VT-x, the same guests | the same tests on an emulated Intel processor, which needs a build machine with KVM |
| T8 | Windows as a guest, with the user's own copy: UEFI for the guest, the devices Windows insists on, a virtual TPM | Windows installs and starts in a window. Restarting into Windows remains for games that refuse a hypervisor |
| T9 | A real device handed to a guest whole, for games in a Linux guest (asked for by the games work): several virtual CPUs with a virtual interrupt controller, guests of 8 GB and more, AMD-Vi so the device's own memory access stays inside the guest, PCI passthrough of the graphics card with its sound function and of a USB controller, firmware in the guest | a Linux guest shows a picture through the real graphics card. This cannot be tested in an emulator, only on Hugo's PC, and RTX 50 cards are reported not to come back from a reset under passthrough: unproven until tried |

Also open in what is built:

- **Never run on a real processor.** Everything here ran under QEMU's emulation only. The first real run belongs with the first boot of Hugo's PC ([REAL-PC.md](REAL-PC.md)): `SVM` must be on in the firmware, and the start-up log says so if it is not.
- **One switch of worlds costs two interrupts.** Linux starts with it, but a busy guest will feel it. A direct stub, or a `vmrun` form in P-Type ([PTYPE-NEEDS.md](PTYPE-NEEDS.md)), fixes that.
- **Linux's console is NeOS's log, not a window.** NeOS can type to it (`hv_serial_type`), but only a test does so far. The window and the keyboard come with T6.
- **One processor per guest.** Linux is started with the local interrupt controller off (`nolapic`); a guest with several processors needs a virtual one.
- Linux measures the processor's clock against the guest's timer chip; its fast method fails under emulation and it falls back to the slower one. To be looked at on a real processor.
- **The device models will be programs, not kernel code.** The kernel keeps the world switch, the guest's memory and the decision what a guest may touch. The drive and network card of T5 are to run in ring 3 like NeOS's own drivers ([SERVICES.md](SERVICES.md)), so a fault in one ends that guest and nothing else. The interrupt controllers, the timer and the serial port of T3 are in the kernel: they are asked thousands of times a second, are small, and touch nothing but the guest's record. The serial port has no input yet, and the clock chip gives no time.
- Debug registers are not separated between two guests yet, and the wide vector registers (AVX) are hidden from guests: `cpuid` does not offer them and switching them on stops the guest.
- A CPU that has run a guest keeps the plain vector registers switched on afterwards (CR4.OSFXSR). The thread that runs a guest gets its own floating-point and vector registers back after every guest turn, so nothing of the guest's stays in the processor. Switching them on for every CPU at start-up, and keeping them per thread, is being built with the Windows programs work.
- The drive is carried out inside the kernel, one request at a time, while the guest waits.

## The rules

[RULES.md](RULES.md) applies to a guest as to an agent. No agent, model or program can start a guest: the only callers of
`hv_guest_new` are the kernel's own tests. When a start from the desktop is built, it asks Hugo, it is written to the ledger first
(rule 4), and one switch ends every guest (rule 5). A guest's network is off until Hugo turns it on for that guest (rule 7).
