# NeOS kernel (0.3): interrupts, memory, scheduler, capabilities, IPC, SMP, ring 3

Everything here is P-Type, built by the self-hosted compiler `pc` (P-Type 1.1) with no C, assembler or linker.
`tools/build.sh` concatenates `kernel/PARTS` (plus the generated `build/kgen.p`) into `build/neos.bin`, a multiboot
image. `python3 tests/test_kernel.py` boots it in QEMU and checks it (self tests, forced faults, input).

This document describes the x86-64 kernel. The AArch64 kernel (QEMU virt) is in [ARM64.md](ARM64.md).

## Map of the code

| file | what |
|---|---|
| `kernel/boot.p` | `target bare`, constants |
| `kernel/hw.p` | COM1 + QEMU debug console output, hex/decimal printing, `irq_save`/`irq_restore`, exit |
| `kernel/gen.py` | writes `build/kgen.p`: readable strings as core P-Type, one interrupt stub per vector, the IDT fill |
| `kernel/idt.p`, `tss.p` | **K1** IDT gates, common interrupt path, panic bundle; GDT with a 64-bit TSS so a double fault runs on its own stack (IST1) |
| `kernel/pic.p`, `apic.p` | 8259 remapped to 0x20-0x2f, PIT at 100 Hz, LAPIC enable, its timer measured with `boot/clock.p`, periodic tick at vector 0x40 |
| `boot/clock.p`, `kernel/pmt.p` | how long a millisecond is: see "Time" below |
| `kernel/ps2.p` | PS/2 keyboard (IRQ 1) and mouse (IRQ 12) into two ring buffers; `kbd_read`, `mouse_read` are the input API for services |
| `kernel/pci.p`, `xhci.p`, `usb.p`, `hid.p`, `usbms.p` | PCI scan, xHCI, USB HID (keyboard, mouse, tablet, touchpad) and mass storage: see `docs/USB.md` |
| `kernel/mbi.p` | multiboot info: command line, memory map |
| `kernel/pmm.p`, `vm.p`, `heap.p` | **K2** frame allocator (bitmap, 64 GiB), 4-level paging, kernel heap |
| `kernel/sched.p` | **K3** threads, priority classes, preemptive round-robin, sleep, block/wake, policy table |
| `kernel/fpu.p` | the floating-point and SSE registers for ring 3: closed to every thread but their owner, stored and loaded on first use ([WINAPPS.md](WINAPPS.md)) |
| `kernel/aml.p`, `kernel/battery.p`, `kernel/acpi.p` | Battery, mains, lid, power button and sleep through the PC's ACPI byte code (`docs/POWER.md`) |
| `kernel/cap.p`, `ipc.p` | capabilities and synchronous IPC |
| `kernel/hv.p`, `kernel/gen_hv.py` | the hypervisor: guests beside NeOS on AMD processors (`docs/TWIN.md`) |
| `kernel/ktest2.p`, `ktest3.p`, `main.p` | boot tests and the entry point |

## K1: interrupts

