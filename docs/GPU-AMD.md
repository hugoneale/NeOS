# AMD graphics

**State: switched off on real PCs.** The driver (`gpu/amd.p`) draws the whole desktop on a stand-in for the chip. It has never run on a real one.
`AM_ON` in `gpu/amd.p` is 0: until that is changed, a real chip is found, left alone, and the processor draws as before.

## Which chips

| Chip | PCI | In | Driver |
|---|---|---|---|
| Renoir, Lucienne (GC 9.3, Vega) | 1002:1636, 1002:164c | Ryzen 4000 and some Ryzen 5000 laptops and desktops, such as the Ryzen 5 5500U | `gpu/amd.p`, on the stand-in only |
| Cezanne, Barcelo (GC 9.3, Vega) | 1002:1638, 1002:15e7 | the other Ryzen 5000 processors | not listed: nearly the same engine, but its own firmware files and register lists to add |
| Graphics of the Ryzen 7000 and 9000 desktop processors (GC 10.3.6, RDNA 2) | 1002:164e, 1002:13c0 | Ryzen 7 9700X | next: see below |
| Radeon RX cards | many | | later |

## How it works

1. **What is prepared ahead of time.** NeOS has a fixed set of shaders, so it needs no compiler for the chip. `gpu/amd/build.sh` has Mesa's RADV driver
   compile them on the developer's computer (RADV can pretend to have a chip) and writes down the commands for one draw with each
   (`recipe.c`). `pick.py` finds out which words depend on sizes, addresses and constants, and keeps the rest as lists: `renoir.txt`.
   `start.py` reads the registers and start lists out of Linux's source: `renoir-start.txt`. `pack.py` puts both and the firmware into the
   asset pack (378 KB before packing). No code of Mesa or Linux is in NeOS.
2. **Finding memory.** The firmware has set a part of the PC's memory aside for the chip (512 MB on many laptops). The driver uses a piece of it well behind
   the firmware's picture, and tells the chip it may reach that memory and nothing else. There are no page tables, and nothing the chip does
   reaches NeOS's own memory.
3. **Firmware.** The chip's security processor checks AMD's signature on nine pieces of firmware and loads them. The files are in
   `assets/firmware/amdgpu`, under AMD's own licence (`LICENSE.amdgpu` there, also on the disc).
4. **Drawing.** Each picture is one buffer of commands on the front end's ring. Before a picture that was just drawn is read, and before one that is being
   read is drawn into again, the driver has the chip finish (`am_settle`). When the chip is silent for three seconds the processor takes over.
5. **The screen.** The display part keeps the mode the firmware set. Only the address it reads from changes, between two pictures, so nothing tears.
   When the driver stops, the firmware's picture is put back.

## How it was checked

| Check | What it shows |
|---|---|
| `tests/test_gpu.py OUT amd` | Six screens drawn by the driver against the same six drawn by the processor. Mean difference 0.8 to 1.7 of 255; the largest is the picture tile, which shows another picture by then |
| `tests/test_amd.py` | A chip with a real laptop's numbers gets not one register write. A chip that takes its firmware and then never answers is given up and NeOS goes on |
| `tests/amd/record.py VRAM FILE check` | The last picture, drawn again outside NeOS in steps through a pretended Linux, comes out the same. Pretended chips that stop, draw nothing or lose one buffer are reported as such |

The **stand-in** (`tests/amd`) is a device for QEMU with the registers the driver touches, the security processor's ring and the front end. It takes the driver's real
commands and runs the real machine code of the shaders, and complains about addresses outside the chip's memory, unknown state, and wrong order of drawing
and reading. It was written from public descriptions (AMD's Vega ISA document, Mesa's register database, the encodings LLVM prints).

**What it cannot show**: whether a real chip accepts the start as written, caches, timing, power and clocks, and any place where driver and stand-in share a
mistake. The addresses of registers come from one list for both. These tests need a QEMU built with the stand-in (`tests/amd/build.sh`) and so are not
run by GitHub.

## What a real chip said

**2 January 2027, Ryzen 5 5500U (Lucienne, 1002:164c), under Linux: it stopped.** `replay.py` gave it a whole picture at once. Ten seconds later Linux restarted the
graphics; nothing else was lost. Linux's own note (the "device coredump") shows the front end waiting for the pixel shaders after the second thing drawn, with
almost every drawing unit busy and the texture unit idle.

| Found | Now |
|---|---|
| The pretended chip Mesa was asked about had no list of usable compute units, so the recipe said "shaders may run on: none" (`SPI_SHADER_PGM_RSRC3_*` = `003f0000`) | The list is filled in; `gpu/amd/pick.py` refuses a recipe without it, and so does the stand-in |
| It also had no firmware version, so Mesa used the old way to set the primitive type (packet `79` with an index). Firmware from ME 26 on wants packet `7a`; the laptop has 167 | Real version numbers; `pick.py` and the stand-in refuse the old form |

**2 January 2027, the same laptop, second version: it stopped again, at step 5 of 15.** An empty command, a word written to memory, the chip's own "finished" and all
settings went through in under half a millisecond each. The first rectangle did not finish.

| Found | Now |
|---|---|
| `recipe.c` leaves out the zeros at the end of a piece of memory, and the last packet of `PRE` lost its three. It swallowed the command behind it, which sets the upper half of the pixel shader's address (`SPI_SHADER_PGM_HI_PS`). The register kept what the desktop had put there, and the chip fetched shader code from nowhere. This also explains the page fault in the first note | `pick.py` completes the packet and refuses one that is cut off |
| The stand-in began with zeros in those registers, so it never saw this | It begins every buffer with another program's leftovers. With the old commands it stopped at the laptop's step |

