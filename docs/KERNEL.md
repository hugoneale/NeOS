# NeOS kernel (0.2): interrupts, memory, scheduler, capabilities, IPC

Everything here is P-Type, built by the self-hosted compiler `pc` (P-Type 1.1) with no C, assembler or linker.
`tools/build.sh` concatenates `kernel/PARTS` (plus the generated `build/kgen.p`) into `build/neos.bin`, a multiboot
image. `python3 tests/test_kernel.py` boots it in QEMU and checks it (self tests, forced faults, input).

x86-64 only for now. The AArch64 kernel needs a bare-metal target in P-Type's AArch64 back end, which does not
exist yet (the self-hosted compiler is x86-64; AArch64 is still the Python back end). It is the next WS9 item.

## Map of the code

| file | what |
|---|---|
| `kernel/boot.p` | `target bare`, constants |
| `kernel/hw.p` | COM1 + QEMU debug console output, hex/decimal printing, `irq_save`/`irq_restore`, exit |
| `kernel/gen.py` | writes `build/kgen.p`: readable strings as core P-Type, one interrupt stub per vector, the IDT fill |
| `kernel/idt.p`, `tss.p` | **K1** IDT gates, common interrupt path, panic bundle; GDT with a 64-bit TSS so a double fault runs on its own stack (IST1) |
| `kernel/pic.p`, `apic.p` | 8259 remapped to 0x20-0x2f, PIT at 100 Hz, LAPIC enable, calibration against the PIT, periodic tick at vector 0x40 |
| `kernel/ps2.p` | PS/2 keyboard (IRQ 1) and mouse (IRQ 12) into two ring buffers; `kbd_read`, `mouse_read` are the input API for services |
| `kernel/pci.p`, `xhci.p`, `usb.p`, `hid.p`, `usbms.p` | PCI scan, xHCI, USB HID (keyboard, mouse, tablet, touchpad) and mass storage: see `docs/USB.md` |
| `kernel/mbi.p` | multiboot info: command line, memory map |
| `kernel/pmm.p`, `vm.p`, `heap.p` | **K2** frame allocator (bitmap, 64 GiB), 4-level paging, kernel heap |
| `kernel/sched.p` | **K3** threads, priority classes, preemptive round-robin, sleep, block/wake, policy table |
| `kernel/cap.p`, `ipc.p` | capabilities and synchronous IPC |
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

## K2: memory

- **Frame allocator.** One bit per 4 KiB frame for up to 64 GiB, filled from the multiboot memory map; the first MiB,
  the kernel image with its statics and the multiboot data are reserved. `pmm_alloc`, `pmm_alloc_low` (below 4 GiB,
  for page tables built before everything is mapped), `pmm_alloc_high` (at or above 4 GiB), `pmm_free` (a second
  free of the same frame is a panic).
- **Paging.** The kernel replaces the boot tables (identity map of 4 GiB) with its own: identity map of all RAM and
  the first 4 GiB in 2 MiB pages (RAM write-back, everything else uncached, all no-execute), the first 2 MiB in
  4 KiB pages with page 0 absent (null guard) and `0x100000-0x1fffff` (the code) read-only, write-protect on, EFER.NXE.
  `vm_map`, `vm_unmap`, `vm_translate`. Frames above 4 GiB are reached through the identity map; the test boots with
  6 GiB of guest RAM and writes a pattern to such a frame.
- **Heap.** `kmalloc n -> address`, `kfree`. Lives at virtual `0x40_0000_0000`, backed page by page from the frame
  allocator. Size classes 32-2048 bytes (16-byte header with class and magic), whole pages above that. Memory is
  reached with `w = phys address len`, so every access through a heap pointer is still bounds-checked.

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

## What is not here yet

- **Ring 3.** All threads are kernel threads in one address space; capabilities are enforced by the kernel API, not by
  hardware isolation. The user-mode `iretq` form, per-process page tables, a syscall entry and the first user process are
  the next kernel step (they need one more P-Type form: a ring-3 return, and `swapgs`/`syscall` MSR set-up is already
  possible with `wrmsr`).
- **SMP, IOAPIC, ACPI tables, HPET/TSC-deadline timer, NMI watchdog.**
- **Capability-checked memory mapping** (the MEM object kind and rights exist, no map call yet).
- **AArch64.** See above.
- IPC fast path, priority inheritance, timeouts, notifications.