Every vector 0-255 has a generated stub, `fn isr_vN isr !hw` (or `esr` where the CPU pushes an error code), that saves
all registers, takes `iframe`, and calls `vec_dispatch vec frame`. The dispatcher sends vectors below 32 to the
exception handler, 32-47 to the PIC IRQ path (keyboard, mouse, PIT counters), 0x40 to the LAPIC timer and
scheduler, 0x81 to the yield path, 0xff to the spurious counter. Breakpoints (#BP) are reported and resumed. Every
other exception ends in a **panic bundle** on the serial console and the QEMU debug console:

```
NEOS-PANIC 1
vec=0e #PF page fault err=0000000000000002
rip=... cs=0008 rflags=... rsp=...
cr0=... cr2=... cr3=... cr4=...
rax=... rbx=... rcx=... rdx=...
rsi=... rdi=... rbp=... r8=...
tick=16
bt: <return addresses along the rbp chain>
END-PANIC
```

Kernel-detected faults (`kpanic reason`: heap corruption or double free, frame double free, out of memory, scheduler
state) print `reason=NN text` in the same frame and exit with status 9; exceptions exit with status 7. QEMU
shows these as `(status << 1) | 1`; `tools/run.sh` maps them back.

The `kbtest` command-line switch makes the kernel print what the PS/2 interrupt handlers received
(`Kxx` scancode bytes, `Mxxxxxx` mouse packets as buttons | dx << 8 | dy << 16); `tests/test_kernel.py` drives it
over QMP. The shell thread's mouse and keyboard drivers should read `kbd_read` and `mouse_read` rather than
polling ports.

## Time

Every animation, caret and film runs by one figure: the cycles the processor's counter makes in a millisecond (`ms_cycles`, `tsc_ms`
in `boot/clock.p`). The scheduler's tick is set with it too. At the start each clock the PC has is asked: the old timer chip, the
ACPI timer (`kernel/pmt.p` finds its port), and the processor, which on AMD says nothing. The figure counts when two agree within
3 %; otherwise the battery clock is watched for a second and decides. While the desktop runs, `tsc_check` measures against the battery
clock over and over, every two seconds until it has confirmed the figure and every eight after that, and after two measurements that agree with each other and not with the figure (6 %) corrects it
without a jump on the screen, the scheduler's tick included. The start-up log says what was found: `processor clock, MHz: 2100, known from the ACPI timer`.
Until 0.17 a PC without the timer chip ran everything about as many times too fast as its clock has GHz. `tests/test_clock.py`.

## K2: memory

- **Frame allocator.** One bit per 4 KiB frame for up to 64 GiB, filled from the multiboot memory map; the first MiB,
  the kernel image with its statics and the multiboot data are reserved. `pmm_alloc`, `pmm_alloc_low` (below 4 GiB,
  for page tables built before everything is mapped), `pmm_alloc_high` (at or above 4 GiB), `pmm_free` (a second
  free of the same frame is a panic).
- **Paging.** The kernel replaces the boot tables (identity map of 4 GiB) with its own: identity map of all RAM and
  the first 4 GiB in 2 MiB pages (RAM write-back, everything else uncached, all no-execute), the first 2 MiB in
  4 KiB pages with page 0 absent (null guard) and `0x100000-0x1fffff` (the code) read-only, write-protect on, EFER.NXE.
  Where the processor has them, SMEP, SMAP and UMIP are switched on (`cpu_guards`): the kernel cannot run or touch a program's pages
  through the program's addresses, and a program cannot ask where the kernel's tables are.
  `vm_map`, `vm_unmap`, `vm_translate`. Frames above 4 GiB are reached through the identity map; the test boots with
  6 GiB of guest RAM and writes a pattern to such a frame.
- **Heap.** `kmalloc n -> address`, `kfree`. Lives at virtual `0x40_0000_0000`, backed page by page from the frame
  allocator. Size classes 32-2048 bytes (16-byte header with class and magic), whole pages above that. Memory is
  reached with `w = phys address len`, so every access through a heap pointer is still bounds-checked.
- **Large buffers of the full image.** A static is part of the image, and the boot loader has to find room for the whole
  image in one piece before NeOS runs. On a UEFI PC with 512 MB that fails once the image ends above about 388 MiB, although
  the memory is there, because the firmware and GRUB hold pieces of it. The buffers named in `kernel/LATE` (Argon2id's memory,
  the language model's caches, the desktop's file store, the fields of the lava look, the room behind the glass: 174 MiB
  together) are therefore not in the image. `late_init` (`kernel/late.p`) takes each from the frame allocator right after
  paging is up, in a piece of its own, and fills it with zeros as a static is; a machine without the room stops with code 3.
  `tools/latemem.py` makes the change in the joined source of the full image, so the files that own the buffers keep their
  `static` lines, and the simulator, NeBoot alone, the installer and the programs are built as before. A buffer the boot
  loader fills (`DISK`) or the frame allocator needs (`PMB`) cannot be in the list; one that a card reads by its address
  can, since all RAM is mapped one to one, but each is moved only with a test of that card path.

