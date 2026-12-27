<p align="center">
  <img src="docs/img/neos-mark.svg" width="120" alt="The NeOS mark">
</p>

<h1 align="center">NeOS</h1>

<p align="center">
  <b>An operating system built from nothing, in its own language.</b><br>
  Kernel, drivers, desktop, apps and on-device AI, all written in <a href="https://github.com/hugoneale/P-Language">P-Type</a>. No C, no assembler, no linker.
</p>

<p align="center">
  <a href="https://github.com/hugoneale/NeOS/actions/workflows/test.yml"><img src="https://github.com/hugoneale/NeOS/actions/workflows/test.yml/badge.svg?branch=main" alt="build and test"></a>
  <img src="https://img.shields.io/badge/version-0.5-C8102E" alt="version 0.5">
  <img src="https://img.shields.io/badge/runs%20in-virtual%20machines-555" alt="runs in virtual machines">
  <img src="https://img.shields.io/badge/written%20in-P--Type-C8102E" alt="written in P-Type">
</p>

<p align="center">
  <a href="#try-it">Try it</a> ·
  <a href="#what-works-today">What works today</a> ·
  <a href="#where-it-is-going">Where it is going</a> ·
  <a href="docs/README.md">Documentation</a>
</p>

![The NeOS 0.5 desktop: a moving lava lamp in clear glass behind the menu bar, the Getting Started window and the dock](docs/img/0.5/desktop.jpg)

> **NeOS 0.5 is a preview.** It runs in virtual machines (QEMU, GNOME Boxes, virt-manager) and has never been started on a real PC.
> Every screenshot on this page was taken from the booted system.

## Why NeOS

- **One language, top to bottom.** The whole system is about 79,000 lines of P-Type and its sister languages, compiled by P-Type's own self-hosted compiler straight to a bootable image.
- **A desktop that feels like material.** Glass, depth, one light source and spring motion, with a slowly moving lava lamp behind it. The same picture is drawn by the processor or by a virtual graphics card.
- **Private by default.** The drive is sealed with a password before anything else starts, and the AI runs on the machine.
- **Honest.** Nothing on screen is decoration: a test presses every control and fails on one that does nothing. A feature nobody has run is marked as such.

## A look around

| | |
|---|---|
| ![Sign-in with the clock and the sleeping agents](docs/img/0.5/sign-in.jpg)<br>**Sign in.** The drive is already unlocked by NeSecure; the agents wake when you do. | ![Snap layouts over the maximise button](docs/img/0.5/snap-layouts.jpg)<br>**Snap layouts.** Rest on the maximise button, or drag a window to an edge. |
| ![Task View with four windows and four desktops](docs/img/0.5/task-view.jpg)<br>**Task View.** Every window and every desktop at once. | ![The Settings app](docs/img/0.5/settings.jpg)<br>**Settings.** Nine pages, each control wired to the system. |
| ![Hive Core panel listing VEGA and five agents](docs/img/0.5/hive-core.jpg)<br>**Hive Core.** VEGA and five agents, each with its real state. | ![The Personalise panel with themes and ready-made looks](docs/img/0.5/personalise.jpg)<br>**Personalise.** Themes, accents and looks, tried for 20 seconds before you keep them. |

## What works today

All of this is in the 0.5 image and is checked by tests that boot it in QEMU on every change (14 test jobs, 40 test scripts).