The registers at the first rectangle were then compared one by one with what Mesa sends for the same thing: only addresses, and the last digit of two rounded numbers, differ.

**2 January 2027, the same laptop, third version: all 16 steps finished.** Wallpaper, windows, text and glass came out as on the stand-in (mean difference under 0.3 of 255), a whole
picture in 3 to 6 ms. But some of what is drawn never arrived, and everything that reads it found the old content. Leaving those passes out on the stand-in gives the laptop's numbers
to the third digit.

**The same day, fourth version: all 43 steps finished, and the losses turned out to be random.** The same commands lose one pass in one run and another in the next, always a whole one, and
nothing lands anywhere else in memory. A pass drawn alone always arrives. Other addresses, other memory, no sorting into tiles, no RB+ and no fast-clear addresses make no difference.
So it looked like timing between passes, not a wrong setting.

**The same day, fifth version: a remedy.** The first four passes, 100 times for each of 28 variations. As they are, the third was lost 39 times and the fourth 74. With all context
registers written again before each draw: 0 and 0; the same after clearing them first. Writing only the shaders' registers again, waits, pauses, fuller cache flushes and no tile batches
did not stop it. The chip's counters show a lost pass's corners and triangles arriving and getting through the clipper, and then 0 pixel shader runs: it disappears in the rasterizer.

**The same day, sixth version: the cause.** Groups of registers written again one at a time: only the group with the view's registers helped (0 and 0 lost), and all others together without
it did not (53 and 71). With the remedy the whole desktop was right 20 times of 20, to the last pixel further than 8 off; without it 0 of 20. In that group are the four registers
`PA_CL_GB_VERT_CLIP_ADJ`, `VERT_DISC_ADJ`, `HORZ_CLIP_ADJ` and `HORZ_DISC_ADJ`. Mesa's other driver says of them: "If any of the GB registers is updated, all of them must be updated."
Our driver wrote only the two `CLIP_ADJ` for each new picture. It fits every observation: the first two things never got lost (everything had just been written), and a thing alone never did.
`am_view` in `gpu/amd.p` now writes all four, and the six of the viewport, at once. The stand-in draws nothing after only some of the four, which with the old commands stops at the same
thing as the laptop. 
**The same day, seventh version: right every time.** With the driver's new commands all 16 steps give the same picture, the whole desktop was right 50 times of 50 (one and the same picture each
time, at most 2 of 255 off) and nothing was lost in 100 tries. In the old way, in the same run: 0 of 50, and 32 and 79 lost. A whole picture takes about 8.5 ms, with Linux deciding how fast the
chip's clock runs. Linux also started the chip; that part of our driver has still never run on a real one.

## Towards a real chip, in this order

Each step needs the owner's yes.

1. **Under Linux**: `tests/amd/replay.py` hands one recorded NeOS picture to the real chip through Linux's own driver, in steps from an empty command
   to the whole picture, and compares each. It tries the commands, shaders, tables and textures, and not the start. The report is saved before each step. `--info` only asks Linux about the chip. Worst case: Linux restarts the graphics.
2. **In NeOS, only looking**: built, not yet run on a real PC. The disc's third entry, "NeOS with the start-up log", reads what the driver relies on and shows it under the chip's name
   (`am_look` in `gpu/amd.p`); `tests/test_amd.py` checks on the stand-in that not one register is written. Each line starts before its numbers are read, so if a PC stops there, the last line says
   at what. The lines: *graphics* revision, whose PC, place of the registers; *memory* size in MiB, first and last place for the chip and place for the processor (units of 16 MiB); *screen*, once
   for each of the four parts that read a picture: control, format, tiling, height and width, pitch, address (upper, lower half); *security* `C2PMSG_81` (not 0: its program runs), 58 (version),
   64, 35; *engine* `GB_ADDR_CONFIG`, `GRBM_STATUS`, `CP_ME_CNTL`, `RLC_CNTL`, memory once more. Last: whether the driver could use the screen, or the reason (`AMS` cell 31: 2 no picture found, 3 a
   format it does not know, 4 memory).
3. **In NeOS, drawing**, with the switch set for this one chip, from the USB stick.

Known gaps: clocks stay where the firmware left them (the power part, SMU, is not spoken to), no sleep and wake, one screen, and no video decoding.

## The others

- **Ryzen 7 9700X (GC 10.3.6)**: the same plan with a new recipe (RADV knows the chip), other firmware files (`gc_10_3_6_*`, same licence), a newer security processor
  (version 13.0.5) and display (DCN 3.1.5). `gpu/amd.p` has to learn a second set of numbers, and the newer way to hand over vertices (NGG). It only draws when a monitor is
  plugged into the mainboard's own socket.
- **Intel** (processors of 2015 to 2020): written, not tried on anything yet: [GPU-INTEL.md](GPU-INTEL.md).
- **NVIDIA (RTX 5060 Ti)**: the largest job. The card only works with NVIDIA's signed firmware running on it (GSP), started through a chain of signed
  steps, and everything is asked of that firmware by messages. Linux's new open driver for it (Nova) is itself unfinished. Shaders could come from Mesa's NVK, as here from RADV.