## K3: scheduler, capabilities, IPC

- **Threads.** 64 slots (slot 0 is the boot thread, slot 1 the idle thread). Stacks are 64 KiB at
  `0x48_0000_0000 + 128 KiB * slot`, mapped from the frame allocator, with unmapped guard pages below and above; running
  into one produces a double fault on the IST stack, hence a panic bundle with `cr2` pointing at the guard.
  `thread_create entry arg class`, `thread_exit`, `sched_sleep ticks`, `sched_yield` (`int 0x81`).
- **Scheduler.** Four classes (0 real-time, 1 high, 2 normal, 3 idle), round-robin inside a class, quanta from the
  policy table `SPOL` (2, 3, 3, 1 ticks at 100 Hz). A timer tick (LAPIC, vector 0x40) preempts when the slice ends or a
  higher class is ready. A context switch swaps the two threads' saved interrupt frames in place and returns with `iretq`
  into the new thread; no assembly, no per-thread kernel entry stub.
- **Capabilities.** A capability is a word: valid bit, generation, rights, object index. 16 slots per thread. Rights:
  SEND, RECV, GRANT, READ, WRITE, MAP, REVOKE. `cap_check` verifies validity, generation, kind and rights;
  `cap_derive` copies a capability with a rights mask and only from a capability that holds GRANT; revoking an object
  bumps its generation and so kills every capability to it.
- **IPC.** Synchronous rendezvous endpoints; a message is a label plus four words copied between thread control blocks,
  with optional capability transfer (needs GRANT). `ipc_send`, `ipc_call` (send and wait for the reply), `ipc_recv`,
  `ipc_reply`, `ep_revoke` (wakes waiters with `E_REVOKED`).

## K3b: several CPUs, ring 3, system calls

Needs P-Type 1.2 (`pc` atomics `aload astore aadd axchg acas`, and `target user`).

**CPUs.** `kernel/smp.p` reads the ACPI MADT (RSDP in the BIOS area, RSDT, "APIC" table) and starts every enabled CPU
(at most 16, `MAXCPU`; all at once, about 40 ms) with INIT + two start-up IPIs. The 166-byte real-mode-to-long-mode trampoline is the one hand-assembled blob
in the kernel (`kernel/gen_smp.py` carries the bytes and the listing's steps; it is copied to `0x8000`): it loads a
GDT, enters protected mode, copies CR4 and CR3 from the boot CPU, sets EFER.LME|NXE, enables paging, looks up its
stack by APIC id and calls `ap_main`. A CPU's number lives in IA32_KERNEL_GS_BASE, so `cpu_id` is one `rdmsr` (0 on the boot
CPU, and before anything else exists). `tss.p` gives every CPU its own TSS, GDT slot and two interrupt stacks.

**Locking.** One recursive spin lock, the kernel lock: `irq_save` turns interrupts off and takes it, `irq_restore` gives
it back, and `vec_dispatch` holds it for every interrupt and exception, so all the old critical sections (heap,
capabilities, IPC, scheduler) are correct on many CPUs without being rewritten. Code that blocks drops it around the
context switch (`klock_drop`/`klock_take`, used by `sched_sleep`, `sched_block`, `thread_exit`); a context switch with
the lock held is a panic (reason 07). Plain `spin_lock`/`spin_unlock` on a buf word are there for code that wants its own
lock. Kernel mappings that were removed bump a TLB epoch; a CPU that finds it behind when it takes the lock flushes.

**Scheduling.** Every CPU has a LAPIC timer (100 Hz), a current thread, an idle thread and a "zombie" slot. A thread has an
affinity (`T_AFF`: a CPU, or -1 for any): `thread_create` keeps the old behaviour (boot CPU), `thread_create_on e arg
class cpu` places it. Hardware interrupts and the yield vector run on the per-CPU IST2 stack, so a context switch never
touches the stack of the thread it leaves, and `T_SAVED` keeps a blocked thread from being resumed on another CPU before
the first one has saved it. A dead thread is reaped when the CPU it died on has switched away.

