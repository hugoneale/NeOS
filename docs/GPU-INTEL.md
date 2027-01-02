# Intel graphics

**State: switched off everywhere** (`I9_ON` in `gpu/intel.p` is 0). The driver is written and compiles. It has drawn nothing yet, not even on a stand-in.

It is meant for the graphics inside Intel Core processors of 2015 to 2020 (generation 9: Skylake, Kaby Lake, Coffee Lake, Comet Lake, and the small Gemini Lake kin), by PCI number.

It follows the same plan as [GPU-AMD.md](GPU-AMD.md), which came later and is further along:

- `gpu/intel/build.sh` has Mesa's compiler for Intel chips make the shaders and the fixed state ahead of time (`recipe.c`, `gen9.txt`); `data.py` turns that into P-Type.
- These chips need no firmware to draw. The driver sets up page tables of its own for the chip, sends each picture as one buffer of commands through the execution
  list registers, and keeps the display mode the firmware set.
- Before a picture that was just drawn is read, or one being read is drawn into again, the chip is told to finish.

Next: a stand-in that runs the chip's shader code, as `tests/amd` does for AMD. Then newer chips (Tiger Lake and on, generation 12), which need a second recipe.
