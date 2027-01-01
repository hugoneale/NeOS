# NeOS

An operating system written in [P-Type](https://github.com/hugoneale/P-Language) and its sister languages.
The kernel is compiled by P-Type's self-hosted compiler `pc`: no C, no assembler, no linker.

```sh
tools/setup.sh      # Debian or Ubuntu: QEMU, GRUB tools and Python packages
# needs a checkout of P-Language (P-Type 1.2: atomics, `target user`) next to this repo (or set PC=/path/to/pc-x86_64) and qemu-system-x86_64
tools/build.sh      # kernel/*.p -> build/neos.bin
tools/run.sh        # boot in QEMU, serial on stdout (MEM=6G for RAM above 4 GiB)
python3 tests/test_kernel.py   # boot tests: self tests (1, 2 and 4 CPUs), ring 3 processes, forced faults and panic bundles, keyboard and mouse
```

## Status

| milestone | state |
|---|---|
| K0: multiboot boot, long mode, serial + VGA output, kernel self test (P-Type) | done |
| S0: shell in P-Type: window manager (Wayland-style configure/ack/commit, snap, Super+arrows, min/max/close), setup, login, top bar, taskbar, Start fused with Spotlight; runs as a Linux simulator (`tools/build_sim.sh`, `tests/test_shell.sh`) | done |
| T0: Terminal app with Wayland-style master/stack tiling of multiple terminals, status icons (clock, battery, connectivity) | done (UI; no shell process behind it yet) |
| K1: IDT, exception stubs, panic bundle, PIC/PIT, LAPIC timer, PS/2 keyboard and mouse interrupts (P-Type 1.1 `isr`/`esr` functions) | done, see [docs/KERNEL.md](docs/KERNEL.md) |
| K2: physical frame allocator, 4-level paging above 4 GiB with null guard and read-only code, kernel heap | done |
| K3: preemptive scheduler with priority classes and a policy table, kernel threads, capabilities, synchronous IPC with capability transfer and revocation | done |
| A0: core apps in P-Type: Files, Settings, Text Editor, Terminal (neosh), Calculator, Image Viewer, Task Manager, on an app SDK and a RAM file system interface; see [docs/APPS.md](docs/APPS.md), `tests/test_apps.py` | done |
| ST1: PCI, virtio-blk, AHCI and NVMe drivers; NeSecure volume in the kernel; NeFS with a journal; VFS; saved settings and accounts that survive reboot | done, see [docs/STORAGE.md](docs/STORAGE.md) |
| A64: AArch64 kernel on QEMU virt: boot, exceptions, GICv2 + timer, MMU, frame allocator, heap, preemptive scheduler, capabilities, IPC; all in P-Type | done, see [docs/ARM64.md](docs/ARM64.md) (`tools/build_a64.sh`, `tests/test_kernel_a64.py`) |
| AU: Intel HDA and AC'97 drivers, 8-voice mixer fed from the timer tick, the glass music and small sounds of NeOS (made from maths by tools/mkmusic.py), tested by recording QEMU's sound card | done, see [docs/AUDIO.md](docs/AUDIO.md) |
| AU: Intel HDA and AC'97 drivers, 8-voice mixer, boot chime (P-Type), tested by recording QEMU's sound card | done, see [docs/AUDIO.md](docs/AUDIO.md) |
| GM: the base for games: Xbox, PlayStation and ordinary USB controllers, a fast picture, full screen that always has a way out, sound with little delay, and Lantern, a small game | done in a virtual machine, never with a real controller; no 3D yet, see [docs/GAMES.md](docs/GAMES.md) |
| K3b: SMP (ACPI, AP start-up, per-CPU scheduler, kernel lock), ring 3, `int 0x80` system calls, per-process address spaces, user programs in P-Type (`user/*.p`), faults that kill only the process | done, see [docs/KERNEL.md](docs/KERNEL.md) |
| K4: framebuffer + glass renderer (`lib/fx.p`) | planned |
| AI: VEGA chat window, Bedrock repair agent (Quack) and Reflex Engine on local models, integer-only in P-Type; NeOS-AI image carries Qwen2.5-Coder-1.5B | done; boots in the combined ISO (no language model unless `AI_MODEL` is set), see [docs/AI.md](docs/AI.md) |
| AI2: agent harness (mandates, user approval, hash-chained ledger) and five agents: Quack, Gremlin, Wrench, Town Crier, Sparkplug (drafts drivers, gated, staged to the inactive slot) | done: Agents tab in the Task Manager, fed by the kernel log (`tests/test_agents.py`, `tests/test_os_agents.py`). With a model in the build it proposes each agent's tool and the user allows it; it was right for 16 of 20 fixed requests, a simple word match for 18, so it only proposes (`tests/test_agent_model.py`). Without a model the fixed steps run, see [docs/AGENTS.md](docs/AGENTS.md) |
| EG: Engram memory, first part: VEGA keeps what it is told to remember in a text file on the sealed drive; list, correct (history kept), forget, switch off; the language model is given the memories that fit a question. Habits, behind a switch: which app follows which, a guess at the next one, scored against a simple baseline | done for what is told and for app habits; the guess is not shown or acted on yet, see [docs/ENGRAM.md](docs/ENGRAM.md), `tests/test_engram.py` |
| INST: disk installer in P-Type on the ISO: GPT + GRUB for UEFI and BIOS, FAT16 boot partition, NeSecure password and wipe policy (never wipe by default), verified by read-back; boots on virtio, AHCI, NVMe and IDE in QEMU | done, see [docs/INSTALL.md](docs/INSTALL.md) |
| INT: one image: kernel + NeBoot + desktop + apps + VEGA; apps' files, settings and the account saved on NeFS, network status in the tray | done, see [docs/INTEGRATION.md](docs/INTEGRATION.md), `tests/test_os.py`; the ISO itself from disc to desktop, `tests/test_iso.py` |
| DEPTH: the desktop as a space: windows at heights that lift on a spring when picked up, and a lamp that is worked out anew only as often as it can be seen and the machine allows (three steps down for a slow machine, slower while a window is dragged, a few pictures a second behind a full-screen window) | done without and with a virtual card (`tests/test_scene.py`); the plasma globe, glow and light on windows are next, see [docs/DEPTH.md](docs/DEPTH.md) |
| HTTPS: TLS 1.3 with the certificates public websites use (RSA, ECDSA P-256 and P-384), checked up to Mozilla's list of roots; `fetch` in the Terminal shows a page's text | done in a virtual machine, see [docs/NETWORK.md](docs/NETWORK.md) (`tests/test_https.py`, `tests/test_https_live.py`, `tests/test_os_fetch.py`); no TLS 1.2, no revocation check, no browser yet |
| NeBoot + NeSecure: 1080p NeoGlass boot menu, Lava Lamp Liquid start-up, Bedrock recovery shell, tiled terminal, password-sealed drive | done, see [docs/NEBOOT.md](docs/NEBOOT.md) |

What a first start on a real PC needs, and the first PC's hardware: [docs/REAL-PC.md](docs/REAL-PC.md).

What NeOS defends against today, what proves it and what is still open: [docs/SECURITY.md](docs/SECURITY.md).

What comes next, in order, with a check for each step: [docs/ROADMAP.md](docs/ROADMAP.md).

The releases those steps are built in, up to 1.0 and beyond: [docs/RELEASES.md](docs/RELEASES.md). The eight rules NeOS holds itself to, and what
enforces each one today: [docs/RULES.md](docs/RULES.md) (`python3 tests/test_rules.py`).

How windows are snapped, switched and moved, with the keys: [docs/WINDOWS.md](docs/WINDOWS.md). Tabs, in every app that has them: [docs/TABS.md](docs/TABS.md).

How every screen should look and behave (spacing, type, colour, icons, controls, words): the design bible, [docs/DESIGN.md](docs/DESIGN.md).

The previous Rust prototype of the desktop lives in the original local NeOS folder; it is the design
reference for the shell, apps and agents, to be rebuilt in P-Type on top of this kernel.

P-Type gaps found while building NeOS are tracked in [docs/PTYPE-NEEDS.md](docs/PTYPE-NEEDS.md).

## Shell demo

`python3 tools/demo_script.py > build/demo.txt && build/neos-sim < build/demo.txt > build/demo.ppm` renders the scripted
session (setup, login, Start+Spotlight, snap, maximise, four auto-tiled terminals); `tools/ppm2png.py` splits the frames.
Keys: Super = Start/Spotlight, Super+Arrows = snap/maximise, Super+T = new terminal (tiled), Super+J = re-tile, Alt+F4 = close.