| Area | In NeOS 0.5 | Read more |
|---|---|---|
| **Start-up** | NeBoot menu, NeSecure drive password, Bedrock recovery shell, BIOS and UEFI boot | [NEBOOT](docs/NEBOOT.md) |
| **Security** | Every block of the drive encrypted and authenticated, memory-hard password hashing (Argon2id), a recovery key, a wipe policy that never wipes by default. Written here and checked against reference libraries; **not yet reviewed by anyone outside** | [STORAGE](docs/STORAGE.md) |
| **Kernel** | Paging, preemptive scheduler, several CPUs, capabilities, IPC, ring 3 programs in their own address spaces | [KERNEL](docs/KERNEL.md), [PROGRAMS](docs/PROGRAMS.md) |
| **Storage** | virtio, AHCI and NVMe drivers, the NeFS journalled file system, files that survive a restart | [STORAGE](docs/STORAGE.md) |
| **Network** | Three wired adapters, IPv4 and IPv6, DHCP, DNS, TCP, and Wi-Fi against a virtual radio | [NETWORK](docs/NETWORK.md) |
| **Desktop** | Windows 11 style window management: snap layouts and groups, Alt+Tab, Task View, virtual desktops; menu bar, dock, app drawer, side panels | [WINDOWS](docs/WINDOWS.md), [DESIGN](docs/DESIGN.md) |
| **Graphics** | Glass and motion at 1080p, drawn by the processor anywhere or by a virtio 3D card; a simulated lava lamp background | [GPU](docs/GPU.md), [MOTION](docs/MOTION.md) |
| **Apps** | Files, Settings, Text Editor, Terminal, Calculator, Image Viewer, Task Manager, Notes, Calendar, Audio Mixer, Disk Utility | [APPS](docs/APPS.md) |
| **Look** | Light, dark and by-the-clock themes; ready-made looks you can ask for by name, on trial, with undo | [LOOK](docs/LOOK.md) |
| **AI** | VEGA chat, five agents with mandates, approval and a tamper-evident ledger, and a small Reflex model. The agents follow scripts today | [AI](docs/AI.md), [AGENTS](docs/AGENTS.md) |
| **Sound** | Intel HDA and AC'97 drivers, an 8-voice mixer, a start-up chime | [AUDIO](docs/AUDIO.md) |
| **Installer** | Installs to a disk from the ISO, on BIOS and UEFI | [INSTALL](docs/INSTALL.md) |
| **Other machines** | Pair NeOS devices by a six-digit code and send text, a look or a question for the other's agents; an ARM64 kernel that boots in QEMU | [DEVICES](docs/DEVICES.md), [ARM64](docs/ARM64.md) |

### What does not work yet

- **Real PCs.** There are no drivers for real graphics chips or real Wi-Fi chips, and nobody has booted NeOS outside a virtual machine.
- **The language model in the booted system.** VEGA has answered with the real model in the simulator only. In the OS the agents run fixed scripts.
- **Isolation.** The desktop and most apps still run inside the kernel's address space. The Calculator is the first app moved out.
- **Speed.** The target is 100 ms from a key press to the app drawer. Measured runs came out between 105 and 484 ms.

## Try it

NeOS builds on Debian or Ubuntu and runs in QEMU. There is no downloadable release yet, so you build the ISO yourself:

```sh
git clone https://github.com/hugoneale/P-Language
git clone https://github.com/hugoneale/NeOS
cd NeOS
tools/setup.sh         # QEMU, GRUB tools and Python packages
tools/build-iso.sh     # build/neos.iso
qemu-system-x86_64 -machine q35 -cdrom build/neos.iso -boot d -m 1024 -device virtio-vga
```

Settings for GNOME Boxes and VirtualBox, and how to let a virtual graphics card do the drawing, are in [docs/RUN-IN-VM.md](docs/RUN-IN-VM.md).
To install onto a virtual disk, pick **Install NeOS to a disk** in the boot menu ([docs/INSTALL.md](docs/INSTALL.md)).

A few keys to start with: `Super` opens Start and search, `Super` with the arrows snaps windows, `Alt+Tab` switches, `Super+Tab` opens Task View.

## How it is put together

```
 apps        Files · Settings · Terminal · Editor · Calculator · Viewer · Task Manager
 desktop     window manager · panels · dock · motion · looks            shell/  apps/
 AI          VEGA · agents and their ledger · Reflex Engine             ai/
 graphics    processor renderer · virtio 3D and SVGA drivers · lava     gpu/
 services    NeFS · encrypted volume · network stack · sound            kernel/
 kernel      memory · scheduler · capabilities · IPC · several CPUs     kernel/
 start-up    NeBoot · NeSecure · Bedrock · installer                    boot/  install/
```

For work on the kernel alone:

```sh
tools/build.sh                  # kernel/*.p -> build/neos.bin
tools/run.sh                    # boot in QEMU, serial on stdout
python3 tests/test_kernel.py    # boot tests on 1, 2 and 4 CPUs
```

## Where it is going

These are plans, not features. The full list, with a check for every step, is the [roadmap](docs/ROADMAP.md).

| Next | What it means |
|---|---|
| **A real PC** | First boot from a USB stick on real hardware, then drivers for its network and Wi-Fi chips |
| **AI that is real** | The language model answering inside the booted OS and choosing the agents' tools, with scripts as the fallback |
| **Apps apart from the kernel** | Every app, driver and service in its own protected process, restarted when it fails |
| **An OS that repairs itself** | Two system slots, trial boots that roll back on their own, signed updates |
| **NeOS 1.0** | A week of daily use on one PC with no lost data |

## Documentation

All documents, grouped by area: [docs/README.md](docs/README.md). The rules for how every screen looks and behaves are in the
[design document](docs/DESIGN.md), and the build history is in [docs/STATUS.md](docs/STATUS.md).

NeOS is written in P-Type, which has its own repository: [hugoneale/P-Language](https://github.com/hugoneale/P-Language).
