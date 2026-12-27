# NeOS documentation

Start with [the front page](../README.md). Everything below describes code that is in this repository; each document names the tests that check it.

## Using NeOS

| Document | What it covers |
|---|---|
| [RUN-IN-VM.md](RUN-IN-VM.md) | Settings for QEMU, GNOME Boxes and VirtualBox |
| [INSTALL.md](INSTALL.md) | Installing onto a (virtual) disk from the ISO |
| [WINDOWS.md](WINDOWS.md) | Snapping, switching and moving windows, with every key |
| [APPS.md](APPS.md) | The built-in apps, and how to write one |
| [LOOK.md](LOOK.md) | Changing the interface while it runs: themes, looks, trial and undo |
| [DEVICES.md](DEVICES.md) | Pairing several NeOS machines |

## How it is built

| Area | Document |
|---|---|
| Start-up and the sealed drive | [NEBOOT.md](NEBOOT.md) |
| Kernel: memory, scheduler, capabilities, IPC, several CPUs, ring 3 | [KERNEL.md](KERNEL.md) |
| Programs outside the kernel | [PROGRAMS.md](PROGRAMS.md) |
| Storage: drivers, encrypted volume, NeFS, VFS | [STORAGE.md](STORAGE.md) |
| Network: Ethernet to TCP, DHCP, DNS, IPv6, the virtual Wi-Fi radio | [NETWORK.md](NETWORK.md) |
| USB and input | [USB.md](USB.md) |
| Sound | [AUDIO.md](AUDIO.md) |
| Graphics: drawing with a graphics card, the lava lamp | [GPU.md](GPU.md) |
| Motion | [MOTION.md](MOTION.md) |
| AI: VEGA, the Reflex Engine, the models | [AI.md](AI.md) |
| Agents: Quack, Gremlin, Wrench, Town Crier, Sparkplug | [AGENTS.md](AGENTS.md) |
| One image from all the parts | [INTEGRATION.md](INTEGRATION.md) |
| The ARM64 kernel | [ARM64.md](ARM64.md) |

## Design and plan

| Document | What it covers |
|---|---|
| [DESIGN.md](DESIGN.md) | How every screen should look and behave: spacing, type, colour, icons, controls, words |
| [ROADMAP.md](ROADMAP.md) | What comes next, in order, with a check for each step |
| [STATUS.md](STATUS.md) | What has been built, piece by piece |
| [PTYPE-NEEDS.md](PTYPE-NEEDS.md) | Gaps found in P-Type while building NeOS |
