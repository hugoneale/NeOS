# NeOS: where things are

Read this page, then the `CLAUDE.md` of the one folder the job is in, then only the files the job needs.
Do not read the README's status table, `docs/ROADMAP.md` or `docs/RELEASES.md` to find your way: they are history and plans, and long.

## The language, in five lines

- NeOS is written in P-Type (`*.p`), compiled by `../P-Language/bootstrap/pc-x86_64`. The P-Language checkout sits next to this one.
- There are no modules and no imports. An image is its source files joined in a fixed order and compiled as one program, so
  every function, `const` and `static` is global. Find a name with `git grep -n '^fn name'`, not by reading files.
- A function's prefix says where it lives (`sched_`, `mod_`, `ag_`, `vfs_`). Some names are defined twice on purpose: one file for
  the kernel alone, another for the full image (`*cli.p`, `*_stub.p`, `standalone.p`). Check which image you are in.
- There are no string literals. Words on the screen live in `*.txt` files and Python generators (`tools/gen*.py`, `apps/gentexts.py`,
  `boot/gentexts.py`) that write P-Type.
- Files marked "Compact P-Type" are lowered to core P-Type by `p op` during the build. Edit the source, never `build/`.

## Folders

| Folder | What it holds | Doc | Its own page |
|---|---|---|---|
| `kernel/` | x86-64 kernel: memory, scheduler, processes, drivers, network, TLS, storage. `kernel/a64/` is the AArch64 kernel | `docs/KERNEL.md` | yes |
| `boot/` | NeBoot (unlock, boot menu, terminal mode), NeSecure crypto, and `os.p`, the entry of the full image | `docs/NEBOOT.md`, `docs/INTEGRATION.md` | yes |
| `shell/` | The desktop: window manager, bars, drawing, themes, motion, saved state | `docs/WINDOWS.md`, `docs/DESIGN.md` | yes |
| `apps/` | The apps, the app SDK, the panels, the page engine (`web*.p`) | `docs/APPS.md` | yes |
| `pkg/` | Apps in a folder each: **a new app goes here** (`python3 tools/genapps.py new <name> <number>`) and changes no list by hand | `docs/APPS.md`, "Adding an app" | |
| `ai/` | VEGA and the agent harness with its five agents | `docs/AI.md`, `docs/AGENTS.md` | yes |
| `gpu/` | Drawing on a graphics card: `draw.p` (the list), `exec.p` (passes), `virgl.p`, `svga.p`, `amd.p` and `intel.p` (drivers; the last two are off on real chips, their lists made by `gpu/amd/build.sh` and `gpu/intel/build.sh`), shaders in Python | `docs/GPU.md`, `docs/GPU-AMD.md` | |
| `tips/` | What every control says after two seconds, as text. **A new control needs a line** | `docs/TIPS.md` | |
| `media/` | Sound file decoders: FLAC, MP3, Vorbis behind `snd.p` | `docs/MEDIA.md` | |
| `box/` | The Windows side of the sealed box: loader and calls (`win.p`), C library (`win_crt.p`, `win_text.p`), threads and time (`win_thr.p`), files (`win_file.p`), typing and `scanf` (`win_in.p`), the environment and single keys (`win_env.p`), mathematics that runs inside the box (`win_math.s`, made into `win_math.p` by `tools/genmath.py`), the network it is refused (`win_net.p`). Its window is `prog/box.p`, the kernel's part `kernel/box.p`, its test `tests/test_box.py` | `docs/WINAPPS.md` | |
| `install/` | The disk installer | `docs/INSTALL.md` | |
| `svc/` | Services: drivers, network and files as ring 3 programs. `svc/SVCS` lists each one's sources | `docs/SERVICES.md`, `docs/MODULES.md` | |
| `prog/` | Apps as programs outside the kernel. `prog/PROGS` lists each one's rights and sources | `docs/PROGRAMS.md` | |
| `user/` | Tiny ring 3 test programs for the kernel's self tests | `docs/KERNEL.md` | |
| `sim/` | The desktop as a Linux program, for tests without a virtual machine | | |
| `tools/` | Build scripts, generators, screenshots | | yes |
| `tests/` | One script per check | | yes |
| `docs/` | One doc per area. `DESIGN.md` is the look, `SECURITY.md` the threats, `RULES.md` the eight rules | | |

## Which image has my file

| Image | Built by | Source list |
|---|---|---|
| Kernel alone, with its boot self tests | `tools/build.sh` | `kernel/PARTS` |
| The whole system (kernel core + NeBoot + desktop + apps + AI) | `tools/build-os.sh` | `kernel/PARTS` minus what that script filters out, plus the lists inside it |
| The disc | `tools/build-iso.sh` | wraps the whole system and the installer |
| Desktop as a Linux program (`build/neos-sim`) | `tools/build_sim.sh` | the `cat` line in that script |
| NeBoot alone | `tools/build-boot.sh` | in the script |
| Apps | `tools/build_apps.sh` | `apps/PARTS` |
| Programs, services | `tools/build_progs.sh`, `tools/build_svcs.sh` | `prog/PROGS`, `svc/SVCS` |

A new `.p` file is in no image until it is added to the right list. `git grep -n 'yourfile.p' tools kernel/PARTS apps/PARTS prog/PROGS svc/SVCS` shows where a file is built.

## Running tests

Always through the wrapper. It prints one line per test and keeps the whole output in `build/logs/`:

```sh
tools/quiet.py tests/test_apps.py tests/test_windows.py
```

Run the one or two tests the folder's page names for your change. CI (`.github/workflows/test.yml`) runs everything; do not run the
whole set here. Tests that say "simulator" or "Linux program" need no virtual machine and take seconds. The rest boot QEMU.

## Do not open

These are made by a script or are data. Change the script, or search them with `git grep`; reading them whole is wasted.

- `build/` (all of it), `shell/text.p` (from `tools/gentext.py`), `apps/webgen.p` (`tools/genweb.py`), `media/mp3tab.p`,
  `media/vorbistab.p`, `kernel/confont.p`
- `assets/`, `tests/data/`, `tests/vectors/`, `tests/aml/`, `tests/web/`, `docs/*.png`
- `kernel/aml.p` (55 KB), `apps/webcss.p` (51 KB), `apps/panels.p` (51 KB), `boot/main.p` (49 KB), `apps/terminal.p` (42 KB),
  `media/mp3.p` (40 KB): read the part you need with `git grep -n '^fn '` and a line range, not the whole file.

## Every feature touches these

Keep edits to them to the few lines the feature needs, and expect other branches to have changed them:
`apps/strings.txt`, `.github/workflows/test.yml`, `docs/ROADMAP.md`, `tools/build-os.sh`, `kernel/PARTS`, `tools/gentext.py`.