**Who runs where, and rest.** In the full image the other CPUs run since 0.18.0. Programs, services and the language model's passes have
affinity -1 and go to another CPU while one rests, so the boot CPU is the desktop's and the devices' (`t_ok`); with one CPU nothing
changes. A CPU without work switches its timer off and halts for as long as there is none (`sched_timer`): a PC with twelve of them has no
more interrupts a second when idle than one with one. Whoever makes a thread ready wakes a resting CPU that may run it with interrupt
0x87 (`sched_kick`, called by `sched_wake`), the boot CPU too, for a service's answer to a kernel thread would otherwise wait for the next
tick every time. The boot CPU's tick looks for ready threads nobody was woken for (`sched_spread`). Before such a CPU halts it gives back
the memory of a thread that ended on it (`ap_main`). A program that uses the hypervisor stays on the boot CPU, where AMD-V is on.
`NEOS_SMP=4 tests/<any>.py` runs a whole-system test with four CPUs.

**User space.** `kernel/proc.p`. A process has its own PML4 whose entry 0 is the shared (supervisor-only) kernel mapping;
the user image, data, stack and `mmap` pages sit under entry 1 (from `0x80_0000_0000`), code pages read-only. The
image is a flat `target user` program (P-Type, built from `user/*.p` by `tools/build.sh` and embedded into the kernel
by `kernel/gen_user.py`; programs from the drive come through `proc_create_img`, see [PROGRAMS.md](PROGRAMS.md)). The thread runs in ring 3 (selectors 0x33/0x2b) and enters
the kernel on its own 64 KiB kernel stack (TSS.rsp0, set at every switch). The context switch loads the process's CR3.

System calls are `int 0x80` (a DPL 3 gate), Linux register order, result in rax. They never block inside the kernel
(sleep and yield save the caller with its result and switch), so the call runs on the interrupt stack like everything else.

| nr | call | |
|---|---|---|
| 0 | `exit(code)` | ends the process |
| 1 | `write(1, ptr, len)` | at most 256 bytes to the console; the pointer is translated through the caller's tables and must be user memory, else `-14` |
| 2 | `yield()` | |
| 3 | `sleep(ticks)` | |
| 4, 5, 6 | `getpid()`, `getcpu()`, `ticks()` | |
| 7 | `mmap(pages)` | zeroed pages at the next free address (at most 64); `-12` when out of room |
| 8 to 20 | windows, events, files, messages | [PROGRAMS.md](PROGRAMS.md) |
| 30 to 36 | a device for a driver outside the kernel | [SERVICES.md](SERVICES.md) |
| 40, 41 | `xmap(pages)`, `enter(ctx)` | the sealed box, only with the right `UR_BOX`: memory that may be run, and a guest whose every `int 0x80` and fault returns to its host ([WINAPPS.md](WINAPPS.md), W.4) |

A fault in ring 3 (page fault, #GP, ...) ends that process (exit status `-1000 - vector`, a log line) and nothing else.

## What is not here yet

- **Fast system calls** (`syscall`/`sysret`): they need a naked entry form in `pc`; `int 0x80` is used until then.
- **More for ring 3**: user-space
  threads in one process, a file system loader for user images, user-space memory sharing through capabilities.
- **Fine-grained locks** (the kernel lock is one big lock), IPIs (TLB shootdown and wake-ups wait for the next tick),
  CPU hot-plug, NUMA, IOAPIC and MSI routing (device interrupts still go to the boot CPU), HPET/TSC-deadline timers.
- **FPU/SSE state in user mode** (user programs are integer-only, as P-Type is for now).

- **Capability-checked memory mapping** (the MEM object kind and rights exist, no map call yet).
- **AArch64.** See above.
- IPC fast path, priority inheritance, timeouts, notifications.
