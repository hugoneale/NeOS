# NeOS

An operating system written in [P-Type](https://github.com/hugoneale/P-Language) and its sister languages.
The kernel is compiled by P-Type's self-hosted compiler `pc`: no C, no assembler, no linker.

```sh
# needs a checkout of P-Language next to this repo (or set PC=/path/to/pc-x86_64) and qemu-system-x86_64
tools/build.sh      # kernel/kernel.p -> build/neos.bin
tools/run.sh        # boot in QEMU, serial on stdout
tests/test_boot.sh  # boot test
```

## Status

| milestone | state |
|---|---|
| K0: multiboot boot, long mode, serial + VGA output, kernel self test (P-Type) | done |
| S0: shell in P-Type: window manager (Wayland-style configure/ack/commit, snap, Super+arrows, min/max/close), setup, login, top bar, taskbar, Start fused with Spotlight; runs as a Linux simulator (`tools/build_sim.sh`, `tests/test_shell.sh`) | done |
| T0: Terminal app with Wayland-style master/stack tiling of multiple terminals, status icons (clock, battery, connectivity) | done (UI; no shell process behind it yet) |
| K1: IDT and interrupt handlers (needs an `iret` function form in P-Type) | next, needs P-Type work |
| K2: memory above 4 GiB, physical page allocator | planned |
| K3: timer, keyboard, scheduler | planned |
| K4: framebuffer + glass renderer (`lib/fx.p`) | planned |
| AI: VEGA chat window, Bedrock repair agent (Quack) and Reflex Engine on local models, integer-only in P-Type; NeOS-AI image carries Qwen2.5-Coder-1.5B | done in the shell simulator, see [docs/AI.md](docs/AI.md); ISO boot not yet tested |
| NeBoot + NeSecure: 1080p NeoGlass boot menu, Lava Lamp Liquid start-up, Bedrock recovery shell, tiled terminal, password-sealed drive | done, see [docs/NEBOOT.md](docs/NEBOOT.md) |

The previous Rust prototype of the desktop lives in the original local NeOS folder; it is the design
reference for the shell, apps and agents, to be rebuilt in P-Type on top of this kernel.

P-Type gaps found while building NeOS are tracked in [docs/PTYPE-NEEDS.md](docs/PTYPE-NEEDS.md).

## Shell demo

`python3 tools/demo_script.py > build/demo.txt && build/neos-sim < build/demo.txt > build/demo.ppm` renders the scripted
session (setup, login, Start+Spotlight, snap, maximise, four auto-tiled terminals); `tools/ppm2png.py` splits the frames.
Keys: Super = Start/Spotlight, Super+Arrows = snap/maximise, Super+T = new terminal (tiled), Super+J = re-tile, Alt+F4 = close.
