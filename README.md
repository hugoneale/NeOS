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
| K1: IDT and interrupt handlers (needs an `iret` function form in P-Type) | next, needs P-Type work |
| K2: memory above 4 GiB, physical page allocator | planned |
| K3: timer, keyboard, scheduler | planned |
| K4: framebuffer + glass renderer (`lib/fx.p`) | planned |
| NeBoot + NeSecure: 1080p NeoGlass boot menu, Lava Lamp Liquid start-up, Bedrock recovery shell, tiled terminal, password-sealed drive | done, see [docs/NEBOOT.md](docs/NEBOOT.md) |

The previous Rust prototype of the desktop lives in the original local NeOS folder; it is the design
reference for the shell, apps and agents, to be rebuilt in P-Type on top of this kernel.

P-Type gaps found while building NeOS are tracked in [docs/PTYPE-NEEDS.md](docs/PTYPE-NEEDS.md).
