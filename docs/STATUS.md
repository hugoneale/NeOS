# What has been built, piece by piece

Each row is one piece of NeOS, in roughly the order it was built, with the document that describes it. Everything here has run in
virtual machines only. What comes next is in [ROADMAP.md](ROADMAP.md).

| milestone | state |
|---|---|
| K0: multiboot boot, long mode, serial + VGA output, kernel self test (P-Type) | done |
| S0: shell in P-Type: window manager (Wayland-style configure/ack/commit, snap, Super+arrows, min/max/close), setup, login, top bar, taskbar, Start fused with Spotlight; runs as a Linux simulator (`tools/build_sim.sh`, `tests/test_shell.sh`) | done |
| T0: Terminal app with Wayland-style master/stack tiling of multiple terminals, status icons (clock, battery, connectivity) | done (UI; no shell process behind it yet) |
| K1: IDT, exception stubs, panic bundle, PIC/PIT, LAPIC timer, PS/2 keyboard and mouse interrupts (P-Type 1.1 `isr`/`esr` functions) | done, see [docs/KERNEL.md](KERNEL.md) |
| K2: physical frame allocator, 4-level paging above 4 GiB with null guard and read-only code, kernel heap | done |
| K3: preemptive scheduler with priority classes and a policy table, kernel threads, capabilities, synchronous IPC with capability transfer and revocation | done |
| A0: core apps in P-Type: Files, Settings, Text Editor, Terminal (neosh), Calculator, Image Viewer, Task Manager, on an app SDK and a RAM file system interface; see [docs/APPS.md](APPS.md), `tests/test_apps.py` | done |
| ST1: PCI, virtio-blk, AHCI and NVMe drivers; NeSecure volume in the kernel; NeFS with a journal; VFS; saved settings and accounts that survive reboot | done, see [docs/STORAGE.md](STORAGE.md) |
| A64: AArch64 kernel on QEMU virt: boot, exceptions, GICv2 + timer, MMU, frame allocator, heap, preemptive scheduler, capabilities, IPC; all in P-Type | done, see [docs/ARM64.md](ARM64.md) (`tools/build_a64.sh`, `tests/test_kernel_a64.py`) |
| AU: Intel HDA and AC'97 drivers, 8-voice mixer, boot chime (P-Type), tested by recording QEMU's sound card | done, see [docs/AUDIO.md](AUDIO.md) |
| K3b: SMP (ACPI, AP start-up, per-CPU scheduler, kernel lock), ring 3, `int 0x80` system calls, per-process address spaces, user programs in P-Type (`user/*.p`), faults that kill only the process | done, see [docs/KERNEL.md](KERNEL.md) |
| K4: framebuffer and glass renderer (`lib/fx.p`), drawn by the processor or by a virtual graphics card | done, see [GPU.md](GPU.md) |
| AI: VEGA chat window, Bedrock repair agent (Quack) and Reflex Engine on local models, integer-only in P-Type; NeOS-AI image carries Qwen2.5-Coder-1.5B | done; boots in the combined ISO (no language model unless `AI_MODEL` is set), see [docs/AI.md](AI.md) |
| AI2: agent harness (mandates, user approval, hash-chained ledger) and five agents: Quack, Gremlin, Wrench, Town Crier, Sparkplug (drafts drivers, gated, staged to the inactive slot) | done with scripted answers: Agents tab in the Task Manager, fed by the kernel log (`tests/test_agents.py`, `tests/test_os_agents.py`); the language model does not drive them yet, see [docs/AGENTS.md](AGENTS.md) |
| INST: disk installer in P-Type on the ISO: GPT + GRUB for UEFI and BIOS, FAT16 boot partition, NeSecure password and wipe policy (never wipe by default), verified by read-back; boots on virtio, AHCI, NVMe and IDE in QEMU | done, see [docs/INSTALL.md](INSTALL.md) |
| INT: one image: kernel + NeBoot + desktop + apps + VEGA; apps' files, settings and the account saved on NeFS, network status in the tray | done, see [docs/INTEGRATION.md](INTEGRATION.md), `tests/test_os.py`; the ISO itself from disc to desktop, `tests/test_iso.py` |
| NeBoot + NeSecure: 1080p NeoGlass boot menu, Lava Lamp Liquid start-up, Bedrock recovery shell, tiled terminal, password-sealed drive | done, see [docs/NEBOOT.md](NEBOOT.md) |

## Shell simulator

The desktop also builds as a Linux program for quick work on the interface (`tools/build_sim.sh`, `tests/test_shell.sh`).
`python3 tools/demo_script.py > build/demo.txt && build/neos-sim < build/demo.txt > build/demo.ppm` renders a scripted session
(setup, login, Start, snap, maximise, four tiled terminals), and `tools/ppm2png.py` splits the frames.

## Where the design came from

An earlier Rust prototype of the desktop was the design reference for the shell, apps and agents. It is not in this repository.
